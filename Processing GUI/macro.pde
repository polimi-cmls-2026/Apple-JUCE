// ================================================================
//  macro.pde  —  Sistema Macro
// ================================================================

float[] macroAmp = new float[n_macros];
int[][]   macroTargets = new int[n_macros][n_macro_slots];
float[][] macroDepth   = new float[n_macros][n_macro_slots];

DropdownList[][] macroDropdowns    = new DropdownList[n_macros][n_macro_slots];
Knob[]           macroAmpKnobs    = new Knob[n_macros];
Button[]         macroResetButtons = new Button[n_macros];

// ── Depth drag custom ─────────────────────────────────────────────
// macroDepth[m][s] ∈ [-1, +1] (normalizzato)
// 200px = range completo [-1, +1]
// Su (+Y neg) = aumenta, Giù = diminuisce
final float DEPTH_DRAG_PIXELS = 200.0;

int   depthDragM = -1, depthDragS = -1;
float depthDragStartVal;
int   depthDragStartMY;

// ── Textfield depth ───────────────────────────────────────────────
Textfield depthTextField = null;
int       depthTFm = -1, depthTFs = -1;

// Rettangoli della depth box in screen-space {x, y, w, h}
// (la box è il rettangolo colorato che mostra il valore)
float[][][] depthBoxRects = new float[n_macros][n_macro_slots][4];

// ── Dropdown aperto ───────────────────────────────────────────────
String openDropdownId = "";

// ================================================================
//  APPLY MACROS
// ================================================================
void applyMacros() {
  arrayCopy(paramValues, paramModulated);

  for (int m = 0; m < n_macros; m++) {
    for (int s = 0; s < n_macro_slots; s++) {
      int target = macroTargets[m][s];
      if (target == NO_TARGET || target >= PARAMS.length) continue;

      float range  = PARAMS[target].max - PARAMS[target].min;
      float amount = macroAmp[m] * macroDepth[m][s] * range;
      paramModulated[target] = constrain(
        paramModulated[target] + amount,
        PARAMS[target].min,
        PARAMS[target].max
      );
    }
  }
  sendModulatedValues();
}

// ================================================================
//  SEND MODULATED VALUES (OSC)
// ================================================================
void sendModulatedValues() {
  for (int i = 0; i < PARAMS.length; i++) {
    if (abs(paramModulated[i] - lastParamSent[i]) <= 0.0001) continue;

    if (i < SYNTH_COUNT) {
      sendOSC(sc, "/synth/" + PARAMS[i].name, paramModulated[i]);
    } else {
      float norm = constrain(
        map(paramModulated[i], PARAMS[i].min, PARAMS[i].max, 0.0, 1.0),
        0.0, 1.0
      );
      sendOSC(juce, "/plugin/" + PARAMS[i].name, norm);
    }
    lastParamSent[i] = paramModulated[i];
  }
}

// ================================================================
//  MODULATION OVERLAY
// ================================================================
void drawModulationOverlay() {
  for (int i = 0; i < PARAMS.length; i++) {
    if (paramKnobs[i] == null) continue;
    drawKnobMarker(
      paramKnobs[i],
      paramValues[i], paramModulated[i],
      PARAMS[i].min,  PARAMS[i].max
    );
  }
}

void drawKnobMarker(Knob k, float base, float mod, float minVal, float maxVal) {
  if (k == null) return;
  float diff = mod - base;
  if (abs(diff) < 0.0001) return;

  pushStyle();
  float angleStart = -PI * 0.75 + 0.1 - PI / 2;
  float angleEnd   =  PI * 0.75 - 0.1 - PI / 2;
  float x      = k.getPosition()[0] + k.getWidth()  / 2.0;
  float y      = k.getPosition()[1] + k.getHeight() / 2.0;
  float radius = k.getWidth() / 2.0 + max(4, 6 * gS);
  float baseNorm  = map(base, minVal, maxVal, 0, 1);
  float modNorm   = map(mod,  minVal, maxVal, 0, 1);
  float baseAngle = map(baseNorm, 0, 1, angleStart, angleEnd);
  float modAngle  = map(modNorm,  0, 1, angleStart, angleEnd);

  stroke(diff > 0 ? color(0, 255, 0) : color(255, 0, 0));
  strokeWeight(max(1, 3 * gS));
  noFill();
  arc(x, y, radius * 2, radius * 2,
      min(baseAngle, modAngle), max(baseAngle, modAngle));
  float mx = x + cos(modAngle) * radius;
  float my = y + sin(modAngle) * radius;
  strokeWeight(max(2, 4 * gS));
  point(mx, my);
  popStyle();
}

// ================================================================
//  SEPARATORI MACRO
// ================================================================
void drawMacroSeparators() {
  int totalW = window_length - macro_pos_x * 2;
  int colW   = totalW / n_macros;
  int availH = macro_len_y - PANEL_HEADER_H;
  int lineH  = int(availH * 0.80);
  int lineY  = macro_pos_y + PANEL_HEADER_H + (availH - lineH) / 2;

  stroke(C_MA_ACC, 220);
  strokeWeight(1.5);
  for (int m = 0; m < n_macros - 1; m++) {
    int lineX = macro_pos_x + (m + 1) * colW;
    line(lineX, lineY, lineX, lineY + lineH);
  }
  noStroke();
}

// ================================================================
//  DEPTH BOXES  (#5 — revisione)
//
//  Layout per ogni slot con target assegnato:
//    [nome parametro]   ← testo fuori dal rettangolino, sopra
//    [ +0.500 ]         ← rettangolo colorato con valore e segno
//
//  Font usati:
//    depthLabelFont  per il nome (più grande, fuori)
//    macroFont       per il valore dentro la box (più grande di prima)
// ================================================================
void drawDepthBoxes() {
  for (int m = 0; m < n_macros; m++) {
    for (int s = 0; s < n_macro_slots; s++) {
      int target = macroTargets[m][s];
      if (target == NO_TARGET) continue;

      float[] r  = depthBoxRects[m][s];
      float   bx = r[0], by = r[1], bw = r[2], bh = r[3];
      float   depth = macroDepth[m][s];

      // ── Box colorata (verde +, rosso -, neutro 0) ──────────────
      int bgCol;
      if (depth > 0.005) {
        int intensity = int(60 + depth * 130);
        bgCol = color(0, intensity, 0, 210);
      } else if (depth < -0.005) {
        int intensity = int(60 + (-depth) * 130);
        bgCol = color(intensity, 0, 0, 210);
      } else {
        bgCol = color(30, 30, 44, 210);
      }
      noStroke();
      fill(bgCol);
      rect(bx, by, bw, bh, 3);

      // Bordo sottile
      stroke(C_MA_ACC, 160);
      strokeWeight(0.8);
      noFill();
      rect(bx, by, bw, bh, 3);

      // ── Valore con segno dentro la box ─────────────────────────
      // #5 — formato "+1.000" / "-0.750", font più grande
      String sign = (depth >= 0) ? "+" : "";
      String valStr;
      if (PARAMS[target].step >= 1.0) {
        valStr = sign + nf(depth, 1, 2);
      } else {
        valStr = sign + nf(depth, 1, 3);
      }

      textFont(macroDepthFont);
      textAlign(CENTER, CENTER);
      fill(255, 255, 255, 230);
      noStroke();
      text(valStr, bx + bw / 2.0, by + bh / 2.0);
    }
  }
  textAlign(LEFT, BASELINE);
}

// ================================================================
//  MACRO PANEL
// ================================================================
void createMacroPanel(int x, int y) {
  int totalW = round((window_length - macro_pos_x * 2) * gS);
  int colW   = totalW / n_macros;

  int ddH     = 18;
  int ddOpenH = 140;
  int rstW    = 50;
  int rstH    = 20;

  int knobAreaH = gKD + round(10 * gS);

  int slotPad = round(4 * gS);
  int slotW   = colW / n_macro_slots;
  int ddW     = slotW - slotPad * 2;
  if (ddW < round(32 * gS)) ddW = round(32 * gS);

  // #5 — La depth box è più alta per ospitare il valore leggibile
  int dbH = 20;
  // Spazio sopra la box per il nome parametro (depthLabelFont ≈ 9px + 2px gap)
  int dbLabelH = 12;

  for (int m = 0; m < n_macros; m++) {
    int cx = x + m * colW;

    // ── AMP knob ──────────────────────────────────────────────
    int knobX = cx + colW / 2 - gKR;
    int knobY = y + 7;
    macroAmpKnobs[m] = cp5.addKnob("macro " + (m + 1))
      .setPosition(knobX, knobY+10)
      .setRadius(gKR)
      .setRange(0, 1)
      .setValue(macroAmp[m]);

    int slotRowY = y + knobAreaH + round(8 * gS);

    // ── Bottone RESET ─────────────────────────────────────────
    // Posizionato sotto sia il dropdown che la depth box (+label)
    int rstY = slotRowY + ddH + 4 + dbLabelH + dbH + 8;
    macroResetButtons[m] = cp5.addButton("macroReset" + m)
      .setPosition(cx + colW / 2 - rstW / 2, rstY + 6)
      .setSize(rstW, rstH)
      .setFont(macroFont)
      .setLabel("RESET");

    // ── Registra posizioni depth box ──────────────────────────
    // La box parte dbLabelH px sotto il dropdown
    for (int s = 0; s < n_macro_slots; s++) {
      int slotX = cx + s * slotW + slotPad;
      depthBoxRects[m][s] = new float[]{
        slotX,
        slotRowY + ddH + 4 + dbLabelH,
        ddW,
        dbH
      };
    }

    // ── Dropdown ─────────────────────────────────────────────
    for (int s = n_macro_slots - 1; s >= 0; s--) {
      int slotX = cx + s * slotW + slotPad;

      macroDropdowns[m][s] =
        cp5.addDropdownList("macro_" + m + "_" + s)
           .setPosition(slotX, slotRowY)
           .setSize(ddW, ddOpenH)
           .setBarHeight(ddH)
           .setItemHeight(ddH);

      macroDropdowns[m][s].setFont(macroFont);
      macroDropdowns[m][s]
        .setColorBackground(color(20, 28, 48))
        .setColorForeground(color(38, 58, 100))
        .setColorActive(color(48, 88, 160));

      for (int i = 0; i < PARAMS.length; i++)
        macroDropdowns[m][s].addItem(PARAMS[i].name, i);
      macroDropdowns[m][s].addItem("NONE", NO_TARGET);

      macroTargets[m][s] = NO_TARGET;
      macroDropdowns[m][s].setValue(NO_TARGET).close()
                          .getCaptionLabel().setFont(macroFont).setText("NONE");
    }
  }
}

// ================================================================
//  CHIUDI TUTTI TRANNE UNO
// ================================================================
void closeAllDropdownsExcept(String except) {
  for (int m = 0; m < n_macros; m++) {
    for (int s = 0; s < n_macro_slots; s++) {
      if (macroDropdowns[m][s] == null) continue;
      if (!(m + "_" + s).equals(except))
        macroDropdowns[m][s].close();
    }
  }
}

// ================================================================
//  CLICK FUORI = CHIUDI  (#3 — solo per i dropdown macro)
//  Da chiamare in mouseClicked(), DOPO che cp5 ha processato il click.
// ================================================================
void handleDropdownClickOutside() {
  if (openDropdownId.equals("")) return;

  // Il click è sopra uno qualsiasi dei dropdown macro?
  boolean overAny = false;
  for (int m = 0; m < n_macros && !overAny; m++) {
    for (int s = 0; s < n_macro_slots && !overAny; s++) {
      DropdownList dd = macroDropdowns[m][s];
      if (dd == null) continue;
      float[] pos  = dd.getPosition();
      float   ddW  = dd.getWidth();
      String  id   = m + "_" + s;
      float   checkH = id.equals(openDropdownId)
                       ? dd.getHeight()
                       : dd.getBarHeight();
      if (mouseX >= pos[0] && mouseX <= pos[0] + ddW &&
          mouseY >= pos[1] && mouseY <= pos[1] + checkH) {
        overAny = true;
      }
    }
  }

  if (!overAny) {
    closeAllDropdownsExcept("");
    openDropdownId = "";
  }
}

// ================================================================
//  DEPTH DRAG
// ================================================================
boolean tryStartDepthDrag() {
  for (int m = 0; m < n_macros; m++) {
    for (int s = 0; s < n_macro_slots; s++) {
      if (macroTargets[m][s] == NO_TARGET) continue;
      float[] r = depthBoxRects[m][s];
      if (mouseX >= r[0] && mouseX <= r[0] + r[2] &&
          mouseY >= r[1] && mouseY <= r[1] + r[3]) {
        depthDragM        = m;
        depthDragS        = s;
        depthDragStartVal = macroDepth[m][s];
        depthDragStartMY  = mouseY;
        return true;
      }
    }
  }
  return false;
}

void updateDepthDrag() {
  if (depthDragM < 0) return;
  // Su = aumenta (deltaY negativo = aumenta)
  float delta = -(mouseY - depthDragStartMY) / DEPTH_DRAG_PIXELS * 2.0;
  macroDepth[depthDragM][depthDragS] =
    constrain(depthDragStartVal + delta, -1.0, 1.0);
  paramsChanged = true;
}

void stopDepthDrag() {
  depthDragM = -1;
  depthDragS = -1;
}

// ================================================================
//  DOPPIO CLICK → TEXTFIELD // DELETED (NOT WORKING)
// ================================================================
void tryDepthDoubleClick() {
  for (int m = 0; m < n_macros; m++) {
    for (int s = 0; s < n_macro_slots; s++) {
      if (macroTargets[m][s] == NO_TARGET) continue;
      float[] r = depthBoxRects[m][s];
      if (mouseX >= r[0] && mouseX <= r[0] + r[2] &&
          mouseY >= r[1] && mouseY <= r[1] + r[3]) {
        //openDepthTextField(m, s, r);
        return;
      }
    }
  }
}

void openDepthTextField(int m, int s, float[] r) {
  if (depthTextField != null) commitDepthTextField();

  depthTFm = m;
  depthTFs = s;

  int    target       = macroTargets[m][s];
  boolean allowDecimal = (PARAMS[target].step < 1.0);
  String  defVal       = allowDecimal
    ? nf(macroDepth[m][s], 1, 3)
    : nf(macroDepth[m][s], 1, 2);

  depthTextField = cp5.addTextfield("depthTF_" + m + "_" + s)
    .setPosition(round(r[0]), round(r[1]))
    .setSize(round(r[2]), round(r[3]))
    .setText(defVal)
    .setFont(macroFont)
    .setAutoClear(false)
    .setColorBackground(color(20, 20, 32))
    .setColorForeground(color(80, 130, 255))
    .setColorActive(color(100, 160, 255))
    .setColorCaptionLabel(color(0, 0, 0, 0))
    .setColorValueLabel(color(240, 240, 240));

  depthTextField.getCaptionLabel().setVisible(false);
  depthTextField.bringToFront();
  depthTextField.setFocus(true);
}

void commitDepthTextField() {
  if (depthTextField == null) return;
  String txt = depthTextField.getText().trim();
  try {
    float v = Float.parseFloat(txt.replace(',', '.'));
    macroDepth[depthTFm][depthTFs] = constrain(v, -1.0, 1.0);
    paramsChanged = true;
  } catch (Exception ex) { /* valore non valido — ignora */ }
  cp5.remove(depthTextField.getName());
  depthTextField = null;
  depthTFm = -1;
  depthTFs = -1;
}

// ================================================================
//  RESET MACRO
// ================================================================
void resetMacro(int m) {
  macroAmp[m] = 0;
  if (macroAmpKnobs[m] != null) macroAmpKnobs[m].setValue(0);
  for (int s = 0; s < n_macro_slots; s++) {
    macroTargets[m][s] = NO_TARGET;
    macroDepth[m][s]   = 0;
    if (macroDropdowns[m][s] != null)
      macroDropdowns[m][s].setValue(NO_TARGET).getCaptionLabel().setText("NONE");
  }
}
