#pragma once
#include <stdint.h>

enum class Relay : uint8_t { K1 = 0, K2 = 1, K3 = 2, COUNT };
enum class RelayState : uint8_t { OFF = 0, ON = 1 };

void        relaysInit();
void        relaySet(Relay id, RelayState s);
void        relaySetSilent(Relay id, RelayState s); // mesma coisa, sem log
void        relayToggle(Relay id);
RelayState  relayGet(Relay id);
const char* relayName(Relay id);
