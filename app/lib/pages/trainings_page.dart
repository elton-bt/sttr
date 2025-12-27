import 'package:flutter/material.dart';

import '../widgets/app_icon.dart';

class TrainingsPage extends StatefulWidget {
  const TrainingsPage({super.key});

  @override
  State<TrainingsPage> createState() => _TrainingsPageState();
}

class _TrainingsPageState extends State<TrainingsPage> {
  bool useTime = false;
  int reps = 10;
  double seconds = 30;
  bool running = false;

  void _toggleMode(bool value) {
    setState(() {
      useTime = value;
    });
  }

  void _increment() {
    setState(() {
      if (useTime) {
        seconds = (seconds + 5).clamp(5, 600);
      } else {
        reps = (reps + 1).clamp(1, 500);
      }
    });
  }

  void _decrement() {
    setState(() {
      if (useTime) {
        seconds = (seconds - 5).clamp(5, 600);
      } else {
        reps = (reps - 1).clamp(1, 500);
      }
    });
  }

  void _toggleRun() {
    setState(() {
      running = !running;
    });
  }

  @override
  Widget build(BuildContext context) {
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
                    Text('Treinos', style: theme.textTheme.displaySmall?.copyWith(color: Colors.white)),
                  ],
                ),
                const SizedBox(height: 16),
                _ControlCard(
                  useTime: useTime,
                  reps: reps,
                  seconds: seconds,
                  running: running,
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
                        Text('Drills predefinidos', style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text(
                          'Em breve você poderá salvar e executar treinos completos com sequências de bolas, tempos e rotações.',
                          style: theme.textTheme.bodyMedium,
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
                        Text('Sugestões', style: theme.textTheme.headlineSmall),
                        const SizedBox(height: 8),
                        Text('Conte qual drill você quer ver primeiro e a gente prioriza!', style: theme.textTheme.bodyMedium),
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
      ),
    );
  }
}

class _ControlCard extends StatelessWidget {
  const _ControlCard({
    required this.useTime,
    required this.reps,
    required this.seconds,
    required this.running,
    required this.highlight,
    required this.onModeChanged,
    required this.onIncrement,
    required this.onDecrement,
    required this.onStartPause,
  });

  final bool useTime;
  final int reps;
  final double seconds;
  final bool running;
  final Color highlight;
  final ValueChanged<bool> onModeChanged;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onStartPause;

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
                  Text(running ? 'Em andamento' : 'Pronto', style: theme.textTheme.labelLarge?.copyWith(color: muted)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: running ? theme.colorScheme.secondary : highlight,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(52),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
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
            Text('Modo de encerramento', style: theme.textTheme.titleMedium?.copyWith(color: Colors.white)),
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
            Text(useTime ? 'Duração' : 'Quantidade de bolas', style: theme.textTheme.titleSmall?.copyWith(color: Colors.white70)),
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
                      Text(useTime ? 'Tempo (s)' : 'Repetições', style: theme.textTheme.labelLarge?.copyWith(color: muted)),
                      const SizedBox(height: 6),
                      Text(
                        useTime ? seconds.toStringAsFixed(0) : reps.toString(),
                        style: theme.textTheme.displaySmall?.copyWith(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Spacer(),
                  _StepperButton(icon: Icons.remove, onTap: onDecrement, highlight: highlight),
                  const SizedBox(width: 10),
                  _StepperButton(icon: Icons.add, onTap: onIncrement, highlight: highlight),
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
  const _ModeChip({required this.label, required this.selected, required this.highlight, required this.onTap});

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
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: highlight.withOpacity(0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(selected ? Icons.check_circle : Icons.radio_button_unchecked, color: Colors.white, size: 18),
            const SizedBox(width: 6),
            Text(label, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Colors.white)),
          ],
        ),
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({required this.icon, required this.onTap, required this.highlight});

  final IconData icon;
  final VoidCallback onTap;
  final Color highlight;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF10182a),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Colors.white12)),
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
