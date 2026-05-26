import oscP5.*;
import netP5.*;
import controlP5.*;

// ── OSC ──────────────────────────────────────────────────────────
OscP5 oscP5;
NetAddress sc;
NetAddress juce;

// ── ZIG SIM / ORIENTAMENTO ───────────────────────────────────────
float orientRoll, orientPitch, orientYaw;
float smoothRoll, smoothPitch, smoothYaw;
float orientSmooth = 0.15;

// ── GUI ──────────────────────────────────────────────────────────
ControlP5 cp5;
PFont guiFont;
PFont titleFont;
PFont knobLabelFont;
PFont knobValueFont;
PFont sectionFont;
PFont macroFont;
PFont macroDepthFont;
PFont depthLabelFont;
PFont macroTitleFont;    // "MACRO N" label — proporzionato
PFont sectionLabelFont;  // nome sezione dentro la barra
PFont subFont;           // richiesto per compilazione

// ── Header ───────────────────────────────────────────────────────
final int PANEL_HEADER_H = 24;

// ── Sprite Bardo knob ────────────────────────────────────────────
PImage   knobSprite;
PImage[] knobFrames;
int      knobFrameCount = 0;
final int KNOB_SPR_SZ   = 40;

// ── Colori tema ──────────────────────────────────────────────────
int C_SY_ACC, C_SY_BG, C_SY_KFG, C_SY_LBL;
int C_PL_ACC, C_PL_BG, C_PL_KFG, C_PL_LBL;
int C_MA_ACC, C_MA_BG, C_MA_KFG, C_MA_LBL;

// ── Array unificato valori ────────────────────────────────────────
float[] paramValues;
float[] paramModulated;
float[] lastParamSent;

// ── Knob unificati ───────────────────────────────────────────────
Knob[] paramKnobs;

boolean paramsChanged = true;

// ── Sezioni visive pannello PLUGIN ───────────────────────────────
final String[] PLUGIN_SECTION_NAMES = {
  "VOICE FILTERS", "DELAY SETUP", "DELAY TONE",
  "MODULATION",    "REVERB",      "OUTPUT"
};

// ================================================================
//  LAYOUT PLUGIN
//
//  #8 — Riserviamo PLUGIN_RIGHT_MARGIN px a destra delle knob
//       per le future sezioni con nome (labels laterali).
//       Le knob vengono distribuite su plugin_len_x - PLUGIN_RIGHT_MARGIN.
// ================================================================
final int PLUGIN_RIGHT_MARGIN = 110;  // px riservati a destra per sezioni

// ── Distanze verticali pannello plugin ──────────────────────────
final int PLUGIN_GAP_PAD_AB   = 18;  // gap tra riga pad A e riga pad B
final int PLUGIN_GAP_PADS_ROW = 14;  // gap tra riga pad B e prima riga knob
final int PLUGIN_ROW_STEP     = 68;  // passo verticale tra righe di knob

// ── Spostamento orizzontale pads+knob laterali ──────────────────
final int PLUGIN_PAD_SHIFT_X  = 20;  // px verso destra per dare spazio alle label

// Righe di knob nel pannello plugin.
// Riga 3 — VOLUME: IN Gain(23) ai lati, C Thr(40) C Depth(41), OUT Gain(42)
final int[][] PLUGIN_KNOB_ROWS = {
  { 29, 30, 31 },         // TONE: D HPF, D LPF, D Drive
  { 32, 33, 34, 35 },     // MODULATION: LFO Depth, Rate, Shape, Stereo
  { 36, 37, 38, 39 },     // REVERB: R DryWet, Decay, Density, Route
  { 23, 40, 41, 42 }      // VOLUME: IN Gain, C Thr, C Depth, OUT Gain
};

// ── Colori e nomi sezioni plugin ────────────────────────────────
final color[] SECTION_COLORS = {
  color(180, 80,  10, 50),   // MULTI DELAY — arancione (anche per pads)
  color( 60, 120, 200, 60),  // TONE        — azzurro
  color(180,  70,  10, 60),  // MODULATION  — arancione scuro
  color( 20,  90,  40, 60),  // REVERB      — verde scuro
  color( 50,  50,  50, 60)   // VOLUME      — grigio scuro
};
final color[] SECTION_TEXT_COLORS = {
  color(255, 140,  60),   // MULTI DELAY
  color(100, 180, 255),   // TONE
  color(255, 120,  40),   // MODULATION
  color( 80, 200, 120),   // REVERB
  color(180, 180, 180)    // VOLUME
};
final String[] SECTION_NAMES = {
  "MULTI TAP DELAY", "DELAY TONE", "TIME MODULATION", "REVERB", "VOLUME & DYNAMICS"
};

// ================================================================
//  SETUP
// ================================================================

void setup() {
  size(1024, 576);

  C_SY_ACC = color( 42, 140,  68);
  C_SY_BG  = color( 16,  26,  18);
  C_SY_KFG = color( 42, 170,  78);
  C_SY_LBL = color(145, 215, 165);

  C_PL_ACC = color(185,  92,  12);
  C_PL_BG  = color( 26,  18,  12);
  C_PL_KFG = color(210, 108,  18);
  C_PL_LBL = color(225, 185, 140);

  C_MA_ACC = color( 28,  98, 178);
  C_MA_BG  = color( 12,  18,  32);
  C_MA_KFG = color( 38, 118, 215);
  C_MA_LBL = color(145, 185, 235);

  paramValues    = new float[PARAMS.length];
  paramModulated = new float[PARAMS.length];
  lastParamSent  = new float[PARAMS.length];
  paramKnobs     = new Knob[PARAMS.length];

  for (int i = 0; i < PARAMS.length; i++) {
    float norm = constrain(PARAMS[i].defaultNorm, 0, 1);
    paramValues[i] = PARAMS[i].min + norm * (PARAMS[i].max - PARAMS[i].min);
    lastParamSent[i] = -99999.0;
  }
  arrayCopy(paramValues, paramModulated);

  initFonts();
  cp5 = new ControlP5(this);
  cp5.setFont(knobLabelFont);
  cp5.setAutoDraw(false);

  knobSprite = loadImage("Bardo_Knob_40x40_100fs.png");
  if (knobSprite != null) {
    knobFrameCount = knobSprite.height / KNOB_SPR_SZ;
    knobFrames     = new PImage[knobFrameCount];
    for (int f = 0; f < knobFrameCount; f++)
      knobFrames[f] = knobSprite.get(0, f * KNOB_SPR_SZ, KNOB_SPR_SZ, KNOB_SPR_SZ);
    println("Bardo OK — " + knobFrameCount + " frame");
  } else {
    println("WARN: Bardo_Knob_40x40_100fs.png non trovato in data/");
  }

  oscP5 = new OscP5(this, 50000);
  sc    = new NetAddress("127.0.0.1", 9000);
  juce  = new NetAddress("127.0.0.1", 9000);

  updateScale();

  createSynthPanel (round(scX(synth_pos_x)),  round(scY(synth_pos_y  + PANEL_HEADER_H)));
  createPluginPanel(round(scX(plugin_pos_x)), round(scY(plugin_pos_y + PANEL_HEADER_H)));
  createMacroPanel (round(scX(macro_pos_x)),  round(scY(macro_pos_y  + PANEL_HEADER_H)));

  styleMacroKnobs();
  initApple();

  // ── Preset ──────────────────────────────────────────────────
  initParamKeys();
  initPresets();
  createPresetDropdown();
}

// ── Font ─────────────────────────────────────────────────────────
void initFonts() {
  guiFont        = createFont("Verdana",       9);
  titleFont      = createFont("Verdana Bold", 10);
  knobLabelFont  = createFont("Verdana",       9);
  knobValueFont  = createFont("Verdana",       6);
  sectionFont    = createFont("Verdana",      10);
  macroFont      = createFont("Verdana",       5);
  macroDepthFont = createFont("Verdana",      12);
  depthLabelFont = createFont("Verdana",      15);
  macroTitleFont = createFont("Verdana",       8);  // "MACRO N" — piccolo e proporzionato
  sectionLabelFont = createFont("Verdana Bold", 8); // nome sezione
  subFont        = createFont("Verdana",       5);  // richiesto per compilazione
}

// ================================================================
//  DRAW
//  Ordine Z:
//    1. Pannelli sfondo
//    2. Mela → Pads (design-space)
//    3. cp5.draw()  (dropdown, button, textfield — trasparenti per le knob)
//    4. Depth boxes custom
//    5. Sprite knob + label/value + modulation overlay
//    6. Dropdown overlay (in cima a tutto, davanti alle knob)
// ================================================================
void draw() {
  background(14, 14, 16);

  pushMatrix();
  translate(gOX, gOY);
  scale(gS);
  drawPanel();
  popMatrix();

  if (paramsChanged) {
    applyMacros();
    paramsChanged = false;
  }
  updateApple();

  pushMatrix();
  translate(gOX, gOY);
  scale(gS);
  drawApple();
  drawPads();
  popMatrix();

  // Depth boxes PRIMA di cp5.draw — così i dropdown le coprono (comportamento corretto)
  drawDepthBoxes();

  cp5.draw();

  drawSpriteKnobs();
  drawKnobValueLabels();
  drawModulationOverlay();

  // Dropdown aperto SOPRA TUTTO (ridisegna anche le depth boxes sotto al dropdown)
  drawOpenDropdownOverlay();
}

// ================================================================
//  DROPDOWN OVERLAY — ridisegna solo l'area macro con clip
// ================================================================
void drawOpenDropdownOverlay() {
  if (openDropdownId.equals("")) return;

  String[] parts = split(openDropdownId, '_');
  if (parts.length < 2) return;
  int om    = int(parts[0]);
  int os_idx = int(parts[1]);
  if (om < 0 || om >= n_macros || os_idx < 0 || os_idx >= n_macro_slots) return;
  DropdownList dd = macroDropdowns[om][os_idx];
  if (dd == null) return;

  dd.bringToFront();

  // Clip all'intera altezza della finestra ma solo larghezza pannello macro
  // → i dropdown si espandono verso il basso anche oltre il pannello macro
  int macroX = round(scX(macro_pos_x));
  int macroW = round(scX(window_length - macro_pos_x)) - macroX;

  clip(macroX, 0, macroW, height);
  cp5.draw();
  noClip();

  // Ridisegna sprite macro-amp sopra il dropdown espanso
  int kd = gKR * 2;
  for (int m2 = 0; m2 < n_macros; m2++) {
    if (macroAmpKnobs[m2] == null) continue;
    float[] pos  = macroAmpKnobs[m2].getPosition();
    float   norm = constrain(macroAmp[m2], 0, 1);
    drawOneSprite(pos[0], pos[1], norm, kd, 38, 118, 215);
  }
}

// ================================================================
//  SPRITE KNOBS
// ================================================================
void drawSpriteKnobs() {
  int kd = gKR * 2;

  for (int i = 0; i < PARAMS.length; i++) {
    if (paramKnobs[i] == null) continue;
    float[] pos  = paramKnobs[i].getPosition();
    float   norm = constrain(map(paramValues[i], PARAMS[i].min, PARAMS[i].max, 0, 1), 0, 1);
    int     rc   = groupColor(PARAMS[i].group);
    drawOneSprite(pos[0], pos[1], norm, kd, (int)red(rc), (int)green(rc), (int)blue(rc));
  }

  for (int m = 0; m < n_macros; m++) {
    if (macroAmpKnobs[m] == null) continue;
    float[] pos  = macroAmpKnobs[m].getPosition();
    float   norm = constrain(macroAmp[m], 0, 1);
    drawOneSprite(pos[0], pos[1], norm, kd, 38, 118, 215);
  }
}

void drawOneSprite(float px, float py, float norm, int kd, int br, int bg, int bb) {
  float cx = px + kd / 2.0;
  float cy = py + kd / 2.0;

  if (knobFrames != null && knobFrameCount > 0) {
    int frame = constrain(int(norm * (knobFrameCount - 1)), 0, knobFrameCount - 1);
    image(knobFrames[frame], px, py, kd, kd);
  } else {
    fill(16, 16, 18);
    noStroke();
    ellipse(cx, cy, kd - 2, kd - 2);
    float aMin = -PI * 0.75 - HALF_PI;
    float aMax =  PI * 0.75 - HALF_PI;
    float aCur = map(norm, 0, 1, aMin, aMax);
    noFill();
    stroke(br, bg, bb, 180);
    strokeWeight(max(1, 2 * gS));
    arc(cx, cy, kd - 6, kd - 6, aMin, aCur);
    stroke(230);
    strokeWeight(max(1, 1.5 * gS));
    line(cx, cy, cx + cos(aCur) * (kd / 2.0 - 4), cy + sin(aCur) * (kd / 2.0 - 4));
  }

  noFill();
  stroke(br, bg, bb);
  strokeWeight(max(1, 1.8 * gS));
  ellipse(cx, cy, kd + 6, kd + 6);
}

// ================================================================
//  ETICHETTE VALORE KNOB
//  #1 — font più grande, posizione più in basso
//        KNOB_LABEL_OFFSET = spazio tra bordo inferiore knob e nome
// ================================================================
final int KNOB_LABEL_OFFSET = 9;    // px sotto il knob → nome

void drawKnobValueLabels() {
  int kd = gKR * 2;

  // ── Nomi parametri knob ──────────────────────────────────────
  for (int i = 0; i < PARAMS.length; i++) {
    if (paramKnobs[i] == null) continue;
    float[] pos    = paramKnobs[i].getPosition();
    float   cx     = pos[0] + kd / 2.0;
    float   labelY = pos[1] + kd + KNOB_LABEL_OFFSET;

    textFont(knobLabelFont);
    textAlign(CENTER, TOP);
    fill((i < SYNTH_COUNT) ? C_SY_LBL : C_PL_LBL);
    noStroke();
    text(PARAMS[i].name, cx, labelY);
  }

  // ── Titolo "MACRO N" con font proporzionato ──────────────────
  for (int m = 0; m < n_macros; m++) {
    if (macroAmpKnobs[m] == null) continue;
    float[] pos = macroAmpKnobs[m].getPosition();
    float   cx  = pos[0] + kd / 2.0;
    float   ly  = pos[1] + kd + 3;
    textFont(macroTitleFont);
    textAlign(CENTER, TOP);
    fill(C_MA_LBL);
    noStroke();
    text("MACRO " + (m + 1), cx, ly);
  }

  textAlign(LEFT, BASELINE);
}

// ================================================================
//  PANNELLI
// ================================================================
void drawPanel() {
  drawStyledPanel(synth_pos_x,  synth_pos_y,  synth_len_x,  synth_len_y,  C_SY_BG, C_SY_ACC, "KARPLUS-STRONG SYNTHESIS");
  drawStyledPanel(plugin_pos_x, plugin_pos_y, plugin_len_x, plugin_len_y, C_PL_BG, C_PL_ACC, "EFFECTS");

  int macroFullW = window_length - (macro_pos_x * 2);
  drawStyledPanel(macro_pos_x, macro_pos_y, macroFullW, macro_len_y, C_MA_BG, C_MA_ACC, "MACROS");

  drawMacroSeparators();
  drawPluginSectionBars();   // barre colorate sezioni plugin
}

void drawStyledPanel(int x, int y, int w, int h, int bg, int accent, String title) {
  fill(bg);
  stroke(accent, 155);
  strokeWeight(1.5);
  rect(x, y, w, h, 6);
  noStroke();
  fill(accent);
  rect(x, y, w, PANEL_HEADER_H, 6, 6, 0, 0);
  fill(255);
  textFont(titleFont);
  textAlign(CENTER, CENTER);
  text(title, x + w / 2.0, y + PANEL_HEADER_H / 2.0);
  textAlign(LEFT, BASELINE);
}

// ================================================================
//  BARRE SEZIONE PLUGIN
//  Le barre TONE/MODULATION/REVERB/VOLUME sono tutte uguali,
//  calcolate dividendo lo spazio da rowsStartY a pluginBottom.
//  La barra MULTI DELAY occupa da padYA a rowsStartY con stesso gap laterale.
// ================================================================
void drawPluginSectionBars() {
  int padSize    = (knob_rad + 5) * 2;
  int padYA      = plugin_pos_y + PANEL_HEADER_H + 10;
  int padYB      = padYA + padSize + PLUGIN_GAP_PAD_AB;
  int rowsStartY = padYB + padSize + PLUGIN_GAP_PADS_ROW;
  int pluginBottom = plugin_pos_y + plugin_len_y;

  int barW  = plugin_len_x - 4;
  int barX  = plugin_pos_x + 2;
  int nRows = PLUGIN_KNOB_ROWS.length;
  int rowH  = (pluginBottom - rowsStartY) / nRows;

  // ── Barra MULTI DELAY — parte dall'header del pannello ────────
  // Arriva fino a rowsStartY (con 1px gap prima delle barre knob)
  int multiTop = plugin_pos_y + PANEL_HEADER_H;  // subito sotto l'header
  int multiH   = rowsStartY - multiTop - 1;
  noStroke(); fill(SECTION_COLORS[0]);
  rect(barX, multiTop, barW, multiH, 3);
  textFont(sectionLabelFont); textAlign(RIGHT, CENTER);
  fill(SECTION_TEXT_COLORS[0]); noStroke();
  text(SECTION_NAMES[0], barX + barW - 4, multiTop + multiH / 2.0);

  // ── Barre righe knob (TONE, MODULATION, REVERB, VOLUME) ───────
  for (int row = 0; row < nRows; row++) {
    int barY = rowsStartY + row * rowH;
    int barH = (row == nRows - 1) ? (pluginBottom - barY) : (rowH - 1);
    noStroke(); fill(SECTION_COLORS[row + 1]);
    rect(barX, barY, barW, barH, 3);
    textFont(sectionLabelFont); textAlign(RIGHT, CENTER);
    fill(SECTION_TEXT_COLORS[row + 1]); noStroke();
    text(SECTION_NAMES[row + 1], barX + barW - 4, barY + barH / 2.0);
  }
  textAlign(LEFT, BASELINE);
}

// ================================================================
//  CREAZIONE KNOB — SYNTH (2 colonne)
// ================================================================
final int SYNTH_ROW_STEP = 58+20;

void createSynthPanel(int x, int y) {
  // Due colonne ben distanziate nella metà sinistra
  int col0 = x + 16;
  int col1 = x + 16 + gKD + 24;   // #6 — più stacco orizzontale tra le colonne

  for (int i = 0; i < SYNTH_COUNT; i++) {
    int steps = int((PARAMS[i].max - PARAMS[i].min) / PARAMS[i].step);
    int col   = i % 2;
    int row   = i / 2;
    int kx    = (col == 0) ? col0 : col1;
    // #6 — passo verticale allargato
    int ky    = y + row * SYNTH_ROW_STEP + 20;

    paramKnobs[i] = cp5.addKnob(PARAMS[i].name)
      .setPosition(kx, ky)
      .setRadius(gKR)
      .setRange(PARAMS[i].min, PARAMS[i].max)
      .setNumberOfTickMarks(steps <= 200 ? steps : 200)
      .snapToTickMarks(true)
      .setValue(paramValues[i])
      .setDragDirection(Knob.HORIZONTAL)
      .setColorBackground(C_SY_BG).setColorForeground(C_SY_BG).setColorActive(C_SY_BG)
      .setColorValue(color(0, 0, 0, 0)).setColorLabel(color(0, 0, 0, 0));
    paramKnobs[i].getCaptionLabel().setVisible(false);
    paramKnobs[i].getValueLabel().setVisible(false);
  }
}

// ================================================================
//  CREAZIONE KNOB — PLUGIN
//
//  Riga pad A: [Delay Time(24)] [Spacing(25)] | pads | [WET(27)]
//  Riga pad B:                  [Feedback(28)] | pads | [DRY(26)]
//
//  Delay Time (24) è allineato alla colonna 0 della griglia knob.
//  Spacing (25) è affiancato a Delay Time (stessa X di col1).
//  Feedback (28) è sotto Spacing (stessa X di col1).
//
//  Righe knob (sotto i pad):
//    TONE       — D HPF(29), D LPF(30), D Drive(31)
//    MODULATION — LFO Depth(32), Rate(33), Shape(34), Stereo(35)
//    REVERB     — R DryWet(36), Decay(37), Density(38), Route(39)
//    VOLUME     — IN Gain(23), C Thr(40), C Depth(41), OUT Gain(42)
//
//  Ogni barra di sezione (TONE..VOLUME) ha altezza rowH = availH/nRows.
//  Le knob sono centrate verticalmente nella propria barra.
// ================================================================
void createPluginPanel(int x, int y) {
  int padSize = (knob_rad + 5) * 2;

  int padYA = plugin_pos_y + PANEL_HEADER_H + 10;
  int padYB = padYA + padSize + PLUGIN_GAP_PAD_AB;

  int knobAreaW = plugin_len_x - PLUGIN_RIGHT_MARGIN;

  // Grid: maxCols colonne, ciascuna larga colSpacing
  int maxCols   = 0;
  for (int[] row : PLUGIN_KNOB_ROWS) maxCols = max(maxCols, row.length);
  int colSpacing = knobAreaW / maxCols;  // ~93px con knobAreaW=374, maxCols=4

  // Centro di ogni colonna
  int col0CX = plugin_pos_x + colSpacing / 2;           // col0 center
  int col3CX = plugin_pos_x + colSpacing * 3 + colSpacing / 2;  // col3 center (ultima)

  // Spacing/Feedback: tra col0 e col1 (offset +colSpacing/2 da col0)
  int sfCX = col0CX + colSpacing / 2 + gKR;  // leggermente dopo col0, non a col1

  // WET/DRY: alla posizione di col3 (ultima colonna della griglia)
  int wetDryCX = col3CX;

  int leftKnobX_DT  = round(scX(col0CX - gKR));   // Delay Time: centrato su col0
  int leftKnobX_SF  = round(scX(sfCX   - gKR));   // Spacing / Feedback: tra col0 e col1
  int rightKnobX    = round(scX(wetDryCX - gKR));  // WET / DRY: centrato su col3

  // ── Riga A ─────────────────────────────────────────────────────
  int kyA = round(scY(padYA + padSize / 2 - gKR));
  createPluginKnob(24, leftKnobX_DT, kyA);   // Delay Time (col0)
  createPluginKnob(25, leftKnobX_SF, kyA);   // Spacing    (tra col0 e col1)
  createPluginKnob(27, rightKnobX,   kyA);   // WET        (col3)

  // ── Riga B ─────────────────────────────────────────────────────
  int kyB = round(scY(padYB + padSize / 2 - gKR));
  createPluginKnob(28, leftKnobX_SF, kyB);   // Feedback   (sotto Spacing)
  createPluginKnob(26, rightKnobX,   kyB);   // DRY        (sotto WET)

  // ── Righe di knob sotto i pad ──────────────────────────────────
  int rowsStartY   = padYB + padSize + PLUGIN_GAP_PADS_ROW;
  int pluginBottom = plugin_pos_y + plugin_len_y;
  int nRows        = PLUGIN_KNOB_ROWS.length;
  int rowH         = (pluginBottom - rowsStartY) / nRows;

  for (int row = 0; row < PLUGIN_KNOB_ROWS.length; row++) {
    int[] indices = PLUGIN_KNOB_ROWS[row];
    int n         = indices.length;

    int barY = rowsStartY + row * rowH;
    int barH = (row == nRows - 1) ? (pluginBottom - barY) : (rowH - 1);

    // Knob centrata verticalmente nella barra
    // knobH = diametro (gKR*2) + spazio etichetta sotto (18px)
    int knobH = gKR * 2 + 14;
    int ky    = round(scY(barY + (barH - knobH) / 2));

    for (int col = 0; col < n; col++) {
      int pidx = indices[col];
      if (pidx < 0 || pidx >= PARAMS.length) continue;
      int kx = round(scX(plugin_pos_x + col * colSpacing + colSpacing / 2 - gKR));
      createPluginKnob(pidx, kx, ky);
    }
  }
}

void createPluginKnob(int idx, int screenX, int screenY) {
  int steps = int((PARAMS[idx].max - PARAMS[idx].min) / PARAMS[idx].step);
  paramKnobs[idx] = cp5.addKnob(PARAMS[idx].name)
    .setPosition(screenX, screenY)
    .setRadius(gKR)
    .setRange(PARAMS[idx].min, PARAMS[idx].max)
    .setNumberOfTickMarks(steps <= 200 ? steps : 200)
    .snapToTickMarks(true)
    .setValue(paramValues[idx])
    .setDragDirection(Knob.HORIZONTAL)
    .setColorBackground(C_PL_BG).setColorForeground(C_PL_BG).setColorActive(C_PL_BG)
    .setColorValue(color(0, 0, 0, 0)).setColorLabel(color(0, 0, 0, 0));
  paramKnobs[idx].getCaptionLabel().setVisible(false);
  paramKnobs[idx].getValueLabel().setVisible(false);
}

void styleMacroKnobs() {
  for (int m = 0; m < n_macros; m++) {
    if (macroAmpKnobs[m] == null) continue;
    macroAmpKnobs[m]
      .setColorBackground(C_MA_BG).setColorForeground(C_MA_BG).setColorActive(C_MA_BG)
      .setColorValue(color(0, 0, 0, 0)).setColorLabel(color(0, 0, 0, 0));
    // Label cp5 nascosta — la disegniamo noi in drawKnobValueLabels()
    macroAmpKnobs[m].getCaptionLabel().setVisible(false);
    macroAmpKnobs[m].getValueLabel().setVisible(false);
  }
}

// ================================================================
//  CALLBACKS & OSC
// ================================================================
void controlEvent(ControlEvent e) {
  String name  = e.getController().getName();
  float  value = e.getController().getValue();

  // ── Gestione dropdown (preset + macro) ───────────────────────
  if (e.getController() instanceof DropdownList) {
    DropdownList dd = (DropdownList) e.getController();
    dd.bringToFront();

    // Preset dropdown
    if (dd == presetDropdown) {
      int idx = int(value);
      loadPreset(idx);
      presetDropdown.getCaptionLabel().setText(
        (idx >= 0 && idx < PRESETS.length) ? PRESETS[idx].name : "— PRESET —");
      presetDropdown.close();
      return;
    }

    // Macro dropdowns
    String clickedId = "";
    outer:
    for (int m = 0; m < n_macros; m++) {
      for (int s = 0; s < n_macro_slots; s++) {
        if (macroDropdowns[m][s] == dd) { clickedId = m + "_" + s; break outer; }
      }
    }
    if (!clickedId.equals("")) {
      if (openDropdownId.equals(clickedId)) { dd.close(); openDropdownId = ""; }
      else { closeAllDropdownsExcept(clickedId); openDropdownId = clickedId; }
    }
  }

  // ── Macro ──────────────────────────────────────────────────
  for (int m = 0; m < n_macros; m++) {
    if (name.equals("macroAmp" + m) || name.equals("macro " + (m + 1))) {
      macroAmp[m] = value; paramsChanged = true; return;
    }
    for (int s = 0; s < n_macro_slots; s++) {
      if (name.equals("macro_" + m + "_" + s)) {
        macroTargets[m][s] = int(value < PARAMS.length ? value : NO_TARGET);
        paramsChanged = true;
        if (macroDropdowns[m][s] != null) macroDropdowns[m][s].close();
        openDropdownId = "";
        return;
      }
      // Textfield depth (submit con Enter)
      if (name.equals("depthTF_" + m + "_" + s)) {
        commitDepthTextField(); return;
      }
    }
    if (name.equals("macroReset" + m)) {
      resetMacro(m); paramsChanged = true; return;
    }
  }

  // ── Parametri unificati ────────────────────────────────────
  for (int i = 0; i < PARAMS.length; i++) {
    if (name.equals(PARAMS[i].name)) {
      paramValues[i] = value; paramsChanged = true; return;
    }
  }
}

void sendOSC(NetAddress dest, String addr, float val) {
  OscMessage msg = new OscMessage(addr);
  msg.add(val);
  oscP5.send(msg, dest);
}

// ================================================================
//  TASTIERA
// ================================================================
void keyPressed() {
  if (key == ' ') { kbPanic(); return; }
  kbKeyPressed();
}
void keyReleased() {
  kbKeyReleased();
}

// ================================================================
//  QUATERNION OSC
// ================================================================
void oscEvent(OscMessage msg) {
  if (msg.addrPattern().endsWith("/quaternion")) {
    float qx = msg.get(0).floatValue();
    float qy = msg.get(1).floatValue();
    float qz = msg.get(2).floatValue();
    float qw = msg.get(3).floatValue();

    float sinr_cosp = 2.0 * (qw * qx + qy * qz);
    float cosr_cosp = 1.0 - 2.0 * (qx * qx + qy * qy);
    orientRoll = atan2(sinr_cosp, cosr_cosp);

    float sinp = 2.0 * (qw * qy - qz * qx);
    if (abs(sinp) >= 1) {
      orientPitch = Math.copySign(PI / 2.0, sinp);
    } else {
      orientPitch = asin(sinp);
    }

    float siny_cosp = 2.0 * (qw * qz + qx * qy);
    float cosy_cosp = 1.0 - 2.0 * (qy * qy + qz * qz);
    orientYaw = atan2(siny_cosp, cosy_cosp);

    smoothRoll  = lerp(smoothRoll,  orientRoll,  orientSmooth);
    smoothPitch = lerp(smoothPitch, orientPitch, orientSmooth);
    smoothYaw   = lerp(smoothYaw,   orientYaw,   orientSmooth);

    float limite = HALF_PI * 0.75;
    macroAmp[0] = constrain(map(smoothRoll,  -limite, limite, 0.0, 1.0), 0.0, 1.0);
    macroAmp[1] = constrain(map(smoothPitch, -limite, limite, 0.0, 1.0), 0.0, 1.0);
    macroAmp[2] = constrain(map(smoothYaw,   -limite, limite, 0.0, 1.0), 0.0, 1.0);

    if (macroAmpKnobs[0] != null) macroAmpKnobs[0].setValue(macroAmp[0]);
    if (macroAmpKnobs[1] != null) macroAmpKnobs[1].setValue(macroAmp[1]);
    if (macroAmpKnobs[2] != null) macroAmpKnobs[2].setValue(macroAmp[2]);

    paramsChanged = true;
  }
}
