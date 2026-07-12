import 'package:findu/src/models/findu_profile.dart';

/// Represents the outcome of a face recognition scan.
///
/// Three terminal states are possible:
/// * [ScanOutcome.match] — a profile was recognised above the confidence
///   threshold.
/// * [ScanOutcome.notFound] — recognition ran successfully but no match was
///   found (unknown person).
/// * [ScanOutcome.qualityError] — the image was rejected before recognition
///   ran (e.g. no face detected, blurry image, multiple people in frame).
class ScanOutcome {
  /// Internal constructor — use the named factories below.
  const ScanOutcome._internal({
    required this.confidence,
    required this.isQualityError,
    this.profile,
    this.errorMessage,
  });

  factory ScanOutcome.match(
    FindUProfile profile, {
    required double confidence,
  }) {
    return ScanOutcome._internal(
      profile: profile,
      confidence: confidence,
      isQualityError: false,
    );
  }

  factory ScanOutcome.notFound() {
    return const ScanOutcome._internal(
      confidence: 0,
      isQualityError: false,
    );
  }

  /// The server-side quality gate rejected the image.
  ///
  /// [message] is a human-readable explanation (e.g. "No face detected.
  /// Make sure your face is clearly visible and well-lit.").
  factory ScanOutcome.qualityError(String message) {
    return ScanOutcome._internal(
      confidence: 0,
      isQualityError: true,
      errorMessage: message,
    );
  }

  final FindUProfile? profile;
  final double confidence;

  /// Non-null only when [isQualityError] is true.
  final String? errorMessage;

  /// True when the scan produced a recognised profile.
  bool get isMatch => profile != null;

  /// True when the image was rejected by the quality gate before recognition.
  final bool isQualityError;
}
