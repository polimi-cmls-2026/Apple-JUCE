#pragma once
#include <JuceHeader.h>
#include <algorithm>
#include <cmath>

// ==============================================================================
// DEFAULT PARAMETERS
// ==============================================================================
#define DEFAULT_DUCKER_THRESHOLD_DB -20.0f
#define DEFAULT_DUCKER_DEPTH 0.5f        // Range: 0.0 (off) to 1.0 (full ducking)
#define DEFAULT_DUCKER_ATTACK_MS 10.0f
#define DEFAULT_DUCKER_RELEASE_MS 150.0f

#define DBFLOOR -60.0f

/**
 * @class SmoothDucker
 * @brief A highly musical, one-pole envelope follower designed for sidechain ducking.
 *
 * This class applies smooth gain reduction to a main audio signal based on the
 * amplitude of a secondary (sidechain) signal. It uses an exponential, analog-modeled
 * envelope with separate attack and release times to prevent clicks, zipper noise,
 * and unnatural pumping.
 * Perfect for tucking delay/reverb tails behind dry transient signals.
 */
class SmoothDucker
{
public:
    SmoothDucker(float threshold_dB = DEFAULT_DUCKER_THRESHOLD_DB, float depth_normalized = DEFAULT_DUCKER_DEPTH, 
                 float attack_ms = DEFAULT_DUCKER_ATTACK_MS, float release_ms = DEFAULT_DUCKER_RELEASE_MS)
    {
        // Initialize with defaults
        setThreshold(threshold_dB);
        setDepth(depth_normalized);
        setAttackTime(attack_ms);
        setReleaseTime(release_ms);
    }

    ~SmoothDucker() {}

    /**
     * @brief Prepares the ducker for playback, resetting internal states.
     * @param sr The sample rate of the audio engine.
     */
    void prepareToPlay(double sr)
    {
        sampleRate = sr;
        envelope = 0.0f;
        updateCoefficients();
    }

    // ==============================================================================
    // SETTERS
    // ==============================================================================

    /**
     * @brief Sets the volume threshold above which ducking occurs.
     * @param newThresholdDB Threshold in Decibels (e.g., -20.0f).
     */
    void setThreshold(float newThresholdDB)
    {
        thresholdLinear = juce::Decibels::decibelsToGain(newThresholdDB, DBFLOOR);
    }

    /**
     * @brief Sets the intensity of the ducking effect.
     * @param newDepth Normalized range [0.0, 1.0]. 0.0 = no ducking, 1.0 = max gain reduction.
     */
    void setDepth(float newDepth)
    {
        duckingDepth = juce::jlimit(0.0f, 1.0f, newDepth);
    }

    /**
     * @brief Sets the attack time (how fast the ducking reacts to transients).
     * @param newAttackMs Attack time in milliseconds.
     */
    void setAttackTime(float newAttackMs)
    {
        if (attackTime != newAttackMs)
        {
            attackTime = juce::jmax(0.1f, newAttackMs); // Prevent div by zero
            updateCoefficients();
        }
    }

    /**
     * @brief Sets the release time (how fast the signal recovers after ducking).
     * @param newReleaseMs Release time in milliseconds.
     */
    void setReleaseTime(float newReleaseMs)
    {
        if (releaseTime != newReleaseMs)
        {
            releaseTime = juce::jmax(0.1f, newReleaseMs); // Prevent div by zero
            updateCoefficients();
        }
    }

    // ==============================================================================
    // DSP PROCESSING
    // ==============================================================================

    /**
     * @brief Processes the audio buffers, applying gain reduction to the mainBuffer.
     * @param mainBuffer The buffer to be attenuated (e.g., the Wet Delay/Reverb signal).
     * @param scBuffer The sidechain reference buffer (e.g., the Dry Input signal).
     */
    void processBlock(juce::AudioBuffer<float>& mainBuffer, const juce::AudioBuffer<float>& scBuffer)
    {
        const int numSamples = mainBuffer.getNumSamples();
        const int numChannels = mainBuffer.getNumChannels();

        // Read pointers for the sidechain (fallback to L if mono sidechain is provided)
        auto scDataL = scBuffer.getReadPointer(0);
        auto scDataR = scBuffer.getNumChannels() > 1 ? scBuffer.getReadPointer(1) : scDataL;

        auto mainData = mainBuffer.getArrayOfWritePointers();

        // Convert threshold from linear gain back to dB for processing
        // (We calculate it once per block to save CPU)
        float thresholdDb = juce::Decibels::gainToDecibels(thresholdLinear, DBFLOOR);

        for (int s = 0; s < numSamples; ++s)
        {
            // 1. DETECTION: Get the absolute peak between L and R channels
            float inputAbs = std::max(std::abs(scDataL[s]), std::abs(scDataR[s]));

            // 2. BALLISTICS: One-pole envelope tracking
            if (inputAbs > envelope)
                envelope += attackCoef * (inputAbs - envelope);  // Fast attack
            else
                envelope += releaseCoef * (inputAbs - envelope); // Smooth release

            // 3. GAIN COMPUTER: Calculate ducking amount using Decibels
            float gainReduction = 1.0f; // Default: unity gain

            if (envelope > thresholdLinear)
            {
                // Convert current envelope to dB to calculate overshoot accurately
                float envDb = juce::Decibels::gainToDecibels(envelope, DBFLOOR);

                // How many dB is the sidechain signal exceeding our threshold?
                float overThresholdDb = envDb - thresholdDb;

                // Apply Depth (0.0 to 1.0). 
                // At 1.0, it suppresses all dB over the threshold (Limit).
                float reductionDb = overThresholdDb * duckingDepth;

                // Convert the calculated reduction (e.g. 12dB) back to a linear gain multiplier (e.g. 0.25)
                // We make reductionDb negative because we are attenuating the signal.
                gainReduction = juce::Decibels::decibelsToGain(-reductionDb, DBFLOOR);
                
            }

            // 4. APPLY GAIN: Apply the calculated reduction to all main channels
            for (int ch = 0; ch < numChannels; ++ch)
            {
                mainData[ch][s] *= gainReduction;
            }
        }
    }


private:
    /**
     * @brief Recalculates the one-pole filter coefficients.
     * Called automatically when sample rate or time parameters change.
     */
    void updateCoefficients()
    {
        attackCoef = 1.0f - std::exp(-1.0f / (attackTime * 0.001f * sampleRate));
        releaseCoef = 1.0f - std::exp(-1.0f / (releaseTime * 0.001f * sampleRate));
    }

    double sampleRate = 44100.0;
    float envelope = 0.0f;

    // User Parameters
    float thresholdLinear = 0.1f;
    float duckingDepth = 0.5f;
    float attackTime = 10.0f;
    float releaseTime = 150.0f;

    // Computed Filter Coefficients
    float attackCoef = 0.0f;
    float releaseCoef = 0.0f;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(SmoothDucker)
};