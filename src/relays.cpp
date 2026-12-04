#include "relays.h"
#include <Arduino.h>
#include "pins.h"

namespace {
struct Channel {
  uint8_t     pin;
  const char* name;
  RelayState  state;
};

Channel g[static_cast<size_t>(Relay::COUNT)] = {
  { PIN_K1, "K1(contato)",   RelayState::OFF },
  { PIN_K2, "K2(aux_lights)", RelayState::OFF },
  { PIN_K3, "K3(arranque)",  RelayState::OFF },
};

inline void apply(const Channel& c) {
  // active-low: ON => LOW, OFF => HIGH
  digitalWrite(c.pin, c.state == RelayState::ON ? LOW : HIGH);
}
} // namespace

void relaysInit() {
  for (auto& c : g) {
    // Pré-carrega latch em OFF (HIGH) ANTES de virar OUTPUT: evita o pulso
    // LOW de alguns microssegundos no boot que o relé active-low enxergaria
    // como "liga".
    digitalWrite(c.pin, HIGH);
    pinMode(c.pin, OUTPUT);
    apply(c);
  }
}

void relaySet(Relay id, RelayState s) {
  auto& c = g[static_cast<size_t>(id)];
  if (c.state == s) return;
  c.state = s;
  apply(c);
  Serial.printf("[relay] %s -> %s\n", c.name, s == RelayState::ON ? "ON" : "OFF");
}

void relaySetSilent(Relay id, RelayState s) {
  auto& c = g[static_cast<size_t>(id)];
  if (c.state == s) return;
  c.state = s;
  apply(c);
}

void relayToggle(Relay id) {
  auto& c = g[static_cast<size_t>(id)];
  relaySet(id, c.state == RelayState::ON ? RelayState::OFF : RelayState::ON);
}

RelayState  relayGet(Relay id)  { return g[static_cast<size_t>(id)].state; }
const char* relayName(Relay id) { return g[static_cast<size_t>(id)].name;  }
