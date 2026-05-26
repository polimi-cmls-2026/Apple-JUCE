#pragma once
#include <JuceHeader.h>

#define DRIVE_SMOOTHING_TIME 0.01
#define CUTOFF_SMOOTHING_TIME 0.02

/*
Analog Tape pre-amp emulation: hipass filter -> drive & soft-clip (with reduced headroom) -> lowpass filter
*/
class TapeFilter
{
public:
    TapeFilter(float initialLpFreq, float initialHpFreq, float initialDrive)
    {
        drive.setCurrentAndTargetValue(initialDrive);
        invDrive.setCurrentAndTargetValue(1.f / initialDrive);

        lpFreq.setCurrentAndTargetValue(initialLpFreq);
        hpFreq.setCurrentAndTargetValue(initialHpFreq);
    };

    ~TapeFilter() = default;

    void prepare(double sampleRate)
    {
        samplerate = sampleRate;
        sampleperiod = 1.0 / samplerate;

        drive.reset(sampleRate, DRIVE_SMOOTHING_TIME);
        invDrive.reset(sampleRate, DRIVE_SMOOTHING_TIME);

        lpFreq.reset(sampleRate, CUTOFF_SMOOTHING_TIME);
        hpFreq.reset(sampleRate, CUTOFF_SMOOTHING_TIME);

        reset();

        updateCoefficients(hpFreq.getTargetValue(), lpFreq.getTargetValue());
    }

    void reset()
    {
        z1_L_LP = 0.0f; z1_R_LP = 0.0f;
        z1_L_HP = 0.0f; z1_R_HP = 0.0f;
    }

    void setLowpassFreq(float newLowPassFreq) {
        lpFreq.setTargetValue(newLowPassFreq);
    }

    void setHipassFreq(float newHighPassFreq) {
        hpFreq.setTargetValue(newHighPassFreq);
    }

    void setCutoffs(float newHighPassFreq, float newLowPassFreq)
    {
        hpFreq.setTargetValue(newHighPassFreq);
        lpFreq.setTargetValue(newLowPassFreq);
    }

    void setDrive(float newDrive)
    {
        jassert(newDrive > 0.001);
        drive.setTargetValue(newDrive);
        invDrive.setTargetValue(1.0f / newDrive);
    }

    // Modify samples IN-PLACE (by reference)
    void processSample(float& left, float& right)
    {
        // update filters coefficients if they are smoothing
        if (hpFreq.isSmoothing() || lpFreq.isSmoothing())
        {
            updateCoefficients(hpFreq.getNextValue(), lpFreq.getNextValue());
        }

        // 1. Highpass Filter (1-pole)
        float hpOutL = left - z1_L_HP;
        z1_L_HP += alphaHP * hpOutL;
        left = hpOutL;

        float hpOutR = right - z1_R_HP;
        z1_R_HP += alphaHP * hpOutR;
        right = hpOutR;

        // 2. Tape Saturation (DRIVE) + headroom reduction
        const auto d = drive.getNextValue();
        const auto invD = invDrive.getNextValue();

        left = fastTanh(left * d) * invD;
        right = fastTanh(right * d) * invD;

        // 3. Lowpass Filter (1-pole)
        z1_L_LP += alphaLP * (left - z1_L_LP);
        left = z1_L_LP;

        z1_R_LP += alphaLP * (right - z1_R_LP);
        right = z1_R_LP;
    }

    // optimized tanh approximation
    inline float fastTanh(float x)
    {
        // limit of the approximation
        x = juce::jlimit(-3.0f, 3.0f, x);

        const float x2 = x * x;
        return x * (27.0f + x2) / (27.0f + 9.0f * x2);
    }

    float getCurrentDrive() { return drive.getCurrentValue(); }
    float getTargetDrive() { return drive.getTargetValue(); }

private:
    // function optimized to be called at sample rate
    void updateCoefficients(float currentHpFreq, float currentLpFreq)
    {
        // alpha = (2*pi*f*FS) / (1 + 2*pi*f*FS)

        float wLP = juce::MathConstants<float>::twoPi * currentLpFreq * sampleperiod;
        alphaLP = wLP / (1.0f + wLP);

        float wHP = juce::MathConstants<float>::twoPi * currentHpFreq * sampleperiod;
        alphaHP = wHP / (1.0f + wHP);
    }

    double samplerate = 44100.0;
    double sampleperiod = 1.0 / samplerate;

    juce::SmoothedValue<float, juce::ValueSmoothingTypes::Multiplicative> lpFreq, hpFreq;

    juce::SmoothedValue<float, juce::ValueSmoothingTypes::Linear> drive, invDrive;

    float alphaLP = 0.0f;
    float alphaHP = 0.0f;

    // Past samples memory (State variables)
    float z1_L_LP = 0.0f, z1_R_LP = 0.0f;
    float z1_L_HP = 0.0f, z1_R_HP = 0.0f;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(TapeFilter)
};

