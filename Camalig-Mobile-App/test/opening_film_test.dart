// The opening film (owner, 2026-12-01: the "Camalig Opening Animation"),
// played by the splash before the welcome pages: every scene draws without
// an error on a phone and a small phone, a tap skips to its last frame, and
// reduce motion shows that frame at once.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/main.dart';
import 'package:camalig_mobile/screens/onboarding/onboarding_screen.dart';
import 'package:camalig_mobile/screens/splash/opening_film.dart';
import 'package:camalig_mobile/screens/splash/splash_screen.dart';

void _viewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  // One frame per scene of the prototype's storyboard, and its edges.
  const moments = [0.0, 0.3, 0.6, 0.9, 1.2, 1.6, 2.0, 2.4, 2.8, 3.1, 3.4, 3.8, 4.1, 4.4, 4.8, 5.0, 5.4];

  for (final size in const [Size(390, 844), Size(320, 568), Size(844, 390)]) {
    testWidgets('every scene draws without an error at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
      _viewport(tester, size);
      for (final t in moments) {
        await tester.pumpWidget(MaterialApp(home: Scaffold(body: OpeningFilm(time: t))));
        expect(tester.takeException(), isNull, reason: 'the film threw at $t s');
      }
      expect(find.text(OpeningFilm.title), findsOneWidget);
      expect(find.text(OpeningFilm.tagline), findsOneWidget);
    });
  }

  testWidgets('the name and tagline rise in at the end, not before', (tester) async {
    _viewport(tester, const Size(390, 844));
    double opacityOf(String text) => tester.widget<Opacity>(find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first).opacity;

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: OpeningFilm(time: 2.0))));
    expect(opacityOf(OpeningFilm.title), 0);
    expect(opacityOf(OpeningFilm.tagline), 0);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: OpeningFilm(time: OpeningFilm.end))));
    expect(opacityOf(OpeningFilm.title), 1);
    expect(opacityOf(OpeningFilm.tagline), 1);
  });

  testWidgets('a tap skips to the last frame, then the welcome pages follow', (tester) async {
    SharedPreferences.setMockInitialValues({});
    _viewport(tester, const Size(390, 844));
    await tester.pumpWidget(const CamaligMobileApp());
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(SplashScreen), findsOneWidget);

    await tester.tap(find.byType(OpeningFilm));
    // The held last frame, then the 800 ms hand-off: far short of the film's
    // own five seconds.
    for (var i = 0; i < 16; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('under reduce motion the last frame shows at once, briefly', (tester) async {
    SharedPreferences.setMockInitialValues({});
    _viewport(tester, const Size(390, 844));
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);

    await tester.pumpWidget(const CamaligMobileApp());
    await tester.pump();
    final film = tester.widget<OpeningFilm>(find.byType(OpeningFilm));
    expect(film.time, OpeningFilm.end, reason: 'reduce motion starts on the last frame');

    await tester.pump(const Duration(milliseconds: 1300));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });
}
