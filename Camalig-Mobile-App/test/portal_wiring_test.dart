// The citizen-portal features that used to be simulated on the device, now
// against esperanza-backend: Report a Problem (support tickets), profile
// edits and contact changes, the Digital ID card, and the Master File
// (Papeles wallet). Notifications and the resident profile have their own
// files (notifications_test, resident_profile_service_test).
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/attachment.dart';
import 'package:camalig_mobile/models/citizen_account.dart';
import 'package:camalig_mobile/screens/profile/digital_id_screen.dart';
import 'package:camalig_mobile/services/api_client.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/master_file_service.dart';
import 'package:camalig_mobile/services/support_service.dart';

import 'support/fake_api.dart';
import 'support/wallet_fixture.dart';

CitizenAccount _account({String status = 'Approved'}) => CitizenAccount(
  id: 'CAM-TEST-0100',
  firstName: 'Testa',
  lastName: 'Sintetiko',
  email: '',
  mobile: '09170000000',
  barangay: 'Poblacion',
  purok: '',
  address: '',
  birthdate: '',
  sex: '',
  civilStatus: '',
  occupation: '',
  profileCompleteness: 50,
  status: status,
);

Map<String, dynamic> _profile({String occupation = 'Fisher', String mobile = '09170000000'}) => {
  'account_no': 'CAM-TEST-0100',
  'first_name': 'Testa',
  'last_name': 'Sintetiko',
  'barangay': 'Poblacion',
  'occupation': occupation,
  'mobile': mobile,
  'status': 'Approved',
  'profile_completeness': 70,
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(FakeApi.restore);

  test('Report a Problem files a real ticket with a backend category', () async {
    FakeApiRequest? sent;
    FakeApi.installFull((r) {
      sent = r;
      return {'ref': 'TKT-2026-0042', 'status': 'Submitted'};
    });
    final ref = await SupportService.fileTicket(category: 'App Problem', subject: ' Crash ', body: ' On open ');
    expect(ref, 'TKT-2026-0042');
    expect(sent!.path, '/citizen/support/tickets');
    expect(sent!.body, {'category': 'App Problem', 'subject': 'Crash', 'body': 'On open'});
    expect(SupportService.categories, ['Account & Login', 'Dokyu', 'Tulong', 'Technical Issue', 'App Problem', 'Other']);
  });

  group('profile edits', () {
    Future<CitizenSessionService> signedIn() async {
      final session = CitizenSessionService();
      addTearDown(session.dispose);
      await pumpEventQueue();
      await session.login(_account());
      return session;
    }

    test('saveProfile PUTs only the changes and adopts the server profile', () async {
      FakeApiRequest? sent;
      FakeApi.installFull((r) {
        sent = r;
        return _profile(occupation: 'Teacher');
      });
      final session = await signedIn();
      await session.saveProfile({'occupation': 'Teacher'});
      expect(sent!.method, 'PUT');
      expect(sent!.path, '/citizen/profile');
      expect(sent!.body, {'occupation': 'Teacher'});
      expect(session.account!.occupation, 'Teacher');
      expect(session.account!.profileCompleteness, 70);
    });

    test('a verified account is identity-locked', () async {
      final session = await signedIn();
      expect(session.identityLocked, isTrue);
    });

    test('a new mobile number changes only after the code is verified', () async {
      final paths = <String>[];
      FakeApi.installFull((r) {
        paths.add(r.path);
        if (r.path == '/citizen/profile/contact') return {'channel': 'mobile', 'destination': '0918****321'};
        return _profile(mobile: '09181234321');
      });
      final session = await signedIn();
      final masked = await session.requestContactChange(channel: 'mobile', value: '09181234321');
      expect(masked, '0918****321');
      expect(session.account!.mobile, '09170000000');
      await session.verifyContactChange('123456');
      expect(paths, ['/citizen/profile/contact', '/citizen/profile/contact/verify']);
      expect(session.account!.mobile, '09181234321');
    });
  });

  testWidgets('Digital ID renders the LGU card with its verification QR', (tester) async {
    FakeApi.installFull((r) => r.path == '/citizen/wallet' ? walletJson() : throw const FakeApiError());
    final session = CitizenSessionService();
    await tester.runAsync(() async {
      await pumpEventQueue();
      await session.login(_account());
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<CitizenSessionService>.value(
        value: session,
        child: const MaterialApp(home: DigitalIdScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Testa Sintetiko'), findsOneWidget);
    // The number is on both faces of the card; the QR side says it is verified.
    expect(find.text('CAM-TEST-0100'), findsNWidgets(2));
    expect(find.text('Valid'), findsOneWidget);
    expect(find.text('Valid · Verified by LGU'), findsOneWidget);
    // The Barangay row used to read "Purok 4, Poblacion".
    expect(find.text('Poblacion'), findsOneWidget);
    expect(find.text('PUROK / SITIO'), findsOneWidget);
    expect(find.text('Purok 4'), findsOneWidget);
    // The QR is on the back of the card: tapping the card turns it over.
    expect(find.byType(QrImageView).hitTestable(), findsNothing);
    await tester.tap(find.text('Testa Sintetiko'));
    await tester.pumpAndSettle();
    expect(find.byType(QrImageView).hitTestable(), findsOneWidget);
    expect(find.text('Tap the card to see your details'), findsOneWidget);
  });

  group('Master File (Papeles)', () {
    test('sync adopts server documents; a saved upload stays on this phone; archive calls the server', () async {
      final dir = await Directory.systemTemp.createTemp('esp_papeles');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/id.jpg')..writeAsBytesSync([1, 2, 3]);
      final calls = <String>[];
      FakeApi.installFull((r) {
        calls.add('${r.method} ${r.path}');
        if (r.method == 'GET') {
          return [
            {'id': 5, 'name': 'Barangay Clearance', 'type': 'Barangay Clearance', 'category': 'Dokyu', 'file_type': 'pdf', 'bytes': 2048, 'uploaded_at': '2026-09-01T00:00:00Z'},
          ];
        }
        if (r.path == '/citizen/papeles') return {'id': 9, 'name': 'Valid ID', 'type': 'Valid ID'};
        return {'archived': true};
      });

      final service = MasterFileService();
      await pumpEventQueue();
      await service.syncFromServer('CAM-TEST-0100');
      expect(service.documentsFor('CAM-TEST-0100').map((d) => d.id), ['pap-5']);
      expect(service.documentsFor('CAM-TEST-0100').single.attachment.category, AttachmentCategory.pdf);

      final saved = await service.saveOrUpdate(
        accountId: 'CAM-TEST-0100',
        documentType: 'Valid ID',
        label: 'Valid ID',
        attachment: Attachment(
          id: 'a1',
          fileName: 'id.jpg',
          category: AttachmentCategory.image,
          sizeBytes: 3,
          localPath: file.path,
          addedAt: DateTime(2026, 9, 28),
          documentTypeLabel: 'Valid ID',
        ),
        origin: 'Dokyu',
      );
      // Not copied into Papeles: the website never did (2026-10-23).
      expect(saved.id, startsWith('mfd-'));
      expect(saved.attachment.localPath, file.path, reason: 'kept for reuse on this device');
      expect(calls.where((c) => c.startsWith('POST')), isEmpty);

      final server = service.documentsFor('CAM-TEST-0100').firstWhere((d) => d.id == 'pap-5');
      await service.archive('CAM-TEST-0100', server);
      expect(calls.last, 'POST /citizen/papeles/5/archive');
      expect(service.documentsFor('CAM-TEST-0100').map((d) => d.id), isNot(contains('pap-5')));
    });

    test('an upload that fails offline keeps the local copy', () async {
      final dir = await Directory.systemTemp.createTemp('esp_papeles');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/id.jpg')..writeAsBytesSync([1]);
      api = ApiClient(httpClient: null, baseUrl: 'http://127.0.0.1:9');
      final service = MasterFileService();
      await pumpEventQueue();
      final saved = await service.saveOrUpdate(
        accountId: 'A',
        documentType: 'Valid ID',
        label: 'Valid ID',
        attachment: Attachment(
          id: 'a1',
          fileName: 'id.jpg',
          category: AttachmentCategory.image,
          sizeBytes: 1,
          localPath: file.path,
          addedAt: DateTime(2026, 9, 28),
          documentTypeLabel: 'Valid ID',
        ),
        origin: 'Dokyu',
      );
      expect(saved.id, startsWith('mfd-'));
      expect(service.documentsFor('A'), hasLength(1));
    });
  });

  test('an upload whose file has vanished is an ApiException, not an I/O error', () async {
    FakeApi.installFull((_) => {'id': 1});
    await expectLater(
      api.postMultipart('/citizen/papeles', filePath: '/nonexistent/pil.jpg', fileField: 'file'),
      throwsA(isA<ApiException>()),
    );
  });
}
