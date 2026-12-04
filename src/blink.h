#pragma once
#include <stdint.h>

void blinkInit();
void blinkTick(uint32_t now_ms);
void blinkToggleMode();
void blinkSetEnabled(bool on);
bool blinkIsEnabled();
