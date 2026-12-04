#include "inputs.h"
#include <Arduino.h>
#include "pins.h"

// Debounce por janela de estabilidade + diferenciação curta/longa no release.
// Assume ativo-baixo (INPUT_PULLUP: HIGH = solto, LOW = pressionado).
namespace {
constexpr uint32_t DEBOUNCE_MS   = 25;
constexpr uint32_t LONG_PRESS_MS = 800;

bool     s_lastRaw   = true;   // HIGH = solto (pullup)
bool     s_stable    = true;
uint32_t s_lastEdge  = 0;
uint32_t s_pressedAt = 0;
bool     s_longFired = false;
} // namespace

void inputsInit() {
  pinMode(PIN_BTN_1, INPUT_PULLUP);
}

BtnEvent inputsPoll(uint32_t now) {
  const bool raw = digitalRead(PIN_BTN_1);

  if (raw != s_lastRaw) {
    s_lastRaw  = raw;
    s_lastEdge = now;
    return BtnEvent::None;
  }
  if ((now - s_lastEdge) < DEBOUNCE_MS) return BtnEvent::None;

  if (raw == s_stable) {
    // enquanto segurar, dispara LongPress uma única vez ao atingir o limiar
    if (!s_stable && !s_longFired && (now - s_pressedAt) >= LONG_PRESS_MS) {
      s_longFired = true;
      Serial.println("[btn] long-press");
      return BtnEvent::LongPress;
    }
    return BtnEvent::None;
  }

  // transição de estado estável
  s_stable = raw;
  if (!s_stable) {
    // borda de descida: pressionou
    s_pressedAt = now;
    s_longFired = false;
    return BtnEvent::None;
  } else {
    // borda de subida: soltou
    const uint32_t held = now - s_pressedAt;
    if (!s_longFired) {
      Serial.printf("[btn] short-press (%lums)\n", (unsigned long)held);
      return BtnEvent::ShortPress;
    }
    return BtnEvent::None;
  }
}
