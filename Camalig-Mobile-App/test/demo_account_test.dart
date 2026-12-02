// The demo account (owner, 2026-12-01): "Try the demo account" on Sign In
// signs in as a verified Camalig resident against the in-app demo backend
// (lib/demo/), through the real sign-in path, and signing out puts the real
// backend back.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/demo/demo_backend.dart';
import 'package:camalig_mobile/demo/demo_identity.dart';
import 'package:camalig_mobile/demo/demo_mode.dart';
import 'package:camalig_mobile/models/access_level.dart';
import 'package:camalig_mobile/screens/auth/login_screen.dart';
import 'package:camalig_mobile/services/api_client.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('the demo backend', () {
    final demoApi = ApiClient(httpClient: DemoBackend.client(), baseUrl: DemoBackend.baseUrl);

    test('a build with no API_BASE_URL runs on it, and nothing leaves the phone', () async {
      // The owner, 2026-12-01: the app is a demo for now, with no backend.
      expect(demoBuild, isTrue, reason: 'tests run without --dart-define=API_BASE_URL');
      final client = defaultApiClient();
      expect(client.baseUrl, DemoBackend.baseUrl);
      expect(Uri.parse(client.baseUrl).host, endsWith('.invalid'), reason: 'an address that can never resolve');
      // Guests read the city's public content from it too.
      expect((await client.getAllPages('/events')), isNotEmpty);
    });

    test('registration says it is not open in the demo', () async {
      await expectLater(
        demoApi.post('/auth/citizen/register', body: {}),
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 'DEMO_ONLY')),
      );
    });

    test('signs in only the demo account', () async {
      final ok = await demoApi.post(
        '/auth/citizen/login',
        body: {'identifier': DemoIdentity.loginIdentifier, 'password': DemoIdentity.loginPassword},
      );
      expect(ok.map['token'], DemoIdentity.token);

      await expectLater(
        demoApi.post('/auth/citizen/login', body: {'identifier': 'someone@example.com', 'password': 'x'}),
        throwsA(isA<ApiException>().having((e) => e.status, 'status', 422)),
      );
    });

    test('its resident is verified, in Camalig', () async {
      final profile = (await demoApi.get('/citizen/profile')).map;
      expect(profile['account_no'], DemoIdentity.accountNo);
      expect(profile['status'], 'Approved');
      expect(profile['access_level'], 'Verified');
      expect(profile['address'], contains('Camalig, Albay'));
    });

    test('a route it does not know is empty, never an error or a 401', () async {
      expect((await demoApi.get('/citizen/something-new')).list, isEmpty);
      expect((await demoApi.post('/citizen/something-new', body: {})).map, isEmpty);
    });

    test('events carry their bundled Camalig posters', () async {
      final events = await demoApi.getAllPages('/events');
      expect(events, isNotEmpty);
      expect(events.whereType<Map>().where((e) => e['image_asset'] != null), isNotEmpty);
    });
  });

  testWidgets('Sign In: "Try the demo account" signs in a verified resident; Sign Out ends the demo', (tester) async {
    final realApi = api;
    final session = CitizenSessionService();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: session, child: const MaterialApp(home: LoginScreen())),
    );
    await tester.pumpAndSettle();

    final button = find.text('Try the demo account');
    await tester.ensureVisible(button);
    await tester.tap(button);
    // The demo backend answers after a short, real-looking delay.
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }

    expect(DemoMode.active.value, isTrue);
    expect(session.account?.id, DemoIdentity.accountNo);
    expect(session.accessLevel, AccessLevel.verified);
    expect(identical(api, realApi), isFalse, reason: 'the demo talks to the demo backend');

    final out = session.logout();
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await out;

    expect(DemoMode.active.value, isFalse);
    expect(session.isSignedIn, isFalse);
    expect(identical(api, realApi), isTrue, reason: 'signing out puts the real backend back');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('camalig_demo_mode'), isNull);
  });
}
