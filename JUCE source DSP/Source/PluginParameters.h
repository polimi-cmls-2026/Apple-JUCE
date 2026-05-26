#pragma once
#include <JuceHeader.h>
#define DBFLOOR -60.f
#define DB_SKEW 1.895f
#define MAX_DELAY_MOD_DEPTH 60.0f
#define MAX_GLOBAL_FB 100.f
#define MAX_DELAY_TIME_MS 5100



namespace Parameters
{
	// PARAM IDs
	static const String nameInGain = "IG";
	static const String nameOutGain = "OG";

	static const String nameGlobal_DelayTime = "GDT";
	static const String nameGlobal_TimeSpacing = "GTS";
	static const String nameGlobal_DryLevel = "GDL";
	static const String nameGlobal_WetLevel = "GWL";
	static const String nameGlobal_FeedbackLevel = "GFBL";

	static const String nameTapeLowpass = "LOWPASS";
	static const String nameTapeHipass = "HIPASS";
	static const String nameTapeDrive = "DRIVE";

	static const String nameDelayModRate = "DMR";
	static const String nameDelayModDepth = "DMD";
	static const String nameDelayModWaveform = "DMW";
	static const String nameDelayModStereoOffset = "DMSO";

	static const String nameFeedback_Head1 = "FBH1";
	static const String nameFeedback_Head2 = "FBH2";
	static const String nameFeedback_Head3 = "FBH3";
	static const String nameFeedback_Head4 = "FBH4";

	static const String nameWetLevel_Head1 = "WLH1";
	static const String nameWetLevel_Head2 = "WLH2";
	static const String nameWetLevel_Head3 = "WLH3";
	static const String nameWetLevel_Head4 = "WLH4";

	static const String namePan_Head1 = "PH1";
	static const String namePan_Head2 = "PH2";
	static const String namePan_Head3 = "PH3";
	static const String namePan_Head4 = "PH4";

	static const String nameFeedbackPan_Head1 = "FPH1";
	static const String nameFeedbackPan_Head2 = "FPH2";
	static const String nameFeedbackPan_Head3 = "FPH3";
	static const String nameFeedbackPan_Head4 = "FPH4";

	static const String	nameRevDryWet = "RDW";
	static const String nameRevDecay = "RDC";
	static const String nameRevDiffusion = "RDIFF";
	static const String	nameRevRouting = "RR";

	static const String	nameDuckThreshold = "DUCKT";
	static const String	nameDuckDepth = "DUCKD";

	// PARAM DEFAULTS  
	static const float defaultInGain = 0.0f; //dB
	static const float defaultOutGain = 0.0f;

	static const float defaultGlobalDelayTime = 500.0f; //milliseconds
	static const float defaultTimeSpacing = 3.0f; // range 1.0 - 9.0

	static const float defaultGlobalDryLevel = 0.0f; //dB
	static const float defaultGlobalWetLevel = 0.0f; //dB
	static const float defaultGlobalFeedbackLevel = 100.0f; //%

	static const float defaultTapeLowpass = 4500.f; //Hz
	static const float defaultTapeHipass = 80.f;  //Hz
	static const float defaultTapeDrive = 0.0f; //dB

	static const float defaultDelayModDepth = 0.0f; //ms
	static const float defaultDelayModRate = 0.25f;
	static const float defaultDelayModWaveform = 1.0f; // 0:sinusoid, 1:triangle, 2:smooth random
	static const float defaultDelayModStereoOffset = 180.0f; // 0-360 degrees of stereo phase offset

	// Heads
	static const float defaultFeedback_Head1 = 0.5f; // range 0-1  (amplitude)
	static const float defaultFeedback_Head2 = 0.5f;
	static const float defaultFeedback_Head3 = 0.5f;
	static const float defaultFeedback_Head4 = 0.5f;

	static const float defaultWetLevel_Head1 = 0.5f;
	static const float defaultWetLevel_Head2 = 0.5f;
	static const float defaultWetLevel_Head3 = 0.5f;
	static const float defaultWetLevel_Head4 = 0.5f;

	static const float defaultPan_Head1 = 0.f; // range -1.0, 1.0
	static const float defaultPan_Head2 = 0.f; // center is 0.0
	static const float defaultPan_Head3 = 0.f;
	static const float defaultPan_Head4 = 0.f;

	static const float defaultFeedbackPan_Head1 = 0.f; // range -1.0, 1.0
	static const float defaultFeedbackPan_Head2 = 0.f; // center is 0.0
	static const float defaultFeedbackPan_Head3 = 0.f;
	static const float defaultFeedbackPan_Head4 = 0.f;

	static const float defaultEchoActive_Head1 = 0.0f; // true / false
	static const float defaultEchoActive_Head2 = 0.0f;
	static const float defaultEchoActive_Head3 = 0.0f;
	static const float defaultEchoActive_Head4 = 1.0f;

	static const float defaultFeedbackActive_Head1 = 0.0f;
	static const float defaultFeedbackActive_Head2 = 0.0f;
	static const float defaultFeedbackActive_Head3 = 0.0f;
	static const float defaultFeedbackActive_Head4 = 1.0f;

	//Reverb
	static const float defaultRevDryWet = 10.f; //%
	static const float defaultRevDecay = 2.5f; //s
	static const float defaultRevDiffusion = 0.90f; //normalized
	static const float defaultRevLowpass = 4800.0f; //Hz
	static const float defaultRevHipass = 90.0f; //Hz
	static const float defaultRevModDepth = 0.33f; //normalized
	static const float defaultRevModRate = 0.5f; //Hz

	static const float defaultRevRouting = 0.0f; //reverb is in post

	static const float defaultDuckThreshold = -24.0f; //dB
	static const float defaultDuckDepth = 0.0f; // normalized (0=no duck, 1=max duck)
	static const float defaultDuckRelease = 150.0f; // ms
	static const float defaultDuckAttack = 10.0f; // ms

	// MODES
	static const bool defaultSafeMode = true;
	static const bool defaultSyncActive = false;

	// All parameter ranges are defined here. when parameters are modified, PluginProcessor.parameterChanged is called.
	// Values conversions are done there. for example I define gain in dB here, and convert to amplitude later inside parameterChanged
	static AudioProcessorValueTreeState::ParameterLayout createParameterLayout()
	{
		std::vector<std::unique_ptr<RangedAudioParameter>> parameters;

		NormalisableRange<float> gainRange(DBFLOOR, 0.0f, 0.1f, 0.769231);
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameInGain, "IN Gain (dB)", gainRange, defaultInGain));

		// TIME                                                                                                                 min, max, step, lin/log_mapping (1.0 = linear)
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameGlobal_DelayTime, "Delay Time(ms)", NormalisableRange<float>(100.f, MAX_DELAY_TIME_MS - 100.0, 0.01, 0.3), defaultGlobalDelayTime));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameGlobal_TimeSpacing, "Spacing", NormalisableRange<float>(1.0, 9.0, 0.001, 1.f), defaultTimeSpacing));

		// GAINS
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameGlobal_DryLevel, "Dry Level (dB)", gainRange, defaultGlobalDryLevel));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameGlobal_WetLevel, "Wet Level (dB)", gainRange, defaultGlobalWetLevel));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameGlobal_FeedbackLevel, "Fb Level (%)", NormalisableRange<float>(0.0, MAX_GLOBAL_FB, 0.01, 1.0), defaultGlobalFeedbackLevel));

		//Filters
		NormalisableRange<float> hipassRange(20.0f, 2000.0f, 0.1f);  hipassRange.setSkewForCentre(400.0f);
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameTapeHipass, "Hipass (Hz)", hipassRange, defaultTapeHipass));
		NormalisableRange<float> lowpassRange(20.0f, 20'000.0f, 0.1f);  lowpassRange.setSkewForCentre(2000.0f);
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameTapeLowpass, "Lowpass (Hz)", lowpassRange, defaultTapeLowpass));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameTapeDrive, "Drive", NormalisableRange<float>(0.0f, 24.0, 0.1, 1.f), defaultTapeDrive));

		//TIME MOD
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameDelayModDepth, "LFO Depth (ms)", NormalisableRange<float>(0.0f, MAX_DELAY_MOD_DEPTH, 0.01, 0.3f), defaultDelayModDepth));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameDelayModRate, "LFO Rate (Hz)", NormalisableRange<float>(0.01f, 10.f, 0.01, 0.2f), defaultDelayModRate));
		parameters.push_back(std::make_unique<AudioParameterChoice>(nameDelayModWaveform, "LFO Shape", StringArray{ "Sinusoid","Triangle","Random" }, defaultDelayModWaveform));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameDelayModStereoOffset, "LFO Stereo", NormalisableRange<float>(0.0f, 360.f, 0.1, 1.f), defaultDelayModStereoOffset));

		//DELAY HEADS
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameWetLevel_Head1, "Out Vol 1", NormalisableRange<float>(0, 1.f, 0.001, 1.f), defaultWetLevel_Head1));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameWetLevel_Head2, "Out Vol 2", NormalisableRange<float>(0, 1.f, 0.001, 1.f), defaultWetLevel_Head2));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameWetLevel_Head3, "Out Vol 3", NormalisableRange<float>(0, 1.f, 0.001, 1.f), defaultWetLevel_Head3));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameWetLevel_Head4, "Out Vol 4", NormalisableRange<float>(0, 1.f, 0.001, 1.f), defaultWetLevel_Head4));
		
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedback_Head1, "Fb Vol 1", NormalisableRange<float>(0.0f, 1.f, 0.001, 1.f), defaultFeedback_Head1));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedback_Head2, "Fb Vol 2", NormalisableRange<float>(0.0f, 1.f, 0.001, 1.f), defaultFeedback_Head2));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedback_Head3, "Fb Vol 3", NormalisableRange<float>(0.0f, 1.f, 0.001, 1.f), defaultFeedback_Head3));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedback_Head4, "Fb Vol 4", NormalisableRange<float>(0.0f, 1.f, 0.001, 1.f), defaultFeedback_Head4));


		parameters.push_back(std::make_unique<AudioParameterFloat>(namePan_Head1, "Out Pan 1", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultPan_Head1));
		parameters.push_back(std::make_unique<AudioParameterFloat>(namePan_Head2, "Out Pan 2", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultPan_Head2));
		parameters.push_back(std::make_unique<AudioParameterFloat>(namePan_Head3, "Out Pan 3", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultPan_Head3));
		parameters.push_back(std::make_unique<AudioParameterFloat>(namePan_Head4, "Out Pan 4", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultPan_Head4));

		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedbackPan_Head1, "Fb Pan 1", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultFeedbackPan_Head1));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedbackPan_Head2, "Fb Pan 2", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultFeedbackPan_Head2));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedbackPan_Head3, "Fb Pan 3", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultFeedbackPan_Head3));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameFeedbackPan_Head4, "Fb Pan 4", NormalisableRange<float>(-1.0f, 1.0f, 0.001), defaultFeedbackPan_Head4));
		
		//REVERB
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameRevDryWet, "REV Dry/Wet", NormalisableRange<float>(0.0f, 100.0f, 0.1), defaultRevDryWet));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameRevDecay, "REV Decay (s)", NormalisableRange<float>(0.50f, 20.f, 0.01, 0.6f), defaultRevDecay));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameRevDiffusion, "REV Density", NormalisableRange<float>(0.40f, 0.95f, 0.001, 0.6f), defaultRevDiffusion));
		parameters.push_back(std::make_unique<AudioParameterBool>(nameRevRouting, "REV route PRE", defaultRevRouting));

		//COMPRESSOR
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameDuckThreshold, "DUCK Thr. (dB)", NormalisableRange<float>(DBFLOOR, 0.0f, 0.1, 0.4f), defaultDuckThreshold));
		parameters.push_back(std::make_unique<AudioParameterFloat>(nameDuckDepth, "DUCK Depth", NormalisableRange<float>(0.000f, 1.000f, 0.001, 1.0f), defaultDuckDepth));

		parameters.push_back(std::make_unique<AudioParameterFloat>(nameOutGain, "OUT Gain (dB)", gainRange, defaultOutGain));


		return { parameters.begin(), parameters.end() };
	}

	static void addListenerToAllParameters(AudioProcessorValueTreeState& valueTreeState, AudioProcessorValueTreeState::Listener* listener)
	{
		std::unique_ptr<XmlElement> xml(valueTreeState.copyState().createXml());

		for (auto* element : xml->getChildWithTagNameIterator("PARAM"))
		{
			const String& id = element->getStringAttribute("id");
			valueTreeState.addParameterListener(id, listener);
		}
	}
}