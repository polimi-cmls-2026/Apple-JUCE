// ================================================================
//  Presets.pde
//
//  COME AGGIUNGERE UN PRESET:
//    new Preset("Nome",
//      new PresetParam[]{ p("chiave", valore), ... },
//      new PresetMacroSlot[]{ pm(macroIdx, slotIdx, "chiave", depth), ... },
//      new float[]{ amp0, amp1, amp2 }   // ampiezze macro [0..1]
//    ),
//
//  Chiavi disponibili: vedi PARAM_KEYS sotto.
//  depth ∈ [-1.0, +1.0]  (normalizzato)
// ================================================================


// ================================================================
//  DIZIONARIO CHIAVI → INDICE PARAMS[]
// ================================================================
java.util.HashMap<String, Integer> PARAM_KEYS;

void initParamKeys() {
  PARAM_KEYS = new java.util.HashMap<String, Integer>();
  PARAM_KEYS.put("smp_sel",     0);  PARAM_KEYS.put("decay",       1);
  PARAM_KEYS.put("hpf",         2);  PARAM_KEYS.put("lpf",         3);
  PARAM_KEYS.put("drive",       4);  PARAM_KEYS.put("volume",      5);
  PARAM_KEYS.put("chorus",      6);
  PARAM_KEYS.put("o1_vol",      7);  PARAM_KEYS.put("o2_vol",      8);
  PARAM_KEYS.put("o3_vol",      9);  PARAM_KEYS.put("o4_vol",     10);
  PARAM_KEYS.put("fb1_vol",    11);  PARAM_KEYS.put("fb2_vol",    12);
  PARAM_KEYS.put("fb3_vol",    13);  PARAM_KEYS.put("fb4_vol",    14);
  PARAM_KEYS.put("o1_pan",     15);  PARAM_KEYS.put("o2_pan",     16);
  PARAM_KEYS.put("o3_pan",     17);  PARAM_KEYS.put("o4_pan",     18);
  PARAM_KEYS.put("fb1_pan",    19);  PARAM_KEYS.put("fb2_pan",    20);
  PARAM_KEYS.put("fb3_pan",    21);  PARAM_KEYS.put("fb4_pan",    22);
  PARAM_KEYS.put("in_gain",    23);  PARAM_KEYS.put("delay_time", 24);
  PARAM_KEYS.put("spacing",    25);  PARAM_KEYS.put("dry",        26);
  PARAM_KEYS.put("wet",        27);  PARAM_KEYS.put("feedback",   28);
  PARAM_KEYS.put("d_hpf",      29);  PARAM_KEYS.put("d_lpf",      30);
  PARAM_KEYS.put("d_drive",    31);  PARAM_KEYS.put("lfo_depth",  32);
  PARAM_KEYS.put("lfo_rate",   33);  PARAM_KEYS.put("lfo_shape",  34);
  PARAM_KEYS.put("lfo_stereo", 35);  PARAM_KEYS.put("r_drywet",   36);
  PARAM_KEYS.put("r_decay",    37);  PARAM_KEYS.put("r_density",  38);
  PARAM_KEYS.put("r_route",    39);  PARAM_KEYS.put("c_thr",      40);
  PARAM_KEYS.put("c_depth",    41);  PARAM_KEYS.put("out_gain",   42);
}

int pk(String key) {
  Integer idx = PARAM_KEYS.get(key);
  if (idx == null) { println("WARN Preset: chiave '" + key + "' non trovata"); return -1; }
  return idx;
}


// ================================================================
//  STRUTTURE DATI
// ================================================================
class PresetParam {
  int paramIdx; float value;
  PresetParam(int i, float v) { paramIdx = i; value = v; }
}
class PresetMacroSlot {
  int macroIdx, slotIdx, targetIdx; float depth;
  PresetMacroSlot(int m, int s, int t, float d) {
    macroIdx=m; slotIdx=s; targetIdx=t; depth=d;
  }
}
class Preset {
  String name;
  PresetParam[] params;
  PresetMacroSlot[] macroSlots;
  float[] macroAmps;
  Preset(String n, PresetParam[] ps, PresetMacroSlot[] ms, float[] amps) {
    name=n;
    params     = (ps   != null) ? ps   : new PresetParam[0];
    macroSlots = (ms   != null) ? ms   : new PresetMacroSlot[0];
    macroAmps  = (amps != null) ? amps : new float[]{0,0,0};
  }
}

PresetParam     p(String key, float val)              { return new PresetParam(pk(key), val); }
PresetMacroSlot pm(int m, int s, String k, float d)   { return new PresetMacroSlot(m, s, pk(k), d); }


// ================================================================
//  LISTA PRESET
// ================================================================
Preset[] PRESETS;

void initPresets() {
  PRESETS = new Preset[] {

    // ── 0 — Default ─────────────────────────────────────────────
    new Preset("Default",
      new PresetParam[]{
        p("smp_sel",64), p("decay",5.0), p("hpf",20), p("lpf",20000),
        p("drive",3.5), p("volume",0.75), p("chorus",0.25),
        p("in_gain", 0), p("delay_time", 2550), p("spacing", 3.0),
        p("dry",0), p("wet",0), p("feedback",20),
        p("d_hpf",69), p("d_lpf",20000), p("d_drive",0),
        p("lfo_depth",0), p("lfo_rate",2.5), p("lfo_shape",0), p("lfo_stereo",180),
        p("r_drywet",0), p("r_decay",10.5), p("r_density",0.7), p("r_route",0),
        p("c_thr",0), p("c_depth",0), p("out_gain",-0),
        p("o1_vol",0.8), p("o2_vol",0.8), p("o3_vol",0.8), p("o4_vol",0.8),
        p("o1_pan",0), p("o2_pan",0), p("o3_pan",0), p("o4_pan",0),
        p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",1.0),
        p("fb1_pan",0), p("fb2_pan",0), p("fb3_pan",0), p("fb4_pan",0),
      },
      new PresetMacroSlot[]{}, new float[]{0,0,0}
    ),

    // ── 1 — Long Echo ───────────────────────────────────────────
    new Preset("Long Echo",
      new PresetParam[]{
        p("smp_sel",128), p("decay",3.5), p("hpf",100), p("lpf",8000),
        p("drive",1.0), p("volume",0.8), p("chorus",0.5),
        p("in_gain",0.0), p("delay_time",2500.0), p("spacing",3.2),
        p("dry",0.0), p("wet",0), p("feedback",75),
        p("d_hpf",200), p("d_lpf",10000), p("d_drive",4),
        p("lfo_depth",8), p("lfo_rate",0.5), p("lfo_shape",1), p("lfo_stereo",90),
        p("r_drywet",30), p("r_decay",4.0), p("r_density",0.85), p("r_route",1),
        p("c_thr",-20), p("c_depth",0.3), p("out_gain",0),
        p("o1_vol",0.9), p("o2_vol",0.7), p("o3_vol",0.5), p("o4_vol",0.3),
        p("o1_pan",-0.5), p("o2_pan",0.5), p("o3_pan",-0.3), p("o4_pan",0.3),
        p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0.2), p("fb4_vol",0.6),
      },
      new PresetMacroSlot[]{
        pm(2,0,"delay_time",0.3), pm(0,0,"feedback",0.3), pm(1,0,"r_drywet",0.6),
      },
      new float[]{0.5,0.3,0.5}
    ),

    // ── 2 — Shimmer ─────────────────────────────────────────────
    new Preset("Shimmer",
      new PresetParam[]{
        p("smp_sel",100), p("decay",1.5), p("hpf",50), p("lpf",15000),
        p("drive",1.5), p("volume",0.7), p("chorus",0.4),
        p("in_gain",0), p("delay_time",300), p("spacing",5.0),
        p("dry",0), p("wet",0), p("feedback",40),
        p("d_hpf",80), p("d_lpf",12000), p("d_drive",12),
        p("lfo_depth",0.7), p("lfo_rate",3.0), p("lfo_shape",2), p("lfo_stereo",180),
        p("r_drywet",60), p("r_decay",6.0), p("r_density",0.9), p("r_route",0),
        p("c_thr",-40), p("c_depth",0), p("out_gain",-8),
        p("o1_vol",0.8), p("o2_vol",0.8), p("o3_vol",0.8), p("o4_vol",0.8),
        p("o1_pan",-0.7), p("o2_pan",0.7), p("o3_pan",-0.4), p("o4_pan",0.4),
        p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",0.5),
      },
      new PresetMacroSlot[]{
        pm(0,0,"lfo_depth",0.8), pm(0,1,"lfo_rate",0.4),
        pm(1,0,"r_drywet",0.5), pm(2,0,"chorus",0.6),
      },
      new float[]{0.3,0.4,0}
    ),

    // ── 3 — Pulse ───────────────────────────────────────────────
    new Preset("Pulse",
      new PresetParam[]{
        p("smp_sel",100), p("decay",4), p("hpf",200), p("lpf",6000),
        p("drive",3.0), p("volume",0.85), p("chorus",0),
        p("in_gain",0), p("delay_time",120), p("spacing",1.5),
        p("dry",0), p("wet",0), p("feedback",10),
        p("d_hpf",300), p("d_lpf",5000), p("d_drive",0),
        p("lfo_depth",7), p("lfo_rate",8.0), p("lfo_shape",0), p("lfo_stereo",0),
        p("r_drywet",0), p("r_decay",1.0), p("r_density",0.5), p("r_route",0),
        p("c_thr",-15), p("c_depth",0.8), p("out_gain",0),
        p("o1_vol",1.0), p("o2_vol",0.0), p("o3_vol",0.57), p("o4_vol",0.57),
        p("o1_pan",0), p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",40), p("fb4_vol",40),
      },
      new PresetMacroSlot[]{
        pm(0,0,"lfo_rate",0.7), pm(0,1,"lfo_depth",0.2),
        pm(1,0,"feedback",0.4), pm(1,1,"d_drive",0.5),
      },
      new float[]{0.6,1.0,0}
    ),

    // ── 4 — Swell ───────────────────────────────────────────────
    new Preset("Swell",
      new PresetParam[]{
        p("smp_sel",19),p("decay",4.0), p("hpf",30), p("lpf",12000),
        p("drive",1.2), p("volume",0.65), p("chorus",0.3),
        p("in_gain",0), p("delay_time",1000), p("spacing",4.0),
        p("dry",0), p("wet",0), p("feedback",30),
        p("d_hpf",50), p("d_lpf",8000), p("d_drive",0),
        p("lfo_depth",12), p("lfo_rate",0.2), p("lfo_shape",0), p("lfo_stereo",120),
        p("r_drywet",80), p("r_decay",8.0), p("r_density",0.92), p("r_route",0),
        p("c_thr",-60), p("c_depth",1.0), p("out_gain",0),
        p("o1_vol",0.9), p("o2_vol",0.7), p("o3_vol",0.5), p("o4_vol",0.3),
        p("o1_pan",-0.6), p("o2_pan",0.6), p("o3_pan",-0.3), p("o4_pan",0.3),
        p("fb1_vol",0.1), p("fb2_vol",0.1), p("fb3_vol",0.1), p("fb4_vol",0.7),
        p("fb1_pan",0.3), p("fb2_pan",-0.3), p("fb3_pan",0.6), p("fb4_pan",-0.6),
      },
      new PresetMacroSlot[]{
        pm(0,0,"wet",-0.4), pm(0,1,"r_drywet",0.5), pm(0,2,"feedback", 0.25),
        pm(1,0,"decay",0.6), pm(1,1,"r_decay",0.3), pm(2,0,"chorus",0.4),
      },
      new float[]{0.4,0.5,0.2}
    ),

    // ── 5 — Flanger Space ───────────────────────────────────────
    new Preset("Flanger Space",
      new PresetParam[]{
        p("smp_sel", 10), p("decay",2.0), p("hpf",80), p("lpf",18000),
        p("drive",1.0), p("volume",0.75), p("chorus",0.6),
        p("in_gain",0), p("delay_time",40), p("spacing",8.0),
        p("dry",0), p("wet",-6), p("feedback",80),
        p("d_hpf",20), p("d_lpf",20000), p("d_drive",0),
        p("lfo_depth",5), p("lfo_rate",0.08), p("lfo_shape",0), p("lfo_stereo",270),
        p("r_drywet",25), p("r_decay",3.0), p("r_density",0.75), p("r_route",0),
        p("c_thr",-60), p("c_depth",0), p("out_gain",0),
        p("o1_vol",0.8), p("o2_vol",0.8), p("o3_vol",0.8), p("o4_vol",0.8),
        p("o1_pan",-1.0), p("o2_pan",1.0), p("o3_pan",-0.5), p("o4_pan",0.5),
        p("fb1_vol",0.3), p("fb2_vol",0.3), p("fb3_vol",0.3), p("fb4_vol",0.3),
        p("fb1_pan",-0.8), p("fb2_pan",0.8), p("fb3_pan",-0.4), p("fb4_pan",0.4),
      },
      new PresetMacroSlot[]{
        pm(0,0,"lfo_rate",0.5), pm(0,1,"lfo_depth",0.6), pm(0,2,"lfo_stereo",0.3),
        pm(1,0,"feedback",0.5),
      },
      new float[]{0.5,0.4,0}
    ),

    // ── 6 — Tape Delay ──────────────────────────────────────────
    new Preset("Tape Delay",
      new PresetParam[]{
        p("smp_sel",35), p("decay",4), p("hpf",60), p("lpf",9000),
        p("drive",2.5), p("volume",0.8), p("chorus",0.15),
        p("in_gain",0), p("delay_time",3000), p("spacing",3.0),
        p("dry",0), p("wet",0), p("feedback",55),
        p("d_hpf",100), p("d_lpf",10000), p("d_drive",8),
        p("lfo_depth",5), p("lfo_rate",0.3), p("lfo_shape",0), p("lfo_stereo",45),
        p("r_drywet",15), p("r_decay",2.5), p("r_density",0.68), p("r_route",0),
        p("c_thr",-25), p("c_depth",0.2), p("out_gain",0),
        p("o1_vol",0.9), p("o2_vol",0.6), p("o3_vol",0.4), p("o4_vol",0.2),
        p("o1_pan",-0.3), p("o2_pan",0.3), p("o3_pan",-0.2), p("o4_pan",0.2),
        p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",0.5),
      },
      new PresetMacroSlot[]{
        pm(0,0,"delay_time",0.1), pm(0,1,"d_drive",0.5),
        pm(1,0,"feedback",0.4), pm(1,1,"d_lpf",-0.3),
      },
      new float[]{0.4,0.3,0}
    ),

    // ── 7 — Granular Cloud ──────────────────────────────────────
    new Preset("Granular Cloud",
      new PresetParam[]{
        p("smp_sel",63), p("decay",5.0), p("hpf",20), p("lpf",20000),
        p("drive",1.0), p("volume",0.6), p("chorus",0.5),
        p("in_gain",-0), p("delay_time",600), p("spacing",9.0),
        p("dry",-0), p("wet",-6), p("feedback",30),
        p("d_hpf",20), p("d_lpf",20000), p("d_drive",0),
        p("lfo_depth",20), p("lfo_rate",0.05), p("lfo_shape",1), p("lfo_stereo",360),
        p("r_drywet",60), p("r_decay",10.0), p("r_density",0.95), p("r_route",0),
        p("c_thr",-60), p("c_depth",0), p("out_gain",-0),
        p("o1_vol",0.6), p("o2_vol",0.6), p("o3_vol",0.6), p("o4_vol",0.6),
        p("o1_pan",-1.0), p("o2_pan",-0.3), p("o3_pan",0.3), p("o4_pan",1.0),
        p("fb1_vol",0.4), p("fb2_vol",0.3), p("fb3_vol",0.3), p("fb4_vol",0.4),
        p("fb1_pan",0.5), p("fb2_pan",-0.5), p("fb3_pan",0.8), p("fb4_pan",-0.8),
      },
      new PresetMacroSlot[]{
        pm(0,0,"r_drywet",0.4), pm(0,1,"r_decay",0.5),
        pm(1,0,"spacing",0.6), pm(1,1,"delay_time",0.4),
        pm(2,0,"lfo_rate",0.3), pm(2,1,"lfo_depth",0.4),
      },
      new float[]{0.3,0.5,0.4}
    ),

    // ── 8 — Freeze ──────────────────────────────────────────────
    new Preset("Freeze",
      new PresetParam[]{
        p("smp_sel",128), p("decay",5.0), p("hpf",20), p("lpf",16000),
        p("drive",1.0), p("volume",0.7), p("chorus",0.2),
        p("in_gain",-0), p("delay_time",4000), p("spacing",1.0),
        p("dry",-0), p("wet",-6), p("feedback",95),
        p("d_hpf",20), p("d_lpf",16000), p("d_drive",0),
        p("lfo_depth",3), p("lfo_rate",0.02), p("lfo_shape",0), p("lfo_stereo",60),
        p("r_drywet",70), p("r_decay",12.0), p("r_density",0.95), p("r_route",0),
        p("c_thr",-60), p("c_depth",20), p("out_gain",-0),
        p("o1_vol",0.8), p("o2_vol",0.8), p("o3_vol",0.8), p("o4_vol",0.8),
        p("o1_pan",-0.5), p("o2_pan",0.5), p("o3_pan",-0.5), p("o4_pan",0.5),
        p("fb1_vol",0.5), p("fb2_vol",0.5), p("fb3_vol",0.5), p("fb4_vol",0.5),
        p("fb1_pan",0.3), p("fb2_pan",-0.3), p("fb3_pan",0.7), p("fb4_pan",-0.7),
      },
      new PresetMacroSlot[]{
        pm(0,0,"feedback",-0.3), pm(1,0,"r_drywet",-0.4),
      },
      new float[]{0.2,0.3,0}
    ),

    // ── 9 — Dry Machine ─────────────────────────────────────────
    new Preset("Dry Machine",
      new PresetParam[]{
        p("smp_sel",128), p("decay",5.0), p("hpf",80), p("lpf",14000),
        p("drive",1.5), p("volume",0.9), p("chorus",0),
        p("in_gain",0), p("delay_time",22), p("spacing",2.0),
        p("dry",0), p("wet",-0), p("feedback",0),
        p("d_hpf",100), p("d_lpf",12000), p("d_drive",0),
        p("lfo_depth",0), p("lfo_rate",1.0), p("lfo_shape",0), p("lfo_stereo",0),
        p("r_drywet",0), p("r_decay",0.5), p("r_density",0.5), p("r_route",0),
        p("c_thr",-60), p("c_depth",0), p("out_gain",0),
        p("o1_vol",1.0), p("o2_vol",0.0), p("o3_vol",0.0), p("o4_vol",0.0),
        p("o1_pan",0), p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",0),
      },
      new PresetMacroSlot[]{ pm(0,0,"delay_time",0.3) },
      new float[]{0.3,0,0}
    ),

    // ── 10 — Ping Pong ──────────────────────────────────────────
    // Pan alternato, spacing massimo, stereo totale
    new Preset("Ping Pong",
      new PresetParam[]{
        p("smp_sel",80), p("decay",1.8), p("hpf",80), p("lpf",12000),
        p("drive",1.3), p("volume",0.78), p("chorus",0.1),
        p("in_gain",-0), p("delay_time",3000), p("spacing",3.0),
        p("dry",-0), p("wet",-0), p("feedback",45),
        p("d_hpf",150), p("d_lpf",8000), p("d_drive",2),
        p("lfo_depth",5), p("lfo_rate",0.4), p("lfo_shape",0), p("lfo_stereo",360),
        p("r_drywet",10), p("r_decay",1.5), p("r_density",0.6), p("r_route",0),
        p("c_thr",-30), p("c_depth",0.1), p("out_gain",-0),
        p("o1_vol",0.9), p("o2_vol",0.9), p("o3_vol",0.7), p("o4_vol",0.7),
        p("o1_pan",-1.0), p("o2_pan",1.0), p("o3_pan",-1.0), p("o4_pan",1.0),
        p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",0.4),
        p("fb4_pan",0),
      },
      new PresetMacroSlot[]{
        pm(0,0,"spacing",-0.3),
        pm(1,0,"feedback",0.35), pm(1,1,"wet",0.3),
      },
      new float[]{0.0,0.3,0}
    ),

    // ── 11 — Dark Room ──────────────────────────────────────────
    // Riverbero scuro, HPF aggressivo, nessun LFO
    new Preset("Dark Room",
      new PresetParam[]{
        p("smp_sel",16), p("decay",3.0), p("hpf",400), p("lpf",5000),
        p("drive",2.0), p("volume",0.7), p("chorus",0),
        p("in_gain",-0), p("delay_time",350), p("spacing",2.5),
        p("dry",-0), p("wet",-0), p("feedback",35),
        p("d_hpf",500), p("d_lpf",3000), p("d_drive",6),
        p("lfo_depth",0), p("lfo_rate",1.0), p("lfo_shape",0), p("lfo_stereo",0),
        p("r_drywet",50), p("r_decay",5.0), p("r_density",0.88), p("r_route",0),
        p("c_thr",-20), p("c_depth",0.4), p("out_gain",-0),
        p("o1_vol",0.8), p("o2_vol",0.6), p("o3_vol",0.4), p("o4_vol",0.2),
        p("o1_pan",-0.4), p("o2_pan",0.4), p("o3_pan",-0.2), p("o4_pan",0.2),
        p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",0.5),
      },
      new PresetMacroSlot[]{
        pm(0,0,"hpf",-0.5), pm(0,1,"d_hpf",-0.4),
        pm(1,0,"r_drywet",0.4), pm(1,1,"r_decay",0.3),
      },
      new float[]{0.4,0.35,0}
    ),

    // ── 12 — Cathedral ──────────────────────────────────────────
    // Riverbero lunghissimo, decay lungo, quasi no delay diretto
    new Preset("Cathedral",
      new PresetParam[]{
        p("smp_sel",71), p("decay",5.0), p("hpf",30), p("lpf",14000),
        p("drive",1.1), p("volume",0.65), p("chorus",0.25),
        p("in_gain",-0), p("delay_time",1500), p("spacing",6.0),
        p("dry",-0), p("wet",-0), p("feedback",70),
        p("d_hpf",40), p("d_lpf",10000), p("d_drive",0),
        p("lfo_depth",6), p("lfo_rate",0.08), p("lfo_shape",0), p("lfo_stereo",90),
        p("r_drywet",50), p("r_decay",15.0), p("r_density",0.96), p("r_route",0),
        p("c_thr",-60), p("c_depth",0), p("out_gain",-0),
        p("o1_vol",0.7), p("o2_vol",0.7), p("o3_vol",0.7), p("o4_vol",0.7),
        p("o1_pan",-0.8), p("o2_pan",0.8), p("o3_pan",-0.5), p("o4_pan",0.5),
        p("fb1_vol",0.2), p("fb2_vol",0.2), p("fb3_vol",0.2), p("fb4_vol",0.6),
        p("fb1_pan",-0.6), p("fb2_pan",0.6), p("fb3_pan",-0.9), p("fb4_pan",0.9),
      },
      new PresetMacroSlot[]{
        pm(0,0,"r_decay",0.5), pm(0,1,"feedback",0.3),
        pm(1,0,"r_drywet",0.2),
      },
      new float[]{0.3,0.4,0}
    ),

    // ── 13 — Stutter ────────────────────────────────────────────
    // Delay brevissimo, LFO veloce, compressore aggressivo
    new Preset("Stutter",
      new PresetParam[]{
        p("smp_sel",73),p("decay",2.5), p("hpf",150), p("lpf",10000),
        p("drive",4.0), p("volume",0.9), p("chorus",0),
        p("in_gain",0), p("delay_time",1000), p("spacing",1),
        p("dry",0), p("wet",-0), p("feedback",5),
        p("d_hpf",200), p("d_lpf",20000), p("d_drive",24),
        p("lfo_depth",0.2), p("lfo_rate",12.0), p("lfo_shape",2), p("lfo_stereo",0),
        p("r_drywet",0), p("r_decay",0.5), p("r_density",0.5), p("r_route",0),
        p("c_thr",-24), p("c_depth",0.95), p("out_gain",-0),
        p("o1_vol",1.0), p("o2_vol",0.0), p("o3_vol",0.0), p("o4_vol",0.0),
        p("o1_pan",0), p("fb1_vol",0), p("fb2_vol",0), p("fb3_vol",0), p("fb4_vol",0),
      },
      new PresetMacroSlot[]{
        pm(0,0,"lfo_rate",0.6), pm(0,1,"c_depth",0.4),
        pm(1,0,"drive",0.5), pm(1,1,"lfo_depth",0.3),
      },
      new float[]{0.7,0.5,0}
    ),

    // ── 14 — Warm Pad ───────────────────────────────────────────
    // LPF basso, chorus ricco, riverbero medio
    new Preset("Warm Pad",
      new PresetParam[]{
        p("smp_sel",18), p("decay",5.0), p("hpf",20), p("lpf",6000),
        p("drive",1.2), p("volume",0.75), p("chorus",0.7),
        p("in_gain",-0), p("delay_time",600), p("spacing",3.0),
        p("dry",-0), p("wet",-0), p("feedback",30),
        p("d_hpf",20), p("d_lpf",9000), p("d_drive",24),
        p("lfo_depth",10), p("lfo_rate",0.15), p("lfo_shape",0), p("lfo_stereo",60),
        p("r_drywet",45), p("r_decay",4.0), p("r_density",0.8), p("r_route",0),
        p("c_thr",-60), p("c_depth",0), p("out_gain",-0),
        p("o1_vol",0.8), p("o2_vol",0.8), p("o3_vol",0.8), p("o4_vol",0.8),
        p("o1_pan",-0.5), p("o2_pan",0.5), p("o3_pan",-0.3), p("o4_pan",0.3),
        p("fb1_vol",0.2), p("fb2_vol",0.2), p("fb3_vol",0.2), p("fb4_vol",0.4),
        p("fb1_pan",0.4), p("fb2_pan",-0.4), p("fb3_pan",0.7), p("fb4_pan",-0.7),
      },
      new PresetMacroSlot[]{
        pm(0,0,"lpf",-0.4), pm(0,1,"chorus",0.3),
        pm(1,0,"r_drywet",0.35), pm(1,1,"r_decay",0.25),
      },
      new float[]{0.35,0.3,0}
    ),

    // ── 15 — Metallic ───────────────────────────────────────────
    // Drive alto, HPF, LFO shape 2, risonanze
    new Preset("Metallic",
      new PresetParam[]{
        p("smp_sel",46), p("decay",1.2), p("hpf",300), p("lpf",8000),
        p("drive",5.0), p("volume",0.75), p("chorus",0),
        p("in_gain",-0), p("delay_time",180), p("spacing",1.8),
        p("dry",-0), p("wet",-0), p("feedback",75),
        p("d_hpf",400), p("d_lpf",6000), p("d_drive",18),
        p("lfo_depth",25), p("lfo_rate",5.0), p("lfo_shape",2), p("lfo_stereo",180),
        p("r_drywet",20), p("r_decay",1.5), p("r_density",0.7), p("r_route",0),
        p("c_thr",-30), p("c_depth",0.5), p("out_gain",-0),
        p("o1_vol",0.9), p("o2_vol",0.7), p("o3_vol",0.5), p("o4_vol",0.3),
        p("o1_pan",-0.6), p("o2_pan",0.6), p("o3_pan",-0.9), p("o4_pan",0.9),
        p("fb1_vol",0.5), p("fb2_vol",0.3), p("fb3_vol",0.2), p("fb4_vol",0.1),
        p("fb1_pan",0), p("fb2_pan",0), p("fb3_pan",0), p("fb4_pan",0),
      },
      new PresetMacroSlot[]{
        pm(0,0,"d_drive",0.5), pm(0,1,"feedback",0.4),
        pm(1,0,"lfo_rate",0.4), pm(1,1,"lfo_depth",0.3),
      },
      new float[]{0.5,0.35,0}
    ),

  }; // fine PRESETS
}


// ================================================================
//  CARICAMENTO PRESET
// ================================================================
void loadPreset(int presetIdx) {
  if (PRESETS == null || presetIdx < 0 || presetIdx >= PRESETS.length) return;
  Preset pr = PRESETS[presetIdx];

  for (PresetParam pp : pr.params) {
    int   idx = pp.paramIdx;
    if (idx < 0 || idx >= PARAMS.length) continue;
    float val = constrain(pp.value, PARAMS[idx].min, PARAMS[idx].max);
    paramValues[idx] = val;
    if (paramKnobs[idx] != null) paramKnobs[idx].setValue(val);
    if (idx >= SYNTH_COUNT + PAD_VO_OFF    && idx < SYNTH_COUNT + PAD_VO_OFF    + 4)
      padVO   [idx - SYNTH_COUNT - PAD_VO_OFF]    = val;
    if (idx >= SYNTH_COUNT + PAD_VF_OFF    && idx < SYNTH_COUNT + PAD_VF_OFF    + 4)
      padFBVO [idx - SYNTH_COUNT - PAD_VF_OFF]    = val;
    if (idx >= SYNTH_COUNT + PAD_PAN_OFF   && idx < SYNTH_COUNT + PAD_PAN_OFF   + 4)
      padPAN  [idx - SYNTH_COUNT - PAD_PAN_OFF]   = val;
    if (idx >= SYNTH_COUNT + PAD_FBPAN_OFF && idx < SYNTH_COUNT + PAD_FBPAN_OFF + 4)
      padFBPAN[idx - SYNTH_COUNT - PAD_FBPAN_OFF] = val;
  }

  for (int m = 0; m < n_macros; m++) resetMacro(m);

  for (int m = 0; m < n_macros && m < pr.macroAmps.length; m++) {
    macroAmp[m] = constrain(pr.macroAmps[m], 0, 1);
    if (macroAmpKnobs[m] != null) macroAmpKnobs[m].setValue(macroAmp[m]);
  }

  for (PresetMacroSlot ms : pr.macroSlots) {
    int m = ms.macroIdx, s = ms.slotIdx;
    if (m < 0 || m >= n_macros || s < 0 || s >= n_macro_slots) continue;
    if (ms.targetIdx < 0 || ms.targetIdx >= PARAMS.length) continue;
    macroTargets[m][s] = ms.targetIdx;
    macroDepth  [m][s] = constrain(ms.depth, -1, 1);
    if (macroDropdowns[m][s] != null)
      macroDropdowns[m][s].getCaptionLabel().setText(PARAMS[ms.targetIdx].name);
  }

  for (int i = 0; i < PARAMS.length; i++) lastParamSent[i] = -99999.0;
  paramsChanged = true;
  println("Preset caricato: " + pr.name);
}


// ================================================================
//  DROPDOWN PRESET
//  DropdownList come i macro: barra chiusa con freccia, si apre
//  verso il basso coprendo l'intera zona SYNTH disponibile.
//  Posizione: colonna destra del pannello SYNTH.
// ================================================================
DropdownList presetDropdown;

void createPresetDropdown() {
  if (PRESETS == null || PRESETS.length == 0) return;

  int barH   = 22;   // altezza barra chiusa
  int itemH  = 20;   // altezza ogni item
  int margin = 6;
  int panelW = 110;

  int ddX = round(scX(synth_pos_x + synth_len_x - panelW - margin));
  int ddY = round(scY(synth_pos_y + PANEL_HEADER_H + margin));

  // Altezza lista aperta = spazio disponibile nel pannello SYNTH
  int availH  = round(scY(synth_pos_y + synth_len_y)) - ddY - margin;
  int openH   = availH;   // si espande fino al fondo del pannello

  presetDropdown = cp5.addDropdownList("presetSelect")
    .setPosition(ddX, ddY)
    .setSize(panelW, openH)
    .setBarHeight(barH)
    .setItemHeight(itemH);

  presetDropdown.setFont(macroFont)
    .setColorBackground(color(20, 50, 20))
    .setColorForeground(color(40, 100, 40))
    .setColorActive(color(65, 155, 65));

  for (int i = 0; i < PRESETS.length; i++)
    presetDropdown.addItem(PRESETS[i].name, i);

  presetDropdown.getCaptionLabel().setFont(macroFont).setText("— PRESET —");
  presetDropdown.close();
}

// Stub vuoto: non più necessario (usato in apple_juce_gui.pde)
void drawPresetTitle() {}
