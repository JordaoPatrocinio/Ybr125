#include "telemetry.h"
#include <Arduino.h>
#include "pins.h"

// Divisor R1=100k (para V_bat), R2=22k (para GND), tap no ADC.
// V_bat = V_adc * (R1 + R2) / R2
// Ratio em ponto fixo (x1000) para evitar floats: 5545 / 1000 = 5,545.
namespace {
constexpr uint32_t DIVIDER_NUM = 122;   // R1 + R2 (em kOhm)
constexpr uint32_t DIVIDER_DEN = 22;    // R2         (em kOhm)

constexpr uint32_t SAMPLE_PERIOD_MS = 200;   // 5 Hz
constexpr uint32_t LOG_PERIOD_MS    = 5000;  // log a cada 5 s
constexpr uint32_t EMA_ALPHA_NUM    = 1;     // alfa = 1/4 (filtro suave)
constexpr uint32_t EMA_ALPHA_DEN    = 4;

uint32_t s_lastSample = 0;
uint32_t s_lastLog    = 0;
uint32_t s_adcMv      = 0;   // EMA do mV no pino ADC
bool     s_warmedUp   = false;
}

static inline uint32_t adcToBatteryMv(uint32_t adc_mv) {
  return (adc_mv * DIVIDER_NUM) / DIVIDER_DEN;
}

void telemetryInit() {
  // Faixa 0-3,3V (atenuacao 11dB). Resolucao padrao 12 bits.
  // analogReadMilliVolts() ja aplica a calibracao de fabrica (eFuse).
  analogSetPinAttenuation(PIN_BAT_ADC, ADC_11db);
  pinMode(PIN_BAT_ADC, INPUT);
  Serial.printf("[tele] init  pin=%u  divider=%u/%u (~%u mV/mV)\n",
                PIN_BAT_ADC, (unsigned)DIVIDER_NUM, (unsigned)DIVIDER_DEN,
                (unsigned)adcToBatteryMv(1000) / 1);
}

void telemetryTick(uint32_t now) {
  if (now - s_lastSample >= SAMPLE_PERIOD_MS) {
    s_lastSample = now;
    uint32_t sample = analogReadMilliVolts(PIN_BAT_ADC);
    if (!s_warmedUp) {
      s_adcMv    = sample;
      s_warmedUp = true;
    } else {
      // EMA inteiro: novo = antigo + alfa*(sample - antigo)
      int32_t delta = (int32_t)sample - (int32_t)s_adcMv;
      s_adcMv = (uint32_t)((int32_t)s_adcMv +
                           (delta * (int32_t)EMA_ALPHA_NUM) / (int32_t)EMA_ALPHA_DEN);
    }
  }

  if (now - s_lastLog >= LOG_PERIOD_MS) {
    s_lastLog = now;
    const uint32_t vbat = adcToBatteryMv(s_adcMv);
    Serial.printf("[tele] adc=%u mV  vbat=%u mV (%u,%02u V)\n",
                  (unsigned)s_adcMv,
                  (unsigned)vbat,
                  (unsigned)(vbat / 1000),
                  (unsigned)((vbat % 1000) / 10));
  }
}

uint32_t telemetryAdcMv()     { return s_adcMv; }
uint32_t telemetryBatteryMv() { return adcToBatteryMv(s_adcMv); }
