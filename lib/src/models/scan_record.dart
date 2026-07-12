import 'package:findu/src/models/scan_outcome.dart';

class ScanRecord {
  const ScanRecord({
    required this.id,
    required this.scannedAt,
    required this.matched,
    required this.title,
    required this.confidence,
  });

  final String id;
  final DateTime scannedAt;
  final bool matched;
  final String title;
  final double confidence;

  factory ScanRecord.fromOutcome(ScanOutcome outcome) {
    final scannedAt = DateTime.now();
    return ScanRecord(
      id: scannedAt.microsecondsSinceEpoch.toString(),
      scannedAt: scannedAt,
      matched: outcome.isMatch,
      title: outcome.profile?.name ?? 'No profile found',
      confidence: outcome.confidence,
    );
  }
}
