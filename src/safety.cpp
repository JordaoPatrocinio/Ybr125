#include "safety.h"
#include <Arduino.h>

// BENCH_MODE=1 -> watchdog DESATIVADO, apenas heartbeat de 2 s no log.
// BENCH_MODE=0 -> watchdog ativo (5 s, panic-reboot). Trocar quando for p/ moto.
#ifndef BENCH_MODE
  #define BENCH_MODE 1
#endif

#if !BENCH_MODE
  #include <esp_task_wdt.h>
  static constexpr uint32_t WDT_TIMEOUT_S = 5;
#endif

namespace {
constexpr uint32_t HEARTBEAT_MS = 2000;
uint32_t s_lastBeat = 0;
}

void safetyInit() {
#if BENCH_MODE
  Serial.println("[safety] BENCH_MODE=1  (WDT OFF, heartbeat 2s)");
#else
  Serial.printf ("[safety] BENCH_MODE=0  (WDT %us, panic-reboot)\n",
                 (unsigned)WDT_TIMEOUT_S);
  esp_task_wdt_init(WDT_TIMEOUT_S, true);
  esp_task_wdt_add(nullptr);
#endif
}

void safetyTick(uint32_t now) {
#if !BENCH_MODE
  esp_task_wdt_reset();
#endif
  if (now - s_lastBeat >= HEARTBEAT_MS) {
    s_lastBeat = now;
    Serial.printf("[hb] up=%lus heap=%u\n",
                  (unsigned long)(now / 1000),
                  (unsigned)ESP.getFreeHeap());
  }
}
