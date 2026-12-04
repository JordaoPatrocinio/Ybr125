import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'ble_manager.dart';

void main() {
  runApp(const YbrApp());
}

class YbrApp extends StatelessWidget {
  const YbrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'YBR125',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE63946),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final BleManager ble = BleManager();

  @override
  void initState() {
    super.initState();
    ble.addListener(_onChanged);
    _ensurePermissions();
  }

  Future<void> _ensurePermissions() async {
    if (Platform.isAndroid) {
      await [
        Permission.bluetoothScan,
        Permission.bluetoothConnect,
        Permission.locationWhenInUse,
      ].request();
    }
    // iOS pede permissao sozinho na primeira operacao BLE.
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    ble.removeListener(_onChanged);
    ble.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final connected = ble.status == BleStatus.connected;
    return Scaffold(
      appBar: AppBar(
        title: const Text('YBR125'),
        actions: [
          IconButton(
            tooltip: connected ? 'Desconectar' : 'Conectar',
            icon: Icon(connected ? Icons.bluetooth_connected : Icons.bluetooth_searching),
            onPressed: () {
              if (connected) {
                ble.disconnect();
              } else {
                ble.startScanAndConnect();
              }
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _StatusCard(status: ble.status, error: ble.lastError),
            const SizedBox(height: 24),
            _BigToggle(
              label: 'IGNICAO',
              sublabel: 'K1 - linha pos-chave',
              on: ble.k1On,
              enabled: connected,
              onTap: ble.toggleK1,
              color: const Color(0xFFE63946),
            ),
            const SizedBox(height: 16),
            _BigToggle(
              label: 'ILUMINACAO',
              sublabel: 'K2 - farol auxiliar',
              on: ble.k2On,
              enabled: connected,
              onTap: ble.toggleK2,
              color: const Color(0xFF457B9D),
            ),
            const Spacer(),
            if (!connected)
              FilledButton.tonal(
                onPressed: ble.status == BleStatus.scanning || ble.status == BleStatus.connecting
                    ? null
                    : ble.startScanAndConnect,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    ble.status == BleStatus.scanning
                        ? 'Procurando YBR125...'
                        : ble.status == BleStatus.connecting
                            ? 'Conectando...'
                            : 'Conectar',
                    style: const TextStyle(fontSize: 18),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final BleStatus status;
  final String?  error;
  const _StatusCard({required this.status, required this.error});

  @override
  Widget build(BuildContext context) {
    final (label, color, icon) = switch (status) {
      BleStatus.connected    => ('Conectado',       Colors.greenAccent, Icons.check_circle),
      BleStatus.scanning     => ('Escaneando...',   Colors.amberAccent, Icons.radar),
      BleStatus.connecting   => ('Conectando...',   Colors.amberAccent, Icons.sync),
      BleStatus.disconnected => ('Desconectado',    Colors.grey,        Icons.bluetooth_disabled),
      BleStatus.error        => ('Erro',            Colors.redAccent,   Icons.error),
      BleStatus.idle         => ('Pronto',          Colors.grey,        Icons.bluetooth),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 16)),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(error!, style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BigToggle extends StatelessWidget {
  final String label, sublabel;
  final bool   on, enabled;
  final VoidCallback onTap;
  final Color  color;
  const _BigToggle({
    required this.label,
    required this.sublabel,
    required this.on,
    required this.enabled,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
          decoration: BoxDecoration(
            color: on ? color : color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color, width: 2),
          ),
          child: Row(
            children: [
              Icon(on ? Icons.power : Icons.power_off, size: 40,
                   color: on ? Colors.white : color),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w700,
                      color: on ? Colors.white : color,
                    )),
                    Text(sublabel, style: TextStyle(
                      fontSize: 12,
                      color: on ? Colors.white70 : color.withValues(alpha: 0.7),
                    )),
                  ],
                ),
              ),
              Switch(value: on, onChanged: enabled ? (_) => onTap() : null,
                     activeThumbColor: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}
