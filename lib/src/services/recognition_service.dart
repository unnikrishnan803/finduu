import 'dart:convert';

import 'package:findu/src/models/findu_profile.dart';
import 'package:findu/src/models/scan_outcome.dart';
import 'package:http/http.dart' as http;

/// Sends a captured JPEG frame to the backend face-search endpoint and
/// returns a [ScanOutcome].
///
/// The backend runs an InsightFace pipeline:
/// 1. Detect & quality-check the face (single face, confidence ≥ 0.80).
/// 2. Generate a 512-d ArcFace embedding.
/// 3. Compare against all enrolled [FaceEmbeddingVector] rows via cosine
///    similarity.
/// 4. Return the best-matching profile (if score ≥ threshold) or `matched:
///    false`.
///
/// HTTP status codes
/// -----------------
/// * 200 — recognition ran; see `matched` field in the JSON body.
/// * 422 — quality gate rejected the image (see `detail` in the body).
/// * Other — treated as a transient error → [ScanOutcome.notFound].
///
/// SETUP — after deploying to Render:
/// -----------------------------------
/// 1. Copy your Render service URL (e.g. https://findu-backend.onrender.com)
/// 2. Replace the [baseUrl] default value below with your URL.
/// 3. Set [authToken] to a valid Django auth token (obtained via
///    POST /api/auth/login/ with admin credentials).
class RecognitionService {
  const RecognitionService({
    // ── Replace this with your Render service URL after deployment ──────────
    this.baseUrl = 'https://YOUR-APP-NAME.onrender.com',
    this.useApi = true,
    this.authToken,
  });

  final String baseUrl;
  final bool useApi;

  /// Django Token auth — obtain via POST /api/auth/login/
  /// Leave null to send unauthenticated requests (will return 401).
  final String? authToken;

  Future<ScanOutcome> recognize({
    required bool useDemoMatch,
    List<int>? imageBytes,
  }) async {
    if (useDemoMatch) {
      await Future<void>.delayed(const Duration(milliseconds: 850));
      return ScanOutcome.match(FindUProfile.sample(), confidence: 0.94);
    }

    if (!useApi) {
      await Future<void>.delayed(const Duration(milliseconds: 850));
      return ScanOutcome.notFound();
    }

    try {
      final response = await _postImage(imageBytes).timeout(
        const Duration(seconds: 30), // Render free tier may cold-start (~15 s)
      );

      // ── Quality error (HTTP 422) ──────────────────────────────────────────
      if (response.statusCode == 422) {
        final payload = _parseJson(response.body);
        final detail = (payload?['detail'] as String?) ??
            'Image quality check failed. Try again with better lighting.';
        return ScanOutcome.qualityError(detail);
      }

      // ── Any other non-2xx ─────────────────────────────────────────────────
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return ScanOutcome.notFound();
      }

      // ── Successful recognition response (HTTP 200) ────────────────────────
      final payload = _parseJson(response.body);
      if (payload == null) return ScanOutcome.notFound();

      final matched = payload['matched'] == true;
      final profileJson = payload['profile'];
      if (!matched || profileJson is! Map<String, dynamic>) {
        return ScanOutcome.notFound();
      }

      final confidence =
          (payload['confidence'] as num?)?.toDouble() ?? 0.0;
      return ScanOutcome.match(
        FindUProfile.fromJson(profileJson),
        confidence: confidence,
      );
    } catch (_) {
      return ScanOutcome.notFound();
    }
  }

  /// Builds and sends a multipart/form-data POST to the `/api/scan/` endpoint.
  ///
  /// Sends the Django token in the Authorization header so the backend
  /// recognises the request as authenticated.
  Future<http.Response> _postImage(List<int>? imageBytes) {
    final headers = <String, String>{};
    if (authToken != null && authToken!.isNotEmpty) {
      headers['Authorization'] = 'Token $authToken';
    }

    if (imageBytes == null || imageBytes.isEmpty) {
      return http.post(
        Uri.parse('$baseUrl/api/scan/'),
        headers: {...headers, 'Content-Type': 'application/json'},
        body: jsonEncode(<String, dynamic>{}),
      );
    }

    final request = http.MultipartRequest(
      'POST',
      Uri.parse('$baseUrl/api/scan/'),
    )
      ..headers.addAll(headers)
      ..files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: 'scan.jpg',
        ),
      );

    return request.send().then(http.Response.fromStream);
  }

  Map<String, dynamic>? _parseJson(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map<String, dynamic> ? decoded : null;
    } catch (_) {
      return null;
    }
  }
}
