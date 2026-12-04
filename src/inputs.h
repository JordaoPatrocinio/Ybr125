#pragma once
#include <stdint.h>

enum class BtnEvent : uint8_t { None, ShortPress, LongPress };

void     inputsInit();
BtnEvent inputsPoll(uint32_t now_ms);
