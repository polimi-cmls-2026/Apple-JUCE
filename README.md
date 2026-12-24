# 🍎 APPLE JUCE

> *A Karplus-Strong physical modelling synthesiser with a custom multi-tap delay effect, gesture-driven macro modulation, and a real-time OSC control interface — all wired together from three different environments.*

![APPLE JUCE Interface](./Diagrams%20&%20Images/Apple%20JUCE%20Screenshot.jpg)

---

## What is this?

**APPLE JUCE** is an experimental live-performance instrument built from three loosely coupled layers:

| Layer | Technology | Role |
|---|---|---|
| **Sound engine** | SuperCollider | Karplus-Strong string synthesis, MIDI input, sample playback, chorus FX |
| **Effect processor** | JUCE / C++ (VST3) | Multi-tap tape delay, reverb, LFO modulation, compressor/ducker |
| **Control interface** | Processing + ControlP5 | Real-time OSC GUI, macro modulation, preset management |

The three layers communicate over **OSC (UDP, localhost:9000)**. The Processing GUI sends parameter values to SuperCollider, which controls both its own synthesis engine and the JUCE plugin loaded inside it via the **VSTPlugin quark**.

---

## Architecture

```
  ┌─────────────────────────┐       OSC /synth/*        ┌─────────────────────────────┐
  │   Processing GUI        │ ───────────────────────▶  │   SuperCollider (sclang)    │
  │   (apple_juce_gui.pde)  │       OSC /plugin/*       │   karplus_strong.scd        │
  │                         │ ───────────────────────▶  │                             │
  │  - Knobs & pads         │       OSC /note/on|off    │  Karplus-Strong SynthDef    │
  │  - Macro modulation     │ ───────────────────────▶  │  Chorus SynthDef            │
  │  - 16 factory presets   │                           │  VSTPluginController        │
  │  - Keyboard (A-K keys)  │                           │       │                     │
  └─────────────────────────┘                           │       ▼                     │
                                                        │  Apple JUCE.vst3            │
                                                        │  (JUCE C++ plugin)          │
                                                        │  Multi-tap tape delay       │
                                                        │  Reverb · LFO · Ducker      │
                                                        └─────────────────────────────┘
                                                                │
                                                                ▼ audio out
```

---

## Signal flow

```
  MIDI / Keyboard
        │
        ▼
  Karplus-Strong voice(s)   ← sample library (1–128.wav)
        │
        ▼  (audio bus)
  Chorus FX
        │
        ▼  (audio bus)
  Apple JUCE VST3
  ├── Multi-tap tape delay  (4 output taps + 4 feedback taps)
  ├── Delay tone (Low Cut · High Cut · Saturation)
  ├── LFO modulation  (depth · rate · shape · stereo offset)
  ├── Reverb  (dry/wet · decay · density · routing)
  ├── Compressor / Ducker
  └── Output Gain
        │
        ▼  stereo out
```

---

## Requirements

### Windows (tested)

| Software | Version | Notes |
|---|---|---|
| [SuperCollider](https://supercollider.github.io/) | 3.12 + | Includes `sclang.exe` |
| [VSTPlugin quark](https://github.com/Spacechild1/vstplugin) | latest | Install from inside SC IDE |
| [Processing](https://processing.org/) | 4.x | Includes `processing-java` |
| [ControlP5](https://www.sojamo.de/libraries/controlP5/) | 2.x | Install via Processing Library Manager |
| [oscP5](https://www.sojamo.de/libraries/oscP5/) | latest | Install via Processing Library Manager |
| A MIDI device or [VMPK](https://vmpk.sourceforge.io/) | — | Virtual MIDI keyboard |
| A VST3-capable host — **not needed** | — | SC hosts the plugin internally |

> **The `Apple JUCE.vst3` file must remain in the same folder as `karplus_strong.scd`.**
> SuperCollider scans that directory at boot and loads the plugin automatically.

---

## Installation

### 1 — Install SuperCollider dependencies

Open SuperCollider IDE and run:

```supercollider
Quarks.install("VSTPlugin")
```

Then recompile the class library: **Language → Recompile Class Library** (or `Ctrl+Shift+L`).

### 2 — Install Processing libraries

Open Processing, go to **Sketch → Import Library → Manage Libraries**, search for and install:
- **ControlP5**
- **oscP5**

### 3 — Install `processing-java`

In Processing: **Tools → Install processing-java**. This CLI runner is what the launcher uses to open the sketch without the full IDE.

### 4 — Place the launcher

Put `LAUNCH_APPLE_JUCE.bat` inside the `APPLE JUCE` folder (same level as `karplus_strong.scd`). The launcher finds all other paths automatically.

```
APPLE JUCE/
├── LAUNCH_APPLE_JUCE.bat   ← launcher goes here
├── karplus_strong.scd
├── Apple JUCE.vst3
├── samples/
│   └── 1.wav … 128.wav
└── Processing GUI/
    ├── apple_juce_gui.pde
    ├── macro.pde
    ├── pads.pde
    ├── Presets.pde
    └── data/
        └── Bardo_Knob_40x40_100fs.png
```

---

## Quick start
## Manual startup

```
1. Open SuperCollider IDE
2. Open karplus_strong.scd
3. Select BLOCK 1 → Ctrl+Enter  (boots server, loads VST, MIDI)
   Wait for "JUCE plugin caricato OK!" in the post window
4. Select BLOCK 2 → Ctrl+Enter  (OSC for synth params)
5. Select BLOCK 3 → Ctrl+Enter  (OSC for JUCE plugin params)
6. Select BLOCK 8 → Ctrl+Enter  (OSC for keyboard notes from Processing)
7. Open Processing → Run apple_juce_gui.pde
```

---

## The GUI in detail

### MACROS section (top bar)
Three independent macro knobs, each with 4 assignable slots.

- **Knob** — sets the macro amplitude (0–1)
- **Dropdown menus** — assign any synth or effect parameter to that slot
- **Depth boxes** — drag up/down to set modulation depth (−1.0 to +1.0, normalised). The colour shows direction: green = positive, red = negative
- **RESET** — clears all assignments for that macro

Macros apply additive modulation: `output = base_value + amplitude × depth × parameter_range`. All modulated values are sent over OSC every frame.

### SYNTH section (left panel)
Controls the Karplus-Strong engine in SuperCollider.

| Knob | Parameter |
|---|---|
| TRIGGER | Sample index (1–128) used as exciter |
| DECAY | String decay time (seconds) |
| HPF | High-pass filter cutoff (Hz) |
| LPF | Low-pass filter cutoff (Hz) |
| DRIVE | Feedback saturation (tanh clipping) |
| VOLUME | Master output amplitude |
| CHORUS | Chorus dry/wet amount |

**PRESET selector** — a dropdown at the right side of the SYNTH panel. 16 factory presets load all parameters, macro assignments and depths in one click.

### PLUGIN / EFFECTS section (right panel)

#### MULTI DELAY area
Controls the 4-tap tape delay engine.

| Control | Description |
|---|---|
| Delay Time | Time of the first tap (ms) |
| Spacing | Multiplicative gap between taps |
| Feedback | Global feedback amount (%) |
| WET / DRY | Output blend |
| **Pad grid** | Each of the 8 pads (4 output + 4 feedback) is a 2D controller. Drag horizontally for pan, vertically for volume |

#### TONE row
Post-delay tonal shaping: Low Cut · High Cut · Saturation (tape saturation model).

#### MODULATION row
LFO applied to the delay line length, creating chorus/vibrato/flange effects.

| Param | Range | Note |
|---|---|---|
| LFO Depth | 0–60 ms | Modulation swing |
| LFO Rate | 0.01–20 Hz | Oscillation speed |
| LFO Shape | 0=sine · 1=triangle · 2=random | Waveshape |
| LFO Stereo | 0–360° | L/R phase offset |

#### REVERB row
Algorithmic reverb placed before or after the delay.

#### VOLUME row
IN Gain · Compressor Threshold · Compressor Depth · OUT Gain.

---

## Keyboard control

The computer keyboard works as a chromatic MIDI keyboard (notes sent via OSC to SuperCollider):

```
  W   E       T   Y   U
A   S   D   F   G   H   J   K
Do  Re  Mi  Fa  Sol La  Si  Do+1
```

- **↑ / ↓ arrow keys** — shift octave up / down
- **Space** — panic (all notes off)

---

## Preset system

Presets are defined in `Presets.pde` as human-readable key→value dictionaries. Example:

```java
new Preset("My Preset",
  new PresetParam[]{
    p("delay_time", 750),   // real units — ms
    p("feedback",   60),    // real units — %
    p("r_drywet",   40),    // real units — %
    p("lpf",       8000),   // real units — Hz
  },
  new PresetMacroSlot[]{
    pm(0, 0, "delay_time", 0.5),  // macro 1, slot 1 → delay_time, depth +50%
    pm(1, 0, "r_drywet",   0.4),  // macro 2, slot 1 → reverb mix, depth +40%
  },
  new float[]{ 0.4, 0.3, 0 }  // initial amplitudes for macro 1, 2, 3
),
```

---

## OSC message reference

All messages go to `127.0.0.1:9000`.

### Synth parameters (`/synth/*`)
Values are in real units (Hz, seconds, 0–1 scalars).

```
/synth/TRIGGER   float   sample index
/synth/DECAY     float   seconds
/synth/HPF       float   Hz
/synth/LPF       float   Hz
/synth/DRIVE     float   multiplier
/synth/VOLUME    float   0.0–1.0
/synth/CHORUS    float   0.0–1.0
```

### Plugin parameters (`/plugin/*`)
Values are **normalised 0.0–1.0**. SuperCollider maps them directly to JUCE parameter indices.

```
/plugin/IN Gain        /plugin/Delay Time    /plugin/Spacing
/plugin/DRY            /plugin/WET           /plugin/FEEDBACK
/plugin/Low Cut          /plugin/High Cut         /plugin/Saturation
/plugin/LFO Depth      /plugin/LFO Rate      /plugin/LFO Shape     /plugin/LFO Stereo
/plugin/O1 Vol … O4 Vol        (output tap volumes)
/plugin/FB1 Vol … FB4 Vol      (feedback tap volumes)
/plugin/O1 Pan … O4 Pan        (output tap panning)
/plugin/FB1 Pan … FB4 Pan      (feedback tap panning)
/plugin/R DryWet       /plugin/R Decay       /plugin/R Density     /plugin/POST-PRE
/plugin/C Thr          /plugin/C Depth    (Sidechain Compressor Ducking parameters)
/plugin/OUT Gain
```

### Keyboard notes (`/note/*`)
Sent by Processing when computer keys are pressed.

```
/note/on    int(midiNote)  int(velocity)
/note/off   int(midiNote)
```

---

## Project structure

```
APPLE JUCE/
│
├── karplus_strong.scd             SuperCollider main file (8 blocks)
├── Apple JUCE.vst3                Compiled JUCE plugin (do not move)
│
├── samples/
│   └── 1.wav … 128.wav           Exciter sample bank
│
├── Processing GUI/
│   ├── apple_juce_gui.pde        Main sketch — setup, draw, layout
│   ├── Constants.pde             Window dimensions, knob sizes
│   ├── Params.pde                Parameter definitions (name, range, group)
│   ├── macro.pde                 Macro system, depth drag, OSC send
│   ├── pads.pde                  2D pad controllers, mouse drag
│   ├── keyboard.pde              Computer keyboard → OSC notes
│   ├── apple.pde                 Animated apple graphic
│   ├── Presets.pde               Factory preset definitions
│   └── data/
│       └── Bardo_Knob_40x40_100fs.png   Knob sprite sheet (100 frames)
│
└── JUCE source DSP/              C++ source (build not required)
    └── Source/
        ├── PluginProcessor.cpp   DSP: tape delay, reverb, LFO, compressor
        ├── PluginEditor.cpp      JUCE editor (used standalone, not in demo)
        └── DSP/                  Sub-modules: oscillator, reverb, tape buffer…
```

---

## Troubleshooting

**"JUCE plugin caricato OK!" never appears**
- Make sure `Apple JUCE.vst3` is in the same folder as `karplus_strong.scd`
- Check that the VSTPlugin quark is installed and the class library is recompiled

**No sound from MIDI keyboard**
- Run `MIDIClient.init; MIDIIn.connectAll;` in SC IDE
- Make sure your MIDI device is connected before SC boots

**Processing GUI opens but knobs don't respond**
- Increase `SC_BOOT_DELAY` in `LAUNCH_APPLE_JUCE.bat` (try 12)
- Check SC post window for errors

**`processing-java` not found by launcher**
- In Processing: **Tools → Install processing-java**, then re-run the launcher

**Samples not found**
- The `samples/` folder must be in the same directory as `karplus_strong.scd`
- If you move files, set `~cartellaCampioni` manually in Block 1 of the `.scd`

---

## Credits & tools used

- **SuperCollider** — James McCartney, The SuperCollider Team — [supercollider.github.io](https://supercollider.github.io/)
- **JUCE** — JUCE Ltd — [juce.com](https://juce.com/)
- **VSTPlugin quark** — Christof Ressi — [github.com/Spacechild1/vstplugin](https://github.com/Spacechild1/vstplugin)
- **Processing** — Processing Foundation — [processing.org](https://processing.org/)
- **ControlP5** — Andreas Schlegel — [sojamo.de/libraries/controlP5](https://www.sojamo.de/libraries/controlP5/)
- **oscP5** — Andreas Schlegel — [sojamo.de/libraries/oscP5](https://www.sojamo.de/libraries/oscP5/)
- **Karplus-Strong algorithm** — Kevin Karplus & Alex Strong (1983)

---

## License

This project is shared for educational and research purposes.
The `Apple JUCE.vst3` binary and the sample bank are proprietary and not for redistribution.
The Processing GUI source and SuperCollider scripts are released under **MIT License**.
