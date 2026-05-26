// ================================================================
//  keyboard.pde  —  Tastiera computer → OSC note On/Off per SC
//
//  Layout (stile DAW, due righe alternate come tasti bianchi/neri):
//
//  Tasto  : Nota    : MIDI (ottava 4 default)
//  -------:--------:--------------------------------
//  A      : Do      : 60
//  W      : Do#     : 61
//  S      : Re      : 62
//  E      : Re#     : 63
//  D      : Mi      : 64
//  F      : Fa      : 65
//  T      : Fa#     : 66
//  G      : Sol     : 67
//  Y      : Sol#    : 68
//  H      : La      : 69
//  U      : La#     : 70
//  J      : Si      : 71
//  K      : Do+1    : 72
//
//  Freccia SU   → ottava + 1  (max 8)
//  Freccia GIÙ  → ottava - 1  (min 0)
//
//  Velocity fissa a 90 (modificabile con KB_VELOCITY).
//  I tasti premuti restano "held" finché non vengono rilasciati:
//  keyReleased() manda noteOff corrispondente.
//
//  OSC inviato a SC su porta 9000 (stesso indirizzo di "sc"):
//    noteOn  → /note/on  [int midiNote, int velocity]
//    noteOff → /note/off [int midiNote, int velocity]
// ================================================================

// ── Configurazione ─────────────────────────────────────────────
final int KB_VELOCITY   = 90;    // velocity fissa (0-127)
final int KB_OCT_MIN    = 0;
final int KB_OCT_MAX    = 8;

// ── Stato ──────────────────────────────────────────────────────
int  kbOctave = 4;               // ottava corrente (Do4 = MIDI 60)
// Teniamo traccia delle note attualmente premute per evitare
// ripetizioni di noteOn (Processing può sparare keyPressed
// continuamente se il tasto è tenuto giù).
boolean[] kbNoteHeld = new boolean[128];

// ── Mappa tasto → semitono relativo al Do dell'ottava ──────────
// (indice nella scala cromatica: Do=0, Do#=1, Re=2, …)
int kbSemitone(char k) {
  switch(k) {
    case 'a': return  0;  // Do
    case 'w': return  1;  // Do#
    case 's': return  2;  // Re
    case 'e': return  3;  // Re#
    case 'd': return  4;  // Mi
    case 'f': return  5;  // Fa
    case 't': return  6;  // Fa#
    case 'g': return  7;  // Sol
    case 'y': return  8;  // Sol#
    case 'h': return  9;  // La
    case 'u': return 10;  // La#
    case 'j': return 11;  // Si
    case 'k': return 12;  // Do (ottava sopra)
    default : return -1;  // tasto non mappato
  }
}

// ── Calcola numero MIDI ─────────────────────────────────────────
int kbMidiNote(char k) {
  int semi = kbSemitone(k);
  if (semi < 0) return -1;
  return constrain(kbOctave * 12 + semi, 0, 127);
}

// ── Invia noteOn via OSC ────────────────────────────────────────
void kbNoteOn(int note) {
  if (note < 0 || note > 127) return;
  if (kbNoteHeld[note]) return;        // già premuto, ignora ripetizione
  kbNoteHeld[note] = true;

  OscMessage msg = new OscMessage("/note/on");
  msg.add(note);
  msg.add(KB_VELOCITY);
  oscP5.send(msg, sc);

  println("KB noteOn  → MIDI " + note + " (" + kbNoteName(note) + ")  vel=" + KB_VELOCITY);
}

// ── Invia noteOff via OSC ───────────────────────────────────────
void kbNoteOff(int note) {
  if (note < 0 || note > 127) return;
  if (!kbNoteHeld[note]) return;       // non era premuto, ignora
  kbNoteHeld[note] = false;

  OscMessage msg = new OscMessage("/note/off");
  msg.add(note);
  msg.add(0);
  oscP5.send(msg, sc);

  println("KB noteOff → MIDI " + note + " (" + kbNoteName(note) + ")");
}

// ── Gestione pressione tasto ─────────────────────────────────────
// Chiamato da keyPressed() in apple_juce_gui.pde
void kbKeyPressed() {
  // frecce: cambio ottava
  if (keyCode == UP) {
    kbOctave = constrain(kbOctave + 1, KB_OCT_MIN, KB_OCT_MAX);
    println("KB ottava → " + kbOctave);
    return;
  }
  if (keyCode == DOWN) {
    kbOctave = constrain(kbOctave - 1, KB_OCT_MIN, KB_OCT_MAX);
    println("KB ottava → " + kbOctave);
    return;
  }

  // nota
  int note = kbMidiNote(Character.toLowerCase(key));
  if (note >= 0) kbNoteOn(note);
}

// ── Gestione rilascio tasto ──────────────────────────────────────
// Chiamato da keyReleased() in apple_juce_gui.pde
void kbKeyReleased() {
  int note = kbMidiNote(Character.toLowerCase(key));
  if (note >= 0) kbNoteOff(note);
}

// ── Panic: rilascia tutte le note attive (utile in caso di blocco) ──
void kbPanic() {
  for (int n = 0; n < 128; n++) {
    if (kbNoteHeld[n]) kbNoteOff(n);
  }
  println("KB PANIC: tutte le note rilasciate.");
}

// ── Utility: nome nota leggibile ─────────────────────────────────
String kbNoteName(int midi) {
  String[] names = {"Do","Do#","Re","Re#","Mi","Fa","Fa#","Sol","Sol#","La","La#","Si"};
  return names[midi % 12] + (midi / 12);
}

// ================================================================
//  OVERLAY VISIVO
//  Disegna una mini tastiera nell'angolo in basso a sinistra
//  del pannello MACRO (coordinate design, chiamata dentro pushMatrix)
// ================================================================
void drawKeyboardOverlay() {
  // posizione: angolo in basso a destra del pannello MACRO
  float kbW   = 180;           // larghezza totale tastiera disegnata
  float kbH   = 36;            // altezza tasti bianchi
  float kbX   = window_length - macro_pos_x - kbW - 8;
  float kbY   = macro_pos_y + macro_len_y - kbH - 8;

  // sfondo
  fill(10, 14, 28, 220);
  noStroke();
  rect(kbX - 4, kbY - 18, kbW + 8, kbH + 26, 4);

  // etichetta ottava
  fill(145, 185, 235);
  textFont(subFont);
  textAlign(CENTER, TOP);
  text("OCT " + kbOctave + "   [↑↓]", kbX + kbW / 2, kbY - 15);
  textAlign(LEFT, BASELINE);

  // tasti bianchi: A S D F G H J K  (8 tasti)
  char[] whites     = {'a','s','d','f','g','h','j','k'};
  int[]  whiteSemi  = { 0,  2,  4,  5,  7,  9, 11, 12};
  float  wW = kbW / whites.length;

  for (int i = 0; i < whites.length; i++) {
    int   note    = constrain(kbOctave * 12 + whiteSemi[i], 0, 127);
    boolean held  = (note >= 0 && note <= 127) && kbNoteHeld[note];
    float   tx    = kbX + i * wW;

    fill(held ? color(80, 200, 120) : color(230, 230, 235));
    stroke(60, 80, 100);
    strokeWeight(0.8);
    rect(tx, kbY, wW - 1, kbH, 2);

    // etichetta tasto
    fill(held ? color(10, 40, 20) : color(80, 80, 100));
    textFont(subFont);
    textAlign(CENTER, BOTTOM);
    text(str(whites[i]).toUpperCase(), tx + wW / 2, kbY + kbH - 2);
  }

  // tasti neri: W E T Y U  (sovrapposti ai bianchi corrispondenti)
  // posizioni relative: dopo A(0), S(1), D(2→salta), F(3), G(4), H(5), J(6→salta)
  char[] blacks    = {'w','e','t','y','u'};
  int[]  blackSemi = { 1,  3,  6,  8, 10};
  // colonna bianca a sinistra di ciascun tasto nero
  int[]  blackCol  = { 0,  1,  3,  4,  5};
  float  bW = wW * 0.6;
  float  bH = kbH * 0.60;

  for (int i = 0; i < blacks.length; i++) {
    int   note   = constrain(kbOctave * 12 + blackSemi[i], 0, 127);
    boolean held = (note >= 0 && note <= 127) && kbNoteHeld[note];
    float   tx   = kbX + (blackCol[i] + 1) * wW - bW / 2;

    fill(held ? color(60, 180, 100) : color(30, 35, 45));
    stroke(20, 25, 35);
    strokeWeight(0.8);
    rect(tx, kbY, bW, bH, 2);

    fill(held ? color(10, 40, 20) : color(160, 170, 190));
    textFont(subFont);
    textAlign(CENTER, BOTTOM);
    text(str(blacks[i]).toUpperCase(), tx + bW / 2, kbY + bH - 2);
  }
}
