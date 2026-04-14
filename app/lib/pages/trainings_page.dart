import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/command_bus.dart';
import '../widgets/app_icon.dart';

const Map<String, int> _combinedModeByName = {
  'Drive(F)Drive(B)': 1,
  'Drive(F)Drive(C)': 2,
  'Drive(C)Drive(B)': 3,
  'Drive(F)Drive(C)Drive(B)': 4,
  'Drive(B)Drive(B)Drive(C)': 5,
  'Drive(B)Drive(B)Drive(F)': 6,
  'Drive aleatório': 7,
  'Tudo aleatório': 7,

  // Novos combinados com mudança de spin/velocidade entre bolas.
  // Obs: o modo define apenas a sequência de posições (F/C/B). Os spins por bola
  // são enviados pelo app via comando V...; no start do drill.
  'Push(F)Drive(F)': 8,
  'Push(B)Loop(B)': 9,
  'Push(B)Loop(F)': 10,
  // Padrão F,B (já existe no modo 1)
  'Push(F)Loop(B)': 1,
  'Loop(F)Drive(B)': 1,
  'Push(B)Loop(F)Drive(B)': 11,
  'Loop(F)Drive(F)Drive(B)': 12,
};

bool _isCombinedDrillName(String name) => _combinedModeByName.containsKey(name);

const String _trainingPrefsKeyPrefix = 'sttr.training.';
const int _trainingPrefsSchemaVersion = 1;

String _trainingPrefsKeyForName(String name) {
  return '$_trainingPrefsKeyPrefix${Uri.encodeComponent(name)}';
}

class _BallConfig {
  const _BallConfig({required this.topSpin, required this.backSpin});

  final double topSpin;
  final double backSpin;

  _BallConfig copyWith({double? topSpin, double? backSpin}) {
    return _BallConfig(
      topSpin: topSpin ?? this.topSpin,
      backSpin: backSpin ?? this.backSpin,
    );
  }
}

abstract class _TrainingConfig {
  const _TrainingConfig();

  int get reservoirPct;
  int get oscFreqPct;
  int get oscMinAngle;
  int get oscMaxAngle;

  List<_BallConfig> get balls;

  _TrainingConfig copyWith({
    List<_BallConfig>? balls,
    int? reservoirPct,
    int? oscFreqPct,
    int? oscMinAngle,
    int? oscMaxAngle,
  });
}

class _SingleTrainingConfig extends _TrainingConfig {
  const _SingleTrainingConfig({
    required this.ball,
    required this.reservoirPct,
    required this.oscFreqPct,
    required this.oscMinAngle,
    required this.oscMaxAngle,
  });

  final _BallConfig ball;

  @override
  final int reservoirPct;
  @override
  final int oscFreqPct;
  @override
  final int oscMinAngle;
  @override
  final int oscMaxAngle;

  @override
  List<_BallConfig> get balls => [ball];

  @override
  _SingleTrainingConfig copyWith({
    List<_BallConfig>? balls,
    int? reservoirPct,
    int? oscFreqPct,
    int? oscMinAngle,
    int? oscMaxAngle,
  }) {
    final nextBall = (balls != null && balls.isNotEmpty) ? balls.first : ball;
    return _SingleTrainingConfig(
      ball: nextBall,
      reservoirPct: reservoirPct ?? this.reservoirPct,
      oscFreqPct: oscFreqPct ?? this.oscFreqPct,
      oscMinAngle: oscMinAngle ?? this.oscMinAngle,
      oscMaxAngle: oscMaxAngle ?? this.oscMaxAngle,
    );
  }
}

class _MultiTrainingConfig extends _TrainingConfig {
  const _MultiTrainingConfig({
    required this.balls,
    required this.reservoirPct,
    required this.oscFreqPct,
    required this.oscMinAngle,
    required this.oscMaxAngle,
  });

  @override
  final List<_BallConfig> balls;

  @override
  final int reservoirPct;
  @override
  final int oscFreqPct;
  @override
  final int oscMinAngle;
  @override
  final int oscMaxAngle;

  @override
  _MultiTrainingConfig copyWith({
    List<_BallConfig>? balls,
    int? reservoirPct,
    int? oscFreqPct,
    int? oscMinAngle,
    int? oscMaxAngle,
  }) {
    return _MultiTrainingConfig(
      balls: balls ?? this.balls,
      reservoirPct: reservoirPct ?? this.reservoirPct,
      oscFreqPct: oscFreqPct ?? this.oscFreqPct,
      oscMinAngle: oscMinAngle ?? this.oscMinAngle,
      oscMaxAngle: oscMaxAngle ?? this.oscMaxAngle,
    );
  }
}


class TrainingsPage extends StatefulWidget {
  const TrainingsPage({super.key});

  @override
  State<TrainingsPage> createState() => _TrainingsPageState();
}

class _TrainingsPageState extends State<TrainingsPage>
    with AutomaticKeepAliveClientMixin {
  final _cmdBus = CommandBus.instance;
  late final ValueNotifier<RepsProgress> _repsNotifier = _cmdBus.repsProgress;
  static const _BallConfig _driveBall = _BallConfig(
    topSpin: 2.75,
    backSpin: 2.75,
  );
  static const _BallConfig _loopBall = _BallConfig(
    topSpin: 3.50,
    backSpin: 2.25,
  );
  static const _BallConfig _pushBall = _BallConfig(
    topSpin: 1.00,
    backSpin: 2.50,
  );

  final Map<String, _TrainingConfig> _drills = {
    'Drive': const _SingleTrainingConfig(
      // Motores FK-130 são bem fortes: níveis moderados evitam "atravessar" a mesa.
      // Drive: bola mais "reta" (top/back próximos) e sem oscilação por padrão.
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Loop': const _SingleTrainingConfig(
      // Loop: mais topspin (top > back).
      ball: _loopBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Push': const _SingleTrainingConfig(
      // Push: mais backspin (back > top) e menor potência de lançamento.
      ball: _pushBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),

    // Combinados 
    'Drive(F)Drive(B)': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Drive(F)Drive(C)': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Drive(C)Drive(B)': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Drive(F)Drive(C)Drive(B)': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Drive(B)Drive(B)Drive(C)': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Drive(B)Drive(B)Drive(F)': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Drive aleatório': const _SingleTrainingConfig(
      ball: _driveBall,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),

    'Tudo aleatório': const _MultiTrainingConfig(
      // 3 presets (Drive/Loop/Push) para o firmware sortear o spin a cada bola.
      balls: [_driveBall, _loopBall, _pushBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),

    // ===== Novos combinados com 2 ou 3 bolas e mudança de spin =====
    'Push(F)Drive(F)': const _MultiTrainingConfig(
      balls: [_pushBall, _driveBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Push(B)Loop(B)': const _MultiTrainingConfig(
      balls: [_pushBall, _loopBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Push(B)Loop(F)': const _MultiTrainingConfig(
      balls: [_pushBall, _loopBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Push(F)Loop(B)': const _MultiTrainingConfig(
      balls: [_pushBall, _loopBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Loop(F)Drive(B)': const _MultiTrainingConfig(
      balls: [_loopBall, _driveBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Push(B)Loop(F)Drive(B)': const _MultiTrainingConfig(
      balls: [_pushBall, _loopBall, _driveBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
    'Loop(F)Drive(F)Drive(B)': const _MultiTrainingConfig(
      balls: [_loopBall, _driveBall, _driveBall],
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 70,
      oscMaxAngle: 110,
    ),
  };

  String _selectedDrill = 'Drive';
  bool useTime = false;
  bool _stopWheelsOnFinish = true;
  bool _multiUser = false;
  Timer? _multiUserRestartTimer;
  static const Duration _reservoirStartDelay = Duration(milliseconds: 3000);
  static const Duration _multiUserGap = Duration(seconds: 7);
  int reps = 10;
  double seconds = 30;
  bool running = false;
  Timer? _stopTimer;
  Timer? _timeUiTimer;
  DateTime? _timeEndsAt;
  double _timeProgress = 0.0; // 0..1
  RepsProgress _repsProgress = const RepsProgress();

  Future<void> _loadPersistedTrainingOverrides() async {
    final prefs = await SharedPreferences.getInstance();

    final updates = <String, _TrainingConfig>{};
    for (final name in _drills.keys) {
      final raw = prefs.getString(_trainingPrefsKeyForName(name));
      if (raw == null || raw.isEmpty) continue;
      final decoded = _trainingConfigFromJsonString(raw);
      if (decoded != null) updates[name] = decoded;
    }

    if (!mounted || updates.isEmpty) return;
    setState(() {
      updates.forEach((name, cfg) {
        _drills[name] = cfg;
      });
    });
  }

  Future<void> _persistTrainingOverride(
    String name,
    _TrainingConfig cfg,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final payload = jsonEncode(_trainingConfigToJson(cfg));
    await prefs.setString(_trainingPrefsKeyForName(name), payload);
  }

  Map<String, Object?> _trainingConfigToJson(_TrainingConfig cfg) {
    return {
      'v': _trainingPrefsSchemaVersion,
      'reservoirPct': cfg.reservoirPct,
      'oscFreqPct': cfg.oscFreqPct,
      'oscMinAngle': cfg.oscMinAngle,
      'oscMaxAngle': cfg.oscMaxAngle,
      'balls': [
        for (final b in cfg.balls)
          {'topSpin': b.topSpin, 'backSpin': b.backSpin},
      ],
    };
  }

  _TrainingConfig? _trainingConfigFromJsonString(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      return _trainingConfigFromJsonMap(decoded);
    } catch (_) {
      return null;
    }
  }

  int _asInt(
    Object? v, {
    required int min,
    required int max,
    required int fallback,
  }) {
    final n = (v is num) ? v.toInt() : int.tryParse(v?.toString() ?? '');
    if (n == null) return fallback;
    return n.clamp(min, max);
  }

  double _asDouble(
    Object? v, {
    required double min,
    required double max,
    required double fallback,
  }) {
    final n = (v is num) ? v.toDouble() : double.tryParse(v?.toString() ?? '');
    if (n == null || n.isNaN) return fallback;
    return n.clamp(min, max);
  }

  double _roundToStep(double v, double step) {
    if (step <= 0) return v;
    return (v / step).round() * step;
  }

  _TrainingConfig? _trainingConfigFromJsonMap(Map decoded) {
    final v = decoded['v'];
    if (v is num && v.toInt() != _trainingPrefsSchemaVersion) {
      // Schema desconhecido: ignora.
      return null;
    }

    final reservoirPct = _asInt(
      decoded['reservoirPct'],
      min: 0,
      max: 100,
      fallback: 10,
    );
    final oscFreqPct = _asInt(
      decoded['oscFreqPct'],
      min: 0,
      max: 100,
      fallback: 0,
    );
    var oscMinAngle = _asInt(
      decoded['oscMinAngle'],
      min: 60,
      max: 116,
      fallback: 70,
    );
    var oscMaxAngle = _asInt(
      decoded['oscMaxAngle'],
      min: 64,
      max: 120,
      fallback: 110,
    );
    if (oscMaxAngle < oscMinAngle + 4) {
      oscMaxAngle = (oscMinAngle + 4).clamp(64, 120);
    }

    final ballsRaw = decoded['balls'];
    if (ballsRaw is! List || ballsRaw.isEmpty) return null;

    final balls = <_BallConfig>[];
    for (final item in ballsRaw) {
      if (item is! Map) continue;
      final top = _roundToStep(
        _asDouble(item['topSpin'], min: 0.0, max: 10.0, fallback: 0.0),
        0.25,
      );
      final back = _roundToStep(
        _asDouble(item['backSpin'], min: 0.0, max: 10.0, fallback: 0.0),
        0.25,
      );
      balls.add(_BallConfig(topSpin: top, backSpin: back));
      if (balls.length >= 3) break;
    }

    if (balls.isEmpty) return null;

    if (balls.length <= 1) {
      return _SingleTrainingConfig(
        ball: balls.first,
        reservoirPct: reservoirPct,
        oscFreqPct: oscFreqPct,
        oscMinAngle: oscMinAngle,
        oscMaxAngle: oscMaxAngle,
      );
    }

    return _MultiTrainingConfig(
      balls: balls,
      reservoirPct: reservoirPct,
      oscFreqPct: oscFreqPct,
      oscMinAngle: oscMinAngle,
      oscMaxAngle: oscMaxAngle,
    );
  }

  @override
  void initState() {
    super.initState();
    _repsProgress = _repsNotifier.value;
    _repsNotifier.addListener(_handleRepsProgress);
    _loadPersistedTrainingOverrides();
  }

  @override
  void dispose() {
    _repsNotifier.removeListener(_handleRepsProgress);
    _stopTimer?.cancel();
    _multiUserRestartTimer?.cancel();
    _timeUiTimer?.cancel();
    super.dispose();
  }

  void _stopTimeUi() {
    _timeUiTimer?.cancel();
    _timeUiTimer = null;
    _timeEndsAt = null;
    _timeProgress = 0.0;
  }

  void _startTimeUi({
    required DateTime startedAt,
    required Duration requested,
  }) {
    _timeUiTimer?.cancel();
    _timeEndsAt = startedAt.add(requested);
    _timeProgress = 0.0;

    _timeUiTimer = Timer.periodic(const Duration(milliseconds: 200), (_) {
      if (!mounted) return;
      final endsAt = _timeEndsAt;
      if (endsAt == null) return;
      final totalMs = requested.inMilliseconds;
      if (totalMs <= 0) return;

      final remaining = endsAt.difference(DateTime.now());
      final elapsedMs = (totalMs - remaining.inMilliseconds).clamp(0, totalMs);
      final next = elapsedMs / totalMs;

      if ((next - _timeProgress).abs() >= 0.01) {
        setState(() => _timeProgress = next);
      }
    });
  }

  void _handleRepsProgress() {
    final progress = _repsNotifier.value;
    if (!mounted) return;
    setState(() {
      _repsProgress = progress;
    });

    if (!useTime && progress.done && running) {
      _stopTimer?.cancel();
      if (_multiUser) {
        _multiUserRestartTimer?.cancel();
        _multiUserRestartTimer = Timer(
          _multiUserGap,
          _restartDrillMultiUser,
        );
      } else {
        setState(() => running = false);
      }
    }
  }

  Future<void> _startDrill() async {
    final startedAt = DateTime.now();
    final drill = _drills[_selectedDrill];
    if (drill == null) return;
    if (!_cmdBus.isConnected) {
      _showToast('Conecte ao robô na Home antes de iniciar.');
      return;
    }

    _stopTimer?.cancel();
    _timeUiTimer?.cancel();

    if (!useTime) {
      _stopTimeUi();
      // Define alvo de repetições no firmware e reseta contagem
      // Envia 2x para aumentar robustez (SoftwareSerial pode perder frames).
      final okTarget = await _cmdBus.sendMany([
        'R$reps;',
        'R$reps;',
      ], gap: const Duration(milliseconds: 60));
      if (!okTarget) {
        _showToast('Falha ao preparar contador de bolas.');
        return;
      }
      _cmdBus.setRepsTarget(reps);
    } else {
      // Envia 2x pelo mesmo motivo.
      await _cmdBus.sendMany(const [
        'R0;',
        'R0;',
      ], gap: const Duration(milliseconds: 60));
      _cmdBus.resetReps();
    }

    // Preferência: desligar rodas ao final do treino.
    await _cmdBus.sendMany([
      'y${_stopWheelsOnFinish ? 1 : 0};',
      'y${_stopWheelsOnFinish ? 1 : 0};',
    ], gap: const Duration(milliseconds: 40));

    final ok = await _applyTrainingConfig(_selectedDrill, drill);
    if (!ok) {
      _showToast('Falha ao enviar comandos. Verifique a conexão.');
      return;
    }

    // Treino combinado: seleciona o modo/padrão no firmware.
    final combinedMode = _combinedModeByName[_selectedDrill] ?? 0;
    // Envia 2x para reduzir chance de perder o frame.
    await _cmdBus.sendMany([
      'T$combinedMode;',
      'T$combinedMode;',
    ], gap: const Duration(milliseconds: 60));

    if (useTime) {
      final requested = Duration(seconds: seconds.round());
      _startTimeUi(startedAt: startedAt, requested: requested);

      final elapsed = DateTime.now().difference(startedAt);
      final remaining = requested - elapsed;

      if (remaining <= Duration.zero) {
        // Se demorou demais para preparar/enviar comandos, para imediatamente.
        scheduleMicrotask(
          _multiUser ? _handleMultiUserTimeEnd : _stopDrill,
        );
      } else {
        _stopTimer = Timer(
          remaining,
          _multiUser ? _handleMultiUserTimeEnd : _stopDrill,
        );
      }
    }

    if (!mounted) return;
    setState(() => running = true);
  }

  Future<void> _stopDrill() async {
    _stopTimer?.cancel();
    _stopTimer = null;
    _multiUserRestartTimer?.cancel();
    _multiUserRestartTimer = null;
    _stopTimeUi();
    // Best-effort: com timeout no CommandBus, não fica preso se o BT travar.
    // Envia redundante (idempotente) para aumentar chance de parar mesmo
    // quando o link estiver instável.
    await _cmdBus.sendMany(const [
      'T0;',
      'T0;',
    ], gap: const Duration(milliseconds: 40));
    if (_stopWheelsOnFinish) {
      await _cmdBus.sendMany(const [
        'H',
        'H',
      ], gap: const Duration(milliseconds: 60));
    } else {
      await _cmdBus.sendMany(const [
        'p',
        'p',
      ], gap: const Duration(milliseconds: 40));
    }
    if (mounted) {
      setState(() => running = false);
    }
  }

  /// Chamado quando o timer de tempo expira e multiusuário está ativo.
  /// Para o reservatório e agenda o reinício após [_multiUserGap].
  Future<void> _handleMultiUserTimeEnd() async {
    _stopTimer?.cancel();
    _stopTimer = null;
    _stopTimeUi();

    if (!_multiUser) {
      // Multiusuário foi desabilitado enquanto o timer rodava.
      await _stopDrill();
      return;
    }

    // Para o ciclo atual (reservatório + combinado) sem desligar rodas.
    await _cmdBus.sendMany(const [
      'T0;',
      'T0;',
    ], gap: const Duration(milliseconds: 40));
    if (_stopWheelsOnFinish) {
      await _cmdBus.sendMany(const [
        'H',
        'H',
      ], gap: const Duration(milliseconds: 60));
    } else {
      await _cmdBus.sendMany(const [
        'p',
        'p',
      ], gap: const Duration(milliseconds: 40));
    }

    _multiUserRestartTimer?.cancel();
    _multiUserRestartTimer = Timer(
      _multiUserGap,
      _restartDrillMultiUser,
    );
  }

  /// Reinicia o treino para o próximo usuário.
  /// Se [_stopWheelsOnFinish], faz reinício completo via [_startDrill].
  /// Caso contrário, faz reinício leve (rodas continuam girando).
  Future<void> _restartDrillMultiUser() async {
    _multiUserRestartTimer = null;
    if (!mounted || !running) return;
    if (!_multiUser) {
      if (mounted) setState(() => running = false);
      return;
    }
    if (!_cmdBus.isConnected) {
      if (mounted) setState(() => running = false);
      return;
    }

    final drill = _drills[_selectedDrill];
    if (drill == null) {
      if (mounted) setState(() => running = false);
      return;
    }

    _cmdBus.resetReps();

    if (_stopWheelsOnFinish) {
      // Rodas foram paradas — reinício completo.
      await _startDrill();
      return;
    }

    // Reinício leve: rodas continuam girando, firmware zerou combined/spin/osc/reservoir.

    // 1. Alvo de repetições
    if (!useTime) {
      await _cmdBus.sendMany([
        'R$reps;',
        'R$reps;',
      ], gap: const Duration(milliseconds: 60));
      _cmdBus.setRepsTarget(reps);
    } else {
      await _cmdBus.sendMany(const [
        'R0;',
        'R0;',
      ], gap: const Duration(milliseconds: 60));
    }

    await _cmdBus.send('y0;'); // stopWheelsOnFinish = false (redundante mas seguro)

    // 2. Spin aleatório
    final spinRandom = _selectedDrill == 'Tudo aleatório';
    await _cmdBus.send(spinRandom ? 'U1;' : 'U0;');

    // 3. Sequência de spin
    final v = _buildSpinSequenceCommand(drill.balls);
    await _cmdBus.sendMany([v, v], gap: const Duration(milliseconds: 40));

    // 4. Oscilação (firmware manteve freq/range, só precisa reativar)
    final isCombined = _isCombinedDrillName(_selectedDrill);
    final effectiveOsc = isCombined ? 0 : drill.oscFreqPct;
    if (effectiveOsc > 0) {
      await _cmdBus.send('K');
    }

    // 5. Modo combinado
    final combinedMode = _combinedModeByName[_selectedDrill] ?? 0;
    await _cmdBus.sendMany([
      'T$combinedMode;',
      'T$combinedMode;',
    ], gap: const Duration(milliseconds: 60));

    // 6. Reservatório
    final reservoirCmds = <String>[];
    if (drill.reservoirPct > 0) {
      reservoirCmds.add('E');
      final targetSteps =
          ((drill.reservoirPct - 10) / 10).round().clamp(0, 9);
      reservoirCmds.addAll(List.filled(targetSteps, 'F'));
      if (targetSteps == 0) {
        reservoirCmds.addAll(const ['F', 'G']);
      }
    }
    if (reservoirCmds.isNotEmpty) {
      await _cmdBus.sendMany(
        reservoirCmds,
        gap: const Duration(milliseconds: 40),
      );
    }

    // 7. Modo tempo: reinicia o timer
    if (useTime) {
      final requested = Duration(seconds: seconds.round());
      _startTimeUi(startedAt: DateTime.now(), requested: requested);
      _stopTimer = Timer(requested, _handleMultiUserTimeEnd);
    }
  }

  Future<bool> _applyTrainingConfig(String name, _TrainingConfig cfg) async {
    // Garante estado conhecido
    // Envia 2x (idempotente) para reduzir chance de os comandos toggles
    // (E/K) ficarem invertidos caso um único 'H' seja perdido.
    final stopped = await _cmdBus.sendMany(const [
      'H',
      'H',
    ], gap: const Duration(milliseconds: 60));
    if (!stopped) return false;

    final isCombined = _isCombinedDrillName(name);
    final effectiveOsc = isCombined ? 0 : cfg.oscFreqPct;

    // Se for drill multi-bola (com mudança de spin), enviamos a sequência de
    // top/back por bola via comando V...; (firmware aplica automaticamente no
    // início e a cada bola detectada).
    final isMulti = cfg.balls.length > 1;

    // Treino especial: tudo aleatório = posição aleatória (T7) + spin aleatório
    // (firmware escolhe entre os 3 presets enviados em V...; a cada bola).
    final spinRandom = name == 'Tudo aleatório';
    final uCmd = spinRandom ? 'U1;' : 'U0;';

    // Comandos: reservatório separado para permitir atraso de partida.
    final reservoirCmds = <String>[];
    final otherCmds = <String>[];

    // Reservatório: liga (E) e acelera com F (10% por passo) a partir de 10%
    if (cfg.reservoirPct > 0) {
      reservoirCmds.add('E');
      final targetSteps = ((cfg.reservoirPct - 10) / 10).round().clamp(0, 9);
      reservoirCmds.addAll(List.filled(targetSteps, 'F'));
      // Se for 10% (sem passos), aplica um "kick" leve para garantir partida
      // mesmo se o toggle E for perdido.
      if (targetSteps == 0) {
        reservoirCmds.addAll(const ['F', 'G']);
      }
    }

    // Oscilação: liga (K) e ajusta frequência com L (0.02 ≈ 10%/3 por passo)
    if (effectiveOsc > 0) {
      otherCmds.add('K');
      final steps = ((effectiveOsc - 10) / 10 * 3).round().clamp(0, 27);
      otherCmds.addAll(List.filled(steps, 'L'));
    }

    // Range da oscilação (padrão 70..110). u/v min, w/x max, passo 2°
    final minDelta = cfg.oscMinAngle - 70;
    if (minDelta < 0) {
      otherCmds.addAll(List.filled((-minDelta / 2).round().clamp(0, 30), 'u'));
    } else if (minDelta > 0) {
      otherCmds.addAll(List.filled((minDelta / 2).round().clamp(0, 30), 'v'));
    }

    final maxDelta = cfg.oscMaxAngle - 110;
    if (maxDelta > 0) {
      otherCmds.addAll(List.filled((maxDelta / 2).round().clamp(0, 30), 'w'));
    } else if (maxDelta < 0) {
      otherCmds.addAll(List.filled((-maxDelta / 2).round().clamp(0, 30), 'x'));
    }

    final v = _buildSpinSequenceCommand(cfg.balls);
    final vBurst = [v, v];

    // Envia spin primeiro (rodas ligam), depois periféricos e aguarda antes do reservatório.
    if (!isMulti) {
      // IMPORTANTE: não use comandos incrementais (A/Z) aqui.
      // Eles geram muitos bytes + muita telemetria de volta do firmware e,
      // em algumas condições, isso pode causar perda de comandos no BT.
      // O comando V...; aplica o nível absoluto imediatamente no firmware.

      final sent = await _cmdBus.sendMany([
        uCmd,
        ...vBurst,
        ...otherCmds,
      ], gap: const Duration(milliseconds: 40));
      if (!sent) return false;

      if (reservoirCmds.isNotEmpty) {
        await Future.delayed(_reservoirStartDelay);
        return await _cmdBus.sendMany(
          reservoirCmds,
          gap: const Duration(milliseconds: 40),
        );
      }
      return true;
    }

    final sent = await _cmdBus.sendMany([
      uCmd,
      ...vBurst,
      ...otherCmds,
    ], gap: const Duration(milliseconds: 40));
    if (!sent) return false;

    if (reservoirCmds.isNotEmpty) {
      await Future.delayed(_reservoirStartDelay);
      return await _cmdBus.sendMany(
        reservoirCmds,
        gap: const Duration(milliseconds: 40),
      );
    }
    return true;
  }

  String _buildSpinSequenceCommand(List<_BallConfig> balls) {
    // Firmware espera 3 pares (t1,b1,t2,b2,t3,b3). Para drills de 2 bolas,
    // duplicamos a 2ª bola como 3ª para manter a sequência consistente.
    final normalized = <_BallConfig>[];
    normalized.addAll(balls);
    if (normalized.length == 1) {
      normalized.add(normalized.first);
      normalized.add(normalized.first);
    } else if (normalized.length == 2) {
      normalized.add(normalized.last);
    } else if (normalized.length > 3) {
      normalized.removeRange(3, normalized.length);
    }

    int steps(double v) => (v / 0.25).round().clamp(0, 40);

    final t1 = steps(normalized[0].topSpin);
    final b1 = steps(normalized[0].backSpin);
    final t2 = steps(normalized[1].topSpin);
    final b2 = steps(normalized[1].backSpin);
    final t3 = steps(normalized[2].topSpin);
    final b3 = steps(normalized[2].backSpin);

    return 'V$t1,$b1,$t2,$b2,$t3,$b3;';
  }

  void _showToast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  void _toggleMode(bool value) {
    setState(() {
      useTime = value;
    });

    if (useTime) {
      _cmdBus.resetReps();
    } else {
      _stopTimeUi();
    }
  }

  void _increment() {
    setState(() {
      if (useTime) {
        seconds = (seconds + 10).clamp(10, 600);
      } else {
        reps = (reps + 1).clamp(1, 500);
      }
    });
  }

  void _decrement() {
    setState(() {
      if (useTime) {
        seconds = (seconds - 10).clamp(10, 600);
      } else {
        reps = (reps - 1).clamp(1, 500);
      }
    });
  }

  Future<void> _toggleRun() async {
    if (running) {
      await _stopDrill();
    } else {
      await _startDrill();
    }
  }

  void _selectDrill(String name) {
    if (_drills.containsKey(name)) {
      setState(() {
        _selectedDrill = name;
        running = false;
        _stopTimer?.cancel();
        _multiUserRestartTimer?.cancel();
        _multiUserRestartTimer = null;
      });
    }
  }

  Future<void> _openDrillEditor(String name) async {
    final drill = _drills[name];
    if (drill == null) return;

    final updated = await showModalBottomSheet<_TrainingConfig>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF0f1624),
      barrierColor: const Color(0xE6000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: _DrillConfigSheet(
          name: name,
          highlight: Theme.of(context).colorScheme.primary,
          initial: drill,
        ),
      ),
    );

    if (updated != null) {
      setState(() {
        _drills[name] = updated;
      });
      await _persistTrainingOverride(name, updated);
    }
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final theme = Theme.of(context);
    final highlight = theme.colorScheme.primary;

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
                    const AppIcon(size: 34),
                    const SizedBox(width: 8),
                    Text(
                      'Treinos',
                      style: theme.textTheme.displaySmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                    const Spacer(),
                    ValueListenableBuilder<ConnectionStatus>(
                      valueListenable: CommandBus.instance.connectionStatus,
                      builder: (context, status, _) =>
                          _StatusChip(status: status),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _ControlCard(
                  selectedDrill: _selectedDrill,
                  repsProgress: _repsProgress,
                  useTime: useTime,
                  reps: reps,
                  seconds: seconds,
                  running: running,
                  timeProgress: _timeProgress,
                  highlight: highlight,
                  onModeChanged: _toggleMode,
                  onIncrement: _increment,
                  onDecrement: _decrement,
                  onStartPause: _toggleRun,
                  stopWheelsOnFinish: _stopWheelsOnFinish,
                  onStopWheelsChanged: (value) {
                    setState(() => _stopWheelsOnFinish = value);
                  },
                  multiUser: _multiUser,
                  onMultiUserChanged: (value) {
                    setState(() => _multiUser = value);
                    if (!value && _multiUserRestartTimer != null) {
                      _multiUserRestartTimer!.cancel();
                      _multiUserRestartTimer = null;
                      setState(() => running = false);
                    }
                  },
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Treinos predefinidos - Básicos',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        _DrillTile(
                          title: 'Drive',
                          selected: _selectedDrill == 'Drive',
                          onTap: () => _selectDrill('Drive'),
                          onLongPress: () => _openDrillEditor('Drive'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Loop',
                          selected: _selectedDrill == 'Loop',
                          onTap: () => _selectDrill('Loop'),
                          onLongPress: () => _openDrillEditor('Loop'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Push',
                          selected: _selectedDrill == 'Push',
                          onTap: () => _selectDrill('Push'),
                          onLongPress: () => _openDrillEditor('Push'),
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
                        Text(
                          'Treinos predefinidos - Combinados',
                          style: theme.textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 12),
                        _DrillTile(
                          title: 'Drive(F)Drive(B)',
                          selected: _selectedDrill == 'Drive(F)Drive(B)',
                          onTap: () => _selectDrill('Drive(F)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(F)Drive(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(F)Drive(C)',
                          selected: _selectedDrill == 'Drive(F)Drive(C)',
                          onTap: () => _selectDrill('Drive(F)Drive(C)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(F)Drive(C)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(C)Drive(B)',
                          selected: _selectedDrill == 'Drive(C)Drive(B)',
                          onTap: () => _selectDrill('Drive(C)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(C)Drive(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(F)Drive(C)Drive(B)',
                          selected:
                              _selectedDrill == 'Drive(F)Drive(C)Drive(B)',
                          onTap: () => _selectDrill('Drive(F)Drive(C)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(F)Drive(C)Drive(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(B)Drive(B)Drive(C)',
                          selected:
                              _selectedDrill == 'Drive(B)Drive(B)Drive(C)',
                          onTap: () => _selectDrill('Drive(B)Drive(B)Drive(C)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(B)Drive(B)Drive(C)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(B)Drive(B)Drive(F)',
                          selected:
                              _selectedDrill == 'Drive(B)Drive(B)Drive(F)',
                          onTap: () => _selectDrill('Drive(B)Drive(B)Drive(F)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(B)Drive(B)Drive(F)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive aleatório',
                          selected: _selectedDrill == 'Drive aleatório',
                          onTap: () => _selectDrill('Drive aleatório'),
                          onLongPress: () =>
                              _openDrillEditor('Drive aleatório'),
                        ),

                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Push(F)Drive(F)',
                          selected: _selectedDrill == 'Push(F)Drive(F)',
                          onTap: () => _selectDrill('Push(F)Drive(F)'),
                          onLongPress: () =>
                              _openDrillEditor('Push(F)Drive(F)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Push(B)Loop(B)',
                          selected: _selectedDrill == 'Push(B)Loop(B)',
                          onTap: () => _selectDrill('Push(B)Loop(B)'),
                          onLongPress: () => _openDrillEditor('Push(B)Loop(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Push(B)Loop(F)',
                          selected: _selectedDrill == 'Push(B)Loop(F)',
                          onTap: () => _selectDrill('Push(B)Loop(F)'),
                          onLongPress: () => _openDrillEditor('Push(B)Loop(F)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Push(F)Loop(B)',
                          selected: _selectedDrill == 'Push(F)Loop(B)',
                          onTap: () => _selectDrill('Push(F)Loop(B)'),
                          onLongPress: () => _openDrillEditor('Push(F)Loop(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Loop(F)Drive(B)',
                          selected: _selectedDrill == 'Loop(F)Drive(B)',
                          onTap: () => _selectDrill('Loop(F)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Loop(F)Drive(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Push(B)Loop(F)Drive(B)',
                          selected: _selectedDrill == 'Push(B)Loop(F)Drive(B)',
                          onTap: () => _selectDrill('Push(B)Loop(F)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Push(B)Loop(F)Drive(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Loop(F)Drive(F)Drive(B)',
                          selected: _selectedDrill == 'Loop(F)Drive(F)Drive(B)',
                          onTap: () => _selectDrill('Loop(F)Drive(F)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Loop(F)Drive(F)Drive(B)'),
                        ),

                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Tudo aleatório',
                          selected: _selectedDrill == 'Tudo aleatório',
                          onTap: () => _selectDrill('Tudo aleatório'),
                          onLongPress: () => _openDrillEditor('Tudo aleatório'),
                        ),
                      ],
                    ),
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

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});

  final ConnectionStatus status;

  @override
  Widget build(BuildContext context) {
    Color color;
    String text;
    switch (status) {
      case ConnectionStatus.connected:
        color = const Color(0xFF17c3b2);
        text = 'Conectado';
        break;
      case ConnectionStatus.connecting:
        color = const Color(0xFFff9f1c);
        text = 'Conectando...';
        break;
      case ConnectionStatus.disconnected:
        color = Colors.redAccent;
        text = 'Desconectado';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withOpacity(0.18),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Text(text),
        ],
      ),
    );
  }
}

class _ControlCard extends StatelessWidget {
  const _ControlCard({
    required this.selectedDrill,
    required this.repsProgress,
    required this.useTime,
    required this.reps,
    required this.seconds,
    required this.running,
    required this.timeProgress,
    required this.highlight,
    required this.onModeChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onStartPause,
    required this.stopWheelsOnFinish,
    required this.onStopWheelsChanged,
    required this.multiUser,
    required this.onMultiUserChanged,
  });

  final String selectedDrill;
  final RepsProgress repsProgress;
  final bool useTime;
  final int reps;
  final double seconds;
  final bool running;
  final double timeProgress;
  final Color highlight;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final Future<void> Function() onStartPause;
  final bool stopWheelsOnFinish;
  final ValueChanged<bool> onStopWheelsChanged;
  final bool multiUser;
  final ValueChanged<bool> onMultiUserChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = Colors.white70;
    final panel = const Color(0xFF11182a);

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      elevation: 10,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Treino ativo: $selectedDrill',
              style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: panel,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.white10),
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    running ? 'Em andamento' : 'Pronto',
                    style: theme.textTheme.labelLarge?.copyWith(color: muted),
                  ),
                  if (!useTime)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        repsProgress.target > 0
                            ? 'Bolas: ${repsProgress.count}/${repsProgress.target}'
                            : 'Bolas: ${repsProgress.count}',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: (running && useTime)
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(26),
                            child: Material(
                              color: theme.colorScheme.secondary,
                              child: InkWell(
                                onTap: onStartPause,
                                child: SizedBox(
                                  height: 52,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: timeProgress.clamp(
                                            0.0,
                                            1.0,
                                          ),
                                          child: Container(color: highlight),
                                        ),
                                      ),
                                      Center(
                                        child: Text(
                                          'Pausar',
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(color: Colors.white),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                        : ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: running
                                  ? theme.colorScheme.secondary
                                  : highlight,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(52),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(26),
                              ),
                              elevation: running ? 0 : 3,
                            ),
                            onPressed: onStartPause,
                            child: Text(running ? 'Pausar' : 'Iniciar'),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Modo de encerramento',
              style: theme.textTheme.titleMedium?.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _ModeChip(
                  label: 'Repetições',
                  selected: !useTime,
                  highlight: highlight,
                  onTap: () => onModeChanged(false),
                ),
                _ModeChip(
                  label: 'Tempo',
                  selected: useTime,
                  highlight: highlight,
                  onTap: () => onModeChanged(true),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1d2940),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Desligar rodas',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Switch(
                        value: stopWheelsOnFinish,
                        onChanged: onStopWheelsChanged,
                        activeColor: highlight,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1d2940),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Multiusuário',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Switch(
                        value: multiUser,
                        onChanged: onMultiUserChanged,
                        activeColor: highlight,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              useTime ? 'Duração' : 'Quantidade de bolas',
              style: theme.textTheme.titleSmall?.copyWith(
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: const Color(0xFF182235),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white12),
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        useTime ? 'Tempo (s)' : 'Repetições',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        useTime ? seconds.toStringAsFixed(0) : reps.toString(),
                        style: theme.textTheme.displaySmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _StepperButton(
                    icon: Icons.remove,
                    onTap: onDecrement,
                    highlight: highlight,
                  ),
                  const SizedBox(width: 10),
                  _StepperButton(
                    icon: Icons.add,
                    onTap: onIncrement,
                    highlight: highlight,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.highlight,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color highlight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? highlight : const Color(0xFF1d2940),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected ? Icons.check_circle : Icons.radio_button_unchecked,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    required this.icon,
    required this.onTap,
    required this.highlight,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF10182a),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: Colors.white12),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 40,
          width: 40,
          child: Icon(icon, color: highlight),
        ),
      ),
    );
  }
}

class _DrillTile extends StatelessWidget {
  const _DrillTile({
    required this.title,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = selected
        ? theme.colorScheme.primary.withOpacity(0.14)
        : Colors.white10;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? theme.colorScheme.primary : Colors.white12,
          ),
        ),
        child: Row(
          children: [
            Icon(Icons.sports_tennis, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Text(title, style: theme.textTheme.titleMedium),
            const Spacer(),
            Icon(Icons.tune, color: Colors.white70, size: 18),
          ],
        ),
      ),
    );
  }
}

class _DrillConfigSheet extends StatefulWidget {
  const _DrillConfigSheet({
    required this.name,
    required this.highlight,
    required this.initial,
  });

  final String name;
  final Color highlight;
  final _TrainingConfig initial;

  @override
  State<_DrillConfigSheet> createState() => _DrillConfigSheetState();
}

class _DrillConfigSheetState extends State<_DrillConfigSheet> {
  late List<_BallConfig> _balls = List<_BallConfig>.of(widget.initial.balls);
  late int _reservoir = widget.initial.reservoirPct;
  late int _oscFreqPct = widget.initial.oscFreqPct;
  late int _oscMin = widget.initial.oscMinAngle;
  late int _oscMax = widget.initial.oscMaxAngle;

  bool get _isCombined => _isCombinedDrillName(widget.name);

  void _bumpBallSpin(int idx, bool isTop, double delta) {
    setState(() {
      final current = _balls[idx];
      final currentV = isTop ? current.topSpin : current.backSpin;
      final next = (currentV + delta).clamp(0.0, 10.0);
      final rounded = (next / 0.25).round() * 0.25;
      _balls[idx] = current.copyWith(
        topSpin: isTop ? rounded : null,
        backSpin: isTop ? null : rounded,
      );
    });
  }

  void _bumpReservoir(int delta) {
    setState(() {
      _reservoir = (_reservoir + delta).clamp(0, 100);
    });
  }

  void _bumpOscFreq(int delta) {
    setState(() {
      _oscFreqPct = (_oscFreqPct + delta).clamp(0, 100);
    });
  }

  void _bumpOscMin(int delta) {
    setState(() {
      final next = (_oscMin + delta).clamp(60, 116);
      if (next <= _oscMax - 4) {
        _oscMin = next;
      }
    });
  }

  void _bumpOscMax(int delta) {
    setState(() {
      final next = (_oscMax + delta).clamp(64, 120);
      if (next >= _oscMin + 4) {
        _oscMax = next;
      }
    });
  }

  void _save() {
    final effectiveOsc = _isCombined ? 0 : _oscFreqPct;
    final result = (_balls.length <= 1)
        ? _SingleTrainingConfig(
            ball: _balls.first,
            reservoirPct: _reservoir,
            oscFreqPct: effectiveOsc,
            oscMinAngle: _oscMin,
            oscMaxAngle: _oscMax,
          )
        : _MultiTrainingConfig(
            balls: _balls,
            reservoirPct: _reservoir,
            oscFreqPct: effectiveOsc,
            oscMinAngle: _oscMin,
            oscMaxAngle: _oscMax,
          );
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final maxSheetHeight = MediaQuery.of(context).size.height * 0.85;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxSheetHeight),
        child: Container(
          decoration: const BoxDecoration(
            color: Color(0xFF0d1422),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'Editar ${widget.name}',
                      style: theme.textTheme.titleLarge,
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  fit: FlexFit.loose,
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < _balls.length; i++) ...[
                          Text(
                            'Bola ${i + 1}',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          _SheetStepperField(
                            label: 'TopSpin',
                            value: _balls[i].topSpin.toStringAsFixed(2),
                            onIncrement: () => _bumpBallSpin(i, true, 0.25),
                            onDecrement: () => _bumpBallSpin(i, true, -0.25),
                            highlight: widget.highlight,
                          ),
                          const SizedBox(height: 10),
                          _SheetStepperField(
                            label: 'BackSpin',
                            value: _balls[i].backSpin.toStringAsFixed(2),
                            onIncrement: () => _bumpBallSpin(i, false, 0.25),
                            onDecrement: () => _bumpBallSpin(i, false, -0.25),
                            highlight: widget.highlight,
                          ),
                          const SizedBox(height: 14),
                        ],
                        const SizedBox(height: 10),
                        _SheetStepperField(
                          label: 'Reservatório (%)',
                          value: '$_reservoir',
                          onIncrement: () => _bumpReservoir(10),
                          onDecrement: () => _bumpReservoir(-10),
                          highlight: widget.highlight,
                        ),
                        if (!_isCombined) ...[
                          const SizedBox(height: 10),
                          _SheetStepperField(
                            label: 'Oscilação (%)',
                            value: '$_oscFreqPct',
                            onIncrement: () => _bumpOscFreq(10),
                            onDecrement: () => _bumpOscFreq(-10),
                            highlight: widget.highlight,
                          ),
                        ],
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _SheetStepperField(
                                label: 'Oscilação min (°)',
                                value: '$_oscMin',
                                onIncrement: () => _bumpOscMin(2),
                                onDecrement: () => _bumpOscMin(-2),
                                highlight: widget.highlight,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _SheetStepperField(
                                label: 'Oscilação max (°)',
                                value: '$_oscMax',
                                onIncrement: () => _bumpOscMax(2),
                                onDecrement: () => _bumpOscMax(-2),
                                highlight: widget.highlight,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancelar'),
                    ),
                    const Spacer(),
                    ElevatedButton(
                      onPressed: _save,
                      child: const Text('Salvar'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetStepperField extends StatelessWidget {
  const _SheetStepperField({
    required this.label,
    required this.value,
    required this.onIncrement,
    required this.onDecrement,
    required this.highlight,
  });

  final String label;
  final String value;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF161f2f),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF161f2f)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  value,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Row(
            children: [
              _SmallStepperButton(
                icon: Icons.remove,
                onTap: onDecrement,
                highlight: highlight,
              ),
              const SizedBox(width: 8),
              _SmallStepperButton(
                icon: Icons.add,
                onTap: onIncrement,
                highlight: highlight,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SmallStepperButton extends StatelessWidget {
  const _SmallStepperButton({
    required this.icon,
    required this.onTap,
    required this.highlight,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF101a2b),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: Color(0xFF101a2b)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 36,
          width: 36,
          child: Icon(icon, color: highlight, size: 18),
        ),
      ),
    );
  }
}
