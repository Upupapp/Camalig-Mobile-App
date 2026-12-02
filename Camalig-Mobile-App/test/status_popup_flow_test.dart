// The clay status pop-ups on the request page (owner, 2026-12-01): a status
// notification opens its request and shows that step's pop-up over it, the
// first time only (remembered across restarts), only while it is still true,
// and never when the request is opened another way. The buttons close onto
// what Camalig's page has: the claim details, the flagged document's replace
// control, Apply Again. Last, every one of the six is reachable from the demo
// account's own notifications. All data here is synthetic.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/demo/demo_backend.dart';
import 'package:camalig_mobile/screens/notifications/notifications_screen.dart';
import 'package:camalig_mobile/screens/shared/new_request_screen.dart';
import 'package:camalig_mobile/screens/shared/request_detail_screen.dart';
import 'package:camalig_mobile/screens/shared/service_request_wizard_screen.dart';
import 'package:camalig_mobile/services/api_client.dart';
import 'package:camalig_mobile/services/balita_service.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/master_file_service.dart';
import 'package:camalig_mobile/services/mock_catalog.dart';
import 'package:camalig_mobile/services/notification_feed.dart';
import 'package:camalig_mobile/services/notifications_service.dart';
import 'package:camalig_mobile/services/requests_service.dart';
import 'package:camalig_mobile/services/resident_profile_service.dart';
import 'package:camalig_mobile/services/status_popup.dart';
import 'package:camalig_mobile/widgets/request_release_cards.dart';

import 'support/dokyu_tulong_fixtures.dart';
import 'support/fake_api.dart';

final _title = find.byKey(const ValueKey('status-popup-title'));
final _button = find.byKey(const ValueKey('status-popup-button'));
final _close = find.byKey(const ValueKey('status-popup-close'));

const _id = 'One (1) valid government-issued ID';

Map<String, dynamic> _request(String ref, String status, {String type = 'dokyu', String service = 'Barangay Business Clearance'}) => {
  'ref': ref,
  'type': type,
  'service': service,
  'status': status,
  'submitted': '2026-11-20T08:00:00Z',
  'office': 'Barangay Hall',
};

final _approved = _request('CAM-DOC-2026-000601', 'Approved');
final _verifying = _request('CAM-DOC-2026-000602', 'Under Verification');
final _released = _request('CAM-DOC-2026-000603', 'Released');
final _ready = {
  ..._request('CAM-DOC-2026-000604', 'Mark to Release', service: 'Certificate of Residency'),
  'pickup': {
    'office': 'Barangay Hall',
    'office_hours': 'Mon-Fri, 8:00 AM - 5:00 PM',
    'ready_since': '2026-11-25T07:00:00Z',
    'bring': ['valid_id', 'reference_number'],
  },
  'payment': {'amount': 50, 'status': 'Approved', 'receipt_no': 'OR-2026-0000001'},
};
final _flagged = {
  ..._request('CAM-DOC-2026-000605', 'Under Review', service: 'Barangay Certification'),
  'requirements': [
    {
      'key': 'req_1',
      'label': _id,
      'status': 'Rejected',
      'attachable': false,
      'replaceable': true,
      'reason': 'Unreadable',
      'remarks': 'The photo is blurred.',
      'file': {'name': 'id-photo.jpg', 'bytes': 98200, 'url': null, 'uploaded_at': '2026-11-20T08:00:00Z'},
    },
  ],
  'needs_correction': [
    {'key': 'req_1', 'label': _id, 'reason': 'Unreadable', 'remarks': 'The photo is blurred.', 'resolved': false},
  ],
};
const _reason = 'The certificate of enrollment is for last school year.';
final _rejected = {
  ..._request('CAM-AST-2026-000606', 'Rejected', type: 'tulong', service: 'Educational Assistance'),
  'office': 'Office of the Municipal Mayor',
  'decision_remarks': _reason,
};

class _App {
  final CitizenSessionService session;
  final RequestsService requests;
  NotificationsService notifications;
  _App(this.session, this.requests, this.notifications);
}

Future<NotificationsService> _loadedNotifications(WidgetTester t) async {
  final n = NotificationsService();
  for (var i = 0; i < 200 && !n.loaded; i++) {
    await t.pump(const Duration(milliseconds: 1));
  }
  expect(n.loaded, isTrue);
  return n;
}

Future<_App> _boot(WidgetTester t) async {
  final session = CitizenSessionService();
  for (var i = 0; i < 200 && session.loading; i++) {
    await t.pump(const Duration(milliseconds: 1));
  }
  await session.login(MockCatalog.demoAccounts.last);
  final requests = RequestsService();
  await t.runAsync(requests.loadCatalog); // Apply Again looks the service up here.
  return _App(session, requests, await _loadedNotifications(t));
}

Future<void> _pump(WidgetTester t, _App app, Widget home, {Size size = const Size(390, 844)}) async {
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<CitizenSessionService>.value(value: app.session),
        ChangeNotifierProvider<RequestsService>.value(value: app.requests),
        ChangeNotifierProvider<NotificationsService>.value(value: app.notifications),
        ChangeNotifierProvider(create: (_) => ResidentProfileService()),
        ChangeNotifierProvider(create: (_) => BalitaService()),
        ChangeNotifierProvider(create: (_) => MasterFileService()),
      ],
      child: MaterialApp(home: home),
    ),
  );
}

/// Lets the page load and the pop-up (if any) appear and play to its end
/// (the longest scene runs 3.65s).
Future<void> _settlePage(WidgetTester t) async {
  for (var i = 0; i < 60 && _title.evaluate().isEmpty; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  for (var i = 0; i < 45; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _tapAndClose(WidgetTester t, Finder target) async {
  // On a small phone the button can sit below the fold: scroll to it, as a
  // resident would.
  await t.ensureVisible(target);
  await t.pump();
  await t.tap(target);
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
  expect(_title, findsNothing);
}

/// Whether [f] is drawn inside the screen's height.
bool _onScreen(WidgetTester t, Finder f, double height) {
  final r = t.getRect(f);
  return r.top >= 0 && r.top < height;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(FakeApi.restore);

  testWidgets('opened from an Approved notification: the stamp, once only, and still once after a restart', (
    tester,
  ) async {
    DokyuTulongFixtures.install(requests: [_approved]);
    final app = await _boot(tester);
    final ref = _approved['ref'] as String;

    await _pump(tester, app, RequestDetailScreen(requestId: ref, popupStatus: 'Approved'));
    await _settlePage(tester);
    expect(find.text("It's official: approved!"), findsOneWidget);
    expect(find.text('BAYAN NG CAMALIG'), findsOneWidget);
    expect(find.text('The office approved your request for Barangay Business Clearance.'), findsOneWidget);
    await _tapAndClose(tester, _button);
    expect(find.byType(RequestDetailScreen), findsOneWidget, reason: '"View status" closes onto the page');
    expect(app.notifications.statusPopupSeen(statusPopupKey(ref, StatusPopupKind.approved)), isTrue);

    // The same notification again: nothing.
    await _pump(tester, app, const SizedBox());
    await _pump(tester, app, RequestDetailScreen(requestId: ref, popupStatus: 'Approved'));
    await _settlePage(tester);
    expect(_title, findsNothing);

    // After a restart: still nothing.
    app.notifications = await _loadedNotifications(tester);
    expect(app.notifications.statusPopupSeen(statusPopupKey(ref, StatusPopupKind.approved)), isTrue);
    await _pump(tester, app, const SizedBox());
    await _pump(tester, app, RequestDetailScreen(requestId: ref, popupStatus: 'Approved'));
    await _settlePage(tester);
    expect(_title, findsNothing);
  });

  testWidgets('opened another way (My Requests, a search): no pop-up', (tester) async {
    DokyuTulongFixtures.install(requests: [_verifying]);
    final app = await _boot(tester);
    await _pump(tester, app, RequestDetailScreen(requestId: _verifying['ref'] as String));
    await _settlePage(tester);
    expect(find.byType(RequestDetailScreen), findsOneWidget);
    expect(_title, findsNothing);
  });

  testWidgets('an older notification after the request moved on: nothing that is no longer true', (tester) async {
    DokyuTulongFixtures.install(requests: [_approved, _released]);
    final app = await _boot(tester);
    // "We're checking your papers" on an approved request.
    await _pump(tester, app, RequestDetailScreen(requestId: _approved['ref'] as String, popupStatus: 'Under Verification'));
    await _settlePage(tester);
    expect(_title, findsNothing);
    // "Ready to claim!" on one already handed over.
    await _pump(tester, app, const SizedBox());
    await _pump(tester, app, RequestDetailScreen(requestId: _released['ref'] as String, popupStatus: 'Mark to Release'));
    await _settlePage(tester);
    expect(_title, findsNothing);
    // Its own step still shows: approved, then released.
    await _pump(tester, app, const SizedBox());
    await _pump(tester, app, RequestDetailScreen(requestId: _released['ref'] as String, popupStatus: 'Released'));
    await _settlePage(tester);
    expect(find.text("Released. You're all set!"), findsOneWidget);
    expect(find.text('RELEASED'), findsOneWidget);
    await _tapAndClose(tester, _close);
  });

  testWidgets('Ready to claim: "See where to claim it" closes onto the claim card', (tester) async {
    DokyuTulongFixtures.install(requests: [_ready]);
    final app = await _boot(tester);
    const small = Size(320, 568);
    await _pump(tester, app, RequestDetailScreen(requestId: _ready['ref'] as String, popupStatus: 'Mark to Release'), size: small);
    await _settlePage(tester);
    expect(find.text('Ready to claim!'), findsOneWidget);
    expect(find.text('CLAIM TICKET · CAMALIG'), findsOneWidget);
    expect(find.text('Bring a valid ID and your reference number to Barangay Hall.'), findsOneWidget);
    expect(find.text('See where to claim it'), findsOneWidget);
    await _tapAndClose(tester, _button);
    await tester.pumpAndSettle();
    expect(find.byType(PickupCard), findsOneWidget);
    expect(_onScreen(tester, find.byType(PickupCard), small.height), isTrue, reason: 'scrolled to where to claim it');
  });

  testWidgets('Flagged: the checklist, the office\'s reason, and Replace goes to the replace control', (tester) async {
    DokyuTulongFixtures.install(requests: [_flagged]);
    final app = await _boot(tester);
    const small = Size(320, 568);
    await _pump(tester, app, RequestDetailScreen(requestId: _flagged['ref'] as String, popupStatus: 'Under Review'), size: small);
    await _settlePage(tester);
    expect(find.text('One document needs attention'), findsOneWidget);
    expect(find.text('FLAGGED BY THE OFFICE · ${_id.toUpperCase()}'), findsOneWidget);
    expect(find.text('The photo is blurred.'), findsOneWidget);
    expect(find.text('Replace the flagged document'), findsOneWidget);
    await _tapAndClose(tester, _button);
    await tester.pumpAndSettle();
    final card = find.text('Reason: The photo is blurred.');
    expect(card, findsOneWidget);
    expect(_onScreen(tester, card, small.height), isTrue, reason: 'scrolled to the flagged document');
  });

  testWidgets('Rejected: the fix-it note with the reason, and Apply Again starts a new application', (tester) async {
    DokyuTulongFixtures.install(requests: [_rejected]);
    final app = await _boot(tester);
    await _pump(tester, app, RequestDetailScreen(requestId: _rejected['ref'] as String, popupStatus: 'Rejected'));
    await _settlePage(tester);
    expect(find.text("Your application wasn't approved"), findsOneWidget);
    expect(find.text('REASON FROM THE OFFICE'), findsOneWidget);
    expect(find.text(_reason), findsWidgets);
    expect(find.text('Not approved'), findsOneWidget);
    await _tapAndClose(tester, _button);
    await tester.pumpAndSettle();
    expect(
      find.byType(ServiceRequestWizardScreen).evaluate().length + find.byType(NewRequestScreen).evaluate().length,
      1,
      reason: 'a new application for the same service',
    );
  });

  testWidgets('the notification list: tapping a status notification opens the request with its pop-up', (
    tester,
  ) async {
    FakeApi.installFull((r) {
      if (r.method == 'POST') return {'unread': false};
      if (r.path == '/citizen/notifications') {
        return [
          {
            'id': 77,
            'category': 'dokyu',
            'title': {'en': 'Approved: Barangay Business Clearance', 'fil': 'Na-approve: Barangay Business Clearance'},
            'body': {'en': 'Your request was approved.', 'fil': 'Na-approve ang request mo.'},
            'pill': 'Approved',
            'ref': _approved['ref'],
            'link': '/citizen/document-requests/${_approved['ref']}',
            'unread': true,
            'pinned': false,
            'time': '2026-11-30T01:00:00Z',
          },
        ];
      }
      if (r.path == '/citizen/requests/${_approved['ref']}') return _approved;
      if (r.path == '/citizen/requests') return [_approved];
      return <dynamic>[];
    });
    final app = await _boot(tester);
    await tester.runAsync(app.notifications.loadServer);
    await _pump(tester, app, const NotificationsScreen());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approved: Barangay Business Clearance'));
    await _settlePage(tester);
    expect(find.byType(RequestDetailScreen), findsOneWidget);
    expect(find.text("It's official: approved!"), findsOneWidget);
    await _tapAndClose(tester, _close);
  });

  test('a notification\'s status reaches the request page; an incident\'s does not', () {
    ServerNotification n(String? link, {String? pill, String? ref, String? category}) => ServerNotification(
      id: 1,
      category: category,
      title: 't',
      body: '',
      pill: pill,
      ref: ref,
      link: link,
      unread: true,
      pinned: false,
      at: DateTime(2026, 11, 30),
    );
    final doc = serverNotificationDestination(n('/citizen/document-requests/CAM-DOC-1', pill: 'Approved'));
    expect(doc, isA<RequestDetailScreen>().having((s) => s.popupStatus, 'popupStatus', 'Approved'));
    final tulong = serverNotificationDestination(n('/citizen/assistance-requests/CAM-AST-1', pill: 'Ready for Release'));
    expect(tulong, isA<RequestDetailScreen>().having((s) => s.popupStatus, 'popupStatus', 'Ready for Release'));
    final old = serverNotificationDestination(n(null, pill: 'Rejected', ref: 'CAM-DOC-2', category: 'dokyu'));
    expect(old, isA<RequestDetailScreen>().having((s) => s.popupStatus, 'popupStatus', 'Rejected'));
    final incident = serverNotificationDestination(n('/citizen/emergency?incident=INC-1', pill: 'Rejected'));
    expect(incident, isA<RequestDetailScreen>().having((s) => s.popupStatus, 'popupStatus', isNull));
  });

  group('the demo account: every pop-up is one notification away', () {
    late ApiClient before;
    setUp(() {
      before = api;
      api = ApiClient(httpClient: DemoBackend.client(), baseUrl: DemoBackend.baseUrl);
    });
    tearDown(() => api = before);

    const expected = <int, (StatusPopupKind, String)>{
      1010: (StatusPopupKind.verification, "We're checking your papers"),
      1011: (StatusPopupKind.approved, "It's official: approved!"),
      1009: (StatusPopupKind.release, 'Ready to claim!'),
      1012: (StatusPopupKind.released, "Released. You're all set!"),
      1003: (StatusPopupKind.released, "Completed. You're all set!"),
      1007: (StatusPopupKind.flagged, 'One document needs attention'),
      1013: (StatusPopupKind.rejected, "Your request wasn't approved"),
    };

    test('all six kinds are covered', () {
      expect(expected.values.map((e) => e.$1).toSet(), StatusPopupKind.values.toSet());
    });

    for (final e in expected.entries) {
      testWidgets('notification ${e.key}: ${e.value.$1.name}', (tester) async {
        final session = CitizenSessionService();
        for (var i = 0; i < 200 && session.loading; i++) {
          await tester.pump(const Duration(milliseconds: 1));
        }
        await session.login(MockCatalog.demoAccounts.last);
        final notifications = await _loadedNotifications(tester);
        await tester.runAsync(notifications.loadServer);
        final notice = notifications.serverNotifications.firstWhere((n) => n.id == e.key);
        expect(statusPopupForStatus(notice.pill), e.value.$1, reason: 'its pill ${notice.pill}');
        final page = serverNotificationDestination(notice);
        expect(page, isA<RequestDetailScreen>());
        final app = _App(session, RequestsService(), notifications);
        await _pump(tester, app, page!);
        for (var i = 0; i < 12; i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        await _settlePage(tester);
        expect(tester.takeException(), isNull);
        expect(find.text(e.value.$2), findsOneWidget, reason: 'the ${e.value.$1.name} pop-up for ${notice.ref}');
        await _tapAndClose(tester, _close);
      });
    }
  });
}
