// ================================================================
//  pads.pde
// ================================================================

float[] padVO    = {0.8, 0.8, 0.8, 0.8};
float[] padPAN   = {0.0, 0.0, 0.0, 0.0};
float[] padFBVO  = {0.0, 0.0, 0.0, 1.0};
float[] padFBPAN = {0.0, 0.0, 0.0, 0.0};

int   padDraggingIdx  = -1;
float padDragStartX, padDragStartY;
float padDragStartVO, padDragStartPAN;

Knob  draggedKnob      = null;
float dragKnobStartVal = 0;
float dragKnobMinVal   = 0;
float dragKnobMaxVal   = 1;
int   dragKnobStartMX, dragKnobStartMY;
String dragKnobName    = "";

final float KNOB_DRAG_PIXELS = 100.0;

final int PAD_A_R = 255;
final int PAD_A_G = 100;
final int PAD_A_B = 50;

final int PAD_B_R = 160;
final int PAD_B_G = 60;
final int PAD_B_B = 220;

final int PAD_VO_OFF    = 0;
final int PAD_VF_OFF    = 4;
final int PAD_PAN_OFF   = 8;
final int PAD_FBPAN_OFF = 12;

// Doppio click su depth box
int lastClickTime = 0;
int lastClickX    = 0;
int lastClickY    = 0;
final int DOUBLE_CLICK_MS = 350;

// ================================================================
//  Geometria pads — centrata nel pannello plugin
// ================================================================
int padComputeSize()    { return (knob_rad + 5) * 2; }
int padComputeSpacing() { return knob_dist; }

float padStartX() {
  int padSpacing = padComputeSpacing();
  int padSize    = padComputeSize();
  int padsBlockW = (padSpacing * 3) + padSize;
  // Stessa logica di createPluginPanel:
  float knobAreaW  = plugin_len_x - PLUGIN_RIGHT_MARGIN;
  float colSpacing = knobAreaW / 4.0;
  float col0CX     = plugin_pos_x + colSpacing / 2.0;
  float sfCX       = col0CX + colSpacing / 2.0 + gKR;   // Spacing/Feedback X center
  float col3CX     = plugin_pos_x + colSpacing * 3 + colSpacing / 2.0;  // WET/DRY center
  // I pad stanno tra sfCX+gKR (fine Spacing) e col3CX-gKR (inizio WET)
  float padLeft  = sfCX + gKR + 4;
  float padRight = col3CX - gKR - 4;
  float padCX    = (padLeft + padRight) / 2.0;
  return padCX - padsBlockW / 2.0;
}

float padRowYA() { return plugin_pos_y + PANEL_HEADER_H + 10; }
float padRowYB() { return padRowYA() + padComputeSize() + PLUGIN_GAP_PAD_AB; }

// ================================================================
//  DRAW PADS
// ================================================================
void drawPads() {
  int   padSpacing = padComputeSpacing();
  float px  = padStartX();
  float pyA = padRowYA();
  float pyB = padRowYB();

  for (int i = 0; i < 4; i++) {
    float x = px + i * padSpacing;
    drawSinglePad(x, pyA,
      padVO[i], padPAN[i],
      paramModulated[SYNTH_COUNT + PAD_VO_OFF  + i],
      paramModulated[SYNTH_COUNT + PAD_PAN_OFF + i],
      PAD_A_R, PAD_A_G, PAD_A_B);
  }
  for (int i = 0; i < 4; i++) {
    float x = px + i * padSpacing;
    drawSinglePad(x, pyB,
      padFBVO[i], padFBPAN[i],
      paramModulated[SYNTH_COUNT + PAD_VF_OFF    + i],
      paramModulated[SYNTH_COUNT + PAD_FBPAN_OFF + i],
      PAD_B_R, PAD_B_G, PAD_B_B);
  }
}

// #2 — rimosso parametro label, nessun testo sopra/sotto il pad
void drawSinglePad(float x, float y,
                   float baseVO, float basePAN,
                   float modVO,  float modPAN,
                   int tR, int tG, int tB) {
  int padSize = padComputeSize();
  modVO  = constrain(modVO,  0, 1);
  modPAN = constrain(modPAN, -1, 1);
  boolean hasMod = (abs(modVO - baseVO) > 0.001) || (abs(modPAN - basePAN) > 0.001);

  float brightness = map(modVO, 0, 1, 40, 180);
  fill(tR * brightness / 255.0, tG * brightness / 255.0, tB * brightness / 255.0);
  stroke(tR, tG, tB, 200);
  strokeWeight(1.5);
  rect(x, y, padSize, padSize, 4);

  float baseDotX = map(basePAN, -1, 1, x + 5, x + padSize - 5);
  float baseDotY = map(baseVO,   0, 1, y + padSize - 5, y + 5);
  float modDotX  = map(modPAN, -1, 1, x + 5, x + padSize - 5);
  float modDotY  = map(modVO,   0, 1, y + padSize - 5, y + 5);

  if (hasMod) {
    stroke(255, 160); strokeWeight(1.2); noFill();
    float cs = 4;
    line(baseDotX - cs, baseDotY, baseDotX + cs, baseDotY);
    line(baseDotX, baseDotY - cs, baseDotX, baseDotY + cs);
    boolean positiveMod = (modVO - baseVO) >= 0;
    color modColor = positiveMod ? color(0, 255, 80) : color(255, 100, 30);
    stroke(modColor); strokeWeight(1.2);
    line(baseDotX, baseDotY, modDotX, modDotY);
    noStroke(); fill(modColor);
    ellipse(modDotX, modDotY, 9, 9);
    noFill(); stroke(255, 180); strokeWeight(0.8);
    ellipse(modDotX, modDotY, 12, 12);
  } else {
    fill(255); noStroke();
    ellipse(modDotX, modDotY, 8, 8);
  }

  // Valori interni al pad (Vol e Pan) — #2 solo questi, nessun label esterno
  textFont(guiFont); noStroke();
  textSize(8); fill(200);
  text("V:" + nf(modVO, 1, 2), x + 2, y + padSize - 12);
  text("P:" + nf(modPAN, 1, 2), x + 2, y + padSize - 3);
}

// ================================================================
//  mousePressed
// ================================================================
void mousePressed() {
  // Depth drag ha la precedenza
  if (tryStartDepthDrag()) return;

  // Commit textfield se aperto e click fuori
  if (depthTextField != null) {
    float[] r = depthBoxRects[depthTFm][depthTFs];
    if (!(mouseX >= r[0] && mouseX <= r[0] + r[2] &&
          mouseY >= r[1] && mouseY <= r[1] + r[3])) {
      commitDepthTextField();
    }
  }

  int   padSize    = padComputeSize();
  int   padSpacing = padComputeSpacing();
  float px  = padStartX();
  float pyA = padRowYA();
  float pyB = padRowYB();
  float mx = dmX();
  float my = dmY();

  for (int i = 0; i < 4; i++) {
    float x = px + i * padSpacing;
    if (mx >= x && mx <= x + padSize && my >= pyA && my <= pyA + padSize) {
      padDraggingIdx = i;
      padDragStartX = mouseX; padDragStartY = mouseY;
      padDragStartVO = padVO[i]; padDragStartPAN = padPAN[i];
      return;
    }
  }
  for (int i = 0; i < 4; i++) {
    float x = px + i * padSpacing;
    if (mx >= x && mx <= x + padSize && my >= pyB && my <= pyB + padSize) {
      padDraggingIdx = i + 4;
      padDragStartX = mouseX; padDragStartY = mouseY;
      padDragStartVO = padFBVO[i]; padDragStartPAN = padFBPAN[i];
      return;
    }
  }

  for (int i = 0; i < PARAMS.length; i++) {
    if (paramKnobs[i] == null) continue;
    if (isMouseOverKnob(paramKnobs[i])) {
      draggedKnob      = paramKnobs[i];
      dragKnobStartVal = paramValues[i];
      dragKnobMinVal   = PARAMS[i].min;
      dragKnobMaxVal   = PARAMS[i].max;
      dragKnobStartMX  = mouseX; dragKnobStartMY = mouseY;
      dragKnobName     = PARAMS[i].name;
      return;
    }
  }

  for (int m = 0; m < n_macros; m++) {
    if (macroAmpKnobs[m] == null) continue;
    if (isMouseOverKnob(macroAmpKnobs[m])) {
      draggedKnob      = macroAmpKnobs[m];
      dragKnobStartVal = macroAmp[m];
      dragKnobMinVal   = 0; dragKnobMaxVal = 1;
      dragKnobStartMX  = mouseX; dragKnobStartMY = mouseY;
      dragKnobName     = "macroAmp" + m;
      return;
    }
  }
}

// ================================================================
//  mouseClicked 
// ================================================================
void mouseClicked() {
  int now = millis();
  boolean isDouble = (now - lastClickTime < DOUBLE_CLICK_MS &&
                      abs(mouseX - lastClickX) < 8 &&
                      abs(mouseY - lastClickY) < 8);
  lastClickTime = now;
  lastClickX    = mouseX;
  lastClickY    = mouseY;

  if (isDouble) {
    tryDepthDoubleClick();
    return;
  }

  // #3 — gestisce SOLO i dropdown della sezione macro
  handleDropdownClickOutside();
}

boolean isMouseOverKnob(Knob k) {
  float[] pos = k.getPosition();
  float kd = gKR * 2;
  float cx = pos[0] + kd / 2.0;
  float cy = pos[1] + kd / 2.0;
  float dx = mouseX - cx;
  float dy = mouseY - cy;
  return (dx * dx + dy * dy) <= (gKR + 6) * (gKR + 6);
}

// ================================================================
//  mouseDragged
// ================================================================
void mouseDragged() {
  updateDepthDrag();
  if (depthDragM >= 0) return;

  if (padDraggingIdx >= 0) {
    float sensitivity = 0.005;
    float newVO  = constrain(padDragStartVO  - (mouseY - padDragStartY) * sensitivity, 0, 1);
    float newPAN = constrain(padDragStartPAN + (mouseX - padDragStartX) * sensitivity, -1, 1);

    if (padDraggingIdx < 4) {
      int i = padDraggingIdx;
      padVO[i] = newVO; padPAN[i] = newPAN;
      paramValues[SYNTH_COUNT + PAD_VO_OFF  + i] = newVO;
      paramValues[SYNTH_COUNT + PAD_PAN_OFF + i] = newPAN;
    } else {
      int i = padDraggingIdx - 4;
      padFBVO[i] = newVO; padFBPAN[i] = newPAN;
      paramValues[SYNTH_COUNT + PAD_VF_OFF    + i] = newVO;
      paramValues[SYNTH_COUNT + PAD_FBPAN_OFF + i] = newPAN;
    }
    paramsChanged = true;
    return;
  }

  if (draggedKnob != null) {
    float dX    =  (mouseX - dragKnobStartMX);
    float dY    = -(mouseY - dragKnobStartMY);
    float delta = (dX + dY) / KNOB_DRAG_PIXELS;
    float range = dragKnobMaxVal - dragKnobMinVal;
    float newVal = constrain(dragKnobStartVal + delta * range,
                             dragKnobMinVal, dragKnobMaxVal);
    draggedKnob.setValue(newVal);

    for (int i = 0; i < PARAMS.length; i++) {
      if (dragKnobName.equals(PARAMS[i].name)) {
        paramValues[i] = newVal; paramsChanged = true; return;
      }
    }
    for (int m = 0; m < n_macros; m++) {
      if (dragKnobName.equals("macroAmp" + m)) {
        macroAmp[m] = newVal; paramsChanged = true; return;
      }
    }
  }
}

// ================================================================
//  mouseReleased
// ================================================================
void mouseReleased() {
  stopDepthDrag();
  padDraggingIdx = -1;
  draggedKnob    = null;
}
