#include "ignition.h"
#include <Arduino.h>
#include "relays.h"

namespace {
enum class Phase : uint8_t { Idle, ContactWarmup, Cranking };

constexpr uint32_t CONTACT_WARMUP_MS = 500;   // aguarda energizar chicote pos-chave
constexpr uint32_t CRANK_MAX_MS      = 1500;  // limite duro no motor de arranque
constexpr uint32_t COOLDOWN_MS       = 2000;  // intervalo minimo entre tentativas

Phase    s_phase      = Phase::Idle;
uint32_t s_phaseStart = 0;
uint32_t s_lastEnd    = 0;
}

void ignitionInit() {
  s_phase = Phase::Idle;
}

void ignitionStart() {
  if (s_phase != Phase::Idle) {
    Serial.println("[ignition] rejeitado: sequencia em andamento");
    return;
  }
  const uint32_t now = millis();
  if (s_lastEnd != 0 && now - s_lastEnd < COOLDOWN_MS) {
    Serial.printf("[ignition] rejeitado: cooldown (%lums restantes)\n",
                  (unsigned long)(COOLDOWN_MS - (now - s_lastEnd)));
    return;
  }

  if (relayGet(Relay::K1) == RelayState::ON) {
    Serial.println("[ignition] START (contato ja ON) -> cranking");
    s_phase      = Phase::Cranking;
    s_phaseStart = now;
    relaySet(Relay::K3, RelayState::ON);
  } else {
    Serial.println("[ignition] START -> contato warmup");
    s_phase      = Phase::ContactWarmup;
    s_phaseStart = now;
    relaySet(Relay::K1, RelayState::ON);
  }
}

void ignitionAbort() {
  if (s_phase == Phase::Idle) return;
  Serial.println("[ignition] ABORT");
  relaySet(Relay::K3, RelayState::OFF);
  s_phase   = Phase::Idle;
  s_lastEnd = millis();
}

void ignitionTick(uint32_t now) {
  switch (s_phase) {
    case Phase::Idle: return;

    case Phase::ContactWarmup:
      if (now - s_phaseStart >= CONTACT_WARMUP_MS) {
        Serial.println("[ignition] cranking START");
        s_phase      = Phase::Cranking;
        s_phaseStart = now;
        relaySet(Relay::K3, RelayState::ON);
      }
      break;

    case Phase::Cranking:
      if (now - s_phaseStart >= CRANK_MAX_MS) {
        Serial.println("[ignition] cranking END");
        relaySet(Relay::K3, RelayState::OFF);
        s_phase   = Phase::Idle;
        s_lastEnd = now;
      }
      break;
  }
}

bool ignitionIsCranking() { return s_phase == Phase::Cranking; }
