#pragma once
#include <JuceHeader.h>
#include <cmath>

/**
 * @class NaiveOscillator
 * @brief A lightweight digital oscillator designed primarily for Low Frequency Modulation (LFO).
 *
 * This class generates standard control waveforms (Sine, Triangle, Saw, Square) using
 * direct mathematical formulation based on a continuously accumulating phase pointer.
 * Because it lacks band-limiting (anti-aliasing) techniques, it is called "Naive" and
 * should be used for sub-audio rate modulation rather than as an audio source.
 * It also includes a state-of-the-art "Smooth Random" (interpolated noise) waveform.
 */
class NaiveOscillator
{
public:
    NaiveOscillator(double defaultFrequency = 440.0, int defaultWaveform = 0)
    {
        waveform = defaultWaveform;
        frequency.setTargetValue(defaultFrequency);
    }

    ~NaiveOscillator() {}

    void prepareToPlay(double sampleRate)
    {
        frequency.reset(sampleRate, 0.02);
        samplePeriod = 1.0 / sampleRate;
        absolutePhase = 0.0;
    }

    void setFrequency(double newValue)
    {
        jassert(newValue > 0);
        frequency.setTargetValue(newValue);
    }

    void setWaveform(int newValue)
    {
        waveform = newValue;
    }

    float getSampleFromPhase(double phase) const {
        // For repeating waveforms, we only care about the fractional part [0.0 - 1.0)
        double wrappedPhase = phase - std::floor(phase); //internally-wrapped normalized phase - defined between 0.0 and 1.0
        double sampleValue = 0.0;

        switch (waveform)
        {
        case 0: // Sine
            sampleValue = sin(MathConstants<double>::twoPi * wrappedPhase);
            break;
        case 1: // Triangle
            sampleValue = 4.0 * abs(wrappedPhase - 0.5) - 1.0;
            break;
        case 2: // Smooth Random
            sampleValue = getSmoothRandom(phase); // Uses absolute phase!
            break;
        case 3: // Saw UP
            sampleValue = 2.0 * wrappedPhase - 1.0;
            break;
        case 4: // Saw down
            sampleValue = -2.0 * wrappedPhase + 1.0;
            break;
        case 5: // Square
            sampleValue = (wrappedPhase > 0.5) - (wrappedPhase < 0.5);
            break;
        default:
            jassertfalse;
            break;
        }

        return static_cast<float>(sampleValue);
    }

    void updatePhase() {
        phaseIncrement = frequency.getNextValue() * samplePeriod;
        absolutePhase += phaseIncrement;
        // prevent precision loss over days of playback
        if (absolutePhase > 1000000.0) absolutePhase -= 1000000.0;
    }

    double getAbsolutePhase() const { return absolutePhase; }

private:
    // Pure stateless pseudo-random function. Returns [-1.0, 1.0] based on integer input
    double pseudoRandom(int n) const {
        n = (n << 13) ^ n;
        int nn = (n * (n * n * 15731 + 789221) + 1376312589) & 0x7fffffff;
        return 1.0 - (static_cast<double>(nn) / 1073741824.0);
    }

    // Interpolates smoothly between random points
    double getSmoothRandom(double t) const {
        int i = static_cast<int>(std::floor(t));
        double f = t - i;

        // Cubic interpolation (Smoothstep) for zero first-derivative at endpoints
        double u = f * f * (3.0 - 2.0 * f);

        return pseudoRandom(i) * (1.0 - u) + pseudoRandom(i + 1) * u;
    }

    int waveform;
    SmoothedValue<double, ValueSmoothingTypes::Multiplicative> frequency;

    double absolutePhase = 0.0;
    double phaseIncrement = 0.0;
    double samplePeriod = 1.0;

    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR(NaiveOscillator)
};