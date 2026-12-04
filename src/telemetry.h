#pragma once
#include <stdint.h>

void     telemetryInit();
void     telemetryTick(uint32_t now_ms);
uint32_t telemetryBatteryMv();   // ultima leitura suavizada (mV na bateria)
uint32_t telemetryAdcMv();       // mV lidos no pino ADC (antes do ratio)
