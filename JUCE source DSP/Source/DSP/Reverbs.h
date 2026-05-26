#pragma once
#include <JuceHeader.h>

#define NUM_DELAYS 4

/**
 * @brief a simple All-pass filter to smooth out transient
 */
struct SchroederAPF
{
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Linear> delay;
    float g = 0.5f; // "Diffusion" parameter (0.0 to 0.99)

    SchroederAPF() : delay(48000)
    {}

    void prepare(const juce::dsp::ProcessSpec& spec, float delayMs)
    {
        delay.prepare(spec);
        delay.setMaximumDelayInSamples(spec.sampleRate * 0.1f); // max 100ms
        delay.setDelay((delayMs / 1000.0f) * spec.sampleRate);
    }

    void reset() { delay.reset(); }

    float processSample(float input)
    {
        // Schroeder All-Pass standard equation:
        // v[n] = x[n] + g * v[n-D]
        // y[n] = -g * v[n] + v[n-D]

        float delayed = delay.popSample(0);
        float v = input + (g * delayed);
        delay.pushSample(0, v);

        return (-g * v) + delayed;
    }

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(SchroederAPF)
};



#define MOD_MULTIPLIER 18.0f
// ==============================================================================
// DEFAULT PARAMETER MACROS
// ==============================================================================
#define LUSH_REV_DEFAULT_MIX        0.50f
#define LUSH_REV_DEFAULT_DECAY      0.85f   // 0.0 to 0.99 (Feedback coefficient)
#define LUSH_REV_DEFAULT_LOWPASS    4500.0f // Lowpass cutoff in Hz
#define LUSH_REV_DEFAULT_HIPASS     80.0f   // hipass cutoff in Hz
#define LUSH_REV_DEFAULT_MOD_RATE   1.2f    // LFO Hz for chorus effect
#define LUSH_REV_DEFAULT_MOD_DEPTH  0.4f    // 0.0 to 1.0
#define LUSH_REV_MAX_DELAY_MS       150.0f  // Max buffer allocation
#define LUSH_REV_DIFFUSION       0.6f    // all-pass diffusion parameter

/**
 * @class LushAmbientReverb
 * @brief A Modulated Feedback Delay Network (FDN) reverb for lush, ambient tails.
 * * Uses a 4-channel Householder matrix for maximum diffusion and modulated
 * delay lines to avoid metallic ringing, resulting in a smooth, chorused tail.
 */
class LushAmbientReverb
{
public:
    LushAmbientReverb(float mix = LUSH_REV_DEFAULT_MIX, float decay = LUSH_REV_DEFAULT_DECAY,
        float cutoff_lowpass = LUSH_REV_DEFAULT_LOWPASS, float cutoff_highpass = LUSH_REV_DEFAULT_HIPASS,
        float modDepth = LUSH_REV_DEFAULT_MOD_DEPTH, float modRate = LUSH_REV_DEFAULT_MOD_RATE, float diffusionAmount = LUSH_REV_DIFFUSION)
        : mix(mix),
        decay(decay),
        cutoff_lowpass(cutoff_lowpass),
        cutoff_hipass(cutoff_highpass),
        modDepth(modDepth),
        modRate(modRate),
        diffusionAmount(diffusionAmount)
    {
        // Initialize LFOs with sine waves
        for (auto& lfo : lfos)
        {
            lfo.initialise([](float x) { return std::sin(x); });
        }
        this->setDecayTimeInSeconds(decay);
    }

    ~LushAmbientReverb() = default;

    void prepare(double newSampleRate, int samplesPerBlock)
    {
        // Stereo specs (Plugin I/O )
        juce::dsp::ProcessSpec spec;
        spec.sampleRate = newSampleRate;
        spec.maximumBlockSize = samplesPerBlock;
        spec.numChannels = 2;

        sampleRate = spec.sampleRate;

        // MONO specs (Feedback Delay Network components)
        juce::dsp::ProcessSpec monoSpec = spec;
        monoSpec.numChannels = 1;

        const float apfDelaysMs[NUM_DELAYS] = { 2.3f, 3.1f, 4.7f, 5.9f };

        for (int i = 0; i < NUM_DELAYS; ++i)
        {
            // Prepare delay lines with linear interpolation
            delayLines[i].prepare(monoSpec);
            delayLines[i].setMaximumDelayInSamples(monoSpec.sampleRate * (LUSH_REV_MAX_DELAY_MS / 1000.0f));

            // Prepare dampening filters (Lowpass/hipass inside the feedback loop)
            filters_lowpass[i].prepare(monoSpec);
            filters_lowpass[i].setType(juce::dsp::StateVariableTPTFilterType::lowpass);
            filters_lowpass[i].setCutoffFrequency(cutoff_lowpass);

            filters_hipass[i].prepare(monoSpec);
            filters_hipass[i].setType(juce::dsp::StateVariableTPTFilterType::highpass);
            filters_hipass[i].setCutoffFrequency(cutoff_hipass);

            // Prepare LFOs for modulation
            lfos[i].prepare(monoSpec);

            // Prime-ish numbers for base delay times to minimize overlapping resonances (in ms).
            // Tuned for a wide, ambient spatialization.
            const float baseDelaysMs[NUM_DELAYS] = { 43.0f, 53.0f, 67.0f, 79.0f };
            baseDelaySamples[i] = (baseDelaysMs[i] / 1000.0f) * sampleRate;

            // Slightly offset LFO frequencies to decouple the modulation per channel
            lfos[i].setFrequency(modRate * (1.0f + (i * 0.15f)));

            // All-pass diffusor
            diffusionFilters[i].prepare(monoSpec, apfDelaysMs[i]);
            diffusionFilters[i].g = diffusionAmount;
        }

        reset();
    }

    void reset()
    {
        for (int i = 0; i < NUM_DELAYS; ++i)
        {
            delayLines[i].reset();
            filters_lowpass[i].reset();
            filters_hipass[i].reset();
            lfos[i].reset();
            diffusionFilters[i].reset();
        }
    }

    void processBlock(juce::AudioBuffer<float>& buffer)
    {
        juce::dsp::AudioBlock<float> block(buffer);
        juce::dsp::ProcessContextReplacing<float> context(block);
        process(context);
    }

    template <typename ProcessContext>
    void process(const ProcessContext& context)
    {
        auto&& inBlock = context.getInputBlock();
        auto&& outBlock = context.getOutputBlock();

        const int numSamples = inBlock.getNumSamples();
        const int numChannels = outBlock.getNumChannels();

        if (numChannels == 0) return;

        auto* outL = outBlock.getChannelPointer(0);
        auto* outR = (numChannels > 1) ? outBlock.getChannelPointer(1) : outL;

        const auto* inL = inBlock.getChannelPointer(0);
        const auto* inR = (inBlock.getNumChannels() > 1) ? inBlock.getChannelPointer(1) : inL;

        for (int i = 0; i < numSamples; ++i)
        {
            // 1. Sum input to mono to feed the reverb tank
            float monoIn = (inL[i] + inR[i]) * 0.5f;

            // 2. Modulate delay times & Read current samples from delays
            float delayOut[NUM_DELAYS];
            for (int d = 0; d < NUM_DELAYS; ++d)
            {
                // LFO outputs -1.0 to 1.0. We modulate the delay time (e.g., +/- 6.0 samples)
                float lfoVal = lfos[d].processSample(0.0f);
                float currentDelay = baseDelaySamples[d] + (lfoVal * modDepth * MOD_MULTIPLIER);

                delayLines[d].setDelay(currentDelay);
                delayOut[d] = delayLines[d].popSample(0);
            }

            // 3. FDN Matrix (Householder reflection for maximum diffusion)
            float sum = (delayOut[0] + delayOut[1] + delayOut[2] + delayOut[3]) * 0.5f;

            for (int d = 0; d < NUM_DELAYS; ++d)
            {
                // Calculate feedback sample
                float feedback = delayOut[d] - sum;

                // Apply decay time
                feedback *= decay;

                // Apply damping (high frequency roll-off in the tail)
                feedback = filters_lowpass[d].processSample(0, feedback);
                feedback = filters_hipass[d].processSample(0, feedback);

                // Apply diffusion (Scroeder All-pass)
                feedback = diffusionFilters[d].processSample(feedback);

                // Push back into the delay line
                delayLines[d].pushSample(0, monoIn + feedback);
            }

            // 4. Stereo Output Mix (Simple pseudo-stereo spread from the 4 channels)
            float wetL = (delayOut[0] - delayOut[1]) * invSqrtTwo;
            float wetR = (delayOut[2] - delayOut[3]) * invSqrtTwo;

            // 5. Apply Dry/Wet Mix
            outL[i] = (inL[i] * (1.0f - mix)) + (wetL * mix);
            if (numChannels > 1)
            {
                outR[i] = (inR[i] * (1.0f - mix)) + (wetR * mix);
            }
        }
    }

    // ==============================================================================
    // SETTERS
    // ==============================================================================
    void setMix(float newMix) { mix = juce::jlimit(0.0f, 1.0f, newMix); }

    // sets the feedback of the FDN
    void setDecay(float newFDNfeedback) { decay = juce::jlimit(0.0f, 0.99f, newFDNfeedback); }

    /**
     * @brief Sets the reverb decay based on RT60 time (in seconds) rather than a raw feedback coefficient.
     * Calculates the required feedback multiplier using the average length of the delay lines.
     * * @param targetRT60 Time in seconds for the reverb tail to drop by 60dB.
     */
    void setDecayTimeInSeconds(float targetRT60)
    {
        // Prevent division by zero or unnaturally short tails
        if (targetRT60 <= 0.1f)
        {
            decay = 0.0f;
            return;
        }

        // Average delay time across the 4 lines (43, 53, 67, 79 ms) in seconds
        const float avgDelayTimeSec = 0.0605f;

        // RT60 to Feedback Coefficient formula: g = 10^(-3 * D / RT60)
        float calculatedFeedback = std::pow(10.0f, (-3.0f * avgDelayTimeSec) / targetRT60);

        // Ensure the feedback remains within safe bounds to prevent runaway oscillation
        decay = juce::jlimit(0.0f, 0.99f, calculatedFeedback);
    }

    void setModDepth(float newDepth) { modDepth = juce::jlimit(0.0f, 1.0f, newDepth); }

    void setModRate(float newRateHz)
    {
        modRate = juce::jlimit(0.1f, 10.0f, newRateHz);
        for (int i = 0; i < NUM_DELAYS; ++i)
            lfos[i].setFrequency(modRate * (1.0f + (i * 0.15f)));
    }

    void setLowpassFreq(float newCutoffFreq)
    {
        cutoff_lowpass = juce::jlimit(200.0f, 20000.0f, newCutoffFreq);
        for (auto& filter : filters_lowpass)
            filter.setCutoffFrequency(cutoff_lowpass);
    }

    void setHipassFreq(float newCutoffFreq)
    {
        cutoff_hipass = juce::jlimit(20.0f, 2000.0f, newCutoffFreq);
        for (auto& filter : filters_hipass)
            filter.setCutoffFrequency(cutoff_hipass);
    }

    void setDiffusion(float newDiffusion)
    {
        // range betweee: 0.0 (no diffusion) and 0.95 (extreme diffusion)
        diffusionAmount = juce::jlimit(0.0f, 0.95f, newDiffusion);

        for (auto& apf : diffusionFilters)
            apf.g = diffusionAmount;
    }

private:
    // Core JUCE DSP blocks
    juce::dsp::DelayLine<float, juce::dsp::DelayLineInterpolationTypes::Linear> delayLines[4];
    juce::dsp::StateVariableTPTFilter<float> filters_lowpass[NUM_DELAYS];
    juce::dsp::StateVariableTPTFilter<float> filters_hipass[NUM_DELAYS];
    juce::dsp::Oscillator<float> lfos[NUM_DELAYS];

    // Nested Allpass
    SchroederAPF diffusionFilters[NUM_DELAYS];

    // Parameter states
    float mix;
    float decay; // technically a feedback parameter (0.0 - 1.0). you can set it directly in setDecay, or set the time in setDecayTimeInSeconds
    float cutoff_lowpass;
    float cutoff_hipass;
    float modDepth;
    float modRate;
    float diffusionAmount = 0.6f;

    // Internal states
    double sampleRate = 44100.0;
    float baseDelaySamples[NUM_DELAYS] = { 0.0f };
    const float invSqrtTwo = 0.7071067811865475f; // 0.7071067811865475 = 1 / sqrt(2)

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(LushAmbientReverb)
};