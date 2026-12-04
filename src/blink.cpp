#include "blink.h"
#include <Arduino.h>
#include "pins.h"
#include "relays.h"

namespace {
constexpr uint32_t PERIOD_MS = 500;
bool     s_enabled  = false;
bool     s_phase    = false;
uint32_t s_lastTick = 0;
}

void blinkInit() {
  // LED onboard: pre-carrega LOW antes de virar OUTPUT
  digitalWrite(PIN_LED_STATUS, LOW);
  pinMode(PIN_LED_STATUS, OUTPUT);
  digitalWrite(PIN_LED_STATUS, LOW);
  s_lastTick = millis();
}

void blinkTick(uint32_t now) {
  if (!s_enabled) return;
  if (now - s_lastTick < PERIOD_MS) return;
  s_lastTick = now;
  s_phase = !s_phase;
  relaySetSilent(Relay::K2, s_phase ? RelayState::ON : RelayState::OFF);
  digitalWrite(PIN_LED_STATUS, s_phase ? HIGH : LOW);
}

void blinkSetEnabled(bool on) {
  if (s_enabled == on) return;
  s_enabled = on;
  if (on) {
    Serial.println("[blink] K2 blink ENABLED @1Hz");
    s_lastTick = millis();
    s_phase    = false;
  } else {
    Serial.println("[blink] K2 blink DISABLED");
    relaySetSilent(Relay::K2, RelayState::OFF);
    digitalWrite(PIN_LED_STATUS, LOW);
  }
}

void blinkToggleMode()  { blinkSetEnabled(!s_enabled); }
bool blinkIsEnabled()   { return s_enabled; }
