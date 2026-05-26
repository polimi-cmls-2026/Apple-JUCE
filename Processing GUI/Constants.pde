// ================================================================
//  Constants.pde  —  Dimensioni, layout e costanti globali
// ================================================================

// ── Finestra ───────────────────
final int window_length = 1024;
final int window_height = 576;

// ── Knob ──────────────────────────────────────────────────────
final int knob_rad  = 11;   // raggio base knob (px) — invariato (sprite 40px)
final int knob_dist = 47;   // passo centri knob — ridotto da 52 per adattarsi

// ── Parametri ─────────────────────────────────────────────────
final int SYNTH_COUNT = 7;

// ── Macro ─────────────────────────────────────────────────────
final int n_macros      = 3;   // numero di macro
final int n_macro_slots = 4;   // parametri assegnabili per macro
final int NO_TARGET     = -1;

// ── Pannello MACRO (tutta la larghezza, sotto synth+plugin) ───
final int macro_pos_x = 14;                   
final int macro_pos_y = 3;
final int macro_len_x = window_length - (macro_pos_x * 2);
final int macro_len_y = window_height /2 -105;

// ── Pannello SYNTH ────────────────────────────────────────────
final int synth_pos_x = macro_pos_x;
final int synth_pos_y = macro_pos_y + macro_len_y;
final int synth_len_x = window_length / 2;        // 512
final int synth_len_y = window_height / 2 + 94;   // 

// ── Pannello PLUGIN ───────────────────────────────────────────
final int plugin_pos_x = macro_pos_x + synth_len_x;  // 654
final int plugin_pos_y = synth_pos_y;                  // 14
final int plugin_len_x = macro_len_x - synth_len_x;  
final int plugin_len_y = synth_len_y;                  // 427


// ================================================================
//  Le funzioni scX/scY/dmX/dmY vengono mantenute per compatibilità
//  con i siti di chiamata esistenti — restituiscono semplicemente
//  la coordinata design senza trasformazione.
// ================================================================
float gS  = 1.0;
float gOX = 0.0;
float gOY = 0.0;
int   gKR = knob_rad;   // raggio knob schermo (= design, gS=1)
int   gKD = knob_dist;  // passo knob schermo

// Design → schermo (identità con gS=1)
float scX(float dx) { return gOX + dx * gS; }
float scY(float dy) { return gOY + dy * gS; }

// Schermo → design (identità con gS=1)
float dmX() { return (mouseX - gOX) / gS; }
float dmY() { return (mouseY - gOY) / gS; }

// Chiamata in setup() — con resize rimosso non fa più nulla di sostanziale
void updateScale() {
  gS  = 1.0;
  gOX = 0.0;
  gOY = 0.0;
  gKR = knob_rad;
  gKD = knob_dist;
}
