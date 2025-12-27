import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

class LogStore {
  LogStore._();

  static final ValueNotifier<String> value = ValueNotifier<String>('');

  static void clear() => value.value = '';

  static void prepend(String entry) {
    value.value = '$entry\n${value.value}';
  }
}

class AppIcon extends StatelessWidget {
  const AppIcon({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.asset(
        'tooling/icons/sttrobot_icon_e_256.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.sports_tennis, color: Color(0xFF17c3b2)),
      ),
    );
  }
}

void main() {
  runApp(const PingPongBotApp());
}

class PingPongBotApp extends StatelessWidget {
  const PingPongBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    const defaultBtnBg = Color(0xFF24344d);
    const defaultBtnFg = Colors.white;

    return MaterialApp(
      title: 'STTRobot',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF17c3b2),
          secondary: Color(0xFFff9f1c),
          surface: Color(0xFF0f1624),
          onPrimary: Colors.black,
          onSecondary: Colors.black,
        ),
        scaffoldBackgroundColor: const Color(0xFF0b1020),
        textTheme: const TextTheme(
          displaySmall: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: 0.4),
          headlineSmall: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 0.3),
          bodyMedium: TextStyle(fontSize: 14, letterSpacing: 0.25),
        ),

        cardTheme: CardThemeData(
          color: const Color(0xFF11182a),
          elevation: 6,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: defaultBtnBg,
            foregroundColor: defaultBtnFg,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      home: const AppShell(),
    );
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _currentIndex = 0;

  final _pages = const [
    ControlPage(),
    TrainingsPage(),
    InfoPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        height: 68,
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        backgroundColor: const Color(0xFF0b1020),
        indicatorColor: const Color(0xFF17c3b2).withOpacity(0.12),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_tennis_outlined),
            selectedIcon: Icon(Icons.sports_tennis),
            label: 'Treinos',
          ),
          NavigationDestination(
            icon: Icon(Icons.info_outline),
            selectedIcon: Icon(Icons.info),
            label: 'Info',
          ),
        ],
      ),
    );
  }
}

class TrainingsPage extends StatelessWidget {
  const TrainingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0b1020), Color(0xFF0f1b2e)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const AppIcon(size: 34),
                  const SizedBox(width: 8),
                  Text('Treinos', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: Colors.white)),
                ],
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Drills predefinidos', style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text(
                        'Em breve você poderá salvar e executar treinos completos com sequências de bolas, tempos e rotações. ',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: const [
                          _ComingSoonChip(label: 'Sequência de bolas'),
                          _ComingSoonChip(label: 'Loops e repetições'),
                          _ComingSoonChip(label: 'Exportar/Importar'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Sugestões', style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 8),
                      Text('Conte qual drill você quer ver primeiro e a gente prioriza!', style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: () {},
                        icon: const Icon(Icons.lightbulb_outline),
                        label: const Text('Enviar sugestão'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class InfoPage extends StatelessWidget {
  const InfoPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0b1020), Color(0xFF0f1b2e)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          width: double.infinity,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AppIcon(size: 48),
                    const SizedBox(width: 10),
                    Text('Info', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sobre o projeto', style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text(
                          'STTRobot é um robô lançador de bolas de tênis de mesa, com firmware em Arduino e app Flutter. Este app controla rotações, reservatório e ângulos em tempo real.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: const [
                            _InfoTile(title: 'Firmware', subtitle: 'Arduino + Bluetooth'),
                            _InfoTile(title: 'App', subtitle: 'Flutter Android'),
                            _InfoTile(title: 'Bluetooth', subtitle: 'Série clássica HC-05/06'),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Contribua', style: Theme.of(context).textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text('Quer ajudar? Abra issues, mande PRs ou compartilhe feedback.', style: Theme.of(context).textTheme.bodyMedium),
                        const SizedBox(height: 8),
                        Row(
                          children: const [
                            Icon(Icons.groups, color: Color(0xFFff9f1c)),
                            SizedBox(width: 6),
                            Text('Comunidade aberta', style: TextStyle(fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                const LogPanel(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ComingSoonChip extends StatelessWidget {
  const _ComingSoonChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Chip(
      label: Text(label),
      avatar: const Icon(Icons.watch_later_outlined, size: 18),
      backgroundColor: const Color(0xFF24344d),
      labelStyle: const TextStyle(color: Colors.white),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 140,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF11182a),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(subtitle, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
        ],
      ),
    );
  }
}

class LogPanel extends StatelessWidget {
  const LogPanel({super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.list_alt, color: Color(0xFF17c3b2)),
                const SizedBox(width: 8),
                Text('Log', style: Theme.of(context).textTheme.headlineSmall),
                const Spacer(),
                IconButton(
                  onPressed: LogStore.clear,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Limpar log',
                ),
              ],
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<String>(
              valueListenable: LogStore.value,
              builder: (context, log, _) {
                return Container(
                  constraints: const BoxConstraints(minHeight: 120, maxHeight: 220),
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0f1624),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: SingleChildScrollView(
                    reverse: true,
                    child: Text(
                      log.isEmpty ? 'Sem eventos ainda.' : log,
                      style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class ControlPage extends StatefulWidget {
  const ControlPage({super.key});

  @override
  State<ControlPage> createState() => _ControlPageState();
}

class _ControlPageState extends State<ControlPage> {
  final FlutterBluetoothSerial _bluetooth = FlutterBluetoothSerial.instance;
  BluetoothConnection? _connection;

  BluetoothState _adapterState = BluetoothState.UNKNOWN;
  List<BluetoothDevice> _bondedDevices = <BluetoothDevice>[];
  BluetoothDevice? _selectedDevice;

  bool _isConnecting = false;
  bool _autoReconnect = true;

  StreamSubscription<BluetoothState>? _btStateSub;
  StreamSubscription<Uint8List>? _rxSub;

  // Escala do app: 0.00 -> 10.00 com passo 0.25
  static const double _spinMin = 0.0;
  static const double _spinMax = 10.0;
  static const double _spinStep = 0.25;

  double _topSpin = 0.0;   // FIX: inicia em 0
  double _backSpin = 0.0;  // FIX: inicia em 0
  int _reservoirPulse = 1200;
  bool _reservoirOn = false;
  int _angle = 90;
  bool _oscillating = false;
  double _oscillationFreq = 0.34;

  // rx buffer
  String _rxBuffer = '';

  // Reservatório (ajuste local para UI; firmware manda telemetria *P..%*)
  static const int _reservoirPulseMin = 1000; // rápido
  static const int _reservoirPulseMax = 1400; // lento
  static const int _reservoirPulseStep = 40;  // passo = 10% da faixa (400us)

  // Oscilação (percentual 0-100, passo 10; 10% = 0.20 Hz, 100% = 0.80 Hz)
  static const double _oscMin = 0.20;
  static const double _oscMax = 0.80;
  static const int _oscStepPct = 10;
  DateTime? _lastOscChangeAt;
  int? _lastOscTargetPct;

  // Ângulo (UI; firmware manda telemetria *Q..*)
  static const int _angleLimitMin = 60;
  static const int _angleLimitMax = 120;
  static const int _angleStep = 2;

  // Range atual de oscilação (iniciado com limites padrão)
  int _oscMinAngle = 75;
  int _oscMaxAngle = 105;

  double _lastTopSpin = 0.0;
  double _lastBackSpin = 0.0;

  // Pequena janela para ignorar telemetria “atrasada” logo após um toque local
  DateTime? _lastTopSpinChangeAt;
  DateTime? _lastBackSpinChangeAt;
  static const _telemetryGrace = Duration(milliseconds: 700); // mantém

  DateTime? _lastReservoirChangeAt; // <-- novo
  int? _lastReservoirTargetPct;     // <-- novo

  // Simplificado: só arredonda e limita
  double _sanitizeSpinUpdate(double prev, double incoming) {
    return _clamp(_roundToStep(incoming, _spinStep), _spinMin, _spinMax);
  }

  @override
  void initState() {
    super.initState();
    _initBluetooth();

    // Mantém UI sincronizada com liga/desliga do adaptador
    _btStateSub = _bluetooth.onStateChanged().listen((state) {
      if (!mounted) return;
      setState(() => _adapterState = state);

      // Se o BT desligar, derruba conexão local e limpa status
      if (state == BluetoothState.STATE_OFF) {
        _disconnect();
      }
    });
  }

  Timer? _syncTimer; // <-- adiciona

  void _scheduleSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer(const Duration(milliseconds: 120), () => _sendCommand('?'));
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _btStateSub?.cancel();
    _rxSub?.cancel();
    _connection?.dispose();
    _connection = null;
    super.dispose();
  }

  bool get _isConnected => _connection?.isConnected ?? false;

  Future<void> _initBluetooth() async {
    try {
      final state = await _bluetooth.state;
      final devices = await _bluetooth.getBondedDevices();

      if (!mounted) return;
      setState(() {
        _adapterState = state;
        _bondedDevices = devices;
        _selectedDevice = devices.isNotEmpty ? devices.first : null;
      });
    } catch (e) {
      _appendLog('Falha ao inicializar Bluetooth: $e');
    }
  }

  Future<void> _refreshBonded() async {
    try {
      final devices = await _bluetooth.getBondedDevices();
      if (!mounted) return;
      setState(() {
        _bondedDevices = devices;
        if (devices.where((d) => d.address == _selectedDevice?.address).isEmpty) {
          _selectedDevice = devices.isNotEmpty ? devices.first : null;
        }
      });
    } catch (e) {
      _appendLog('Falha ao atualizar pareados: $e');
    }
  }

  double _roundToStep(double value, double step) => (value / step).round() * step;

  double _pwmToLevel(int pwm) {
    // compat opcional se algum firmware antigo ainda mandar PWM:
    // agora: 0..60 -> 0..10
    const pwmMin = 0.0;
    const pwmMax = 60.0;
    const levelMin = _spinMin; // 0.0
    const levelMax = _spinMax; // 10.0
    final clamped = pwm.clamp(pwmMin.toInt(), pwmMax.toInt()).toDouble();
    final t = (clamped - pwmMin) / (pwmMax - pwmMin); // 0..1
    final level = levelMin + t * (levelMax - levelMin);
    return _clamp(_roundToStep(level, _spinStep), 0.0, _spinMax);
  }

  void _handleTelemetryLine(String rawLine) {
    final line = rawLine.trim();
    if (line.isEmpty) return;

    // Oscilação (estado): *S0* / *S1*
    final mOscState = RegExp(r'^\*S([01])\*$').firstMatch(line);
    if (mOscState != null) {
      final v = mOscState.group(1) == '1';
      setState(() => _oscillating = v);
      return;
    }

    // TopSpin: *N<level>*
    final mTop = RegExp(r'^\*N([0-9]+(?:\.[0-9]+)?)\*$').firstMatch(line);
    if (mTop != null) {
      final v = double.tryParse(mTop.group(1)!);
      if (v != null) {
        final normalized = (v > _spinMax)
            ? _pwmToLevel(v.round())
            : _clamp(_roundToStep(v, _spinStep), 0.0, _spinMax);

        // Se acabamos de apertar o botão e a telemetria diverge mais de 1 passo, ignora
        final recentlyChanged = _lastTopSpinChangeAt != null &&
            DateTime.now().difference(_lastTopSpinChangeAt!) <= _telemetryGrace;
        final delta = (normalized - _topSpin).abs();
        if (recentlyChanged && delta > _spinStep + 1e-6) {
          return;
        }

        setState(() {
          _topSpin = _sanitizeSpinUpdate(_lastTopSpin, normalized);
          _lastTopSpin = _topSpin;
        });
      }
      return;
    }

    // BackSpin: *O<level>*
    final mBack = RegExp(r'^\*O([0-9]+(?:\.[0-9]+)?)\*$').firstMatch(line);
    if (mBack != null) {
      final v = double.tryParse(mBack.group(1)!);
      if (v != null) {
        final normalized = (v > _spinMax)
            ? _pwmToLevel(v.round())
            : _clamp(_roundToStep(v, _spinStep), 0.0, _spinMax);

        final recentlyChanged = _lastBackSpinChangeAt != null &&
            DateTime.now().difference(_lastBackSpinChangeAt!) <= _telemetryGrace;
        final delta = (normalized - _backSpin).abs();
        if (recentlyChanged && delta > _spinStep + 1e-6) {
          return;
        }

        setState(() {
          _backSpin = _sanitizeSpinUpdate(_lastBackSpin, normalized);
          _lastBackSpin = _backSpin;
        });
      }
      return;
    }

    // Ângulo: *Q<angulo>*  (ex: *Q90*)
    final mAngle = RegExp(r'^\*Q([0-9]{1,3})\*$').firstMatch(line);
    if (mAngle != null) {
      final v = int.tryParse(mAngle.group(1)!);
      if (v != null) setState(() => _angle = v);
      return;
    }

    // Reservatório (%): *P<percent>%* (ex: *P80%*), ou *P0%* (off)
    final mRes = RegExp(r'^\*P([0-9]{1,3})%\*$').firstMatch(line);
    if (mRes != null) {
      final p = int.tryParse(mRes.group(1)!);
      if (p != null) {
        final percent = p.clamp(0, 100);
        final percentRounded = ((percent + 5) / 10).floor() * 10;

        final recentlyChanged = _lastReservoirChangeAt != null &&
            DateTime.now().difference(_lastReservoirChangeAt!) <= _telemetryGrace;

        if (recentlyChanged &&
            _lastReservoirTargetPct != null &&
            percentRounded != _lastReservoirTargetPct) {
          return;
        }

        setState(() {
          _reservoirOn = percentRounded > 0;
          if (_reservoirOn) {
            final pctSafe = percentRounded.clamp(10, 100); // mínimo 10% ligado
            final t = pctSafe / 100.0;
            final pulso = _reservoirPulseMax - t * (_reservoirPulseMax - _reservoirPulseMin);
            _reservoirPulse = pulso.round().clamp(_reservoirPulseMin, _reservoirPulseMax);
          } else {
            _reservoirPulse = 1500; // parado
          }
        });
      }
      return;
    }

    // Oscilação (%): *R<percent>%* (ex: *R40%* ou *R0%* desligado)
    final mOsc = RegExp(r'^\*R([0-9]{1,3})%\*$').firstMatch(line);
    if (mOsc != null) {
      final p = int.tryParse(mOsc.group(1)!);
      if (p != null) {
        final percent = p.clamp(0, 100);
        final percentRounded = ((percent + 5) / 10).floor() * 10;

        final recentlyChanged = _lastOscChangeAt != null &&
            DateTime.now().difference(_lastOscChangeAt!) <= _telemetryGrace;

        if (recentlyChanged &&
            _lastOscTargetPct != null &&
            percentRounded != _lastOscTargetPct) {
          return;
        }

        setState(() {
          _oscillating = percentRounded > 0 ? _oscillating : false;
          if (percentRounded > 0) {
            final pctSafe = percentRounded.clamp(10, 100);
            final t = (pctSafe - 10) / 90.0;
            _oscillationFreq = _oscMin + t * (_oscMax - _oscMin);
          } else {
            _oscillationFreq = _oscMin; // padrão ao religar
          }
        });
      }
      return;
    }

    // Range da oscilação: *W<min>,<max>*
    final mOscRange = RegExp(r'^\*W([0-9]{1,3}),([0-9]{1,3})\*$').firstMatch(line);
    if (mOscRange != null) {
      final minA = int.tryParse(mOscRange.group(1)!);
      final maxA = int.tryParse(mOscRange.group(2)!);
      if (minA != null && maxA != null) {
        setState(() {
          _oscMinAngle = minA;
          _oscMaxAngle = maxA;
        });
      }
      return;
    }

    _appendLog('Arduino -> $line');
  }

  Future<void> _connect() async {
    if (_selectedDevice == null || _isConnecting || _isConnected) return;

    if (_adapterState == BluetoothState.STATE_OFF) {
      _appendLog('Bluetooth do celular/PC está desligado.');
      return;
    }

    setState(() => _isConnecting = true);
    try {
      final conn = await BluetoothConnection.toAddress(_selectedDevice!.address);
      if (!mounted) return;

      setState(() {
        _connection = conn;
        _isConnecting = false;
        _appendLog('Conectado a ${_selectedDevice!.name ?? _selectedDevice!.address}');
      });

      _rxSub?.cancel();
      _rxSub = _connection!.input?.listen((data) {
        final chunk = utf8.decode(data, allowMalformed: true);
        _rxBuffer += chunk;

        while (true) {
          final idx = _rxBuffer.indexOf('\n');
          if (idx < 0) break;
          final line = _rxBuffer.substring(0, idx);
          _rxBuffer = _rxBuffer.substring(idx + 1);
          _handleTelemetryLine(line);
        }
      });

      _rxSub?.onDone(() {
        if (!mounted) return;
        setState(() => _connection = null);

        if (_autoReconnect && _selectedDevice != null) {
          _appendLog('Conexão perdida. Tentando reconectar...');
          _connect();
        } else {
          _appendLog('Conexão encerrada.');
        }
      });

      // <-- Solicita estado completo ao conectar
      _sendCommand('?');

    } catch (e) {
      _appendLog('Falha na conexão: $e');
      if (mounted) setState(() => _isConnecting = false);
    }
  }

  Future<void> _disconnect() async {
    _rxSub?.cancel();
    _rxSub = null;

    try {
      await _connection?.close();
    } catch (_) {
      // ignora
    }

    if (!mounted) return;
    setState(() => _connection = null);
  }

  Future<void> _sendCommand(String command) async {
    if (!_isConnected) {
      _appendLog('Envio cancelado, não conectado.');
      return;
    }
    try {
      // IMPORTANTE: sem '\n' porque o firmware lê 1 char por vez (evita "comando fantasma" '\n')
      final bytes = Uint8List.fromList(utf8.encode(command));
      _connection!.output.add(bytes);
      await _connection!.output.allSent;
      _appendLog('App -> $command');
    } catch (e) {
      _appendLog('Erro ao enviar: $e');
    }
  }

  void _appendLog(String text) {
    final now = TimeOfDay.now();
    final stamp = '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
    if (!mounted) return;
    LogStore.prepend('$stamp  $text');
  }

  // clamp tipado (corrige o retorno num do clamp())
  double _clamp(double value, double min, double max) => value.clamp(min, max).toDouble();
  int _clampInt(int value, int min, int max) => value.clamp(min, max).toInt();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF0b1020), Color(0xFF0f1b2e)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                const SizedBox(height: 12),
                _buildConnectionCard(),
                const SizedBox(height: 12),
                _buildControlsGrid(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        const AppIcon(size: 34),
        const SizedBox(width: 8),
        Text('STTRobot', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: Colors.white)),
        const Spacer(),
        _statusChip(),
      ],
    );
  }

  Widget _statusChip() {
    Color color;
    String text;
    if (_isConnected) {
      color = const Color(0xFF17c3b2);
      text = 'Conectado';
    } else if (_isConnecting) {
      color = const Color(0xFFff9f1c);
      text = 'Conectando...';
    } else {
      color = Colors.redAccent;
      text = 'Desconectado';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        // withValues() dá erro em muitas versões do Flutter/Dart -> usa withOpacity()
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Text(text),
        ],
      ),
    );
  }

  Widget _buildConnectionCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.bluetooth, color: Color(0xFF17c3b2)),
                const SizedBox(width: 8),
                Text('Conexão Bluetooth', style: Theme.of(context).textTheme.headlineSmall),
                const Spacer(),
                Switch(
                  value: _autoReconnect,
                  onChanged: (v) => setState(() => _autoReconnect = v),
                  activeThumbColor: const Color(0xFFff9f1c),
                ),
                const Text('Auto-reconectar'),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 260,
                  child: DropdownButtonFormField<BluetoothDevice>(
                    decoration: const InputDecoration(labelText: 'Dispositivo pareado'),
                    dropdownColor: const Color(0xFF0f1624),
                    initialValue: _selectedDevice,
                    items: _bondedDevices
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(d.name ?? d.address, overflow: TextOverflow.ellipsis),
                          ),
                        )
                        .toList(),
                    onChanged: (device) => setState(() => _selectedDevice = device),
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _refreshBonded,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Atualizar pareados'),
                ),

                // Usa o padrão do tema (escuro + texto branco)
                ElevatedButton.icon(
                  onPressed: () async {
                    if (_adapterState == BluetoothState.STATE_OFF) {
                      await _bluetooth.requestEnable();
                    } else {
                      await _bluetooth.requestDisable();
                    }
                  },
                  icon: Icon(_adapterState == BluetoothState.STATE_OFF ? Icons.toggle_on : Icons.toggle_off),
                  label: Text(_adapterState == BluetoothState.STATE_OFF ? 'Ligar BT' : 'Desligar BT'),
                ),

                // Override só onde precisa (verde/ vermelho)
                ElevatedButton.icon(
                  onPressed: _isConnected ? _disconnect : _connect,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _isConnected ? Colors.redAccent : const Color(0xFF17c3b2),
                    foregroundColor: _isConnected ? Colors.white : Colors.black, // verde -> preto (legível)
                  ),
                  icon: Icon(_isConnected ? Icons.link_off : Icons.link),
                  label: Text(_isConnected ? 'Desconectar' : (_isConnecting ? 'Conectando...' : 'Conectar')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlsGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 640;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(width: isWide ? constraints.maxWidth / 2 - 6 : constraints.maxWidth, child: _controlCard('Topspin', _topSpin, _changeTopSpin)),
            SizedBox(width: isWide ? constraints.maxWidth / 2 - 6 : constraints.maxWidth, child: _controlCard('Backspin', _backSpin, _changeBackSpin)),
            SizedBox(width: isWide ? constraints.maxWidth / 2 - 6 : constraints.maxWidth, child: _reservoirCard()),
            SizedBox(width: isWide ? constraints.maxWidth / 2 - 6 : constraints.maxWidth, child: _angleOscillationCard()),
            SizedBox(width: constraints.maxWidth, child: _emergencyCard()),
          ],
        );
      },
    );
  }

  Widget _controlCard(String title, double value, void Function(bool) onChange) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title.toUpperCase(), style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.redAccent)),
            const SizedBox(height: 12),
            Row(
              children: [
                _circleButton(Icons.keyboard_arrow_up, () => onChange(true)),
                Expanded(
                  child: Center(
                    // FIX: passo 0.25 precisa de 2 casas decimais para não arredondar errado
                    child: Text(value.toStringAsFixed(2), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_down, () => onChange(false)),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                '${_spinMin.toStringAsFixed(2)}-${_spinMax.toStringAsFixed(2)} / ${_spinStep.toStringAsFixed(2)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }

  int get _reservoirPercent {
    if (!_reservoirOn) return 0;
    final range = (_reservoirPulseMax - _reservoirPulseMin).toDouble(); // 400
    final t = (_reservoirPulseMax - _reservoirPulse) / range; // 0->1
    final pct = (t * 100).round();
    // passo 10, mínimo 10% se ligado
    final snapped = ((pct + 5) / 10).floor() * 10;
    return snapped.clamp(10, 100);
  }

  Widget _reservoirCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Reservatório', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: const Color(0xFFff9f1c))),
                const Spacer(),
                Switch(
                  value: _reservoirOn,
                  onChanged: (_) => _toggleReservoir(),
                  activeThumbColor: const Color(0xFF17c3b2),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                _circleButton(Icons.keyboard_arrow_up, () => _changeReservoirSpeed(true)),
                Expanded(
                  child: Column(
                    children: [
                      Text('Velocidade', style: Theme.of(context).textTheme.bodyMedium),
                      Text('$_reservoirPercent %', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_down, () => _changeReservoirSpeed(false)),
              ],
            ),
            const SizedBox(height: 6),
            Center(
              child: Text('0-100 / 10', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
            ),
          ],
        ),
      ),
    );
  }

  int get _oscillationPercent {
    if (!_oscillating) return 0;
    final t = (_oscillationFreq - _oscMin) / (_oscMax - _oscMin); // 0..1
    final pct = (10 + t * 90).round();
    final snapped = ((pct + 5) / 10).floor() * 10;
    return snapped.clamp(10, 100);
  }

  Widget _angleOscillationCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Angulação', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.blueAccent)),
            const SizedBox(height: 12),
            Row(
              children: [
                _circleButton(Icons.keyboard_arrow_left, () => _changeAngle(true), enabled: !_oscillating),
                Expanded(
                  child: Column(
                    children: [
                      Text('$_angle°', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                      Text('60° - 120°', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_right, () => _changeAngle(false), enabled: !_oscillating),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                Text('Oscilação', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.purpleAccent)),
                const Spacer(),
                Switch(
                  value: _oscillating,
                  onChanged: (_) => _toggleOscillation(),
                  activeThumbColor: const Color(0xFFff9f1c),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                _circleButton(Icons.keyboard_arrow_up, () => _changeOscillationFreq(true)),
                Expanded(
                  child: Column(
                    children: [
                      Text('Velocidade', style: Theme.of(context).textTheme.bodyMedium),
                      Text('$_oscillationPercent %', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      Text('0-100 / 10', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_down, () => _changeOscillationFreq(false)),
              ],
            ),
            const SizedBox(height: 10),
            Center(
              child: Column(
                children: [
                  Text('Range', style: Theme.of(context).textTheme.bodyMedium),
                  Text('$_oscMinAngle° - $_oscMaxAngle°', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _circleButton(Icons.remove, () => _changeOscRange(isMin: true, increase: false), padding: 8, iconSize: 20),
                      _circleButton(Icons.add, () => _changeOscRange(isMin: true, increase: true), padding: 8, iconSize: 20),
                      const SizedBox(width: 12),
                      _circleButton(Icons.remove, () => _changeOscRange(isMin: false, increase: false), padding: 8, iconSize: 20),
                      _circleButton(Icons.add, () => _changeOscRange(isMin: false, increase: true), padding: 8, iconSize: 20),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _emergencyCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Emergência', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.redAccent)),
                  const SizedBox(height: 6),
                  Text('Corta motores, para reservatório e zera oscilações.', style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
            ElevatedButton(
              onPressed: _emergencyStop,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.redAccent,
                foregroundColor: Colors.white, // garante contraste
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              ),
              child: const Text('STOP', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback onTap, {bool enabled = true, double padding = 10, double iconSize = 26}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: const Color(0xFF24344d).withOpacity(enabled ? 1.0 : 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: Icon(icon, size: iconSize, color: Colors.white.withOpacity(enabled ? 1.0 : 0.45)),
          ),
        ),
      ),
    );
  }

  // ====== Handlers ======

  void _changeTopSpin(bool increase) {
    setState(() {
      if (increase) {
        _topSpin = _clamp(_topSpin + _spinStep, _spinMin, _spinMax);
      } else {
        _topSpin = _clamp(_topSpin - _spinStep, _spinMin, _spinMax);
      }
      _topSpin = _roundToStep(_topSpin, _spinStep);
      _lastTopSpin = _topSpin;
      _lastTopSpinChangeAt = DateTime.now();
    });
    _sendCommand(increase ? 'A' : 'B');
    _scheduleSync(); // <-- força sincronização
  }

  void _changeBackSpin(bool increase) {
    setState(() {
      if (increase) {
        _backSpin = _clamp(_backSpin + _spinStep, _spinMin, _spinMax);
      } else {
        _backSpin = _clamp(_backSpin - _spinStep, _spinMin, _spinMax);
      }
      _backSpin = _roundToStep(_backSpin, _spinStep);
      _lastBackSpin = _backSpin;
      _lastBackSpinChangeAt = DateTime.now();
    });
    _sendCommand(increase ? 'Z' : 'D');
    _scheduleSync(); // <-- força sincronização
  }

  void _toggleReservoir() {
    // Firmware: E = liga/desliga reservatório
    setState(() => _reservoirOn = !_reservoirOn);
    _sendCommand('E');
  }

  void _changeReservoirSpeed(bool faster) {
    // Se estiver desligado no toggle, não faz nada
    if (!_reservoirOn) return;

    // faster = mais rápido -> pulso menor
    final delta = faster ? -_reservoirPulseStep : _reservoirPulseStep;
    setState(() {
      _reservoirPulse = _clampInt(_reservoirPulse + delta, _reservoirPulseMin, _reservoirPulseMax);

      // Garante mínimo 10% (pulsoMax - 10% da faixa)
      final minPulseOn = _reservoirPulseMax - (_reservoirPulseMax - _reservoirPulseMin) ~/ 10; // 40us
      _reservoirPulse = _clampInt(_reservoirPulse, _reservoirPulseMin, minPulseOn);

      _lastReservoirChangeAt = DateTime.now();
      _lastReservoirTargetPct = _reservoirPercent; // alvo em passo 10
    });
    _sendCommand(faster ? 'F' : 'G');
    _scheduleSync(); // igual aos spins
  }

  void _changeAngle(bool left) {
    if (_oscillating) return;
    setState(() {
      if (left) {
        _angle = _clampInt(_angle + _angleStep, _angleLimitMin, _angleLimitMax);
      } else {
        _angle = _clampInt(_angle - _angleStep, _angleLimitMin, _angleLimitMax);
      }
    });
    _sendCommand(left ? 'J' : 'I');
  }

  void _toggleOscillation() {
    setState(() => _oscillating = !_oscillating);
    _sendCommand('K');
  }

  void _changeOscillationFreq(bool increase) {
    if (!_oscillating) return; // botões só funcionam com toggle ligado

    final currentPct = _oscillationPercent;
    final nextPct = _clampInt(
      currentPct + (increase ? _oscStepPct : -_oscStepPct),
      10,
      100,
    );
    final t = (nextPct - 10) / 90.0;
    final nextFreq = _oscMin + t * (_oscMax - _oscMin);

    setState(() {
      _oscillationFreq = double.parse(nextFreq.toStringAsFixed(2));
      _lastOscChangeAt = DateTime.now();
      _lastOscTargetPct = nextPct;
    });

    _sendCommand(increase ? 'L' : 'M');
    _scheduleSync();
  }

  void _changeOscRange({required bool isMin, required bool increase}) {
    // comandos: u (min-), v (min+), w (max+), x (max-)
    String cmd;
    if (isMin && !increase) {
      cmd = 'u';
    } else if (isMin && increase) cmd = 'v';
    else if (!isMin && increase) cmd = 'w';
    else cmd = 'x';
    _sendCommand(cmd);
    _scheduleSync();
  }

  void _emergencyStop() {
    // Firmware: H = parada de emergência (e deve reenviar telemetria)
    setState(() {
      _topSpin = 0.0;
      _backSpin = 0.0;
      _reservoirOn = false;
      _angle = 90;
      _oscillating = false;
      // mantém _reservoirPulse como está (telemetria deve corrigir)
    });

    _sendCommand('H');
  }
}
