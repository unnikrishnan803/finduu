import 'package:camera/camera.dart';
import 'package:findu/src/models/scan_outcome.dart';
import 'package:findu/src/screens/no_profile_screen.dart';
import 'package:findu/src/screens/result_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class ScanScreen extends StatefulWidget {
  const ScanScreen({
    required this.runRecognition,
    this.cameraProvider = availableCameras,
    this.useCameraPreviewFallback = false,
    super.key,
  });

  final Future<ScanOutcome> Function(List<int>? imageBytes) runRecognition;
  final Future<List<CameraDescription>> Function() cameraProvider;
  final bool useCameraPreviewFallback;

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  CameraController? _cameraController;
  _ScanStage _stage = _ScanStage.loading;
  String? _errorMessage;
  bool _usingPreviewFallback = false;

  bool get _canCapture {
    return (_stage == _ScanStage.ready || _stage == _ScanStage.qualityError) &&
        (_cameraController?.value.isInitialized == true ||
            _usingPreviewFallback);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _initializeCamera());
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  Future<void> _initializeCamera() async {
    setState(() {
      _stage = _ScanStage.loading;
      _errorMessage = null;
    });

    if (widget.useCameraPreviewFallback || kIsWeb) {
      setState(() {
        _stage = _ScanStage.ready;
        _usingPreviewFallback = true;
      });
      return;
    }

    PermissionStatus permission;
    try {
      permission = await Permission.camera.request();
    } on MissingPluginException {
      setState(() {
        _stage = _ScanStage.ready;
        _usingPreviewFallback = true;
      });
      return;
    }

    if (!permission.isGranted) {
      setState(() {
        _stage = _ScanStage.permissionDenied;
        _errorMessage = 'Camera permission is required to scan faces.';
        _usingPreviewFallback = false;
      });
      return;
    }

    try {
      final cameras = await widget.cameraProvider();
      if (cameras.isEmpty) {
        setState(() {
          _stage = _ScanStage.unavailable;
          _errorMessage = 'No camera found on this device.';
        });
        return;
      }

      final selectedCamera = _preferredCamera(cameras);
      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _cameraController = controller;
        _stage = _ScanStage.ready;
        _usingPreviewFallback = false;
      });
    } on CameraException catch (error) {
      setState(() {
        _stage = _ScanStage.unavailable;
        _errorMessage = _cameraErrorMessage(error);
        _usingPreviewFallback = false;
      });
    } catch (_) {
      setState(() {
        _stage = _ScanStage.unavailable;
        _errorMessage = 'Camera could not be started.';
        _usingPreviewFallback = false;
      });
    }
  }

  CameraDescription _preferredCamera(List<CameraDescription> cameras) {
    for (final camera in cameras) {
      if (camera.lensDirection == CameraLensDirection.front) {
        return camera;
      }
    }
    return cameras.first;
  }

  Future<void> _captureAndRecognize() async {
    if (!_canCapture) {
      return;
    }

    setState(() {
      _stage = _ScanStage.detecting;
      _errorMessage = null;
    });

    try {
      final image = await _cameraController?.takePicture();
      final imageBytes = await image?.readAsBytes();
      if (!mounted) {
        return;
      }

      setState(() {
        _stage = _ScanStage.recognizing;
      });

      final outcome = await widget.runRecognition(imageBytes);
      await Future<void>.delayed(const Duration(milliseconds: 250));

      if (!mounted) {
        return;
      }

      // Quality errors stay on this screen with a helpful message.
      if (outcome.isQualityError) {
        setState(() {
          _stage = _ScanStage.qualityError;
          _errorMessage = outcome.errorMessage;
        });
        return;
      }

      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => outcome.isMatch
              ? ResultScreen(outcome: outcome)
              : const NoProfileScreen(),
        ),
      );
    } on CameraException catch (error) {
      setState(() {
        _stage = _ScanStage.ready;
        _errorMessage = _cameraErrorMessage(error);
      });
    } catch (_) {
      setState(() {
        _stage = _ScanStage.ready;
        _errorMessage = 'Could not capture the face. Try again.';
      });
    }
  }

  String _cameraErrorMessage(CameraException error) {
    return switch (error.code) {
      'CameraAccessDenied' => 'Camera permission was denied.',
      'CameraAccessDeniedWithoutPrompt' =>
        'Camera permission is blocked. Enable it from app settings.',
      'CameraAccessRestricted' => 'Camera access is restricted on this device.',
      'CameraAccessDeniedWithoutPromptAndNoRedirect' =>
        'Camera permission is blocked for this app.',
      _ => error.description ?? 'Camera could not be started.',
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF102A2D),
      appBar: AppBar(
        backgroundColor: const Color(0xFF102A2D),
        foregroundColor: Colors.white,
        title: const Text('Camera'),
        actions: [
          IconButton(
            tooltip: 'Retry camera',
            onPressed: _stage == _ScanStage.loading ? null : _initializeCamera,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: _CameraFrame(
                    controller: _cameraController,
                    stage: _stage,
                    errorMessage: _errorMessage,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _ScanStatus(stage: _stage, errorMessage: _errorMessage),
              // Quality-error detail shown below the status line.
              if (_stage == _ScanStage.qualityError && _errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    _errorMessage!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('scan-capture-button'),
                onPressed: _canCapture ? _captureAndRecognize : null,
                icon: _stage == _ScanStage.recognizing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : const Icon(Icons.center_focus_strong),
                label: Text(
                  _stage == _ScanStage.recognizing
                      ? 'Recognizing...'
                      : 'Capture & Recognize',
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: Theme.of(context).colorScheme.secondary,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _ScanStage {
  loading,
  ready,
  detecting,
  recognizing,
  /// The backend quality gate rejected the image (no face, blurry, etc.).
  /// The screen stays visible so the user can adjust and retry.
  qualityError,
  permissionDenied,
  unavailable,
}

class _CameraFrame extends StatelessWidget {
  const _CameraFrame({
    required this.controller,
    required this.stage,
    required this.errorMessage,
  });

  final CameraController? controller;
  final _ScanStage stage;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFF163A3F)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (controller?.value.isInitialized == true)
                CameraPreview(controller!)
              else
                _CameraFallback(stage: stage, errorMessage: errorMessage),
              CustomPaint(
                painter: _FaceReticlePainter(
                  color: stage == _ScanStage.recognizing
                      ? Theme.of(context).colorScheme.secondary
                      : Colors.white,
                ),
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 16,
                child: _StatusPanel(stage: stage),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CameraFallback extends StatelessWidget {
  const _CameraFallback({required this.stage, required this.errorMessage});

  final _ScanStage stage;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final isError =
        stage == _ScanStage.permissionDenied || stage == _ScanStage.unavailable;

    return ColoredBox(
      color: const Color(0xFF163A3F),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isError
                    ? Icons.no_photography_outlined
                    : Icons.camera_alt_outlined,
                color: Colors.white,
                size: 56,
              ),
              const SizedBox(height: 12),
              Text(
                isError
                    ? errorMessage ?? 'Camera unavailable'
                    : 'Starting camera...',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScanStatus extends StatelessWidget {
  const _ScanStatus({required this.stage, required this.errorMessage});

  final _ScanStage stage;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final status = switch (stage) {
      _ScanStage.loading => 'Starting camera',
      _ScanStage.ready => 'Camera ready. Align the face inside the frame.',
      _ScanStage.detecting => 'Face captured',
      _ScanStage.recognizing => 'Recognition running',
      _ScanStage.qualityError => 'Image quality check failed — try again.',
      _ScanStage.permissionDenied => errorMessage ?? 'Camera permission denied',
      _ScanStage.unavailable => errorMessage ?? 'Camera unavailable',
    };

    return Text(
      status,
      textAlign: TextAlign.center,
      style: TextStyle(
        color: stage == _ScanStage.qualityError
            ? Theme.of(context).colorScheme.error
            : Colors.white,
        fontWeight: FontWeight.w800,
        letterSpacing: 0,
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.stage});

  final _ScanStage stage;

  @override
  Widget build(BuildContext context) {
    final icon = switch (stage) {
      _ScanStage.loading => Icons.camera_alt_outlined,
      _ScanStage.ready => Icons.face_outlined,
      _ScanStage.detecting => Icons.task_alt,
      _ScanStage.recognizing => Icons.auto_awesome_motion_outlined,
      _ScanStage.qualityError => Icons.warning_amber_rounded,
      _ScanStage.permissionDenied => Icons.lock_outline,
      _ScanStage.unavailable => Icons.no_photography_outlined,
    };
    final label = switch (stage) {
      _ScanStage.loading => 'Opening camera',
      _ScanStage.ready => 'Ready to scan',
      _ScanStage.detecting => 'Face captured',
      _ScanStage.recognizing => 'Comparing face',
      _ScanStage.qualityError => 'Quality check failed',
      _ScanStage.permissionDenied => 'Permission needed',
      _ScanStage.unavailable => 'Camera unavailable',
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.34),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FaceReticlePainter extends CustomPainter {
  const _FaceReticlePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.88)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.43),
      width: size.width * 0.66,
      height: size.height * 0.42,
    );
    const length = 34.0;

    canvas.drawLine(
      rect.topLeft,
      rect.topLeft + const Offset(length, 0),
      paint,
    );
    canvas.drawLine(
      rect.topLeft,
      rect.topLeft + const Offset(0, length),
      paint,
    );
    canvas.drawLine(
      rect.topRight,
      rect.topRight + const Offset(-length, 0),
      paint,
    );
    canvas.drawLine(
      rect.topRight,
      rect.topRight + const Offset(0, length),
      paint,
    );
    canvas.drawLine(
      rect.bottomLeft,
      rect.bottomLeft + const Offset(length, 0),
      paint,
    );
    canvas.drawLine(
      rect.bottomLeft,
      rect.bottomLeft + const Offset(0, -length),
      paint,
    );
    canvas.drawLine(
      rect.bottomRight,
      rect.bottomRight + const Offset(-length, 0),
      paint,
    );
    canvas.drawLine(
      rect.bottomRight,
      rect.bottomRight + const Offset(0, -length),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _FaceReticlePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
