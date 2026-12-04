#pragma once
#include <stdint.h>

// ---------- Relés (módulo active-low; LOW energiza a bobina) ----------
// K1: linha auxiliar / pós-chave controlada (relé auxiliar).
// K2: iluminação auxiliar / farol auxiliar (carga leve).
constexpr uint8_t PIN_K1 = 26;  // IN1 do módulo
constexpr uint8_t PIN_K2 = 27;  // IN2 do módulo
// K3: pulso para a BOBINA do solenoide/rele de partida (~0.5A @ 12V). NUNCA
// alimenta o motor de arranque direto — este rele so excita a bobina do
// solenoide de partida, que sim carrega os ~80-150A pro arranque.
constexpr uint8_t PIN_K3 = 25;  // IN3 do modulo de 4 canais

// ---------- Entrada digital única com debounce ----------
// BANCADA: reaproveita o botao BOOT da placa (GPIO 0 -> GND quando apertado).
// GPIO 0 e pino de strap: NAO segurar BOOT durante o power-on (senao o ESP32
// entra em modo flash download). Apos o boot, apertar e normal.
// MOTO (pos-chave 12V): trocar PIN_BTN_1 para um GPIO livre (ex.: 25) e
// NUNCA ligar 12V direto no GPIO. Condicionar com:
//   (a) optoacoplador (PC817 etc.) alimentando a saida em 3,3V, OU
//   (b) divisor resistivo 12V -> 3,3V com clamp (zener 3V3 + R serie),
//       de preferencia buffer Schmitt-trigger.
constexpr uint8_t PIN_BTN_1 = 0;

// ---------- LED de status (onboard do ESP32 WROOM 30p) ----------
// LED azul da placa. Serve de feedback visual quando o modulo rele nao
// estiver energizado. Espelha o estado logico de K2.
constexpr uint8_t PIN_LED_STATUS = 2;

// ---------- Telemetria: ADC para tensao da bateria ----------
// Pino ADC1 (independente do Wi-Fi), input-only. Divisor externo:
//   V_bat (12V) --[R1=100k]--+--[R2=22k]-- GND
//                            |
//                           ADC (GPIO 34)
// Ratio = (R1+R2)/R2 = 122/22 ~= 5,545.
// Com Vbat_max = 16V -> V_adc_max ~= 2,88V (margem segura sob 3,3V).
constexpr uint8_t PIN_BAT_ADC = 34;
