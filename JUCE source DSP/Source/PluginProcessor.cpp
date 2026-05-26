#include "PluginProcessor.h"
#include "PluginEditor.h"
#include "../Source/PluginParameters.h"

//==============================================================================
AppleJUCEAudioProcessor::AppleJUCEAudioProcessor()
    : parameters(*this, nullptr, "DELAY_PARAMS", Parameters::createParameterLayout()),

    volanteDelay(Decibels::decibelsToGain(Parameters::defaultGlobalWetLevel, DBFLOOR),
        Parameters::defaultGlobalFeedbackLevel * 0.01, Parameters::defaultGlobalDelayTime, Parameters::defaultTimeSpacing,
        Parameters::defaultTapeHipass, Parameters::defaultTapeLowpass, Decibels::decibelsToGain(Parameters::defaultTapeDrive),
        Parameters::defaultDelayModDepth, Parameters::defaultDelayModRate, Parameters::defaultDelayModStereoOffset,
        Parameters::defaultDelayModWaveform),

    reverb(Parameters::defaultRevDryWet * 0.01f, Parameters::defaultRevDecay, Parameters::defaultRevLowpass,
        Parameters::defaultRevHipass, Parameters::defaultRevModDepth, Parameters::defaultRevModRate, Parameters::defaultRevDiffusion),

    duckerCompressor(Parameters::defaultDuckThreshold, Parameters::defaultDuckDepth, Parameters::defaultDuckAttack, Parameters::defaultDuckRelease),

    isReverbPre(Parameters::defaultRevRouting)

{
    // we scan (at 30fps) if the delay updated the feedback threshold internally (due to safe mode engaged), 
    // if so, notify the host (to update the displayed parameter according to real value)
    startTimerHz(30);
    volanteDelay.onFeedbackInternalUpdate = [this](float newValue) { lastSafeFeedbackValue.set(newValue); };

    //parameters initialization
    volanteDelay.setHeadParams(0, Parameters::defaultWetLevel_Head1, Parameters::defaultFeedback_Head1, Parameters::defaultPan_Head1);
    
    volanteDelay.setHeadParams(1, Parameters::defaultWetLevel_Head2, Parameters::defaultFeedbackPan_Head2, Parameters::defaultPan_Head2);

    volanteDelay.setHeadParams(2, Parameters::defaultWetLevel_Head3, Parameters::defaultFeedback_Head3, Parameters::defaultPan_Head3);
    
    volanteDelay.setHeadParams(3, Parameters::defaultWetLevel_Head4, Parameters::defaultFeedback_Head4, Parameters::defaultPan_Head4);

    smoothedInGain.setCurrentAndTargetValue(Decibels::decibelsToGain(Parameters::defaultInGain));
    smoothedOutGain.setCurrentAndTargetValue(Decibels::decibelsToGain(Parameters::defaultOutGain));
    smoothedDryGain.setCurrentAndTargetValue(Decibels::decibelsToGain(Parameters::defaultGlobalDryLevel));

    Parameters::addListenerToAllParameters(parameters, this);
}

AppleJUCEAudioProcessor::~AppleJUCEAudioProcessor()
{
}


//==============================================================================
void AppleJUCEAudioProcessor::prepareToPlay (double sampleRate, int samplesPerBlock)
{
    wetBuffer.setSize(getTotalNumOutputChannels(), samplesPerBlock);
    volanteDelay.prepare(sampleRate, samplesPerBlock);
    reverb.prepare(sampleRate, samplesPerBlock);

    duckerCompressor.prepareToPlay(sampleRate);

    smoothedInGain.reset(sampleRate, 0.1);
    smoothedOutGain.reset(sampleRate, 0.1);
    smoothedDryGain.reset(sampleRate, 0.1);
}

void AppleJUCEAudioProcessor::releaseResources()
{
    wetBuffer.setSize(0.0, 0.0);
}


void AppleJUCEAudioProcessor::processBlock (juce::AudioBuffer<float>& buffer, juce::MidiBuffer& midiMessages)
{
    juce::ScopedNoDenormals noDenormals;
    auto numSamples = buffer.getNumSamples();
    auto numChannels = buffer.getNumChannels();

    // dry signal = raw input signal
    // wet signal = delay repetitions, reverb tail, compression...

    //clear the buffers to remove incoming garbage
    for (auto ch = numChannels; ch < getTotalNumOutputChannels(); ++ch)
        buffer.clear(ch, 0, numSamples);
    
    // apply IN gain from the start
    smoothedInGain.applyGain(buffer, numSamples);

    // make a copy of the input where the FX can add their content
    for (int ch = 0; ch < numChannels; ++ch)
        wetBuffer.copyFrom(ch, 0, buffer, ch, 0, numSamples);


    // AUDIO PROCESSING
    if (isReverbPre) {
        // PRE: Reverb only affects the echoes. Main buffer is untouched.
        reverb.processBlock(wetBuffer);
        volanteDelay.processBlock(wetBuffer);
        
        // reverb and delay are compressed by the dry signal
        duckerCompressor.processBlock(wetBuffer, buffer);

        // after the compressor worked on full dry signal, 
        // now apply dry gain (only to dry signal)  -  Wet level is handled directly by volanteDelay
        smoothedDryGain.applyGain(buffer, numSamples);

        // add delay and reverb to our dry signal
        for (int ch = 0; ch < numChannels; ++ch)
            buffer.addFrom(ch, 0, wetBuffer, ch, 0, numSamples);
    }
    else {
        // POST: Delay processes first (and gets compressed), then mixes with Dry, Reverb glues everything.
        volanteDelay.processBlock(wetBuffer);
        duckerCompressor.processBlock(wetBuffer, buffer);

        // after the compressor worked on full dry signal, 
        // now apply dry gain (only to dry signal)  -  Wet level is handled directly by volanteDelay
        smoothedDryGain.applyGain(buffer, numSamples);

        // add delay to our dry signal
        for (int ch = 0; ch < numChannels; ++ch)
            buffer.addFrom(ch, 0, wetBuffer, ch, 0, numSamples);

        reverb.processBlock(buffer);
    }


    // apply OUT Gain
    smoothedOutGain.applyGain(buffer, numSamples);


    // Safety hard-clip (Speaker protection). Transparent between -1.0 and 1.0.
    auto channelData = buffer.getArrayOfWritePointers();

    for (int ch = 0; ch < buffer.getNumChannels(); ++ch)
    {
        for (int smp = 0; smp < buffer.getNumSamples(); ++smp)
        {
            channelData[ch][smp] = juce::jlimit(-1.0f, 1.0f, channelData[ch][smp]);
        }
    }
}

void AppleJUCEAudioProcessor::resetState()
{
    volanteDelay.reset();
    reverb.reset();

    smoothedInGain.setCurrentAndTargetValue(smoothedInGain.getTargetValue());
    smoothedOutGain.setCurrentAndTargetValue(smoothedOutGain.getTargetValue());
    smoothedDryGain.setCurrentAndTargetValue(smoothedDryGain.getTargetValue());
}

void AppleJUCEAudioProcessor::setInGain(float newValue)
{
    smoothedInGain.setTargetValue(newValue);
}
void AppleJUCEAudioProcessor::setOutGain(float newValue)
{
    smoothedOutGain.setTargetValue(newValue);
}
void AppleJUCEAudioProcessor::setDryGain(float newValue)
{
    smoothedDryGain.setTargetValue(newValue);
}
void AppleJUCEAudioProcessor::setRouting(bool isReverbPre)
{
    if (this->isReverbPre == isReverbPre) //avoid resetting for no reason
        return;
    this->isReverbPre = isReverbPre;
    this->reset();
}

//==============================================================================
bool AppleJUCEAudioProcessor::hasEditor() const
{
    return false;
}

juce::AudioProcessorEditor* AppleJUCEAudioProcessor::createEditor()
{
    return new AppleJUCEAudioProcessorEditor (*this);
}

//==============================================================================
void AppleJUCEAudioProcessor::getStateInformation(juce::MemoryBlock& destData)
{
    auto state = parameters.copyState();
    std::unique_ptr<XmlElement> xml(state.createXml());
    copyXmlToBinary(*xml, destData);
}

void AppleJUCEAudioProcessor::setStateInformation(const void* data, int sizeInBytes)
{
    std::unique_ptr<XmlElement> xmlState(getXmlFromBinary(data, sizeInBytes));
    if (xmlState.get() != nullptr)
        if (xmlState->hasTagName(parameters.state.getType()))
            parameters.replaceState(ValueTree::fromXml(*xmlState));

    this->resetState();
}

void AppleJUCEAudioProcessor::timerCallback()
{
    float dspValueToNotify = lastSafeFeedbackValue.get();

    // default valueToNotify = -1.0, then do nothing, else...
    if (dspValueToNotify >= 0.0f)
    {
        // notify the host that feedback has been internally limited
        if (auto* param = parameters.getParameter(Parameters::nameGlobal_FeedbackLevel))
        {
            float unnormalizedSafeValue = dspValueToNotify * 100.0f;
            float safeNormalizedValue = param->convertTo0to1(unnormalizedSafeValue);

            if (std::abs(param->getValue() - safeNormalizedValue) > 0.0001f) // if old_feedback != new_feedback, then update it
            {
                param->setValueNotifyingHost(safeNormalizedValue * 0.9980f);
            }
        }
        // Reset atomic value
        lastSafeFeedbackValue.set(-1.0f);
    }
}

void AppleJUCEAudioProcessor::parameterChanged(const String& paramID, float newValue)
    {
    //DELAY GLOBALS
    if (paramID == Parameters::nameGlobal_DelayTime) { volanteDelay.setGlobalDelayTimeInMS(newValue); }
    else if (paramID == Parameters::nameGlobal_TimeSpacing) { volanteDelay.setTimeSpacing(newValue); }
    else if (paramID == Parameters::nameGlobal_DryLevel) { smoothedDryGain.setTargetValue(Decibels::decibelsToGain(newValue)); }
    else if (paramID == Parameters::nameGlobal_WetLevel) { volanteDelay.setGlobalWetGain(newValue); }
    else if (paramID == Parameters::nameGlobal_FeedbackLevel) { volanteDelay.setGlobalFbGain(newValue * 0.01); }

    //DELAY FILTERS
    else if (paramID == Parameters::nameTapeLowpass) { volanteDelay.setTapeLowpass(newValue); }
    else if (paramID == Parameters::nameTapeHipass) { volanteDelay.setTapeHipass(newValue); }
    else if (paramID == Parameters::nameTapeDrive) { volanteDelay.setTapeDrive(Decibels::decibelsToGain(newValue)); }

    //DELAY TIME MODULATION
    else if (paramID == Parameters::nameDelayModDepth) { volanteDelay.setModDepth(newValue); }
    else if (paramID == Parameters::nameDelayModRate) { volanteDelay.setModRate(newValue); }
    else if (paramID == Parameters::nameDelayModStereoOffset) { volanteDelay.setModStereoOffset(newValue / 360.f); }
    else if (paramID == Parameters::nameDelayModWaveform) { volanteDelay.setModWaveform(static_cast<int>(newValue)); }

    //DELAY HEADS
                  // Feedback Level
    else if (paramID == Parameters::nameFeedback_Head1) { volanteDelay.setHeadFeedbackLevel(0, newValue); }
    else if (paramID == Parameters::nameFeedback_Head2) { volanteDelay.setHeadFeedbackLevel(1, newValue); }
    else if (paramID == Parameters::nameFeedback_Head3) { volanteDelay.setHeadFeedbackLevel(2, newValue); }
    else if (paramID == Parameters::nameFeedback_Head4) { volanteDelay.setHeadFeedbackLevel(3, newValue); }
                  // OUT Level
    else if (paramID == Parameters::nameWetLevel_Head1) { volanteDelay.setHeadEchoLevel(0, newValue); }
    else if (paramID == Parameters::nameWetLevel_Head2) { volanteDelay.setHeadEchoLevel(1, newValue); }
    else if (paramID == Parameters::nameWetLevel_Head3) { volanteDelay.setHeadEchoLevel(2, newValue); }
    else if (paramID == Parameters::nameWetLevel_Head4) { volanteDelay.setHeadEchoLevel(3, newValue); }
                  // OUT PAN
    else if (paramID == Parameters::namePan_Head1) { volanteDelay.setHeadPan(0, newValue); }
    else if (paramID == Parameters::namePan_Head2) { volanteDelay.setHeadPan(1, newValue); }
    else if (paramID == Parameters::namePan_Head3) { volanteDelay.setHeadPan(2, newValue); }
    else if (paramID == Parameters::namePan_Head4) { volanteDelay.setHeadPan(3, newValue); }
                  // Feedback PAN
    else if (paramID == Parameters::nameFeedbackPan_Head1) { volanteDelay.setHeadFeedbackPan(0, newValue); }
    else if (paramID == Parameters::nameFeedbackPan_Head2) { volanteDelay.setHeadFeedbackPan(1, newValue); }
    else if (paramID == Parameters::nameFeedbackPan_Head3) { volanteDelay.setHeadFeedbackPan(2, newValue); }
    else if (paramID == Parameters::nameFeedbackPan_Head4) { volanteDelay.setHeadFeedbackPan(3, newValue); }

    //REVERB
    else if (paramID == Parameters::nameRevDryWet) { reverb.setMix(newValue * 0.01f); }
    else if (paramID == Parameters::nameRevDecay) { reverb.setDecayTimeInSeconds(newValue); }
    else if (paramID == Parameters::nameRevDiffusion) { reverb.setDiffusion(newValue); }
    else if (paramID == Parameters::nameRevRouting) { setRouting(newValue > 0.5); }

    //DUCKER
    else if (paramID == Parameters::nameDuckThreshold) { duckerCompressor.setThreshold(newValue); } // in dB
    else if (paramID == Parameters::nameDuckDepth) { duckerCompressor.setDepth(newValue); }

    // Input/Output Gains
    else if (paramID == Parameters::nameInGain) { setInGain(Decibels::decibelsToGain(newValue, DBFLOOR)); }
    else if (paramID == Parameters::nameOutGain) { setOutGain(Decibels::decibelsToGain(newValue, DBFLOOR)); }
}

//==============================================================================
juce::AudioProcessor* JUCE_CALLTYPE createPluginFilter()
{
    return new AppleJUCEAudioProcessor();
}
