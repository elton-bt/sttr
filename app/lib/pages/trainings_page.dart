import 'dart:async';

import 'package:flutter/material.dart';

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
};

bool _isCombinedDrillName(String name) => _combinedModeByName.containsKey(name);

class _DrillConfig {
  const _DrillConfig({
    required this.topSpin,
    required this.backSpin,
    required this.reservoirPct,
    required this.oscFreqPct,
    required this.oscMinAngle,
    required this.oscMaxAngle,
  });

  final double topSpin;
  final double backSpin;
  final int reservoirPct; // 0-100%
  final int oscFreqPct; // 0-100%
  final int oscMinAngle;
  final int oscMaxAngle;

  _DrillConfig copyWith({
    double? topSpin,
    double? backSpin,
    int? reservoirPct,
    int? oscFreqPct,
    int? oscMinAngle,
    int? oscMaxAngle,
  }) {
    return _DrillConfig(
      topSpin: topSpin ?? this.topSpin,
      backSpin: backSpin ?? this.backSpin,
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
  final Map<String, _DrillConfig> _drills = {
    'Drive': const _DrillConfig(
      // Motores FK-130 são bem fortes: níveis moderados evitam "atravessar" a mesa.
      // Drive: bola mais "reta" (top/back próximos) e sem oscilação por padrão.
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Loop': const _DrillConfig(
      // Loop: mais topspin (top > back).
      topSpin: 3.50,
      backSpin: 2.25,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Push': const _DrillConfig(
      // Push: mais backspin (back > top) e menor potência de lançamento.
      topSpin: 1.75,
      backSpin: 3.0,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),

    // Combinados (por enquanto é só um placeholder de configuração base;
    // a lógica específica será implementada depois.)
    'Drive(F)Drive(B)': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),

    'Drive(F)Drive(C)': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Drive(C)Drive(B)': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Drive(F)Drive(C)Drive(B)': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Drive(B)Drive(B)Drive(C)': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Drive(B)Drive(B)Drive(F)': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
    'Drive aleatório': const _DrillConfig(
      topSpin: 2.75,
      backSpin: 2.75,
      reservoirPct: 10,
      oscFreqPct: 0,
      oscMinAngle: 75,
      oscMaxAngle: 105,
    ),
  };

  String _selectedDrill = 'Drive';
  bool useTime = false;
  int reps = 10;
  double seconds = 30;
  bool running = false;
  Timer? _stopTimer;
  Timer? _timeUiTimer;
  DateTime? _timeEndsAt;
  double _timeProgress = 0.0; // 0..1
  RepsProgress _repsProgress = const RepsProgress();

  @override
  void initState() {
    super.initState();
    _repsProgress = _repsNotifier.value;
    _repsNotifier.addListener(_handleRepsProgress);
  }

  @override
  void dispose() {
    _repsNotifier.removeListener(_handleRepsProgress);
    _stopTimer?.cancel();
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
      setState(() => running = false);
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
      final okTarget = await _cmdBus.send('R$reps;');
      if (!okTarget) {
        _showToast('Falha ao preparar contador de bolas.');
        return;
      }
      _cmdBus.setRepsTarget(reps);
    } else {
      await _cmdBus.send('R0;');
      _cmdBus.resetReps();
    }

    final ok = await _applyDrillConfig(drill);
    if (!ok) {
      _showToast('Falha ao enviar comandos. Verifique a conexão.');
      return;
    }

    // Treino combinado: seleciona o modo/padrão no firmware.
    final combinedMode = _combinedModeByName[_selectedDrill] ?? 0;
    await _cmdBus.send('T$combinedMode;');

    if (useTime) {
      final requested = Duration(seconds: seconds.round());
      _startTimeUi(startedAt: startedAt, requested: requested);

      final elapsed = DateTime.now().difference(startedAt);
      final remaining = requested - elapsed;

      if (remaining <= Duration.zero) {
        // Se demorou demais para preparar/enviar comandos, para imediatamente.
        scheduleMicrotask(_stopDrill);
      } else {
        _stopTimer = Timer(remaining, _stopDrill);
      }
    }

    if (!mounted) return;
    setState(() => running = true);
  }

  Future<void> _stopDrill() async {
    _stopTimer?.cancel();
    _stopTimer = null;
    _stopTimeUi();
    // Best-effort: com timeout no CommandBus, não fica preso se o BT travar.
    await _cmdBus.send('T0;');
    await _cmdBus.send('H');
    if (mounted) {
      setState(() => running = false);
    }
  }

  Future<bool> _applyDrillConfig(_DrillConfig cfg) async {
    // Garante estado conhecido
    final stopped = await _cmdBus.send('H');
    if (!stopped) return false;

    // TopSpin / BackSpin (0.25 por passo)
    final topSteps = (cfg.topSpin / 0.25).round().clamp(0, 40);
    final backSteps = (cfg.backSpin / 0.25).round().clamp(0, 40);

    final cmds = <String>[];
    cmds.addAll(List.filled(topSteps, 'A'));
    cmds.addAll(List.filled(backSteps, 'Z'));

    // Reservatório: liga (E) e acelera com F (10% por passo) a partir de 10%
    if (cfg.reservoirPct > 0) {
      cmds.add('E');
      final targetSteps = ((cfg.reservoirPct - 10) / 10).round().clamp(0, 9);
      cmds.addAll(List.filled(targetSteps, 'F'));
    }

    // Oscilação: liga (K) e ajusta frequência com L (0.02 ≈ 10%/3 por passo)
    if (cfg.oscFreqPct > 0) {
      cmds.add('K');
      final steps = ((cfg.oscFreqPct - 10) / 10 * 3).round().clamp(0, 27);
      cmds.addAll(List.filled(steps, 'L'));
    }

    // Range da oscilação (padrão 75..105). u/v min, w/x max, passo 2°
    final minDelta = cfg.oscMinAngle - 75;
    if (minDelta < 0) {
      cmds.addAll(List.filled((-minDelta / 2).round().clamp(0, 30), 'u'));
    } else if (minDelta > 0) {
      cmds.addAll(List.filled((minDelta / 2).round().clamp(0, 30), 'v'));
    }

    final maxDelta = cfg.oscMaxAngle - 105;
    if (maxDelta > 0) {
      cmds.addAll(List.filled((maxDelta / 2).round().clamp(0, 30), 'w'));
    } else if (maxDelta < 0) {
      cmds.addAll(List.filled((-maxDelta / 2).round().clamp(0, 30), 'x'));
    }

    final sent = await _cmdBus.sendMany(
      cmds,
      gap: const Duration(milliseconds: 40),
    );
    return sent;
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
      });
    }
  }

  Future<void> _openDrillEditor(String name) async {
    final drill = _drills[name];
    if (drill == null) return;

    final updated = await showModalBottomSheet<_DrillConfig>(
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
                          onTap: () =>
                              _selectDrill('Drive(F)Drive(C)Drive(B)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(F)Drive(C)Drive(B)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(B)Drive(B)Drive(C)',
                          selected:
                              _selectedDrill == 'Drive(B)Drive(B)Drive(C)',
                          onTap: () =>
                              _selectDrill('Drive(B)Drive(B)Drive(C)'),
                          onLongPress: () =>
                              _openDrillEditor('Drive(B)Drive(B)Drive(C)'),
                        ),
                        const SizedBox(height: 10),
                        _DrillTile(
                          title: 'Drive(B)Drive(B)Drive(F)',
                          selected:
                              _selectedDrill == 'Drive(B)Drive(B)Drive(F)',
                          onTap: () =>
                              _selectDrill('Drive(B)Drive(B)Drive(F)'),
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
            Row(
              children: [
                _ModeChip(
                  label: 'Repetições',
                  selected: !useTime,
                  highlight: highlight,
                  onTap: () => onModeChanged(false),
                ),
                const SizedBox(width: 10),
                _ModeChip(
                  label: 'Tempo',
                  selected: useTime,
                  highlight: highlight,
                  onTap: () => onModeChanged(true),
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
  final _DrillConfig initial;

  @override
  State<_DrillConfigSheet> createState() => _DrillConfigSheetState();
}

class _DrillConfigSheetState extends State<_DrillConfigSheet> {
  late double _topSpin = widget.initial.topSpin;
  late double _backSpin = widget.initial.backSpin;
  late int _reservoir = widget.initial.reservoirPct;
  late int _oscFreqPct = widget.initial.oscFreqPct;
  late int _oscMin = widget.initial.oscMinAngle;
  late int _oscMax = widget.initial.oscMaxAngle;

  bool get _isCombined => _isCombinedDrillName(widget.name);

  void _bumpSpin(bool isTop, double delta) {
    setState(() {
      final next = ((isTop ? _topSpin : _backSpin) + delta).clamp(0.0, 10.0);
      final rounded = (next / 0.25).round() * 0.25;
      if (isTop) {
        _topSpin = rounded;
      } else {
        _backSpin = rounded;
      }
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
    Navigator.of(context).pop(
      _DrillConfig(
        topSpin: _topSpin,
        backSpin: _backSpin,
        reservoirPct: _reservoir,
        oscFreqPct: _isCombined ? 0 : _oscFreqPct,
        oscMinAngle: _oscMin,
        oscMaxAngle: _oscMax,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SafeArea(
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
              _SheetStepperField(
                label: 'TopSpin',
                value: _topSpin.toStringAsFixed(2),
                onIncrement: () => _bumpSpin(true, 0.25),
                onDecrement: () => _bumpSpin(true, -0.25),
                highlight: widget.highlight,
              ),
              const SizedBox(height: 10),
              _SheetStepperField(
                label: 'BackSpin',
                value: _backSpin.toStringAsFixed(2),
                onIncrement: () => _bumpSpin(false, 0.25),
                onDecrement: () => _bumpSpin(false, -0.25),
                highlight: widget.highlight,
              ),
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
              const SizedBox(height: 18),
              Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancelar'),
                  ),
                  const Spacer(),
                  ElevatedButton(onPressed: _save, child: const Text('Salvar')),
                ],
              ),
            ],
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
