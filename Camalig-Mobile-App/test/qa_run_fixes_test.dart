// What the live QA run of 2026-10-04 found on the Android app against
// staging, pinned so it cannot come back. Each test is named for what a
// resident saw. Nothing here reaches the network.
import 'dart:convert';

import 'package:camalig_mobile/services/api_client.dart';
import 'package:camalig_mobile/services/requests_service.dart';
import 'package:camalig_mobile/utils/banner_memory.dart';
import 'package:camalig_mobile/models/attachment.dart';
import 'package:camalig_mobile/utils/requirement_document_type.dart';
import 'package:camalig_mobile/widgets/app_button.dart';
import 'package:camalig_mobile/widgets/live_banners.dart';
import 'package:camalig_mobile/services/notifications_service.dart';
import 'package:camalig_mobile/widgets/requirement_uploader.dart';
import 'package:camalig_mobile/services/message_language.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_api.dart';

void main() {
  tearDown(FakeApi.restore);

  test('a refused sign-in says what is wrong, not "some fields need correcting"', () {
    const e = ApiException(
      status: 422,
      code: 'VALIDATION_FAILED',
      messageFil: 'May mga field na kailangang itama.',
      messageEn: 'Some fields need to be corrected.',
      fields: {
        'identifier': ['Maling identifier o password. / Invalid identifier or password.'],
      },
    );
    expect(e.explain(), 'Invalid identifier or password.', reason: 'English by default, like the screens (UX-15)');
    expect(e.explain(filipino: true), 'Maling identifier o password.');
    expect(e.explain(filipino: false), 'Invalid identifier or password.');

    const plain = ApiException(status: 500, messageEn: 'Server error', messageFil: 'May mali');
    expect(plain.explain(filipino: false), 'Server error', reason: 'no field message: the envelope');
  });

  test('a replaced document stays on the correction list, so Resubmit stays', () async {
    api = ApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {
              'ref': 'TUL-2026-00001',
              'type': 'tulong',
              'status': 'Needs Requirements',
              'history': [
                {'from': 'Initial Screening', 'to': 'Needs Requirements', 'at': '2026-10-04T01:00:00Z'},
              ],
              'needs_correction': [
                {'key': 'valid_id', 'label': 'Valid ID', 'reason': 'Unreadable', 'remarks': 'Clearer copy', 'resolved': true},
                {'key': 'indigency', 'label': 'Certificate of Indigency', 'reason': 'Expired', 'remarks': null, 'resolved': false},
              ],
              'can_resubmit': false,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      baseUrl: 'https://test.invalid',
    );
    final service = RequestsService();
    addTearDown(service.dispose);

    final r = await service.loadDetail('TUL-2026-00001');

    expect(r.flaggedRequirements.map((f) => f.id), ['valid_id', 'indigency']);
    expect(r.flaggedRequirements.first.isResolved, isTrue);
    expect(r.flaggedRequirements.last.isResolved, isFalse);
  });

  test('the history of a request starts with when it was filed', () async {
    api = ApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {
              'ref': 'TUL-2026-00009',
              'type': 'tulong',
              'status': 'Needs Requirements',
              'submitted': '2026-10-04T06:16:00Z',
              'history': [
                {'from': 'Submitted', 'to': 'Initial Screening', 'at': '2026-10-04T06:21:00Z'},
                {'from': 'Initial Screening', 'to': 'Needs Requirements', 'at': '2026-10-04T06:21:30Z'},
              ],
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      baseUrl: 'https://test.invalid',
    );
    final service = RequestsService();
    addTearDown(service.dispose);

    final r = await service.loadDetail('TUL-2026-00009');

    expect(r.statusHistory.map((h) => h.status), ['Submitted', 'Initial Screening', 'Needs Requirements']);
    expect(r.statusHistory.first.at, DateTime.utc(2026, 10, 4, 6, 16));
  });

  test('a request with a fee carries its amount, status and receipt; a free one has none', () async {
    var paid = true;
    api = ApiClient(
      httpClient: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'data': {
              'ref': 'DOK-2026-00009',
              'type': 'dokyu',
              'status': 'Under Verification',
              'submitted': '2026-10-05T01:00:00Z',
              'payment': paid ? {'ref': 'PAY-2026-00009', 'amount': 30, 'status': 'Approved', 'receipt_no': 'OR-2026-0000009'} : null,
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        ),
      ),
      baseUrl: 'https://test.invalid',
    );
    final service = RequestsService();
    addTearDown(service.dispose);

    final r = await service.loadDetail('DOK-2026-00009');
    expect(r.payment?.amount, 30);
    expect(r.payment?.isPaid, isTrue);
    expect(r.payment?.receiptNo, 'OR-2026-0000009');

    paid = false;
    final free = await service.loadDetail('DOK-2026-00009');
    expect(free.payment, isNull);
  });

  test('the banners staff publish are read from the live list', () async {
    api = ApiClient(
      httpClient: MockClient((req) async {
        expect(req.url.path, endsWith('/banners'));
        return http.Response(
          jsonEncode({
            'data': [
              {
                'id': 4,
                'title': 'Sample Fiesta',
                'subtitle': 'Sample line',
                'alt_text': 'Sample plaza at dusk',
                'cta_label': 'View',
                'cta_route': 'citizen.events',
                'theme': 'from-purple-600 to-navy-900',
                'placement': 'home',
                'order': 1,
                'image_url': '/api/v1/media/banner-4?signature=synthetic',
              },
              {'id': 5, 'title': '', 'theme': null},
              {'id': '6', 'title': 'Sample Notice', 'alt_text': '', 'image_url': null},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUrl: 'https://test.invalid',
    );

    final banners = await LiveBanner.load();
    expect(banners, hasLength(2), reason: 'a banner without a title is skipped');
    final fiesta = banners.first;
    expect(fiesta.title, 'Sample Fiesta');
    expect(fiesta.action, isNotNull, reason: 'the events button opens the Events tab');
    // A signed media link, resolved against the API like a Balita photo.
    expect(fiesta.imageUrl, 'https://test.invalid/api/v1/media/banner-4?signature=synthetic');
    expect(fiesta.imageLabel, 'Sample plaza at dusk');
    expect(banners.last.id, 6);
    expect(banners.last.imageUrl, isNull);
    expect(banners.last.imageLabel, 'Sample Notice', reason: 'no alt text: the title is said');
    expect(LiveBanner.fromApi(const {'title': 'x', 'cta_route': 'citizen.dashboard'}).action, isNull, reason: 'Home itself is the dashboard');
  });

  testWidgets('a live banner shows its title, subtitle and button', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LiveBannersStrip(
            banners: [
              LiveBanner(title: 'Sample Fiesta', subtitle: 'Sample line', ctaLabel: 'View', ctaRoute: 'citizen.events'),
              LiveBanner(title: 'Second sample', ctaLabel: 'Hidden', ctaRoute: 'citizen.dashboard'),
            ],
          ),
        ),
      ),
    );
    expect(find.text('Sample Fiesta'), findsOneWidget);
    expect(find.text('Sample line'), findsOneWidget);
    expect(find.text('View'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('Second sample'), findsOneWidget);
    expect(find.text('Hidden'), findsNothing, reason: 'no button where it would lead to this same screen');
  });

  testWidgets("a live banner's picture fills the card, centred, and is described by its alt text", (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: LiveBannersStrip(
            banners: [
              LiveBanner(
                title: 'Sample Fiesta',
                imageUrl: 'https://test.invalid/api/v1/media/banner-4?signature=synthetic',
                altText: 'Sample plaza at dusk',
              ),
            ],
          ),
        ),
      ),
    );
    final picture = tester.widget<Image>(find.byType(Image));
    expect(picture.fit, BoxFit.cover);
    expect(picture.alignment, Alignment.center);
    expect(picture.semanticLabel, 'Sample plaza at dusk');
    expect((picture.image as NetworkImage).url, 'https://test.invalid/api/v1/media/banner-4?signature=synthetic');
  });

  test('a Sakuna alert in the feed is offered as a pop-up once', () async {
    // These notices are checked in Filipino, the language chosen in Settings
    // (English is the default since the live test of 2026-10-07, UX-15).
    MessageLanguage.filipino.value = true;
    addTearDown(() => MessageLanguage.filipino.value = false);
    SharedPreferences.setMockInitialValues({});
    api = ApiClient(
      httpClient: MockClient((req) async {
        if (req.method == 'POST') return http.Response('{"data":{}}', 200, headers: {'content-type': 'application/json'});
        return http.Response(
          jsonEncode({
            'data': [
              {'id': 7, 'category': 'sakuna', 'title': {'fil': 'Pagsasanay', 'en': 'Drill'}, 'body': {'fil': 'Pagsubok', 'en': 'Test'}, 'pill': 'Information', 'unread': true, 'popup': true, 'time': '2026-10-05T02:00:00Z'},
              {'id': 6, 'category': 'dokyu', 'title': {'en': 'Approved'}, 'body': {'en': 'x'}, 'unread': true, 'popup': false, 'time': '2026-10-05T01:00:00Z'},
            ],
            'meta': {'page': 1, 'last_page': 1},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
      baseUrl: 'https://test.invalid',
    );
    final service = NotificationsService();
    addTearDown(service.dispose);
    await service.loadServer();

    final alert = service.pendingAlert;
    expect(alert?.id, 7);
    expect(alert?.title, 'Pagsasanay', reason: 'Filipino first, like every server message');
    await service.alertShown(alert!);
    expect(service.pendingAlert, isNull, reason: 'shown once, then read');
  });

  test('each promotional poster is shown once on a phone, not on every app start', () async {
    SharedPreferences.setMockInitialValues({});
    var shown = 0;

    await BannerMemory.showOnce('assets/images/Dokyu Tab.png', () => shown++);
    await BannerMemory.showOnce('assets/images/Dokyu Tab.png', () => shown++);
    expect(shown, 1);

    await BannerMemory.showOnce('assets/images/Tulong Tab.png', () => shown++);
    expect(shown, 2, reason: 'another poster still shows');
  });

  testWidgets('a screen reader reaches Replace on its own inside a correction card', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              const Text('Application Needs Correction'),
              const Text('Reason: the ID is cut off'),
              RequirementUploader(
                requirement: const RequirementInfo(label: 'Valid ID', documentType: 'Valid ID', isRequired: true),
                attachment: Attachment(
                  id: 'a1',
                  fileName: 'valid-id-sample.pdf',
                  category: AttachmentCategory.pdf,
                  sizeBytes: 41000,
                  addedAt: DateTime(2026, 10, 4),
                  documentTypeLabel: 'Valid ID',
                ),
                accent: Colors.purple,
                existingMasterDoc: null,
                showTitle: false,
                onAttachNew: (_) {},
                onUseExisting: () {},
              ),
            ],
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.text('Replace'));
    expect(node.label, 'Replace', reason: 'its own node, not merged into the card');
    expect(node.getSemanticsData().flagsCollection.isButton, isTrue);
    handle.dispose();
  });

  testWidgets('a disabled button looks disabled', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppButton(label: 'Resubmit Application', onPressed: null),
            ],
          ),
        ),
      ),
    );
    final dimmed = tester.widget<Opacity>(
      find.ancestor(of: find.text('Resubmit Application'), matching: find.byType(Opacity)).first,
    );
    expect(dimmed.opacity, lessThan(1));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppButton(label: 'Resubmit Application', onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    final active = tester.widget<Opacity>(
      find.ancestor(of: find.text('Resubmit Application'), matching: find.byType(Opacity)).first,
    );
    expect(active.opacity, 1);
  });
}
