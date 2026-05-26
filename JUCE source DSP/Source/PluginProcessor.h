#pragma once

#include <JuceHeader.h>
#include "DSP/VolanteDelay.h"
#include "DSP/Reverbs.h"
#include "DSP/SmoothDucker.h"


class AppleJUCEAudioProcessor  : public juce::AudioProcessor, public AudioProcessorValueTreeState::Listener, public::Timer
{
public:
    //==============================================================================
    AppleJUCEAudioProcessor();
    ~AppleJUCEAudioProcessor() override;

    //==============================================================================
    void prepareToPlay (double sampleRate, int samplesPerBlock) override;
    void releaseResources() override;

    void processBlock (juce::AudioBuffer<float>&, juce::MidiBuffer&) override;
    
    void resetState();

    //==============================================================================
    juce::AudioProcessorEditor* createEditor() override;
    bool hasEditor() const override;

    //==============================================================================
    const juce::String getName() const { return JucePlugin_Name; }

    bool acceptsMidi() const { return true; }
    bool producesMidi() const { return true; }
    bool isMidiEffect() const { return false; }
    double getTailLengthSeconds() const { return 0.0; }

    //==============================================================================
    int getNumPrograms() { return 1; }
    int getCurrentProgram() { return 0; }
    void setCurrentProgram(int index) {}
    const juce::String getProgramName (int index) { return {}; }
    void changeProgramName(int index, const juce::String& newName) {}


    juce::Atomic<bool> mustResetBuffers{ false }; // used only if we want to change presets without clicks


    void setInGain(float newValue);
    void setOutGain(float newValue);
    void setDryGain(float newValue);
    void setRouting(bool isReverbPre);

    //==============================================================================
    void getStateInformation (juce::MemoryBlock& destData) override;
    void setStateInformation (const void* data, int sizeInBytes) override;
    void timerCallback() override;
    void parameterChanged(const String& paramID, float newValue);

private:

    AudioProcessorValueTreeState parameters; // reference to the parameters

    // used to update host regarding the safe feedback threshold
    juce::Atomic<float> lastSafeFeedbackValue{ -1.0f };

    // smoothed gain values
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> smoothedInGain;
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> smoothedOutGain;
    juce::SmoothedValue<float, ValueSmoothingTypes::Linear> smoothedDryGain;
    
    // routing flag variable
    bool isReverbPre = false;

    // Multi-tap delay
    VolanteDelay volanteDelay;

    // Ambient reverb
    LushAmbientReverb reverb;

    // Sidechain compression
    SmoothDucker duckerCompressor;

    // work memory
    juce::AudioBuffer<float> wetBuffer;

    //==============================================================================
    JUCE_DECLARE_NON_COPYABLE_WITH_LEAK_DETECTOR (AppleJUCEAudioProcessor)
};
