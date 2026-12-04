#pragma once
#include <stdint.h>

// Sequencia de partida nao-bloqueante:
//   IDLE -> CONTATO WARMUP (500ms, K1 ON) -> CRANKING (1.5s, K3 ON) -> IDLE
// Se o contato (K1) ja estava ON, pula o warmup. Se a sequencia esta rodando,
// chamadas extras a ignitionStart() sao ignoradas. Ha um cooldown de 2s entre
// tentativas para nao fritar o motor de arranque.
void ignitionInit();
void ignitionTick(uint32_t now);
void ignitionStart();     // dispara a sequencia (no-op se ja rodando/cooldown)
void ignitionAbort();     // corta K3 imediatamente, volta pra IDLE
bool ignitionIsCranking();
