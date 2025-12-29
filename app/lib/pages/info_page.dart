import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../widgets/app_icon.dart';
import '../widgets/log_panel.dart';

const bool _kShowLogsInInfoPage = false;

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
                    Text(
                      'Info',
                      style: Theme.of(
                        context,
                      ).textTheme.displaySmall?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Center(
                  child: SvgPicture.asset(
                    'tooling/icons/logo.svg',
                    height: 180,
                    semanticsLabel: 'STTRobot logo',
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Sobre o projeto',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'STTRobot é um robô simples para lançamento de bolas de tênis de mesa, com firmware em Arduino e app Flutter. Este app controla rotações, reservatório e ângulos em tempo real.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: const [
                            _InfoTile(
                              title: 'Firmware',
                              subtitle: 'Arduino + Bluetooth',
                            ),
                            _InfoTile(
                              title: 'App',
                              subtitle: 'Flutter Android',
                            ),
                            _InfoTile(
                              title: 'Bluetooth',
                              subtitle: 'Série clássica HC-05/06',
                            ),
                            _InfoTile(
                              title: 'Desenvolvedores',
                              subtitle: 'Elton Torres\nAlice Torres',
                              bottom: Text(
                                '👨‍👧',
                                style: TextStyle(fontSize: 22),
                              ),
                            ),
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
                        Text(
                          'Contribua',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Quer ajudar? Abra issues, mande PRs ou compartilhe feedback.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: const [
                            Icon(Icons.groups, color: Color(0xFFff9f1c)),
                            SizedBox(width: 6),
                            Text(
                              'Comunidade aberta',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_kShowLogsInInfoPage) const LogPanel(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.title, required this.subtitle, this.bottom});

  final String title;
  final String subtitle;
  final Widget? bottom;

  static const double _kTileWidth = 140;
  static const double _kTileHeight = 112;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _kTileWidth,
      height: _kTileHeight,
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
          Text(
            subtitle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.white70),
          ),
          const Spacer(),
          if (bottom != null) const SizedBox(height: 6),
          if (bottom != null) bottom!,
        ],
      ),
    );
  }
}
