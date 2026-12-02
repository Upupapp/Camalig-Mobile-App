// The citizen app's remaining scope (owner decisions, 2026-10-15): where and
// how to claim a ready request, the issued document with its verification QR
// and the scan of the signed paper, the encrypted sign-in token, and push
// notifications. Synthetic data; Firebase is replaced by a fake platform.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/request_release.dart';
import 'package:camalig_mobile/services/api_client.dart';
import 'package:camalig_mobile/services/push_service.dart';
import 'package:camalig_mobile/theme/app_colors.dart';
import 'package:camalig_mobile/widgets/request_release_cards.dart';

import 'support/fake_api.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
  await tester.pumpAndSettle();
}

class _FakeKeystore implements SecureTokenStore {
  final values = <String, String>{};
  bool broken = false;

  @override
  Future<String?> read(String key) async => broken ? throw Exception('keystore') : values[key];
  @override
  Future<void> write(String key, String value) async => broken ? throw Exception('keystore') : values[key] = value;
  @override
  Future<void> delete(String key) async => broken ? throw Exception('keystore') : values.remove(key);
}

class _FakePush implements PushPlatform {
  bool permission = true;
  String? currentToken = 'fcm-token-synthetic-0000000000000000000000';
  bool deleted = false;
  final refresh = StreamController<String>.broadcast();
  final foreground = StreamController<PushMessage>.broadcast();
  final opened = StreamController<PushMessage>.broadcast();

  @override
  Future<bool> init() async => true;
  @override
  Future<bool> requestPermission() async => permission;
  @override
  Future<String?> token() async => currentToken;
  @override
  Future<void> deleteToken() async => deleted = true;
  @override
  Stream<String> get onTokenRefresh => refresh.stream;
  @override
  Stream<PushMessage> get onForeground => foreground.stream;
  @override
  Stream<PushMessage> get onOpened => opened.stream;
  @override
  Future<PushMessage?> initialMessage() async => null;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Ready to claim', () {
    test('reads the server\'s pickup details', () {
      final p = RequestPickup.fromApi({
        'office': 'Office of the Punong Barangay',
        'office_contact': '0917 000 0000',
        'office_hours': 'Mon-Fri, 8:00 AM - 5:00 PM',
        'ready_since': '2026-10-14T07:00:00Z',
        'fee_due': 50,
        'bring': ['valid_id', 'reference_number', 'fee'],
      })!;
      expect(p.feeDue, 50);
      expect(p.bring, ['valid_id', 'reference_number', 'fee']);
      expect(RequestPickup.fromApi(null), isNull);
    });

    testWidgets('says where to go, the hours, and what to bring, fee included', (tester) async {
      await _pump(
        tester,
        PickupCard(
          pickup: RequestPickup.fromApi({
            'office': 'Office of the Punong Barangay',
            'office_contact': '0917 000 0000',
            'office_hours': 'Mon-Fri, 8:00 AM - 5:00 PM',
            'fee_due': 50,
            'bring': ['valid_id', 'reference_number', 'fee'],
          })!,
          reference: 'DOK-2026-000123',
          accent: AppColors.brand700,
        ),
      );
      expect(find.text('Ready to claim'), findsOneWidget);
      expect(find.text('Office of the Punong Barangay'), findsOneWidget);
      expect(find.text('Mon-Fri, 8:00 AM - 5:00 PM'), findsOneWidget);
      expect(find.text('A valid ID'), findsOneWidget);
      expect(find.text('Your reference number, DOK-2026-000123'), findsOneWidget);
      expect(find.textContaining('The fee of ₱50'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Call 0917 000 0000')), findsOneWidget);
    });
  });

  group('Issued document', () {
    Map<String, dynamic> doc({
      bool revoked = false,
      String? scan = 'https://example.invalid/files/scan.pdf?signature=x',
    }) => {
      'control_number': 'BC-2026-000042',
      'serial': 'ABCD-EFGH',
      'verify_url': 'https://example.invalid/verify/?code=abcdefgh',
      'issued_on': '2026-10-14',
      'valid_until': '2027-04-14',
      'expired': false,
      'revoked': revoked,
      'revoked_reason': revoked ? 'Issued with the wrong purpose.' : null,
      'has_scan': scan != null || revoked,
      'scan_url': revoked ? null : scan,
    };

    testWidgets('a valid one shows its number, dates, the verification QR and the signed copy', (tester) async {
      await _pump(
        tester,
        IssuedDocumentsCard(documents: [IssuedDocumentInfo.fromApi(doc())!], accent: AppColors.brand700),
      );
      expect(find.text('BC-2026-000042'), findsOneWidget);
      expect(find.text('Valid'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.text('View signed copy'), findsOneWidget);
      expect(find.text('Check online'), findsOneWidget);
    });

    testWidgets('before the scan is attached, the paper is said to be the official copy', (tester) async {
      await _pump(
        tester,
        IssuedDocumentsCard(documents: [IssuedDocumentInfo.fromApi(doc(scan: null))!], accent: AppColors.brand700),
      );
      expect(find.text('View signed copy'), findsNothing);
      expect(find.textContaining('The paper copy you claim is the official document.'), findsOneWidget);
    });

    testWidgets('a revoked one says so and why, with no QR or copy to hand out', (tester) async {
      await _pump(
        tester,
        IssuedDocumentsCard(documents: [IssuedDocumentInfo.fromApi(doc(revoked: true))!], accent: AppColors.brand700),
      );
      expect(find.text('Revoked'), findsOneWidget);
      expect(find.textContaining('Issued with the wrong purpose.'), findsOneWidget);
      expect(find.byType(QrImageView), findsNothing);
      expect(find.text('View signed copy'), findsNothing);
      expect(find.text('Check online'), findsNothing);
    });
  });

  group('Secure sign-in', () {
    late _FakeKeystore keystore;
    setUp(() => ApiClient.secureStore = keystore = _FakeKeystore());
    tearDown(() => ApiClient.secureStore = null);

    test("the token is kept in the phone's secure store, never in plain storage", () async {
      await ApiClient().setToken('t0k3n-synthetic');
      expect(keystore.values['camalig_api_token'], 't0k3n-synthetic');
      expect((await SharedPreferences.getInstance()).getString('camalig_api_token'), isNull);
      expect(await ApiClient().getToken(), 't0k3n-synthetic', reason: 'A fresh launch reads it back.');

      await ApiClient().setToken(null);
      expect(keystore.values, isEmpty);
    });

    test('a token an older version kept in plain storage moves across once, without signing out', () async {
      SharedPreferences.setMockInitialValues({'camalig_api_token': 'older-t0k3n'});
      expect(await ApiClient().getToken(), 'older-t0k3n');
      expect(keystore.values['camalig_api_token'], 'older-t0k3n');
      expect((await SharedPreferences.getInstance()).getString('camalig_api_token'), isNull);
    });

    test('a broken secure store falls back rather than signing the resident out', () async {
      keystore.broken = true;
      await ApiClient().setToken('t0k3n-synthetic');
      expect(await ApiClient().getToken(), 't0k3n-synthetic');
    });
  });

  group('Push', () {
    late _FakePush fake;
    final sent = <String>[];

    setUp(() async {
      sent.clear();
      fake = _FakePush();
      PushService.platform = fake;
      FakeApi.installFull((r) {
        sent.add('${r.method} ${r.path} ${r.body?['platform'] ?? ''} ${r.body?['locale'] ?? ''}'.trim());
        return {'registered': true, 'push': true};
      });
      await PushService.start();
    });
    tearDown(() {
      FakeApi.restore();
      PushService.platform = null;
    });

    test('a signed-in phone registers its token once, in the app\'s language', () async {
      await PushService.register();
      await PushService.register();
      expect(sent, ['POST /citizen/devices android en']);
    });

    test('no permission, no registration', () async {
      fake.permission = false;
      await PushService.register();
      expect(sent, isEmpty);
    });

    test('signing out forgets the phone on the server and drops the token', () async {
      await PushService.register();
      await PushService.unregister();
      expect(sent.last, 'DELETE /citizen/devices');
      expect(fake.deleted, isTrue);
    });

    test('the Camalig notice carries what it opens, and a garbled one opens nothing', () {
      final m = PushNotices.decode(
        '{"title":"Your request was approved","body":"Claim it at the office.","data":{"link":"/dokyu/DOK-2026-000123","ref":"DOK-2026-000123"}}',
      )!;
      expect(m.title, 'Your request was approved');
      expect(m.data['ref'], 'DOK-2026-000123');
      expect(PushNotices.decode('not json'), isNull);
      expect(PushNotices.decode(null), isNull);
    });

    test('a new token from the push service is sent again', () async {
      await PushService.register();
      fake.refresh.add('fcm-token-rotated-000000000000000000000000');
      await Future<void>.delayed(Duration.zero);
      expect(sent.where((s) => s.startsWith('POST')).length, 2);
    });
  });
}
