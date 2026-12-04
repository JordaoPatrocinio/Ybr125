#include <Arduino.h>
#include "pins.h"
#include "relays.h"
#include "inputs.h"
#include "safety.h"
#include "telemetry.h"
#include "blink.h"
#include "comms.h"
#include "ignition.h"

// ----- Ganchos Fase 2 restantes (reservados) -----
// #include "storage.h"   // NVS / Preferences

void setup() {
  Serial.begin(115200);
  delay(50);
  Serial.println();
  Serial.println("[boot] YBR125 automation - Fase 2 (BLE)");

  relaysInit();
  inputsInit();
  blinkInit();
  safetyInit();
  telemetryInit();
  ignitionInit();
  commsInit();

  Serial.println("[boot] pronto. short-press=K1  long-press=toggle blink K2  (BLE ativo)");
}

void loop() {
  const uint32_t now = millis();

  safetyTick(now);
  blinkTick(now);
  telemetryTick(now);
  ignitionTick(now);
  commsTick(now);

  switch (inputsPoll(now)) {
    case BtnEvent::ShortPress: ignitionStart();   break;  // bancada: BOOT = ligar moto
    case BtnEvent::LongPress:  blinkToggleMode(); break;
    case BtnEvent::None:                           break;
  }
}
