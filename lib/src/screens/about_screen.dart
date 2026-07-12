import 'package:findu/src/widgets/app_logo.dart';
import 'package:flutter/material.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('About FindU')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: const [
            AppLogo(),
            SizedBox(height: 18),
            _AboutCard(
              icon: Icons.verified_user_outlined,
              title: 'Opt-in profiles',
              message:
                  'Only people added by an admin and marked searchable can appear in results.',
            ),
            SizedBox(height: 10),
            _AboutCard(
              icon: Icons.cloud_sync_outlined,
              title: 'Simple mobile flow',
              message:
                  'The app captures a face image, sends it to the Django API, and opens the matched profile.',
            ),
            SizedBox(height: 10),
            _AboutCard(
              icon: Icons.admin_panel_settings_outlined,
              title: 'Separate admin panel',
              message:
                  'Profile creation, face photo uploads, and analytics stay in a secure web dashboard.',
            ),
          ],
        ),
      ),
    );
  }
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(message),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
