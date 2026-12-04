#include "comms.h"
#include <Arduino.h>
#include <NimBLEDevice.h>
#include <esp_bt.h>
#include "relays.h"
#include "blink.h"
#include "ignition.h"

// Servico BLE customizado para controle dos reles (via NimBLE).
//   K1 char: write 0x00/0x01 -> rele K1 OFF/ON (linha auxiliar / ignicao)
//   K2 char: write 0x00/0x01 -> rele K2 OFF/ON (ilum. aux.), pausa o blink
// Teste no iPhone: apps "LightBlue" ou "nRF Connect" (gratis na App Store).
namespace {
constexpr const char* DEV_NAME     = "YBR125";
constexpr const char* SERVICE_UUID = "aabb0001-c0de-face-cafe-f0f0f0f0f0f0";
constexpr const char* CHAR_K1_UUID    = "aabb0011-c0de-face-cafe-f0f0f0f0f0f0";
constexpr const char* CHAR_K2_UUID    = "aabb0012-c0de-face-cafe-f0f0f0f0f0f0";
constexpr const char* CHAR_START_UUID = "aabb0013-c0de-face-cafe-f0f0f0f0f0f0";

NimBLEServer*         s_server    = nullptr;
NimBLECharacteristic* s_charK1    = nullptr;
NimBLECharacteristic* s_charK2    = nullptr;
NimBLECharacteristic* s_charStart = nullptr;
bool                  s_connected = false;

class ServerCb : public NimBLEServerCallbacks {
  void onConnect(NimBLEServer*) override {
    s_connected = true;
    Serial.println("[ble] client CONNECTED");
  }
  void onDisconnect(NimBLEServer*) override {
    s_connected = false;
    Serial.println("[ble] client DISCONNECTED, re-advertising");
    NimBLEDevice::startAdvertising();
  }
};

class K1Cb : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    std::string v = c->getValue();
    if (v.empty()) return;
    uint8_t b = (uint8_t)v[0];
    Serial.printf("[ble] K1 write=%u\n", (unsigned)b);
    relaySet(Relay::K1, b ? RelayState::ON : RelayState::OFF);
  }
};

class K2Cb : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    std::string v = c->getValue();
    if (v.empty()) return;
    uint8_t b = (uint8_t)v[0];
    Serial.printf("[ble] K2 write=%u (pausa blink)\n", (unsigned)b);
    blinkSetEnabled(false);
    relaySet(Relay::K2, b ? RelayState::ON : RelayState::OFF);
  }
};

class StartCb : public NimBLECharacteristicCallbacks {
  void onWrite(NimBLECharacteristic* c) override {
    std::string v = c->getValue();
    if (v.empty()) return;
    uint8_t b = (uint8_t)v[0];
    Serial.printf("[ble] START write=%u\n", (unsigned)b);
    if (b) ignitionStart();
    else   ignitionAbort();
  }
};
} // namespace

void commsInit() {
  // Garante que o BT controller esta em IDLE antes do NimBLE assumir.
  // O framework Arduino as vezes pre-inicializa o controller, o que faz o
  // esp_bt_controller_init() dentro do NimBLE falhar com INVALID_STATE.
  esp_bt_controller_status_t st = esp_bt_controller_get_status();
  if (st != ESP_BT_CONTROLLER_STATUS_IDLE) {
    Serial.printf("[ble] pre-cleanup controller (status=%d)\n", (int)st);
    if (st == ESP_BT_CONTROLLER_STATUS_ENABLED) esp_bt_controller_disable();
    esp_bt_controller_deinit();
  }
  // Libera ~30KB do stack BT Classic (nao usamos).
  esp_bt_controller_mem_release(ESP_BT_MODE_CLASSIC_BT);

  Serial.println("[ble] init (NimBLE)");
  NimBLEDevice::init(DEV_NAME);
  NimBLEDevice::setPower(ESP_PWR_LVL_P9); // max TX power (~9 dBm)

  s_server = NimBLEDevice::createServer();
  s_server->setCallbacks(new ServerCb());

  NimBLEService* svc = s_server->createService(SERVICE_UUID);

  const uint32_t props = NIMBLE_PROPERTY::READ
                       | NIMBLE_PROPERTY::WRITE
                       | NIMBLE_PROPERTY::NOTIFY;

  s_charK1 = svc->createCharacteristic(CHAR_K1_UUID, props);
  s_charK1->setCallbacks(new K1Cb());
  uint8_t zero = 0;
  s_charK1->setValue(&zero, 1);

  s_charK2 = svc->createCharacteristic(CHAR_K2_UUID, props);
  s_charK2->setCallbacks(new K2Cb());
  s_charK2->setValue(&zero, 1);

  s_charStart = svc->createCharacteristic(CHAR_START_UUID, props);
  s_charStart->setCallbacks(new StartCb());
  s_charStart->setValue(&zero, 1);

  svc->start();

  NimBLEAdvertising* adv = NimBLEDevice::getAdvertising();
  adv->addServiceUUID(SERVICE_UUID);
  adv->setScanResponse(true);
  NimBLEDevice::startAdvertising();

  Serial.printf("[ble] advertising como '%s'\n", DEV_NAME);
  Serial.printf("[ble] svc  =%s\n", SERVICE_UUID);
  Serial.printf("[ble] K1   =%s (contato)\n",  CHAR_K1_UUID);
  Serial.printf("[ble] K2   =%s (aux light)\n", CHAR_K2_UUID);
  Serial.printf("[ble] START=%s (partida)\n",  CHAR_START_UUID);
}

void commsTick(uint32_t now) {
  // Notifica clientes conectados quando o estado dos reles muda (em qq origem).
  // Suavizado a cada 200 ms para o app ver o cranking em tempo real.
  static uint32_t s_lastNotify = 0;
  static uint8_t  s_lastK1     = 0xFF;
  static uint8_t  s_lastK2     = 0xFF;
  static uint8_t  s_lastStart  = 0xFF;

  if (!s_connected) return;
  if (now - s_lastNotify < 200) return;
  s_lastNotify = now;

  uint8_t k1    = (relayGet(Relay::K1) == RelayState::ON) ? 1 : 0;
  uint8_t k2    = (relayGet(Relay::K2) == RelayState::ON) ? 1 : 0;
  uint8_t start = ignitionIsCranking() ? 1 : 0;

  if (k1 != s_lastK1) {
    s_charK1->setValue(&k1, 1);
    s_charK1->notify();
    s_lastK1 = k1;
  }
  if (k2 != s_lastK2) {
    s_charK2->setValue(&k2, 1);
    s_charK2->notify();
    s_lastK2 = k2;
  }
  if (start != s_lastStart) {
    s_charStart->setValue(&start, 1);
    s_charStart->notify();
    s_lastStart = start;
  }
}
