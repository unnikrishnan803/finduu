import 'package:findu/src/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('FindU scans a known face and opens the profile card', (
    tester,
  ) async {
    await tester.pumpWidget(
      const FindUApp(useCameraPreviewFallback: true, useApiRecognition: false),
    );

    expect(find.text('FindU'), findsOneWidget);
    expect(find.text('Scan Face'), findsOneWidget);
    expect(find.text('About FindU'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-settings-button')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('settings-demo-known-face')));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-scan-button')));
    await _completeScan(tester);

    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Admin Added User'), findsOneWidget);
    expect(find.text('FindU Member'), findsOneWidget);
    expect(find.text('Admin managed'), findsOneWidget);
    expect(find.text('Face scan'), findsOneWidget);
    expect(find.text('Public profile'), findsWidgets);
  });

  testWidgets('FindU shows no profile found by default', (tester) async {
    await tester.pumpWidget(
      const FindUApp(useCameraPreviewFallback: true, useApiRecognition: false),
    );

    await tester.tap(find.byKey(const Key('home-scan-button')));
    await _completeScan(tester);

    expect(find.text('No profile found.'), findsOneWidget);
    expect(
      find.text('This face did not match any opted-in profile.'),
      findsOneWidget,
    );
  });
}

Future<void> _completeScan(WidgetTester tester) async {
  await tester.pump();
  await tester.pumpAndSettle();
  expect(
    find.text('Camera ready. Align the face inside the frame.'),
    findsOneWidget,
  );

  await tester.tap(find.byKey(const Key('scan-capture-button')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  await tester.pump();
  expect(find.text('Recognition running'), findsOneWidget);

  await tester.pump(const Duration(milliseconds: 850));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 250));
  await tester.pumpAndSettle();
}
