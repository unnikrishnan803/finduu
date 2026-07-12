import 'package:findu/src/models/scan_outcome.dart';
import 'package:findu/src/widgets/profile_card.dart';
import 'package:flutter/material.dart';

class ResultScreen extends StatelessWidget {
  const ResultScreen({required this.outcome, super.key});

  final ScanOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final profile = outcome.profile!;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            ProfileCard(profile: profile, confidence: outcome.confidence),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () =>
                  Navigator.of(context).popUntil((route) => route.isFirst),
              icon: const Icon(Icons.center_focus_strong),
              label: const Text('Back to home'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
