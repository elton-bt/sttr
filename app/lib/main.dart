import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

void main() {
  runApp(const PingPongBotApp());
}

class PingPongBotApp extends StatelessWidget {
  const PingPongBotApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'NSTTR Bot',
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
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
      home: const ControlPage(),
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
  StreamSubscription<BluetoothState>? _stateSubscription;
  BluetoothState _adapterState = BluetoothState.UNKNOWN;
  List<BluetoothDevice> _bondedDevices = [];
  BluetoothDevice? _selectedDevice;
  bool _isConnecting = false;
  bool _autoReconnect = true;
  String _log = '';

  double _topSpin = 20;
  double _backSpin = 20;
  int _reservoirPulse = 1200;
  bool _reservoirOn = false;
  int _angle = 90;
  bool _oscillating = false;
  double _oscillationFreq = 0.34;

  @override
  void initState() {
    super.initState();
    _initBluetooth();
  }

  @override
  void dispose() {
    _stateSubscription?.cancel();
    _connection?.dispose();
    super.dispose();
  }

  // Considera conectado se a conexão existe; alguns firmwares não atualizam isConnected corretamente.
  bool get _isConnected => _connection != null;

  Future<void> _initBluetooth() async {
    final state = await _bluetooth.state;
    final devices = await _bluetooth.getBondedDevices();

    _stateSubscription = _bluetooth.onStateChanged().listen((event) {
      setState(() => _adapterState = event);
      if (event == BluetoothState.STATE_OFF) {
        _disconnect();
      }
    });

    setState(() {
      _adapterState = state;
      _bondedDevices = devices;
      _selectedDevice = devices.isNotEmpty ? devices.first : null;
    });
  }

  Future<void> _refreshBonded() async {
    final devices = await _bluetooth.getBondedDevices();
    setState(() {
      _bondedDevices = devices;
      if (devices.where((d) => d.address == _selectedDevice?.address).isEmpty) {
        _selectedDevice = devices.isNotEmpty ? devices.first : null;
      }
    });
  }

  Future<void> _connect() async {
    if (_selectedDevice == null || _isConnecting || _isConnected) return;
    setState(() => _isConnecting = true);
    try {
      final conn = await BluetoothConnection.toAddress(_selectedDevice!.address);
      setState(() {
        _connection = conn;
        _isConnecting = false;
        _appendLog('Conectado a ${_selectedDevice!.name ?? _selectedDevice!.address}');
      });

      _connection?.input?.listen((data) {
        _appendLog('Arduino -> ${String.fromCharCodes(data)}');
      }).onDone(() {
        if (_autoReconnect && _selectedDevice != null) {
          _appendLog('Conexão perdida. Tentando reconectar...');
          _connection = null;
          _connect();
        } else {
          setState(() => _connection = null);
        }
      });
    } catch (e) {
      _appendLog('Falha na conexão: $e');
      setState(() => _isConnecting = false);
    }
  }

  Future<void> _disconnect() async {
    await _connection?.close();
    setState(() => _connection = null);
  }

  Future<void> _sendCommand(String command) async {
    if (!_isConnected) {
      _appendLog('Envio cancelado, não conectado.');
      return;
    }
    try {
      final bytes = Uint8List.fromList(utf8.encode('$command\n'));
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
    setState(() {
      _log = '$stamp  $text\n$_log';
    });
  }

  void _changeTopSpin(bool increase) {
    setState(() {
      _topSpin = _clamp(_topSpin + (increase ? 2.5 : -2.5), 15, 60);
    });
    _sendCommand(increase ? 'A' : 'B');
  }

  void _changeBackSpin(bool increase) {
    setState(() {
      _backSpin = _clamp(_backSpin + (increase ? 2.5 : -2.5), 15, 60);
    });
    _sendCommand(increase ? 'Z' : 'D');
  }

  void _toggleReservoir() {
    setState(() => _reservoirOn = !_reservoirOn);
    _sendCommand('E');
  }

  void _changeReservoirSpeed(bool increase) {
    setState(() {
      final delta = 50 * (increase ? -1 : 1);
      _reservoirPulse = _clampInt(_reservoirPulse + delta, 1000, 1400);
    });
    _sendCommand(increase ? 'F' : 'G');
  }

  void _changeAngle(bool toLeft) {
    setState(() {
      _angle = _clampInt(_angle + (toLeft ? 2 : -2), 75, 105);
    });
    _sendCommand(toLeft ? 'J' : 'I');
  }

  void _toggleOscillation() {
    setState(() => _oscillating = !_oscillating);
    _sendCommand('K');
  }

  void _changeOscillationFreq(bool increase) {
    setState(() {
      _oscillationFreq = _clamp(_oscillationFreq + (increase ? 0.02 : -0.02), 0.05, 0.8);
    });
    _sendCommand(increase ? 'L' : 'M');
  }

  void _applyPreset(String code, {double? top, double? back, int? angle}) {
    if (top != null || back != null || angle != null) {
      setState(() {
        if (top != null) _topSpin = top;
        if (back != null) _backSpin = back;
        if (angle != null) _angle = angle;
      });
    }
    _sendCommand(code);
  }

  void _emergencyStop() {
    _sendCommand('H');
    setState(() {
      _topSpin = 0;
      _backSpin = 0;
      _reservoirPulse = 1200;
      _reservoirOn = false;
      _angle = 90;
      _oscillating = false;
    });
  }

  double _clamp(double value, double min, double max) => value.clamp(min, max);
  int _clampInt(int value, int min, int max) => value.clamp(min, max);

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
                const SizedBox(height: 12),
                _presetCard(),
                const SizedBox(height: 12),
                _logCard(),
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
        const Icon(Icons.sports_tennis, color: Color(0xFF17c3b2), size: 30),
        const SizedBox(width: 8),
        Text('NSTTR Bot', style: Theme.of(context).textTheme.displaySmall?.copyWith(color: Colors.white)),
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
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color),
      ),
      child: Row(children: [Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)), const SizedBox(width: 8), Text(text)]),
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
                FilledButton.icon(
                  onPressed: _refreshBonded,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Atualizar pareados'),
                ),
                FilledButton.icon(
                  onPressed: _adapterState == BluetoothState.STATE_OFF ? _bluetooth.requestEnable : _bluetooth.requestDisable,
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF24344d)),
                  icon: Icon(_adapterState == BluetoothState.STATE_OFF ? Icons.toggle_on : Icons.toggle_off),
                  label: Text(_adapterState == BluetoothState.STATE_OFF ? 'Ligar BT' : 'Desligar BT'),
                ),
                FilledButton.icon(
                  onPressed: _isConnected ? _disconnect : _connect,
                  style: FilledButton.styleFrom(backgroundColor: _isConnected ? Colors.redAccent : const Color(0xFF17c3b2)),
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
                    child: Text(value.toStringAsFixed(1), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_down, () => onChange(false)),
              ],
            ),
            const SizedBox(height: 6),
            Text('Faixa 15-60 / passo 2.5', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
          ],
        ),
      ),
    );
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
                      Text('Pulso', style: Theme.of(context).textTheme.bodyMedium),
                      Text('$_reservoirPulse µs', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_down, () => _changeReservoirSpeed(false)),
              ],
            ),
            const SizedBox(height: 6),
            Text('1000 = rápido, 1400 = lento', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
          ],
        ),
      ),
    );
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
                _circleButton(Icons.keyboard_arrow_left, () => _changeAngle(true)),
                Expanded(
                  child: Column(
                    children: [
                      Text('$_angle°', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                      Text('75° - 105°', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_right, () => _changeAngle(false)),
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
                      Text('${_oscillationFreq.toStringAsFixed(2)} Hz', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                      Text('0.05 - 0.80 Hz', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70)),
                    ],
                  ),
                ),
                _circleButton(Icons.keyboard_arrow_down, () => _changeOscillationFreq(false)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetButton(String label, String code, {double? top, double? back, int? angle}) {
    return SizedBox(
      width: 64,
      child: FilledButton(
        onPressed: () => _applyPreset(code, top: top, back: back, angle: angle),
        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF24344d), padding: const EdgeInsets.symmetric(vertical: 12)),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }

  Widget _presetCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Presets de mesa', style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.tealAccent)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _presetButton('P1', 'T', top: 50, back: 50, angle: 105),
                _presetButton('P2', 'V', top: 45, back: 45, angle: 90),
                _presetButton('P3', 'X', top: 50, back: 50, angle: 75),
                _presetButton('P4', '4', top: 80, back: 80, angle: 105),
                _presetButton('P5', 'Y', top: 75, back: 75, angle: 90),
                _presetButton('P6', '6', top: 80, back: 80, angle: 75),
                _presetButton('P7', '7', top: 120, back: 120, angle: 105),
                _presetButton('P8', '8', top: 115, back: 115, angle: 90),
                _presetButton('P9', '9', top: 120, back: 120, angle: 75),
              ],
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
            FilledButton(
              onPressed: _emergencyStop,
              style: FilledButton.styleFrom(backgroundColor: Colors.redAccent, padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16)),
              child: const Text('STOP', style: TextStyle(fontSize: 16)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _logCard() {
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
                  onPressed: () => setState(() => _log = ''),
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Limpar log',
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              constraints: const BoxConstraints(minHeight: 120, maxHeight: 200),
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
                  _log.isEmpty ? 'Sem eventos ainda.' : _log,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _circleButton(IconData icon, VoidCallback onTap) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      child: Material(
        color: const Color(0xFF24344d),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, size: 26, color: Colors.white),
          ),
        ),
      ),
    );
  }
}
