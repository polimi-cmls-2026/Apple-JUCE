#pragma once
#include <JuceHeader.h>
#include "TapeBuffer.h"

#define DELAY_TIME_SMOOTHING_MS 200.0f // between 100 - 200 ms
#define PARAM_TIME_SMOOTHING_S 0.02


struct HeadParameters {
    float echoLevel = 1.f;     // Output gain of delays
    float feedbackLevel = 0.5f; // Output gain of feedback onto the tape
    float delayTimeInSamples = 0.0f;
    float pan = 0.5f;           // 0.0 = Hard Left, 0.5 = Center, 1.0 = Hard Right
    float feedbackPan = 0.5f;
};

struct HeadResult {
    float outL = 0.0f;
    float outR = 0.0f;
    float fbL = 0.0f;
    float fbR = 0.0f;
};

/*
@class PlaybackHead
@brief Emulates a single read/write magnetic tape head within a multi-tap delay architecture.
This class is responsible for reading the delayed audio signal from the tape buffer (output)
and calculating the signal to be injected back into the loop (feedback). It features
independent, constant-power stereo panning for both the output and feedback paths,
allowing for complex spatial cross-routing. All internal parameters are smoothed to
guarantee artifact-free parameter adjustments during real-time performance.
*/
class PlaybackHead {
public:
    PlaybackHead() {};

    ~PlaybackHead() {};

    void prepare(double sampleRate) {
        this->sampleRate = sampleRate;
        smoothedDelayTime.reset(sampleRate, DELAY_TIME_SMOOTHING_MS * 0.001);
        smoothedEchoLevel.reset(sampleRate, PARAM_TIME_SMOOTHING_S);
        smoothedFeedbackLevel.reset(sampleRate, PARAM_TIME_SMOOTHING_S);
        smoothedPan.reset(sampleRate, PARAM_TIME_SMOOTHING_S);
        smoothedFeedbackPan.reset(sampleRate, PARAM_TIME_SMOOTHING_S);
        update_echo_gain();
        update_feedback_gain();
    }

    void snapToTargets() {
        // instantaneous parameters setting
        smoothedDelayTime.setCurrentAndTargetValue(params.delayTimeInSamples);
        smoothedPan.setCurrentAndTargetValue(params.pan);
        smoothedFeedbackPan.setCurrentAndTargetValue(params.feedbackPan);
        smoothedEchoLevel.setCurrentAndTargetValue(params.echoLevel);
        smoothedFeedbackLevel.setCurrentAndTargetValue(params.feedbackLevel);
    }

    void setDelayTimeInSamples(float newDelay) {
        params.delayTimeInSamples = newDelay;
        smoothedDelayTime.setTargetValue(newDelay);
    }

    void setPan(float newPan) {
        /* newPan between 0 (L) and 1 (R) */
        params.pan = newPan;
        smoothedPan.setTargetValue(newPan);
    }

    void setFeedbackPan(float newPan) {
        /* newPan between 0 (L) and 1 (R) */
        params.feedbackPan = newPan;
        smoothedFeedbackPan.setTargetValue(newPan);
    }

    void setEchoLevel(float newEchoLevel) {
        /* newEchoLevel between 0 and 1 */
        params.echoLevel = newEchoLevel;
        update_echo_gain();
    }

    void setFeedbackLevel(float newFeedback) {
        /* newFeedback between 0 and 1 */
        params.feedbackLevel = newFeedback;
        update_feedback_gain();
    }


    float getTargetFeedback()
    {
        return smoothedFeedbackLevel.getTargetValue();
    }

    float getTargetFeedbackPan()
    {
        return smoothedFeedbackPan.getTargetValue();
    }


    /**
    @brief Processes a single sample with independent L/R delay time modulation.
    Unlike standard processing, this function calculates the read pointers for the Left and Right
    channels independently by applying unlinked modulation offsets. This enables true stereo width
    manipulation, such as wide tape flutter or lush chorus effects. The resulting modulated signals
    are then routed through the constant-power panning matrix.
    @param tape: a reference to the circular tape buffer.
    @param modL: The modulation offset (in samples) to be added to the base delay time for the Left channel.
    @param modR: The modulation offset (in samples) to be added to the base delay time for the Right channel.
    @return A HeadResult struct containing the modulated and spatially processed output and feedback signals.
    */
    HeadResult processSampleModulated(const TapeBuffer& tape, float modL, float modR) {
        float baseDelay = smoothedDelayTime.getNextValue();
        float currentEcho = smoothedEchoLevel.getNextValue();
        float currentPan = smoothedPan.getNextValue();
        float currentFb = smoothedFeedbackLevel.getNextValue();
        float currentFbPan = smoothedFeedbackPan.getNextValue();


        // avoid feedback on 0-sample delay by limiting it in PluginParameters

        // Apply modulation and clamp for safety (min 4.0 samples for Hermite)
        float delayL = std::max(4.0f, baseDelay + modL);
        float delayR = std::max(4.0f, baseDelay + modR);

        // Read from buffer separately for L and R
        float sampleL = tape.readMonoSample(0, delayL);
        float sampleR = tape.readMonoSample(1, delayR);

        // Panning math
        // out 
        float posL = std::max(0.0f, currentPan * 2.0f - 1.0f);
        float posR = std::min(1.0f, currentPan * 2.0f);

        float gainL_to_L = std::cos(posL * juce::MathConstants<float>::halfPi);
        float gainL_to_R = std::sin(posL * juce::MathConstants<float>::halfPi);
        float gainR_to_L = std::cos(posR * juce::MathConstants<float>::halfPi);
        float gainR_to_R = std::sin(posR * juce::MathConstants<float>::halfPi);

        // feedback
        float fbPosL = std::max(0.0f, currentFbPan * 2.0f - 1.0f);
        float fbPosR = std::min(1.0f, currentFbPan * 2.0f);

        float fbGainL_to_L = std::cos(fbPosL * juce::MathConstants<float>::halfPi);
        float fbGainL_to_R = std::sin(fbPosL * juce::MathConstants<float>::halfPi);
        float fbGainR_to_L = std::cos(fbPosR * juce::MathConstants<float>::halfPi);
        float fbGainR_to_R = std::sin(fbPosR * juce::MathConstants<float>::halfPi);


        // output struct
        HeadResult result;

        float rawOutL = (sampleL * gainL_to_L) + (sampleR * gainR_to_L);
        float rawOutR = (sampleL * gainL_to_R) + (sampleR * gainR_to_R);

        float rawFbL = (sampleL * fbGainL_to_L) + (sampleR * fbGainR_to_L);
        float rawFbR = (sampleL * fbGainL_to_R) + (sampleR * fbGainR_to_R);

        result.outL = rawOutL * currentEcho;
        result.outR = rawOutR * currentEcho;

        result.fbL = rawFbL * currentFb;
        result.fbR = rawFbR * currentFb;

        return result;
    }

private:
    void update_echo_gain() {
        // smoothed variable for gain parameters
        smoothedEchoLevel.setTargetValue(params.echoLevel);
    }
    void update_feedback_gain() {
        smoothedFeedbackLevel.setTargetValue(params.feedbackLevel);
    }

    HeadParameters params;


    juce::SmoothedValue<float, ValueSmoothingTypes::Multiplicative> smoothedDelayTime; //multiplicative smoothed value to ensure a tape-like effect
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> smoothedPan, smoothedFeedbackPan;
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> smoothedFeedbackLevel;
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> smoothedEchoLevel;

    float currentGlideTimeSecs = -1.0f;
    double sampleRate = 1.0;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(PlaybackHead)
};