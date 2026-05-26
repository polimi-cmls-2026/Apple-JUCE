#pragma once
#include <JuceHeader.h>
#include <array>
#include "TapeBuffer.h"
#include "PlaybackHead.h"
#include "TapeFilter.h"
#include "Oscillator.h"

#define NUM_HEADS 4
#define DBFLOOR -60.f
#define SMOOTH_GAIN_TIME 0.02f

#define DEFAULT_SAFE_MODE true

/**
 * @class VolanteDelay
 * @brief The core DSP engine for the multi-tap magnetic tape delay emulation.
 *
 * VolanteDelay acts as the central orchestrator for the delay effect. It manages a shared
 * circular tape buffer and coordinates an array of independent playback/record heads.
 * * Key architectural features include:
 * - Rhythmic Morphing: Dynamically interpolates the time spacing between heads across
 * various rhythmic and mathematical patterns (e.g., Even, Triplets, Golden Ratio).
 * - Analog Feedback Loop: Sums the feedback from all active heads and processes it through
 * a non-linear tape filter (Highpass, Drive, Lowpass) before re-injecting it into the tape.
 * - Tape Mechanics: Utilizes an internal LFO with an adjustable stereo phase offset to modulate
 * delay times independently per channel, recreating the lush wow and flutter of physical tape machines.
 * - Safe Mode: A dynamic protection system that continuously monitors the combined feedback gain
 * of all active heads and clamps the master feedback to prevent runaway self-oscillation.
 * - Real-time Metering: Computes and exports precise peak magnitude values for GUI visualization.
 */
class VolanteDelay {
public:
    VolanteDelay(float wetGain = 1.0f,
        float globalFeedbackGain = 0.707, float globalDelayTime_ms = 1000, float timeSpacing = 2.0f,
        float tapeHipassFreq = 80.f, float tapeLowpassFreq = 4500.f, float tapeDrive = 1.f, //linear drive here
        float modDepthMs = 150.0f, float modRate = 0.5f,
        float stereoOffset = 0.5f, float modWaveform = 0.0f)

        :tapeFilter(tapeLowpassFreq, tapeHipassFreq, tapeDrive)
    {
        const auto targetMakeup = sqrt(jmax(1.0f, tapeFilter.getTargetDrive()));
        smoothedMakeupGain.setCurrentAndTargetValue(targetMakeup);
        this->wetGain.setCurrentAndTargetValue(wetGain);
        this->globalFeedbackGain.setCurrentAndTargetValue(globalFeedbackGain);
        this->globalDelayTime_ms = globalDelayTime_ms;
        this->timeSpacing = timeSpacing;

        this->modDepthMs.setCurrentAndTargetValue(modDepthMs);
        this->setModRate(modRate);
        this->stereoOffset.setCurrentAndTargetValue(stereoOffset / 360);
        this->setModWaveform(static_cast<int>(modWaveform));
    };

    ~VolanteDelay() {};

    void prepare(double sampleRate, int samplesPerBlock) {
        currentSampleRate = sampleRate;
        ms_to_samples = currentSampleRate / 1000.0;
        wetGain.reset(sampleRate, SMOOTH_GAIN_TIME);
        globalFeedbackGain.reset(sampleRate, SMOOTH_GAIN_TIME);
        smoothedMakeupGain.reset(sampleRate, SMOOTH_GAIN_TIME);
        modDepthMs.reset(sampleRate, 0.1f);
        stereoOffset.reset(sampleRate, 0.1f);

        lfo.prepareToPlay(sampleRate);

        tapeFilter.prepare(sampleRate);

        tapeBuffer.prepare(sampleRate);
        for (auto& head : heads) {
            head.prepare(sampleRate);
        }

        this->setGlobalDelayTimeInMS(globalDelayTime_ms); //to set the heads

        for (auto& head : heads) {
            head.snapToTargets();
        }
    }

    void reset()
    { // use when you need to stop the delay. clears memory and reset filters
        tapeBuffer.clearBuffers();
        tapeFilter.reset();

        for (int i = 0; i < NUM_HEADS; ++i)
        {
            heads[i].snapToTargets(); // snap smoothed values to target
            // delay time snapped here
        }

        // snap smoothed values to target
        modDepthMs.setCurrentAndTargetValue(modDepthMs.getTargetValue());
        stereoOffset.setCurrentAndTargetValue(stereoOffset.getTargetValue());
        globalFeedbackGain.setCurrentAndTargetValue(globalFeedbackGain.getTargetValue());
        wetGain.setCurrentAndTargetValue(wetGain.getTargetValue());
        smoothedMakeupGain.setCurrentAndTargetValue(smoothedMakeupGain.getTargetValue());
    }


    void processBlock(juce::AudioBuffer<float>& buffer) {
        juce::ScopedNoDenormals noDenormals;

        int numSamples = buffer.getNumSamples();
        int numChannels = buffer.getNumChannels();
        const bool isStereo = numChannels > 1;
        float* leftChannel = buffer.getWritePointer(0);
        float* rightChannel = isStereo ? buffer.getWritePointer(1) : nullptr;


        float lfoNormL = 0.0f; // LFO intentisy (L) ranging (0, 1)
        float lfoNormR = 0.0f; // LFO intentisy (R) ranging (0, 1)

        // Tape Delay Processing
        for (int i = 0; i < numSamples; ++i) {
            const float inL = leftChannel[i];
            const float inR = (rightChannel != nullptr) ? rightChannel[i] : inL;

            // stereo out and stereo feedback
            float outMixL = 0.0f, outMixR = 0.0f; // delay output to WET path
            float fbMixL = 0.0f, fbMixR = 0.0f; // feedback signal from tape

            // 1. LFO update
            const auto phaseDifference = stereoOffset.getNextValue();
            lfo.updatePhase();
            const double absPhaseL = lfo.getAbsolutePhase();
            const double absPhaseR = absPhaseL + phaseDifference;

            // lfo mod values normalized between 0 and 1 (unipolar and positive lfo on delay time)
            lfoNormL = ((lfo.getSampleFromPhase(absPhaseL) + 1) * 0.5);
            lfoNormR = ((lfo.getSampleFromPhase(absPhaseR) + 1) * 0.5);

            // modulation amount in samples
            const auto modDepthSamples = modDepthMs.getNextValue() * ms_to_samples;
            const float modL = lfoNormL * modDepthSamples; // TimeMod in samples L
            const float modR = lfoNormR * modDepthSamples; // TimeMod in samples R

            // 2. read from all the delay heads with modulation (they have two stereo outputs: delay out & feedback)
            for (auto& head : heads)
            {
                HeadResult hr = head.processSampleModulated(tapeBuffer, modL, modR);
                outMixL += hr.outL;
                outMixR += hr.outR;
                fbMixL += hr.fbL;
                fbMixR += hr.fbR;
            }

            // 3. DELAY INPUT (dry signal + feedback signal)
            const auto globalFbGain = globalFeedbackGain.getNextValue();
            const auto totalFeedbackL = fbMixL * globalFbGain;
            const auto totalFeedbackR = fbMixR * globalFbGain;

            float recordL = inL + totalFeedbackL;
            float recordR = inR + totalFeedbackR;

            // 4. Tape process on 'input + feedback' signal
            // Hipass -> drive -> soft-clip -> Lowpass 
            // (soft-clip introduces gain reduction inside feedback loop to avoid explosions).
            tapeFilter.processSample(recordL, recordR); // modifies the samples IN-PLACE (by reference)

            // 5. MAKUP GAIN (on the 'out' signal, never on feedback signal!)
            const auto safeMakeupGain = smoothedMakeupGain.getNextValue();
            outMixL *= safeMakeupGain;
            outMixR *= safeMakeupGain;

            // 6. WRITE ON TAPE
            tapeBuffer.writeSample(recordL, recordR);
            tapeBuffer.advancePointer();

            // 7. Final MIX OUT
            const auto currentWetGain = wetGain.getNextValue();

            const auto totalWetL = outMixL * currentWetGain;
            const auto totalWetR = outMixR * currentWetGain;

            // Safety hard-clip ceiling (Transparent as long as output is below 0dBFS)
            leftChannel[i] = juce::jlimit(-1.0f, 1.0f, totalWetL);
            if (isStereo) { rightChannel[i] = juce::jlimit(-1.0f, 1.0f, totalWetR); } // there is a warning, but this line is 100% safe

        }
    }


    //SETTERS
    //DELAY GLOBALS (GAINS & TIMES)
    void setGlobalDelayTimeInMS(float newDelay_in_ms) {
        //set global delay
        globalDelayTime_ms = newDelay_in_ms;
        updateDelays();
    }

    void setTimeSpacing(float newSpacing) {
        jassert(newSpacing >= 1.0 && newSpacing <= 9.0); // number of spacing declared in plugin parameters
        timeSpacing = newSpacing;
        updateDelays();
    }
    const std::array<float, 4> getSpacingValues()
    {
        return current_spacing_values;
    }

    void setGlobalWetGain(float wetGain) {
        this->wetGain.setTargetValue(Decibels::decibelsToGain(wetGain, DBFLOOR));
    }
    const float getGlobalWetGain() { return wetGain.getTargetValue(); }

    void setGlobalFbGain(float fbGain) {
        if (!isSafeModeActive) {
            globalFeedbackGain.setTargetValue(fbGain);
        }
        else { // safe mode active
            auto safeFb = juce::jmin(fbGain, getFeedbackSafeThreshold());
            globalFeedbackGain.setTargetValue(safeFb);
            updateFeedbackSafeThreshold();
            
            // to do: notify host of parameter changed
            { }
        }
    }
    const float getGlobalFbGain() { return globalFeedbackGain.getTargetValue(); }

    // Filters
    void setTapeLowpass(float newCutoffFreq) { tapeFilter.setLowpassFreq(newCutoffFreq); }
    void setTapeHipass(float newCutoffFreq) { tapeFilter.setHipassFreq(newCutoffFreq); }
    void setTapeDrive(float newDrive)
    {
        tapeFilter.setDrive(newDrive);
        auto safeMakeup = sqrt(jmax(1.0f, tapeFilter.getTargetDrive())); // drive < 1 causes samples to range over limit [-1, 1]  // sqrt smooths out the makeup, otherwise delay tails would cover the dry signal
        smoothedMakeupGain.setTargetValue(safeMakeup);
    }

    //Time Modulation
    void setModRate(float newRate) {
        lfo.setFrequency(juce::jmax(0.001f, newRate));
    }
    void setModDepth(float newDepthIn_ms) {
        modDepthMs.setTargetValue(newDepthIn_ms);
    }
    void setModWaveform(int newWaveform) {
        lfo.setWaveform(newWaveform);
    }
    void setModStereoOffset(float newOffset) {
        // new offset between 0 and 1
        stereoOffset.setTargetValue(newOffset);
    }

    // HEADS Params
    void setHeadEchoLevel(int headIndex, float newEchoLevel) {
        heads[headIndex].setEchoLevel(newEchoLevel);
    }
    void setHeadFeedbackLevel(int headIndex, float newFeedback) {
        heads[headIndex].setFeedbackLevel(newFeedback);
        updateFeedbackSafeThreshold();
    }
    void setHeadPan(int headIndex, float newPan) {
        auto value = (newPan + 1) * 0.5;
        heads[headIndex].setPan(value);
    }
    void setHeadFeedbackPan(int headIndex, float newFbPan)
    {
        auto value = (newFbPan + 1) * 0.5;
        heads[headIndex].setFeedbackPan(value);
        updateFeedbackSafeThreshold();
    }

    void setHeadParams(int headIndex, float echoLevel, float feedbackLevel, float outPan) {
        this->setHeadEchoLevel(headIndex, echoLevel);
        this->setHeadFeedbackLevel(headIndex, feedbackLevel);
        this->setHeadPan(headIndex, outPan);
        updateFeedbackSafeThreshold();
    }


    // SAFE MODE
    // returns the normalized threshold of the feedback gain over which the delay self-oscillates
    const float getFeedbackSafeThreshold() { return normSafeFeedbackThreshold; }

    void setSafeModeActive(bool newState) {
        isSafeModeActive = newState;
        if (isSafeModeActive) {
            updateFeedbackSafeThreshold();
        }
    }
    const bool getSafeModeState() { return isSafeModeActive; }

    std::function<void(float)> onFeedbackInternalUpdate; //this function tells PROCESSOR to notify host of param change
    // END SAFE MODE


private:
    void updateFeedbackSafeThreshold()
    {
        float totalFbL = 0.0f;
        float totalFbR = 0.0f;

        // Calculate the maximum possible energy accumulation per channel
        for (int i = 0; i < NUM_HEADS; ++i)
        {
            float fbLevel = heads[i].getTargetFeedback();
            float panValue = heads[i].getTargetFeedbackPan();

            // Constant Power Math for the worst-case scenario
            float posL = std::max(0.0f, panValue * 2.0f - 1.0f);
            float posR = std::min(1.0f, panValue * 2.0f);

            // Maximum potential gain injected into the Left channel from both tape channels
            float maxInjectionL = std::cos(posL * juce::MathConstants<float>::halfPi) +
                std::cos(posR * juce::MathConstants<float>::halfPi);

            // Maximum potential gain injected into the Right channel from both tape channels
            float maxInjectionR = std::sin(posL * juce::MathConstants<float>::halfPi) +
                std::sin(posR * juce::MathConstants<float>::halfPi);

            totalFbL += fbLevel * maxInjectionL;
            totalFbR += fbLevel * maxInjectionR;
        }

        // The true danger is whichever channel is accumulating the most energy
        float maxReturnGain = std::max(totalFbL, totalFbR);

        if (maxReturnGain <= 0.0f) {
            normSafeFeedbackThreshold = 1.0f;
            return;
        }

        // The safe limit is inversely proportional to the maximum energy buildup
        const float safeLimit = 1.0f / maxReturnGain;

        normSafeFeedbackThreshold = std::min(safeLimit, 1.0f);

        if (isSafeModeActive) {
            auto safeFB = jmin(normSafeFeedbackThreshold, globalFeedbackGain.getTargetValue());
            globalFeedbackGain.setTargetValue(safeFB);

            if (onFeedbackInternalUpdate) onFeedbackInternalUpdate(safeFB);
        }
    }

    void updateDelays() {
        // either GlobalDelayTime or Spacing has changed, we must update the delay time for every head
        // every head will have it's delay set as a fraction of the global delay time defined by the spacing arrays

        jassert(NUM_HEADS == 4); //if you change number of heads you need to redefine the "spacing" arrays
        jassert(timeSpacing >= 1.0f && timeSpacing <= 11.00f); // parameter should have this range

        // get the integer part (index) + fractional part (for linear interpolation)
        int interpIndex = static_cast<int>(timeSpacing - 1); // from range 1-11 to correct range 0 - 10
        float interpFactor = timeSpacing - 1 - interpIndex; // range 0.0 - 1.0

        // protection from index out of bounds
        int nextIndex = std::min(interpIndex + 1, static_cast<int>(spacingPatterns.size() - 1));

        //get fractions of the global delay time
        current_spacing_values = interpolateArray(spacingPatterns[interpIndex], spacingPatterns[nextIndex], interpFactor);

        //set individual delay times
        for (int i = 0; i < NUM_HEADS; ++i) {
            auto delay_in_smp = static_cast<float>((globalDelayTime_ms * 0.001f) * currentSampleRate);
            heads[i].setDelayTimeInSamples(delay_in_smp * current_spacing_values[i]);
        }
    }

    //returns a new array in which entries are calculated as linear interpolation of the 2 arrays given as arguments
    std::array<float, 4> interpolateArray(const std::array<float, 4>& array1, const std::array<float, 4>& array2, float interpolation) {
        jassert(array1.size() == array2.size());
        std::array<float, 4> result = {};
        for (int i = 0; i < array1.size(); ++i) {
            result[i] = (array1[i] * (1.0f - interpolation) + array2[i] * interpolation);
        }
        return result;
    }

    double currentSampleRate = 44100.0;
    double ms_to_samples = currentSampleRate / 1000.0;
    bool isSafeModeActive = DEFAULT_SAFE_MODE; // if active, prevents user from setting feedback params that cause self-oscillation
    float normSafeFeedbackThreshold = 0.25; // normalized feedback value over which the delay auto-oscillates

    TapeBuffer tapeBuffer;
    std::array<PlaybackHead, NUM_HEADS> heads;

    TapeFilter tapeFilter;


    NaiveOscillator lfo;
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> modDepthMs; // linear smoothing, so that depth=0.0 is allowed
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> stereoOffset; // 0.0 to 1.0 (equivalent to 0 to 360 degrees)

    /*juce::SmoothedValue<float, ValueSmoothingTypes::Linear> dryGain;*/
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> wetGain;
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> globalFeedbackGain;
    juce::SmoothedValue<float> smoothedMakeupGain;

    float globalDelayTime_ms = 1000.0f;
    float timeSpacing = 0.0f;


    // collection of time coefficient. each number represent a fraction of the master delay time applied to the single delay head
    // Ordered from left to right in the GUI Slider:
    /*const std::array<float, NUM_HEADS> diffusionReversed =  { 0.150f,  0.30f,  0.50f,  0.80f };
    const std::array<float, NUM_HEADS> goldenRatio =         { 0.236f, 0.382f, 0.618f, 1.0f  };
    const std::array<float, NUM_HEADS> prime =               { 0.181f, 0.454f, 0.727f, 1.0f  };
    const std::array<float, NUM_HEADS> silverRatio =         { 0.293f, 0.414f, 0.707f, 1.0f  };
    const std::array<float, NUM_HEADS> triplets =            { 0.333f, 0.50f,  0.666f, 1.0f  };
    const std::array<float, NUM_HEADS> even =                { 0.25f,  0.5f,   0.75f,  1.0f  };
    const std::array<float, NUM_HEADS> swing =               { 0.33f,  0.43f,  0.83f,  0.93f };
    const std::array<float, NUM_HEADS> goldenRatioReversed = { 0.382f, 0.618f, 0.854f, 1.0f  };
    const std::array<float, NUM_HEADS> clave =               { 0.375f, 0.75f,  0.875f, 1.0f };
    const std::array<float, NUM_HEADS> accel =               { 0.4f,   0.7f,   0.9f,   1.0f  };
    const std::array<float, NUM_HEADS> diffusion =           { 0.82f,  0.88f,  0.94f,  1.0f  };*/

    const std::array<float, NUM_HEADS> diffusionReversed = { 0.15f,  0.30f,  0.50f,  0.80f };
    const std::array<float, NUM_HEADS> goldenRatio = { 0.236f, 0.382f, 0.618f, 1.0f };
    const std::array<float, NUM_HEADS> even = { 0.25f,  0.5f,   0.75f,  1.0f };
    const std::array<float, NUM_HEADS> silverRatio = { 0.293f, 0.414f, 0.707f, 1.0f };
    const std::array<float, NUM_HEADS> triplets = { 0.333f, 0.50f,  0.666f, 1.0f };
    const std::array<float, NUM_HEADS> swing = { 0.33f,  0.43f,  0.83f,  0.93f };
    const std::array<float, NUM_HEADS> clave = { 0.375f, 0.75f,  0.875f, 1.0f };
    const std::array<float, NUM_HEADS> accel = { 0.4f,   0.7f,   0.9f,   1.0f };
    const std::array<float, NUM_HEADS> diffusion = { 0.82f,  0.88f,  0.94f,  1.0f };


    std::array<float, NUM_HEADS> current_spacing_values = { 0.25f, 0.5f, 0.75f, 1.0f }; //spacing: even

    // ordered using "center of gravity": for every array, I calculated the sum of the entries, and ordered the arrays from small to big
    //std::vector<std::array<float, 4>> spacingPatterns = { diffusionReversed, goldenRatio, prime,
    //silverRatio, triplets, even, swing, goldenRatioReversed, clave, accel, diffusion};

    std::vector<std::array<float, 4>> spacingPatterns = { diffusionReversed, goldenRatio, even,
    silverRatio, triplets, swing, clave, accel, diffusion };

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(VolanteDelay)
};