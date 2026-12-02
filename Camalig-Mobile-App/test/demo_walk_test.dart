// The demo account, walked: the whole app signed in as the demo resident, every
// tab opened, and no screen in an error state. Each screen reads the in-app
// demo backend (lib/demo/) through its real parser, so a demo payload that
// does not match a parser shows here as "Something went wrong".
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/demo/demo_mode.dart';
import 'package:camalig_mobile/services/api_client.dart';

import 'support/start_app.dart';

Future<void> _settle(WidgetTester tester) async {
  // The demo backend answers after a short delay; let every load finish.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

/// Closes a tab's promotional poster (or any pop-up) if one is open.
Future<void> _closePopups(WidgetTester tester) async {
  for (var i = 0; i < 3 && find.byType(Dialog).evaluate().isNotEmpty; i++) {
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.pop();
    await _settle(tester);
  }
}

void _expectNoError(WidgetTester tester, String where) {
  expect(find.text('Something went wrong'), findsNothing, reason: '$where shows an error');
  expect(find.textContaining('Authentication is required'), findsNothing, reason: '$where says sign-in is required');
}

void main() {
  testWidgets('signed in as the demo resident, every tab opens without an error', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final realApi = api;
    addTearDown(() async {
      await DemoMode.stop();
      api = realApi;
    });

    await pumpAppToSignIn(tester);
    final demo = find.text('Try the demo account');
    await tester.ensureVisible(demo);
    await tester.tap(demo);
    await _settle(tester);
    await _closePopups(tester);

    expect(DemoMode.active.value, isTrue);
    // The ribbon marks the demo account only in a build with a real backend;
    // a demo build (as here, with no API_BASE_URL) is all sample data.
    expect(
      find.byWidgetPredicate((w) => w is Banner && w.message == 'DEMO'),
      demoBuild ? findsNothing : findsOneWidget,
      reason: 'the DEMO ribbon marks the demo account in a real build only',
    );
    _expectNoError(tester, 'Home');

    for (final tab in ['Balita', 'Events', 'Emergency', 'Home']) {
      final target = find.text(tab).last;
      await tester.tap(target, warnIfMissed: false);
      await _settle(tester);
      await _closePopups(tester);
      _expectNoError(tester, tab);
    }

    for (final service in ['Dokyu', 'Tulong']) {
      await tester.tap(find.byKey(const ValueKey('nav-center-action')), warnIfMissed: false);
      await _settle(tester);
      final entry = find.text(service);
      if (entry.evaluate().isEmpty) fail('$service is not offered by the centre button');
      await tester.tap(entry.last, warnIfMissed: false);
      await _settle(tester);
      await _closePopups(tester);
      _expectNoError(tester, service);
    }
  });
}
