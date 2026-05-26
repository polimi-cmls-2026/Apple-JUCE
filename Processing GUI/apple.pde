// ============================================================
//  apple.pde  —  Mela animata
// ============================================================

// ── Indici PARAMS[] ───────────────────────────────────────────
final int APPLE_IDX_VOLUME      = 5;   // S_VOLUME
final int APPLE_IDX_DELAY       = 24;  // DELAY_TIME
final int APPLE_IDX_LFO_RATE    = 33;  // LFO_RATE
final int APPLE_IDX_DRIVE       = 31;  // DRIVE
final int APPLE_IDX_REVERB_WET  = 36;  // R_DRY_WET
final int APPLE_IDX_REVERB_DEC  = 37;  // R_DECAY

// ── Posizione e dimensione (scalate a ~80% della finestra) ────
final int   APPLE_X      = 300;
final int   APPLE_Y      = 380;
final float APPLE_BASE_R =  78.0;

// variabili di scala relative a synth_volume e delay_time (quanto si ingrandisce al massimo il tutto)
float max_volume_scale = 1.1;
float max_delaytime_scale = 1.25;

// ── Stato animazione ──────────────────────────────────────────
float appleAngle       = 0.0;
float appleScaleSmooth = 1.0;
int   appleFillR = 175;
int   appleFillG =  12;
int   appleFillB =  12;

// ── Smooth riverbero ──────────────────────────────────────────
float appleWetSmooth   = 0.0;  // R_DRY_WET → intensità blur/aura
float appleDecaySmooth = 0.0;  // R_DECAY   → ampiezza coda aura

// ── Morsi ─────────────────────────────────────────────────────
final float[][] BITES_DEF = {
  {  0.62, -0.10,  0.42,  0.12 },
  {  0.55,  0.50,  0.38, -0.08 },
  { -0.60,  0.20,  0.44,  0.22 },
  {  0.12, -0.60,  0.34,  0.04 },
  { -0.18,  0.75,  0.36, -0.14 },
};
final int N_BITES = 5;
float[] biteSmooth = new float[N_BITES];
final float[] BITE_STARTS = { 0.50, 0.62, 0.72, 0.82, 0.91, 1.01 };

// ============================================================
void initApple() {
  appleFillR = 175; appleFillG = 12; appleFillB = 12;
  appleWetSmooth   = 0.0;
  appleDecaySmooth = 0.0;
  for (int i = 0; i < N_BITES; i++) biteSmooth[i] = 0;
}

// ============================================================
void updateApple() {
  appleAngle += 0.007;

  // S_VOLUME → scala su
  float volNorm = constrain(map(
    paramModulated[APPLE_IDX_VOLUME],
    PARAMS[APPLE_IDX_VOLUME].min, PARAMS[APPLE_IDX_VOLUME].max, 0, 1), 0, 1);

  // DELAY_TIME → scala giu
  float delayNorm = constrain(map(
    paramModulated[APPLE_IDX_DELAY],
    PARAMS[APPLE_IDX_DELAY].min, PARAMS[APPLE_IDX_DELAY].max, 0, 1), 0, 1);

  float targetScale = map(volNorm,   0, 1, 0.00, max_volume_scale)
                    * map(delayNorm, 0, 1, max_delaytime_scale, 0.60);
  appleScaleSmooth = lerp(appleScaleSmooth, targetScale, 0.06);

  // LFO_RATE → colore (mid=rosso, low=verde, high=giallo)
  float lfoNorm = constrain(map(
    paramModulated[APPLE_IDX_LFO_RATE],
    PARAMS[APPLE_IDX_LFO_RATE].min, PARAMS[APPLE_IDX_LFO_RATE].max, 0, 1), 0, 1);

  if (lfoNorm < 0.5) {
    float t = lfoNorm * 2.0;
    appleFillR = int(lerp( 35, 175, t));
    appleFillG = int(lerp(145,  12, t));
    appleFillB = int(lerp( 35,  12, t));
  } else {
    float t = (lfoNorm - 0.5) * 2.0;
    appleFillR = int(lerp(175, 220, t));
    appleFillG = int(lerp( 12, 190, t));
    appleFillB = int(lerp( 12,  15, t));
  }

  // DRIVE → morsi
  float driveNorm = constrain(map(
    paramModulated[APPLE_IDX_DRIVE],
    PARAMS[APPLE_IDX_DRIVE].min, PARAMS[APPLE_IDX_DRIVE].max, 0, 1), 0, 1);

  for (int i = 0; i < N_BITES; i++) {
    float target = constrain(map(
      driveNorm, BITE_STARTS[i], BITE_STARTS[i + 1], 0, 1), 0, 1);
    biteSmooth[i] = lerp(biteSmooth[i], target, 0.06);
  }

  // R_DRY_WET → intensita sfocatura (0=secco, 1=massimo effetto)
  float wetNorm = constrain(map(
    paramModulated[APPLE_IDX_REVERB_WET],
    PARAMS[APPLE_IDX_REVERB_WET].min, PARAMS[APPLE_IDX_REVERB_WET].max, 0, 1), 0, 1);
  appleWetSmooth = lerp(appleWetSmooth, wetNorm, 0.05);

  // R_DECAY → ampiezza dell'aura (piu lungo il decay, piu grande la coda)
  float decayNorm = constrain(map(
    paramModulated[APPLE_IDX_REVERB_DEC],
    PARAMS[APPLE_IDX_REVERB_DEC].min, PARAMS[APPLE_IDX_REVERB_DEC].max, 0, 1), 0, 1);
  appleDecaySmooth = lerp(appleDecaySmooth, decayNorm, 0.04);
}

// ============================================================
void appleShape(float r) {
  ellipse(0, r * 0.08, r * 1.96, r * 2.00);
}

// ============================================================
void drawApple() {
  pushMatrix();
  translate(APPLE_X, APPLE_Y);
  rotate(appleAngle);
  scale(appleScaleSmooth);

  float r = APPLE_BASE_R;
  int R = appleFillR, G = appleFillG, B = appleFillB;

  // ─────────────────────────────────────────────────────────
  //  EFFETTI RIVERBERO  (disegnati PRIMA del corpo, quindi
  //  stanno dietro alla mela come la coda di un riverbero
  //  sta "dietro" al suono diretto)
  // ─────────────────────────────────────────────────────────

  // ── AURA (R_DECAY → ampiezza coda) ───────────────────────
  //    Strati espansi della sagoma-mela, semi-trasparenti.
  //    Piu lungo il decay, piu si estendono verso l'esterno.
  //    L'opacita di ogni strato dipende anche da R_DRY_WET:
  //    senza wet, l'aura non compare.
  if (appleWetSmooth > 0.005) {
    noStroke();
    int nAura = 8;
    for (int layer = nAura - 1; layer >= 0; layer--) {
      float t       = (float)(layer + 1) / nAura;   // 0.125 → 1.0
      // Espansione: al massimo decay, il layer esterno
      // raggiunge +120% del raggio originale
      float haloR   = r * (1.0 + appleDecaySmooth * 1.2 * t);
      // Opacita: decade verso l'esterno (falloff quadratico)
      float falloff = 1.0 - t * t * 0.92;
      float alpha   = appleWetSmooth * 58 * falloff;
      // Leggera virata verso bianco-caldo per effetto "glow"
      int aR = min(int(R + (255 - R) * t * 0.22), 255);
      int aG = min(int(G + (255 - G) * t * 0.16), 255);
      int aB = min(int(B + (210 - B) * t * 0.12), 255);
      fill(aR, aG, aB, alpha);
      ellipse(0, haloR * 0.08, haloR * 1.96, haloR * 2.00);
    }
  }

  // ── SFOCATURA / BLUR (R_DRY_WET → spreading ghost copies) ─
  //    Il riverbero "spalma" il suono nello spazio.
  //    Qui N copie trasparenti della mela vengono distribuite
  //    a corona attorno al centro: illusione di blur/fuoco mosso.
  //    Piu wet, piu distante lo spread e piu visibili i ghost.
  if (appleWetSmooth > 0.005) {
    noStroke();
    int   nGhost = 10;
    float spread = appleWetSmooth * r * 0.15;  // spread max = 15% del raggio
    for (int g = 0; g < nGhost; g++) {
      float ang   = TWO_PI * g / nGhost;
      float gx    = cos(ang) * spread;
      float gy    = sin(ang) * spread;
      float alpha = appleWetSmooth * 30;
      fill(R, G, B, alpha);
      pushMatrix();
        translate(gx, gy);
        appleShape(r);
      popMatrix();
    }
    // Ghost centrale leggermente allargato: "velo" diretto
    fill(R, G, B, appleWetSmooth * 16);
    appleShape(r * 1.04);
  }

  // ─────────────────────────────────────────────────────────
  //  CORPO PRINCIPALE
  // ─────────────────────────────────────────────────────────

  // ── Ombra ─────────────────────────────────────────────────
  noStroke();
  fill(0, 0, 0, 30);
  ellipse(6, 10, r * 2.3, r * 2.2);
  fill(0, 0, 0, 14);
  ellipse(10, 14, r * 2.65, r * 2.55);

  // ── Corpo ─────────────────────────────────────────────────
  fill(int(R * 0.52), int(G * 0.52), int(B * 0.52));
  noStroke();
  appleShape(r);

  fill(R, G, B);
  noStroke();
  appleShape(r);

  // ── Luce primaria ─────────────────────────────────────────
  fill(min(R + 85, 255), min(G + 65, 255), min(B + 65, 255), 165);
  pushMatrix();
    rotate(0.45);
    ellipse(r * 0.18, -r * 0.05, r * 1.08, r * 0.80);
  popMatrix();

  // ── Incavo superiore ──────────────────────────────────────
  fill(red(C_SY_BG), green(C_SY_BG), blue(C_SY_BG));
  noStroke();
  ellipse(0, -r * 0.82, r * 0.44, r * 0.44);

  // ── Riflessi ──────────────────────────────────────────────
  fill(255, 255, 255, 85);
  noStroke();
  pushMatrix();
    rotate(-0.55);
    ellipse(-r * 0.10, -r * 0.28, r * 0.64, r * 0.44);
  popMatrix();

  fill(255, 255, 255, 55);
  pushMatrix();
    rotate(-0.40);
    ellipse(-r * 0.30, -r * 0.06, r * 0.30, r * 0.22);
  popMatrix();

  fill(255, 255, 255, 130);
  ellipse(-r * 0.34, -r * 0.30, r * 0.11, r * 0.09);

  // ── Bordo scuro ───────────────────────────────────────────
  noFill();
  stroke(int(R * 0.35), int(G * 0.35), int(B * 0.35), 140);
  strokeWeight(3.5);
  appleShape(r);
  noStroke();

  // ── Morsi (DRIVE) ─────────────────────────────────────────
  float totalBite = 0;
  for (int i = 0; i < N_BITES; i++) totalBite += biteSmooth[i];

  for (int i = 0; i < N_BITES; i++) {
    if (biteSmooth[i] < 0.01) continue;

    float bx    = BITES_DEF[i][0] * r;
    float by    = BITES_DEF[i][1] * r;
    float biteR = BITES_DEF[i][2] * r * biteSmooth[i];
    float bang  = BITES_DEF[i][3];

    fill(red(C_SY_BG), green(C_SY_BG), blue(C_SY_BG));
    noStroke();
    pushMatrix();
      translate(bx, by);
      rotate(bang);
      ellipse(0, 0, biteR * 2.0, biteR * 1.75);
    popMatrix();

    if (biteSmooth[i] > 0.50) {
      fill(228, 208, 162, 170);
      noStroke();
      for (int t = 0; t < 4; t++) {
        float ang = map(t, 0, 3, PI * 0.55, PI * 1.15) + bang;
        ellipse(bx + cos(ang) * biteR, by + sin(ang) * biteR * 0.88, 6.5, 5.0);
      }
    }
  }

  // ── Torsolo ───────────────────────────────────────────────
  float torsoloT = constrain(map(totalBite, 3.0, 5.0, 0, 1), 0, 1);
  if (torsoloT > 0.01) {
    int ta = int(torsoloT * 255);
    fill(195, 172, 128, ta); noStroke();
    ellipse(0, r * 0.08, r * 0.26, r * 1.28);
    fill(150, 125, 85, int(ta * 0.6));
    ellipse(r * 0.04, r * 0.10, r * 0.16, r * 1.08);
    fill(70, 48, 22, ta);
    for (int s = 0; s < 4; s++) {
      float sy = map(s, 0, 3, -r * 0.28, r * 0.42);
      pushMatrix(); translate(0, sy); rotate(0.15);
        ellipse(0, 0, r * 0.08, r * 0.13);
      popMatrix();
    }
  }

  // ── Gambo ─────────────────────────────────────────────────
  stroke(55, 35, 12);
  strokeWeight(5.5);
  noFill();
  line(0, -r * 0.82, r * 0.05, -r * 1.10);
  bezier(r * 0.05, -r * 1.10,
         r * 0.12, -r * 1.30,
         r * 0.26, -r * 1.32,
         r * 0.18, -r * 1.48);
  noStroke();

  // ── Foglia ────────────────────────────────────────────────
  fill(52, 148, 42);
  noStroke();
  pushMatrix();
    translate(r * 0.10, -r * 1.24);
    rotate(0.42);
    beginShape();
      vertex(0, 0);
      bezierVertex(r * 0.12, -r * 0.30, r * 0.44, -r * 0.32, r * 0.58, -r * 0.11);
      bezierVertex(r * 0.52,  r * 0.08, r * 0.21,  r * 0.15, 0, 0);
    endShape(CLOSE);
    stroke(35, 108, 28);
    strokeWeight(1.2);
    line(0, 0, r * 0.52, -r * 0.05);
    noStroke();
    fill(80, 185, 65, 80);
    beginShape();
      vertex(r * 0.04, -r * 0.04);
      bezierVertex(r * 0.15, -r * 0.25, r * 0.38, -r * 0.25, r * 0.46, -r * 0.09);
      bezierVertex(r * 0.34,  r * 0.02, r * 0.15,  r * 0.06, r * 0.04, -r * 0.04);
    endShape(CLOSE);
  popMatrix();

  popMatrix();
}
