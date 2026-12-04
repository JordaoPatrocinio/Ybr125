import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'ble_manager.dart';

// Paleta: painel de instrumentos de moto a noite
class _P {
  static const bg       = Color(0xFF0C0D10);
  static const panel    = Color(0xFF14161B);
  static const steel    = Color(0xFF2A2F38);
  static const mute     = Color(0xFF6B7280);
  static const text     = Color(0xFFE8EAED);
  static const ignOn    = Color(0xFFE11D2E);  // ignicao ativa (vermelho sinal)
  static const ignGlow  = Color(0x66E11D2E);
  static const warmOn   = Color(0xFFFFB84A);  // farol auxiliar (ambar tungstenio)
  static const warmGlow = Color(0x44FFB84A);
  static const ok       = Color(0xFF34D399);
}

void main() {
  runApp(const YbrApp());
}

class YbrApp extends StatelessWidget {
  const YbrApp({super.key});

  @override
  Widget build(BuildContext context) {
    final base = ThemeData.dark(useMaterial3: true);
    return MaterialApp(
      title: 'YBR 125',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        scaffoldBackgroundColor: _P.bg,
        colorScheme: const ColorScheme.dark(
          surface: _P.bg,
          primary: _P.ignOn,
          secondary: _P.warmOn,
        ),
        textTheme: GoogleFonts.interTextTheme(base.textTheme).apply(
          bodyColor: _P.text,
          displayColor: _P.text,
        ),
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
  }

  void _onChanged() => setState(() {});

  @override
  void dispose() {
    ble.removeListener(_onChanged);
    ble.dispose();
    super.dispose();
  }

  bool get _connected => ble.status == BleStatus.connected;
  bool get _busy => ble.status == BleStatus.scanning || ble.status == BleStatus.connecting;

  void _onStartButton() {
    HapticFeedback.heavyImpact();
    if (ble.cranking) return;              // ja dando partida
    if (ble.k1On) { ble.killEngine(); }    // moto ativa -> desligar contato
    else          { ble.startEngine(); }   // moto parada -> partida
  }

  void _onCrankAgain() {
    HapticFeedback.heavyImpact();
    ble.startEngine();
  }

  void _toggleAux() {
    HapticFeedback.lightImpact();
    ble.toggleK2();
  }

  void _onConnectTap() {
    if (_connected) {
      ble.disconnect();
    } else {
      ble.startScanAndConnect();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TopStrip(
              status: ble.status,
              onConnectTap: _onConnectTap,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 24),
                child: Column(
                  children: [
                    const Spacer(flex: 2),
                    _IgnitionButton(
                      on: ble.k1On,
                      cranking: ble.cranking,
                      enabled: _connected,
                      onTap: _onStartButton,
                    ),
                    const SizedBox(height: 18),
                    if (ble.k1On && !ble.cranking)
                      _CrankAgainButton(
                        enabled: _connected,
                        onTap: _onCrankAgain,
                      )
                    else
                      const SizedBox(height: 44),
                    const Spacer(flex: 2),
                    _HairlineDivider(),
                    const SizedBox(height: 28),
                    _AuxLightSwitch(
                      on: ble.k2On,
                      enabled: _connected,
                      onTap: _toggleAux,
                    ),
                    const Spacer(flex: 3),
                    _BottomStatus(
                      status: ble.status,
                      error: ble.lastError,
                      busy: _busy,
                      onConnect: _onConnectTap,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Top strip (sem AppBar, slim, wordmark + BT)
// ---------------------------------------------------------------------------
class _TopStrip extends StatelessWidget {
  final BleStatus status;
  final VoidCallback onConnectTap;
  const _TopStrip({required this.status, required this.onConnectTap});

  @override
  Widget build(BuildContext context) {
    final connected = status == BleStatus.connected;
    final busy = status == BleStatus.scanning || status == BleStatus.connecting;

    return Container(
      padding: const EdgeInsets.fromLTRB(28, 18, 20, 18),
      child: Row(
        children: [
          Text(
            'YBR',
            style: GoogleFonts.rajdhani(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: 6,
              color: _P.text,
              height: 1,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 6, height: 6,
            margin: const EdgeInsets.only(top: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _P.ignOn,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '125',
            style: GoogleFonts.rajdhani(
              fontSize: 26,
              fontWeight: FontWeight.w400,
              letterSpacing: 6,
              color: _P.mute,
              height: 1,
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: onConnectTap,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: _P.panel,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: connected ? _P.ok : _P.steel,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy)
                    SizedBox(
                      width: 10, height: 10,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.5,
                        color: _P.mute,
                      ),
                    )
                  else
                    Container(
                      width: 8, height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: connected ? _P.ok : _P.mute,
                      ),
                    ),
                  const SizedBox(width: 8),
                  Text(
                    connected ? 'LINKED' : (busy ? 'LINKING' : 'OFFLINE'),
                    style: GoogleFonts.rajdhani(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2.5,
                      color: connected ? _P.ok : _P.mute,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Botao de partida: estados (off / cranking / running)
//   off      -> toque dispara contato + arranque (sequencia)
//   cranking -> animacao pulsante, toques bloqueados
//   running  -> toque desliga o contato (killswitch)
// ---------------------------------------------------------------------------
class _IgnitionButton extends StatefulWidget {
  final bool on, cranking, enabled;
  final VoidCallback onTap;
  const _IgnitionButton({
    required this.on,
    required this.cranking,
    required this.enabled,
    required this.onTap,
  });
  @override
  State<_IgnitionButton> createState() => _IgnitionButtonState();
}

class _IgnitionButtonState extends State<_IgnitionButton>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const double size = 240;
    final on = widget.on;
    final cranking = widget.cranking;
    final enabled = widget.enabled && !cranking;

    // cor "viva": vermelho durante cranking (acao em curso) e quando contato ON.
    final active = on || cranking;

    return GestureDetector(
      onTapDown:   enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp:     enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      onTap:       enabled ? widget.onTap : null,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (context, child) {
            final pulse = cranking ? _pulse.value : 1.0;
            final glowMult = cranking ? (0.6 + pulse * 0.6) : 1.0;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: active
                    ? RadialGradient(
                        colors: [
                          _P.ignOn,
                          _P.ignOn.withValues(alpha: 0.85),
                        ],
                        stops: const [0.4, 1.0],
                      )
                    : const RadialGradient(
                        colors: [_P.panel, Color(0xFF0E1014)],
                      ),
                border: Border.all(
                  color: active ? _P.ignOn : _P.steel,
                  width: 2,
                ),
                boxShadow: active
                    ? [
                        BoxShadow(
                          color: _P.ignGlow.withValues(alpha: 0.4 * glowMult),
                          blurRadius: 80 * glowMult,
                          spreadRadius: 6 * glowMult,
                        ),
                      ]
                    : const [
                        BoxShadow(
                          color: Colors.black,
                          blurRadius: 24,
                          offset: Offset(0, 8),
                        ),
                      ],
              ),
              child: child,
            );
          },
          child: Opacity(
            opacity: widget.enabled ? 1.0 : 0.35,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  on ? Icons.power_settings_new_rounded
                     : cranking ? Icons.autorenew_rounded
                                : Icons.vpn_key_rounded,
                  size: 60,
                  color: (on || cranking) ? Colors.white : _P.mute,
                ),
                const SizedBox(height: 14),
                Text(
                  on       ? 'MOTO ATIVA'
                  : cranking ? 'PARTINDO'
                             : 'LIGAR MOTO',
                  style: GoogleFonts.rajdhani(
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 5,
                    color: (on || cranking) ? Colors.white : _P.text,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  on       ? 'toque para desligar'
                  : cranking ? 'arranque ativo'
                             : 'toque para dar partida',
                  style: GoogleFonts.rajdhani(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 3,
                    color: (on || cranking)
                        ? Colors.white.withValues(alpha: 0.75)
                        : _P.mute,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Botao secundario: "re-dar partida" quando moto ja esta em contato mas
// nao pegou na primeira tentativa.
// ---------------------------------------------------------------------------
class _CrankAgainButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  const _CrankAgainButton({required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: _P.steel),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.replay_rounded, size: 16, color: _P.mute),
              const SizedBox(width: 8),
              Text(
                'dar partida de novo',
                style: GoogleFonts.rajdhani(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 2,
                  color: _P.mute,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Farol auxiliar: switch estilo pill horizontal, com lampada indicadora
// ---------------------------------------------------------------------------
class _AuxLightSwitch extends StatelessWidget {
  final bool on, enabled;
  final VoidCallback onTap;
  const _AuxLightSwitch({required this.on, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1.0 : 0.4,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
          decoration: BoxDecoration(
            color: _P.panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: on ? _P.warmOn : _P.steel,
              width: 1.5,
            ),
            boxShadow: on
                ? [BoxShadow(color: _P.warmGlow, blurRadius: 28, spreadRadius: -2)]
                : null,
          ),
          child: Row(
            children: [
              // Lampada indicadora (esquerda)
              Container(
                width: 16, height: 16,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: on ? _P.warmOn : _P.steel,
                  boxShadow: on
                      ? [BoxShadow(color: _P.warmOn, blurRadius: 12, spreadRadius: 1)]
                      : null,
                ),
              ),
              const SizedBox(width: 16),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'AUX LIGHT',
                    style: GoogleFonts.rajdhani(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                      color: _P.text,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'farol auxiliar',
                    style: GoogleFonts.inter(
                      fontSize: 11,
                      fontWeight: FontWeight.w400,
                      color: _P.mute,
                      height: 1,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(
                on ? 'ON' : 'OFF',
                style: GoogleFonts.rajdhani(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 3,
                  color: on ? _P.warmOn : _P.mute,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Divisor fino com acento central (hairline motorcycle-dash style)
// ---------------------------------------------------------------------------
class _HairlineDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Container(height: 1, color: _P.steel)),
        Container(
          width: 4, height: 4,
          margin: const EdgeInsets.symmetric(horizontal: 12),
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            color: _P.steel,
          ),
        ),
        Expanded(child: Container(height: 1, color: _P.steel)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Status rodape: linha discreta quando conectado, CTA quando offline
// ---------------------------------------------------------------------------
class _BottomStatus extends StatelessWidget {
  final BleStatus status;
  final String? error;
  final bool busy;
  final VoidCallback onConnect;
  const _BottomStatus({
    required this.status,
    required this.error,
    required this.busy,
    required this.onConnect,
  });

  @override
  Widget build(BuildContext context) {
    if (status == BleStatus.connected) {
      return Text(
        'Conectado  ·  YBR125',
        style: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w400,
          color: _P.mute,
          letterSpacing: 1,
        ),
      );
    }

    final label = switch (status) {
      BleStatus.scanning   => 'Procurando YBR125',
      BleStatus.connecting => 'Conectando',
      BleStatus.error      => error ?? 'Erro de conexao',
      _                    => 'Toque para conectar a YBR125',
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: busy ? null : onConnect,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: _P.panel,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _P.steel),
            ),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (busy) ...[
                    SizedBox(
                      width: 14, height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6, color: _P.mute,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Text(
                    label,
                    style: GoogleFonts.rajdhani(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 2,
                      color: status == BleStatus.error ? _P.ignOn : _P.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
