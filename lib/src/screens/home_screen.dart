import 'package:findu/src/models/scan_outcome.dart';
import 'package:findu/src/models/scan_record.dart';
import 'package:findu/src/screens/about_screen.dart';
import 'package:findu/src/screens/history_screen.dart';
import 'package:findu/src/screens/scan_screen.dart';
import 'package:findu/src/screens/settings_screen.dart';
import 'package:findu/src/widgets/app_logo.dart';
import 'package:flutter/material.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    required this.history,
    required this.demoKnownFace,
    required this.useCameraPreviewFallback,
    required this.onRunRecognition,
    required this.onDemoKnownFaceChanged,
    required this.onClearHistory,
    super.key,
  });

  final List<ScanRecord> history;
  final bool demoKnownFace;
  final bool useCameraPreviewFallback;
  final Future<ScanOutcome> Function(List<int>? imageBytes) onRunRecognition;
  final ValueChanged<bool> onDemoKnownFaceChanged;
  final VoidCallback onClearHistory;

  void _openScan(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ScanScreen(
          runRecognition: onRunRecognition,
          useCameraPreviewFallback: useCameraPreviewFallback,
        ),
      ),
    );
  }

  void _openAbout(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const AboutScreen()));
  }

  void _openHistory(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            HistoryScreen(history: history, onClearHistory: onClearHistory),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          demoKnownFace: demoKnownFace,
          onDemoKnownFaceChanged: onDemoKnownFaceChanged,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final recentHistory = history.take(3).toList();

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
          children: [
            Row(
              children: [
                const Expanded(child: AppLogo()),
                IconButton.outlined(
                  key: const Key('home-settings-button'),
                  tooltip: 'Settings',
                  onPressed: () => _openSettings(context),
                  icon: const Icon(Icons.settings_outlined),
                  style: IconButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Face-based digital profiles',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w900,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Scan an opted-in person and open their public profile instantly.',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: const Color(0xFF566A70),
                height: 1.35,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(height: 24),
            _ScanButton(onPressed: () => _openScan(context)),
            const SizedBox(height: 20),
            _HomeActionTile(
              icon: Icons.info_outline,
              title: 'About FindU',
              subtitle: 'Privacy-first face profile discovery',
              onTap: () => _openAbout(context),
            ),
            const SizedBox(height: 10),
            _HomeActionTile(
              icon: Icons.history_outlined,
              title: 'History',
              subtitle: history.isEmpty
                  ? 'No recent scans yet'
                  : '${history.length} recent scan${history.length == 1 ? '' : 's'}',
              onTap: () => _openHistory(context),
            ),
            const SizedBox(height: 10),
            _HomeActionTile(
              icon: Icons.tune_outlined,
              title: 'Settings',
              subtitle: demoKnownFace
                  ? 'Demo scan returns a match'
                  : 'Demo scan returns no match',
              onTap: () => _openSettings(context),
            ),
            if (recentHistory.isNotEmpty) ...[
              const SizedBox(height: 22),
              Text(
                'Recent scans',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
              const SizedBox(height: 10),
              for (final record in recentHistory)
                _RecentScanTile(record: record),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScanButton extends StatelessWidget {
  const _ScanButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Material(
      color: colorScheme.primary,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        key: const Key('home-scan-button'),
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 178,
          child: Stack(
            children: [
              Positioned(
                right: -24,
                top: -28,
                child: Icon(
                  Icons.radar_outlined,
                  size: 150,
                  color: Colors.white.withValues(alpha: 0.08),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Padding(
                        padding: EdgeInsets.all(16),
                        child: Icon(
                          Icons.face_retouching_natural_outlined,
                          color: Colors.white,
                          size: 44,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Scan Face',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HomeActionTile extends StatelessWidget {
  const _HomeActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        leading: Icon(icon),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
      ),
    );
  }
}

class _RecentScanTile extends StatelessWidget {
  const _RecentScanTile({required this.record});

  final ScanRecord record;

  @override
  Widget build(BuildContext context) {
    final color = record.matched
        ? Theme.of(context).colorScheme.tertiary
        : Theme.of(context).colorScheme.secondary;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: ListTile(
          leading: Icon(
            record.matched ? Icons.check_circle_outline : Icons.search_off,
            color: color,
          ),
          title: Text(record.title),
          subtitle: Text(_formatTime(record.scannedAt)),
          trailing: record.matched
              ? Text('${(record.confidence * 100).round()}%')
              : const Text('Miss'),
        ),
      ),
    );
  }

  String _formatTime(DateTime value) {
    final hour = value.hour.toString().padLeft(2, '0');
    final minute = value.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }
}
