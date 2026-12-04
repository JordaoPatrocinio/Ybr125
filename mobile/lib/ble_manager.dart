import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

// UUIDs devem bater exatamente com os definidos em src/comms.cpp do ESP32.
const String kSvcUuid   = 'aabb0001-c0de-face-cafe-f0f0f0f0f0f0';
const String kK1Uuid    = 'aabb0011-c0de-face-cafe-f0f0f0f0f0f0';
const String kK2Uuid    = 'aabb0012-c0de-face-cafe-f0f0f0f0f0f0';
const String kStartUuid = 'aabb0013-c0de-face-cafe-f0f0f0f0f0f0';
const String kDevName   = 'YBR125';

enum BleStatus { idle, scanning, connecting, connected, disconnected, error }

class BleManager extends ChangeNotifier {
  BleStatus status = BleStatus.idle;
  String?   lastError;
  bool      k1On      = false;   // contato
  bool      k2On      = false;   // farol aux
  bool      cranking  = false;   // sequencia de partida em andamento

  BluetoothDevice?         _device;
  BluetoothCharacteristic? _k1;
  BluetoothCharacteristic? _k2;
  BluetoothCharacteristic? _start;
  StreamSubscription?     _scanSub;
  StreamSubscription?     _connSub;
  final List<StreamSubscription> _notifySubs = [];

  Future<void> startScanAndConnect() async {
    await disconnect();
    _setStatus(BleStatus.scanning);
    try {
      // escaneia por nome; para antes de conectar
      await FlutterBluePlus.startScan(
        withNames: [kDevName],
        timeout: const Duration(seconds: 10),
      );

      _scanSub = FlutterBluePlus.scanResults.listen((results) async {
        for (final r in results) {
          if (r.device.platformName == kDevName) {
            await FlutterBluePlus.stopScan();
            await _scanSub?.cancel();
            _scanSub = null;
            await _connectTo(r.device);
            return;
          }
        }
      });

      // se o timeout do scan estourar sem achar o device
      FlutterBluePlus.isScanning.where((v) => v == false).first.then((_) async {
        if (status == BleStatus.scanning) {
          _setError('YBR125 nao encontrado. Esta ligado e proximo?');
        }
      });
    } catch (e) {
      _setError('Falha no scan: $e');
    }
  }

  Future<void> _connectTo(BluetoothDevice d) async {
    _setStatus(BleStatus.connecting);
    _device = d;
    try {
      await d.connect(autoConnect: false, timeout: const Duration(seconds: 10));
      _connSub = d.connectionState.listen((st) {
        if (st == BluetoothConnectionState.disconnected) {
          _onDisconnected();
        }
      });

      final services = await d.discoverServices();
      final svc = services.firstWhere(
        (s) => s.uuid.str128.toLowerCase() == kSvcUuid,
        orElse: () => throw 'Servico ${kSvcUuid.substring(0, 8)}... nao encontrado',
      );
      for (final c in svc.characteristics) {
        final id = c.uuid.str128.toLowerCase();
        if (id == kK1Uuid)    _k1    = c;
        if (id == kK2Uuid)    _k2    = c;
        if (id == kStartUuid) _start = c;
      }
      if (_k1 == null || _k2 == null || _start == null) {
        throw 'Caracteristicas (K1/K2/START) nao encontradas';
      }

      // Habilita notify + estado inicial
      await _subscribeAndRead(_k1!,    (b) { k1On     = b; notifyListeners(); });
      await _subscribeAndRead(_k2!,    (b) { k2On     = b; notifyListeners(); });
      await _subscribeAndRead(_start!, (b) { cranking = b; notifyListeners(); });

      _setStatus(BleStatus.connected);
    } catch (e) {
      _setError('Falha ao conectar: $e');
      await disconnect();
    }
  }

  Future<void> _subscribeAndRead(
    BluetoothCharacteristic c,
    void Function(bool) onValue,
  ) async {
    await c.setNotifyValue(true);
    _notifySubs.add(c.onValueReceived.listen((bytes) {
      if (bytes.isEmpty) return;
      onValue(bytes[0] != 0);
    }));
    try {
      final initial = await c.read();
      if (initial.isNotEmpty) onValue(initial[0] != 0);
    } catch (_) {/* nem toda char suporta read sem autenticacao */}
  }

  Future<void> setK1(bool on) => _write(_k1, on);
  Future<void> setK2(bool on) => _write(_k2, on);
  Future<void> toggleK1()     => setK1(!k1On);
  Future<void> toggleK2()     => setK2(!k2On);

  /// Dispara a sequencia de partida (contato warmup + crank 1.5s).
  Future<void> startEngine()  => _write(_start, true);

  /// Aborta a sequencia (corta o rele de arranque imediatamente).
  Future<void> abortStart()   => _write(_start, false);

  /// Desliga o contato (K1 OFF) — "desligar moto".
  Future<void> killEngine()   => setK1(false);

  Future<void> _write(BluetoothCharacteristic? c, bool on) async {
    if (c == null || status != BleStatus.connected) return;
    try {
      await c.write([on ? 0x01 : 0x00], withoutResponse: false);
    } catch (e) {
      _setError('Falha ao escrever: $e');
    }
  }

  Future<void> disconnect() async {
    try { await _scanSub?.cancel(); } catch (_) {}
    try { await _connSub?.cancel(); } catch (_) {}
    for (final s in _notifySubs) { try { await s.cancel(); } catch (_) {} }
    _notifySubs.clear();
    _scanSub = null;
    _connSub = null;
    try { await FlutterBluePlus.stopScan(); } catch (_) {}
    try { await _device?.disconnect(); } catch (_) {}
    _device = null;
    _k1 = null;
    _k2 = null;
    _start = null;
    if (status != BleStatus.error) _setStatus(BleStatus.idle);
  }

  void _onDisconnected() {
    k1On     = false;
    k2On     = false;
    cranking = false;
    _setStatus(BleStatus.disconnected);
  }

  void _setStatus(BleStatus s) {
    status = s;
    if (s != BleStatus.error) lastError = null;
    notifyListeners();
  }

  void _setError(String msg) {
    lastError = msg;
    status = BleStatus.error;
    notifyListeners();
  }

  @override
  void dispose() {
    disconnect();
    super.dispose();
  }
}
