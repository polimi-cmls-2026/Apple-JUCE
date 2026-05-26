// =====================================================================
// BLOCCO 1 — AVVIO SERVER, SINTESI, MIDI, JUCE
// Seleziona tutto questo blocco ed esegui con Ctrl+Enter
// Aspetta che stampi "JUCE plugin caricato OK!" prima di andare avanti
// =====================================================================
s.freeAll;
s.quit;



s.boot;

(
// SC ascolta anche su porta 9000 (messaggi /plugin/* da Processing)
thisProcess.openUDPPort(9000);
"Porta 9000 aperta per ricevere da Processing.".postln;

// =====================================================================
// 1. PARAMETRI UTENTE
// =====================================================================
~decayTempo   = 20.5;    // Tempo in secondi prima che la corda smetta di suonare
~saturazione  = 0.3;     // Drive dentro la corda (1.0 = pulito, > 1.0 = saturo)
~filtroAcuti  = 4000;    // Più è basso, più la corda suona "scura" e attutita
~filtroBassi  = 120;     // Taglia le basse per evitare rimbombi fangosi nel loop
~mixChorus    = 0.1;     // Quantità di chorus globale (da 0.0 a 1.0)
~volumeMaster = 0.8;     // Volume generale dell'output
~sampleIndex  = 1;

// PERCORSO CAMPIONI — se non li trova, metti il percorso assoluto qui sotto
~cartellaCampioni = (thisProcess.nowExecutingPath.dirname +/+ "./samples").standardizePath;


// =====================================================================
// 2. MOTORE AUDIO E MIDI
// =====================================================================
s.freeAll;
s.waitForBoot {

	// --- A. Caricamento Campioni ---
	if(~buffers.notNil) { ~buffers.do(_.free) };
	~buffers = [];

	["wav", "WAV", "aif", "AIF", "aiff", "AIFF", "flac", "FLAC"].do { |ext|
		var percorsoRicerca = ~cartellaCampioni +/+ "*." ++ ext;
		percorsoRicerca.pathMatch.do { |fileTrovato|
			~buffers = ~buffers.add(Buffer.readChannel(s, fileTrovato, channels: [0]));
		};
	};

	if(~buffers.isEmpty) {
		"ATTENZIONE: Nessun campione trovato. Carico un buffer vuoto di sicurezza.".warn;
		~buffers = [Buffer.alloc(s, 512, 1)];
	} {
		"Campioni caricati: %".format(~buffers.size).postln;
	};

	s.sync;

	// --- B. SynthDef Karplus-Strong ---
	SynthDef(\ksVoice, {
		|outBus = 0, bufnum = 0, freq = 600, velocity = 0.5, gate = 1,
		decay = 3.0, lpF = 6000, hpF = 80, drive = 1.0|

		var maxDT = 0.2;
		// Sottraggo la durata del blocco (ControlDur.ir) per compensare LocalIn/LocalOut
		var delayT = (freq.reciprocal - ControlDur.ir).max(0.0001).clip(0, maxDT);
		var activeDecay, fbCoef, exciter, fbIn, loopIn, wet, sig;

		activeDecay = Select.kr(gate, [0.1, decay]);
		fbCoef = exp(-6.9077 * delayT / activeDecay.max(0.01));
		exciter = PlayBuf.ar(1, bufnum, BufRateScale.kr(bufnum), trigger: 1, doneAction: 0);

		fbIn   = LocalIn.ar(1, 0.0);
		loopIn = (fbIn * fbCoef) + (exciter * velocity);

		wet = tanh(loopIn * drive.max(1.0)) / drive.max(1.0);
		wet = LPF.ar(wet, lpF);
		wet = HPF.ar(wet, hpF);
		wet = DelayC.ar(wet, maxDT, delayT);
		LocalOut.ar(wet);

		DetectSilence.ar(wet, amp: 0.0001, time: 0.1, doneAction: 2);
		sig = Pan2.ar(wet, 0);
		Out.ar(outBus, sig);
	}).add;

	// --- C. SynthDef Chorus ---
	SynthDef(\chorusFX, {
		|inBus = 0, outBus = 0, dryWet = 0.0, masterAmp = 1.0|
		var dry, wet, sig, mod1, mod2, mod3, mod4;

		dry  = In.ar(inBus, 2);
		mod1 = SinOsc.kr(0.18, 0,        0.0030, 0.0090);
		mod2 = SinOsc.kr(0.23, pi * 0.5, 0.0040, 0.0120);
		mod3 = SinOsc.kr(0.31, pi,       0.0025, 0.0075);
		mod4 = SinOsc.kr(0.27, pi * 1.5, 0.0035, 0.0105);

		wet = [
			DelayC.ar(dry[0], 0.05, mod1) + DelayC.ar(dry[0], 0.05, mod2),
			DelayC.ar(dry[1], 0.05, mod3) + DelayC.ar(dry[1], 0.05, mod4)
		] * 0.25;

		sig = XFade2.ar(dry, wet, (dryWet * 2) - 1);
		Out.ar(outBus, sig * masterAmp);
	}).add;

	// --- D. SynthDef JUCE (carica il VST dentro SC) ---
	SynthDef(\juceEffect, {
		|in = 0, out = 0|
		var input     = In.ar(in, 2);
		var processed = VSTPlugin.ar(input, 2);
		Out.ar(out, processed);
	}).add;

	s.sync;

	// --- E. Bus audio ---
	if(~mixBus.notNil)    { ~mixBus.free };
	if(~fxBus.notNil)     { ~fxBus.free };
	if(~juceSynth.notNil) { ~juceSynth.free };

	~mixBus = Bus.audio(s, 2);   // voci KS → chorus
	~fxBus  = Bus.audio(s, 2);   // chorus → JUCE

	if(~chorusSynth.notNil) { ~chorusSynth.free };
	~chorusSynth = Synth(\chorusFX,
		[\inBus, ~mixBus.index, \outBus, ~fxBus.index],
		addAction: \addToTail
	);

	~juceSynth = Synth(\juceEffect,
		[\in, ~fxBus.index, \out, 0],
		addAction: \addToTail
	);

	// --- F. Carica il plugin JUCE ---
	~juceCtrl = VSTPluginController(~juceSynth);
	~scriptDir = thisProcess.nowExecutingPath.dirname;
	~targetPath = (~scriptDir +/+ "Apple JUCE.vst3").replace("\\", "/");

	"Scansionando la cartella: %".format(~scriptDir).postln;

	VSTPlugin.search(s, ~scriptDir, action: {
		var foundKey = nil;

		// Spulciamo il dizionario interno di SC
		VSTPlugin.plugins(s).keysValuesDo { |key, desc|
			if(desc.path.replace("\\", "/") == ~targetPath) {
				foundKey = key;
			};
		};

		if(foundKey.notNil) {
			("Trovato! SC ha registrato il plugin con la chiave: '" ++ foundKey ++ "'").postln;

			~juceCtrl.open(foundKey, action: { |c, ok|
				if(ok) {
					"JUCE plugin caricato OK! In attesa di segnali OSC da Processing...".postln;
				} {
					"ERRORE FATALE: Fallita apertura tramite chiave.".warn;
				};
			});
		} {
			("Chiave non trovata. Forzo l'apertura brutale tramite path: " ++ ~targetPath).postln;
			~juceCtrl.open(~targetPath, action: { |c, ok|
				if(ok) {
					"JUCE plugin caricato OK tramite PATH! In attesa di segnali OSC...".postln;
				} {
					"ERRORE FATALE: Fallita apertura tramite path.".warn;
				};
			});
		};
	});

	// --- G. MIDI ---
	MIDIClient.init;
	MIDIIn.connectAll;

	~vociAttive = Array.newClear(128);

	MIDIdef.noteOn(\ksNoteOn, { |vel, note|
		if(~vociAttive[note].notNil) { ~vociAttive[note].set(\gate, 0) };
		~vociAttive[note] = Synth(\ksVoice, [
			\outBus,   ~mixBus.index,
			\bufnum,   ~buffers[~sampleIndex].bufnum,
			\freq,     note.midicps,
			\velocity, vel / 127.0,
			\gate,     1,
			\decay,    ~decayTempo,
			\lpF,      ~filtroAcuti,
			\hpF,      ~filtroBassi,
			\drive,    ~saturazione
		]);
		if(~chorusSynth.notNil) {
			~chorusSynth.set(\dryWet, ~mixChorus, \masterAmp, ~volumeMaster)
		};
	});

	MIDIdef.noteOff(\ksNoteOff, { |vel, note|
		if(~vociAttive[note].notNil) {
			~vociAttive[note].set(\gate, 0);
			~vociAttive[note] = nil;
		};
	});

	"--- MOTORE KARPLUS-STRONG E MIDI PRONTI ---".postln;
	"Suona sulla tua tastiera MIDI o tramite VMPK!".postln;
};
)


// =====================================================================
// BLOCCO 2 — OSCdef SYNTH
// Riceve da Processing i parametri del synth KS (/synth/*)
// I valori arrivano in unità reali (Hz, secondi, ecc.)
// =====================================================================
(
OSCdef(\leggiSampleSel, { |msg|
	~sampleIndex = msg[1].asInteger.clip(0, ~buffers.size - 1);
	("SYNTH TRIGGER -> " ++ ~sampleIndex).postln;
}, '/synth/TRIGGER');

OSCdef(\leggiDecay, { |msg|
	~decayTempo = msg[1];
	~vociAttive.do { |synth| if(synth.notNil) { synth.set(\decay, ~decayTempo) } };
	("SYNTH DECAY      -> " ++ ~decayTempo).postln;
}, '/synth/DECAY');

OSCdef(\leggiLpf, { |msg|
	~filtroAcuti = msg[1];
	~vociAttive.do { |synth| if(synth.notNil) { synth.set(\lpF, ~filtroAcuti) } };
	("SYNTH LPF        -> " ++ ~filtroAcuti).postln;
}, '/synth/LPF');

OSCdef(\leggiHpf, { |msg|
	~filtroBassi = msg[1];
	~vociAttive.do { |synth| if(synth.notNil) { synth.set(\hpF, ~filtroBassi) } };
	("SYNTH HPF        -> " ++ ~filtroBassi).postln;
}, '/synth/HPF');

OSCdef(\leggiDrive, { |msg|
	~saturazione = msg[1];
	~vociAttive.do { |synth| if(synth.notNil) { synth.set(\drive, ~saturazione) } };
	("SYNTH DRIVE      -> " ++ ~saturazione).postln;
}, '/synth/DRIVE');

OSCdef(\leggiVolume, { |msg|
	~volumeMaster = msg[1];
	if(~chorusSynth.notNil) { ~chorusSynth.set(\masterAmp, ~volumeMaster) };
	("SYNTH VOLUME     -> " ++ ~volumeMaster).postln;
}, '/synth/VOLUME');

OSCdef(\leggiChorus, { |msg|
	~mixChorus = msg[1];
	if(~chorusSynth.notNil) { ~chorusSynth.set(\dryWet, ~mixChorus) };
	("SYNTH CHORUS     -> " ++ ~mixChorus).postln;
}, '/synth/CHORUS');

"--- OSCdef SYNTH attivi ---".postln;
)


// =====================================================================
// BLOCCO 3 — OSCdef PLUGIN
// Riceve da Processing i parametri di JUCE (/plugin/*)
// I valori arrivano già normalizzati 0.0-1.0 (normalizzazione fatta in Processing)
// SC li passa direttamente a ~juceCtrl.set() senza modificarli
// =====================================================================
(
~pluginMap = Dictionary[
	// Nome Processing → indice JUCE
	"IN Gain"    -> 0,    // IN Gain (dB)
	"Delay Time" -> 1,    // Delay Time (ms)
	"Spacing"    -> 2,    // Spacing tra i tap
	"DRY"        -> 3,    // Dry Level (dB)
	"WET"        -> 4,    // Wet Level (dB)
	"FEEDBACK"   -> 5,    // Feedback Level (%)
	"Low Cut"        -> 6,    // Hipass filter (Hz)
	"High Cut"        -> 7,    // Lowpass filter (Hz)
	"Saturation"      -> 8,    // Drive (dB)
	"LFO Depth"  -> 9,    // LFO Depth (ms)
	"LFO Rate"   -> 10,   // LFO Rate (Hz)
	"LFO Shape"  -> 11,   // LFO Shape (0=sin 1=tri 2=random)
	"LFO Stereo" -> 12,   // LFO Stereo offset (gradi)
	"O1 Vol"        -> 13,   // Output Volume Tap 1
	"O2 Vol"        -> 14,   // Output Volume Tap 2
	"O3 Vol"        -> 15,   // Output Volume Tap 3
	"O4 Vol"        -> 16,   // Output Volume Tap 4
	"FB1 Vol"        -> 17,   // Feedback Volume Tap 1
	"FB2 Vol"        -> 18,   // Feedback Volume Tap 2
	"FB3 Vol"        -> 19,   // Feedback Volume Tap 3
	"FB4 Vol"        -> 20,   // Feedback Volume Tap 4
	"O1 Pan"       -> 21,   // Pan Output Tap 1
	"O2 Pan"       -> 22,   // Pan Output Tap 2
	"O3 Pan"       -> 23,   // Pan Output Tap 3
	"O4 Pan"       -> 24,   // Pan Output Tap 4
	"FB1 Pan"   -> 25,   // pan feedback1
	"FB2 Pan"   -> 26,   // pan feedback2
	"FB3 Pan"   -> 27,   // pan feedback3
	"FB4 Pan"   -> 28,   // pan feedback4
	"R DryWet"  -> 29,   // Reverb Dry/Wet (%)
	"R Decay"    -> 30,   // Reverb Decay (s)
	"R Density"  -> 31,   // Reverb Density
	"POST-PRE"        -> 32,   // Reverb routing PRE/POST
	"C Thr"      -> 33,   // Ducker Threshold (dB)
	"C Depth"    -> 34,   // Ducker Depth
	"OUT Gain"   -> 35    // OUT Gain (dB)
];

~pluginMap.keysValuesDo { |name, idx|
	OSCdef(
		(\plugin_ ++ name).asSymbol,
		{ |msg|
			// Il valore arriva già normalizzato 0.0-1.0 da Processing
			var val = msg[1].asFloat;
			if(~juceCtrl.notNil) {
				~juceCtrl.set(idx, val);
				("PLUGIN [" ++ idx ++ "] " ++ name ++ " -> " ++ val.round(0.001)).postln;
			} {
				"ATTENZIONE: ~juceCtrl non ancora inizializzato!".warn;
			};
		},
		("/plugin/" ++ name)
	);
};

"--- OSCdef PLUGIN attivi: valori 0-1 passati direttamente a JUCE ---".postln;
)


// =====================================================================
// BLOCCO 4 — MONITOR OSC (debug)
// Intercetta tutti i messaggi /synth/* e /plugin/* in arrivo
// =====================================================================
/*
(
~oscMonitor = OSCFunc({ |msg, time, addr|
	var path = msg[0].asString;
	if(path.beginsWith("/synth/") or: { path.beginsWith("/plugin/") }) {
		("MONITOR | " ++ path ++ " = " ++ msg[1]).postln;
	};
}, path: nil);
"--- Monitor OSC attivo: muovi i knob in Processing ---".postln;
"--- Per fermarlo esegui: ~oscMonitor.free ---".postln;
)

// Ferma il monitor OSC (esegui solo questa riga con Shift+Enter)
~oscMonitor.free;
*/


// =====================================================================
// BLOCCO 5 — VERIFICA VALORI DENTRO JUCE (debug)
// Stampa i valori correnti di tutti i parametri dentro JUCE
// =====================================================================
/*
(
if(~juceCtrl.notNil and: { ~juceCtrl.info.notNil }) {
	"--- VALORI CORRENTI DENTRO JUCE ---".postln;
	~juceCtrl.info.parameters.do { |p, i|
		~juceCtrl.get(i, { |val|
			"  [%] % = %".format(i, p.name, val.round(0.001)).postln;
		});
	};
} {
	"Plugin non ancora caricato!".warn;
};
)
*/

// =====================================================================
// BLOCCO 6 — IMPOSTAZIONI INIZIALI JUCE (opzionale)
// Valori di partenza — tutti normalizzati 0.0-1.0
// =====================================================================
/*
(
~juceCtrl.set(0,  0.77);  // IN Gain   → circa 0 dB
~juceCtrl.set(3,  0.77);  // Dry Level → circa 0 dB
~juceCtrl.set(4,  0.77);  // Wet Level → circa 0 dB
~juceCtrl.set(31, 0.77);  // OUT Gain  → circa 0 dB
~juceCtrl.set(5,  0.70);  // Feedback  → 70%
~juceCtrl.set(25, 0.10);  // Reverb Dry/Wet → 10%
~juceCtrl.set(26, 0.20);  // Reverb Decay → circa 2.5s
~juceCtrl.set(8,  0.0);   // Drive → 0 dB
"--- Impostazioni iniziali JUCE applicate ---".postln;
)
*/


// =====================================================================
// BLOCCO 7 — SEQUENZA DI TEST
// =====================================================================
/*
(
~testRoutine.stop;
~testRoutine = fork {
	var notePattern = [40, 52, 40, 64, 40, 52, 40, 71].mirror;
	loop {
		notePattern.do { |nota|
			~vociAttive[nota] = Synth(\ksVoice, [
				\outBus,   ~mixBus.index,
				\freq,     nota.midicps,
				\bufnum,   ~buffers[0].bufnum,
				\decay,    3.5,
				\velocity, 0.7,
				\drive,    1.5
			]);
			0.25.wait;
		};
	}
};
"--- Sequenza di test avviata ---".postln;
"--- Per fermarla esegui: ~testRoutine.stop ---".postln;
)

// Ferma la sequenza di test (Shift+Enter)
~testRoutine.stop;

// Mostra i meter del server audio (Shift+Enter)
s.meter;
*/


// =====================================================================
// BLOCCO 8 — TASTIERA COMPUTER (Processing → OSC → SC)
// Riceve /note/on e /note/off da Processing e li gestisce esattamente
// come i messaggi MIDI: la stessa ~vociAttive[], lo stesso ~ksVoice.
// La logica MIDI esistente rimane INVARIATA e parallela.
//
// Esegui questo blocco DOPO il Blocco 1 (server già avviato).
// =====================================================================
(
OSCdef(\kbNoteOn, { |msg|
	var note = msg[1].asInteger;
	var vel  = msg[2].asInteger;
	// Stessa logica di MIDIdef.noteOn — kill eventuale voce precedente
	if(~vociAttive[note].notNil) { ~vociAttive[note].set(\gate, 0) };
	~vociAttive[note] = Synth(\ksVoice, [
		\outBus,   ~mixBus.index,
		\bufnum,   ~buffers[~sampleIndex].bufnum,
		\freq,     note.midicps,
		\velocity, vel / 127.0,
		\gate,     1,
		\decay,    ~decayTempo,
		\lpF,      ~filtroAcuti,
		\hpF,      ~filtroBassi,
		\drive,    ~saturazione
	]);
	if(~chorusSynth.notNil) {
		~chorusSynth.set(\dryWet, ~mixChorus, \masterAmp, ~volumeMaster)
	};
	("KB noteOn  → MIDI " ++ note ++ "  vel=" ++ vel).postln;
}, '/note/on');

OSCdef(\kbNoteOff, { |msg|
	var note = msg[1].asInteger;
	// Stessa logica di MIDIdef.noteOff
	if(~vociAttive[note].notNil) {
		~vociAttive[note].set(\gate, 0);
		~vociAttive[note] = nil;
	};
	("KB noteOff → MIDI " ++ note).postln;
}, '/note/off');

"--- Blocco 8: OSCdef tastiera computer attivi (/note/on  /note/off) ---".postln;
"--- Suona da Processing con A-K (Do→Do+1), W/E/T/Y/U (semitoni) ---".postln;
"--- Frecce ↑↓ cambiano ottava. Spazio = panic (tutte le note off). ---".postln;
)