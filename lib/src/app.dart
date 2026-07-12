import 'package:findu/src/models/scan_outcome.dart';
import 'package:findu/src/models/scan_record.dart';
import 'package:findu/src/screens/home_screen.dart';
import 'package:findu/src/services/recognition_service.dart';
import 'package:findu/src/theme/findu_theme.dart';
import 'package:flutter/material.dart';

// ── Render backend configuration ─────────────────────────────────────────────
// After deploying to Render, replace these two values:
//
//  1. [_kBackendUrl]  — your Render service URL, e.g.:
//                       'https://findu-backend.onrender.com'
//
//  2. [_kAuthToken]   — a valid Django token. Obtain it by running:
//       curl -X POST https://YOUR-APP.onrender.com/api/auth/login/ \
//            -d '{"username":"admin","password":"yourpass"}' \
//            -H 'Content-Type: application/json'
//     Copy the "token" value from the response.
//
// For a production app you would fetch the token at login time and store it
// securely with flutter_secure_storage. For now a static token is fine.
// ─────────────────────────────────────────────────────────────────────────────
const String _kBackendUrl = 'https://YOUR-APP-NAME.onrender.com';
const String _kAuthToken = 'PASTE-YOUR-DJANGO-TOKEN-HERE';

class FindUApp extends StatefulWidget {
  const FindUApp({
    this.useCameraPreviewFallback = false,
    this.useApiRecognition = true,
    super.key,
  });

  final bool useCameraPreviewFallback;
  final bool useApiRecognition;

  @override
  State<FindUApp> createState() => _FindUAppState();
}

class _FindUAppState extends State<FindUApp> {
  bool _demoKnownFace = false;
  final List<ScanRecord> _history = [];

  Future<ScanOutcome> _runRecognition(List<int>? imageBytes) async {
    final recognitionService = RecognitionService(
      baseUrl: _kBackendUrl,
      authToken: _kAuthToken,
      useApi: widget.useApiRecognition,
    );
    final outcome = await recognitionService.recognize(
      useDemoMatch: _demoKnownFace,
      imageBytes: imageBytes,
    );

    setState(() {
      _history.insert(0, ScanRecord.fromOutcome(outcome));
    });

    return outcome;
  }

  void _setDemoKnownFace(bool value) {
    setState(() {
      _demoKnownFace = value;
    });
  }

  void _clearHistory() {
    setState(_history.clear);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FindU',
      theme: FindUTheme.light(),
      home: HomeScreen(
        history: _history,
        demoKnownFace: _demoKnownFace,
        useCameraPreviewFallback: widget.useCameraPreviewFallback,
        onRunRecognition: _runRecognition,
        onDemoKnownFaceChanged: _setDemoKnownFace,
        onClearHistory: _clearHistory,
      ),
    );
  }
}

