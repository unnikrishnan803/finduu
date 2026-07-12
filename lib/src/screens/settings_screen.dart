import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.demoKnownFace,
    required this.onDemoKnownFaceChanged,
    super.key,
  });

  final bool demoKnownFace;
  final ValueChanged<bool> onDemoKnownFaceChanged;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late bool _demoKnownFace;

  @override
  void initState() {
    super.initState();
    _demoKnownFace = widget.demoKnownFace;
  }

  void _setDemoKnownFace(bool value) {
    setState(() {
      _demoKnownFace = value;
    });
    widget.onDemoKnownFaceChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          children: [
            Card(
              child: SwitchListTile(
                key: const Key('settings-demo-known-face'),
                value: _demoKnownFace,
                onChanged: _setDemoKnownFace,
                secondary: const Icon(Icons.science_outlined),
                title: const Text('Demo match result'),
                subtitle: const Text(
                  'Uses a neutral sample until the Django API is connected.',
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Card(
              child: ListTile(
                leading: Icon(Icons.api_outlined),
                title: Text('API endpoint'),
                subtitle: Text('Django REST API integration placeholder'),
              ),
            ),
            const SizedBox(height: 10),
            const Card(
              child: ListTile(
                leading: Icon(Icons.lock_outline),
                title: Text('Access'),
                subtitle: Text(
                  'Face search should require a registered user token.',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
