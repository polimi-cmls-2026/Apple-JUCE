// ================================================================
//  Params.pde  —  Sorgente della verità per tutti i parametri
//
//  STRUTTURA di ogni riga:
//    new ParamDef( "NOME", min, max, step, defaultNorm, "gruppo", "unità" )
//
//  defaultNorm è in [0,1]: il valore reale sarà  min + norm*(max-min).
//
//
//  I primi SYNTH_COUNT elementi sono parametri SYNTH (inviati a SC).
//  I restanti sono parametri PLUGIN (inviati a JUCE normalizzati 0-1).
//
//  Gruppi disponibili e relativi colori:
//    "grigio"    →  grigio      (200, 200, 200)
//    "azzurro"   →  azzurro     (100, 180, 255)
//    "arancione" →  arancione   (255, 100,  50)
//    "rosso"     →  rosso       (255,   0,   0)
//    "giallo"    →  giallo      (255, 255, 150)
//    "viola"     →  viola       (160, 100, 255)
//    "rosa"      →  rosa        (200,  80, 200)
//    "verde"     →  verde-acqua ( 80, 200, 150)
//    "gate"     →  grigio soft (180, 180, 180)
// ================================================================

class ParamDef {
  String name;
  float  min, max, step, defaultNorm;
  String group;
  String unit;

  ParamDef(String n, float mn, float mx, float st, float df, String g, String u) {
    name = n; min = mn; max = mx; step = st; defaultNorm = df; group = g; unit = u;
  }
}

// ── Array principale ──────────────────────────────────────────────
//    Indici  0 .. SYNTH_COUNT-1   → SYNTH   (OSC → SuperCollider)
//    Indici  SYNTH_COUNT .. fine  → PLUGIN  (OSC → JUCE, normalizzati)
//
//    Gli indici 7-22 (VO,VF,PAN,FBPAN) sono gestiti dai pad XY
//    e non ottengono un knob nel pannello plugin.

ParamDef[] PARAMS = {
  // ── SYNTH (0-6) ──────────────────────────────────────────────────
  //             nome      min     max   step  defNorm  colore    unità
  new ParamDef("TRIGGER",  0.0,  128.0,   1.000, 0.50, "grigio", ""  ),
  new ParamDef("DECAY",       0.25,   5.0,   0.001, 1.00, "grigio", "s" ),
  new ParamDef("HPF",        20.0,  1000.0,  1.000, 0.00, "azzurro",  "Hz"),
  new ParamDef("LPF",       300.0, 20000.0,  1.000, 1.00, "azzurro",  "Hz"),
  new ParamDef("DRIVE",       1.0,     5.0,  0.010, 0.50, "rosso",   "" ),
  new ParamDef("VOLUME",      0.0,     1.0,  0.001, 0.75, "giallo",  "dB"),
  new ParamDef("CHORUS",      0.0,     1.0,  0.001, 0.25, "verde",     "%" ),

  // ── PLUGIN: Pad A — delay out (7-10) — gestiti da pad XY ─────────
  new ParamDef("O1 Vol",           0.0,     1.0,  0.001, 0.80, "giallo",  "" ),
  new ParamDef("O2 Vol",           0.0,     1.0,  0.001, 0.80, "giallo",  "" ),
  new ParamDef("O3 Vol",           0.0,     1.0,  0.001, 0.80, "giallo",  "" ),
  new ParamDef("O4 Vol",           0.0,     1.0,  0.001, 0.80, "giallo",  "" ),

  // ── PLUGIN: Pad A — feedback vol (11-14) — gestiti da pad XY ─────
  new ParamDef("FB1 Vol",           0.0,     1.0,  0.001, 0.00, "grigio", "" ),
  new ParamDef("FB2 Vol",           0.0,     1.0,  0.001, 0.00, "grigio", "" ),
  new ParamDef("FB3 Vol",           0.0,     1.0,  0.001, 0.00, "grigio", "" ),
  new ParamDef("FB4 Vol",           0.0,     1.0,  0.001, 1.00, "grigio", "" ),

  // ── PLUGIN: Pad A — pan delay out (15-18) — gestiti da pad XY ────
  new ParamDef("O1 Pan",         -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),
  new ParamDef("O2 Pan",         -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),
  new ParamDef("O3 Pan",         -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),
  new ParamDef("O4 Pan",         -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),

  // ── PLUGIN: Pad B — pan feedback (19-22) — gestiti da pad XY ─────
  new ParamDef("FB1 Pan",       -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),
  new ParamDef("FB2 Pan",       -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),
  new ParamDef("FB3 Pan",       -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),
  new ParamDef("FB4 Pan",       -1.0,     1.0,  0.001, 0.50, "rosa",     ""  ),

  // ── PLUGIN: knob visibili nel pannello (23-42) ────────────────────
  new ParamDef("IN Gain",     -60.0,    0.0,  0.100, 0.80, "giallo",  "dB"),
  new ParamDef("Delay Time",    100.0,  5000.0,  1.000, 0.5, "arancione",   "ms"),
  new ParamDef("Spacing",       1.0,     9.0,  0.001, 0.25, "arancione",   ""  ),
  new ParamDef("DRY",         -60.0,    0.0,  0.100, 0.80, "giallo",  "dB"),
  new ParamDef("WET",         -60.0,    0.0,  0.100, 0.80, "giallo",  "dB"),
  new ParamDef("FEEDBACK",      0.0,   100.0,  0.010, 0.20, "viola",   "%" ),
  new ParamDef("Low Cut",          20.0,  2000.0,  1.000, 0.00, "azzurro",  "Hz"),
  new ParamDef("High Cut",         200.0, 20000.0,  1.000, 1.00, "azzurro",  "Hz"),
  new ParamDef("Saturation",         0.0,    24.0,  0.100, 0.00, "rosso",   "dB"),
  new ParamDef("LFO Depth",     0.0,    60.0,  0.010, 0.00, "arancione",     "%" ),
  new ParamDef("LFO Rate",      0.01,   10.0,  0.010, 0.30, "arancione",     "Hz"),
  new ParamDef("LFO Shape",     0.0,     2.0,  1.000, 0.00, "arancione",     ""  ),
  new ParamDef("LFO Stereo",    0.0,   360.0,  0.100, 0.50, "arancione",     "deg"),
  new ParamDef("R DryWet",     0.0,   100.0,  0.100, 0.00, "verde",  "%" ),
  new ParamDef("R Decay",       0.5,    20.0,  0.100, 0.50, "verde",  "s" ),
  new ParamDef("R Density",     0.4,     0.95, 0.010, 0.50, "verde",  ""  ),
  new ParamDef("POST-PRE",           0.0,     1.0,  1.000, 0.00, "verde",  ""  ),
  new ParamDef("C Thr",       -60.0,     0.0,  0.100, 0.30, "gate",    "dB"),
  new ParamDef("C Depth",       0.0,     1.0,  0.001, 0.00, "gate",    "%" ),
  new ParamDef("OUT Gain",    -60.0,    0.0,  0.100, 0.80, "giallo",  "dB"),
};


// ── Colore anello in base al gruppo ──────────────────────────────
int groupColor(String group) {
  if (group.equals("azzurro"))  return color(100, 180, 255);
  if (group.equals("arancione"))   return color(255, 100,  50);
  if (group.equals("rosso"))   return color(255, 0,  0);
  if (group.equals("giallo"))  return color(255, 255, 150);
  if (group.equals("viola"))     return color(160, 100, 255);
  //if (group.equals("rosa"))     return color(200,  80, 200);
  if (group.equals("verde"))  return color( 80, 200, 150);
  if (group.equals("gate"))    return color(180, 180, 180);
  return color(200, 200, 200); // "grigio" / fallback
}
