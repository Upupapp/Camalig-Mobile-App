// Functional (not just static) verification of the three scenarios from
// the nav/access-control spec, driven through the real app entry point
// (CamaligMobileApp) with real taps — not just code review.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/citizen_account.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/mock_catalog.dart';

import 'support/dokyu_tulong_fixtures.dart';
import 'support/fake_api.dart';
import 'support/start_app.dart';

/// The demo-account login cards were removed from LoginScreen (see
/// PRODUCTION_READINESS.md 4(d)) as a credential-enumeration surface once
/// the screen talks to a real backend. These scenarios exist to drive
/// post-login access control, not the on-ramp itself, so they sign in the
/// same way the removed cards used to -- by calling
/// CitizenSessionService.login() directly -- rather than re-testing the
/// (now gone) tap target.
Future<void> _loginAs(WidgetTester tester, CitizenAccount account) async {
  final ctx = tester.element(find.byType(MaterialApp));
  await ctx.read<CitizenSessionService>().login(account);
  await tester.pumpAndSettle();
}

/// The default test viewport (800x600) is shorter than a real phone and
/// cuts off the login screen's demo-account cards below the fold, making
/// them untappable without scrolling. Use a realistic phone size instead.
void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Home shows the promotional HomeWelcomeBanner pop-up once per session,
/// right after it first loads — dismiss it (tap its "Close" button) the
/// same way a real user would before continuing to interact with Home,
/// otherwise the modal barrier intercepts every subsequent tap.
Future<void> _dismissWelcomeBanner(WidgetTester tester) async {
  final closeButton = find.byIcon(Icons.close_rounded);
  if (closeButton.evaluate().isNotEmpty) {
    // warnIfMissed: false — Icon widgets are painted leaves, not hit-test
    // targets themselves (the enclosing IconButton is), so tapping one
    // reliably prints a benign "would not hit test on the specified
    // widget" warning even though the tap correctly reaches the button.
    await tester.tap(closeButton, warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

/// Dokyu/Tulong no longer have their own bottom-nav slots — reaching them
/// now means tapping the center "+" launcher to open ServiceLauncherMenu,
/// then tapping the destination inside that menu. Found by its stable key
/// (`nav-center-action`, set in widgets/camalig_curved_navbar.dart)
/// rather than by icon — the "+" is a single always-on circle now (no
/// separate inactive/active icon states to disambiguate between).
final _launcherFinder = find.byKey(const ValueKey('nav-center-action'));

Future<void> _openService(WidgetTester tester, String label) async {
  await tester.tap(_launcherFinder.first, warnIfMissed: false);
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}


/// Dokyu loads the resident's requests when the shell starts (every tab is
/// built at once): empty lists for those, as an unverified resident sees
/// Dokyu since 2026-10-26; anything else is unconfigured, as before.
void _emptyRequestLists() => FakeApi.install(
      (path, query) => const {'/services', '/citizen/requests', '/citizen/records'}.contains(path)
          ? const []
          : throw const FakeApiError(status: 503, code: 'NOT_CONFIGURED', messageEn: 'Not configured in this test.'),
    );

void main() {
  tearDown(FakeApi.restore);

  testWidgets('Scenario A — Guest: Home -> Balita public -> Dokyu shows restricted notice', (tester) async {
    // Onboarding-complete pre-seeded: these scenarios exercise the normal
    // returning-user flow, not the first-run Onboarding screens — see
    // onboarding_flow_test.dart for that.
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    // 1. Open Sign-In.
    expect(find.text('Welcome back'), findsOneWidget);

    // 2. Tap Continue as Guest.
    await tester.ensureVisible(find.text('Continue as Guest'));
    await tester.tap(find.text('Continue as Guest'));
    await tester.pumpAndSettle();

    // 3. Enter Home successfully — Guest branch renders, not a crash on
    // `account!`.
    await _dismissWelcomeBanner(tester);
    expect(find.textContaining('Welcome, Guest'), findsOneWidget);
    expect(find.text('Home'), findsWidgets); // bottom nav label

    // 4. Open public Balita content successfully.
    await tester.tap(find.text('Balita'));
    await tester.pumpAndSettle();
    // Scoped to the AppBar — once Balita is the selected nav tab, the
    // navbar's own floating active label also reads "Balita".
    expect(find.descendant(of: find.byType(AppBar), matching: find.text('Balita')), findsOneWidget);
    expect(find.byType(Scaffold), findsWidgets); // real screen, not a notice
    await _dismissWelcomeBanner(tester); // Balita's own promotional popup

    // 5. Try a restricted feature (Dokyu).
    await _openService(tester, 'Dokyu');

    // 6. Confirm the registration/sign-in notice appears, not the real
    // Dokyu screen (which would show "Dokyu Requests" content/FAB).
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign In'), findsOneWidget);
    expect(
      find.text('This feature is available to registered Camalig users. Create an account or sign in to continue.'),
      findsOneWidget,
    );
  });

  testWidgets('Scenario B — Nicanor Sarmiento: registered but unverified, sees Dokyu but cannot file, allowed into Emergency', (tester) async {
    _emptyRequestLists();
    addTearDown(FakeApi.restore);
    // Onboarding-complete pre-seeded: these scenarios exercise the normal
    // returning-user flow, not the first-run Onboarding screens — see
    // onboarding_flow_test.dart for that.
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    // 1. Sign in as Nicanor Sarmiento — registered but unverified
    // (MockCatalog.demoAccounts.first, status 'Pending Review').
    await _loginAs(tester, MockCatalog.demoAccounts.first);
    await _dismissWelcomeBanner(tester);

    // 2 & 3. Confirm registered-but-unverified is recognized, and status
    // is clearly visible — via Profile (hamburger drawer -> Profile).
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Account Verification'), findsOneWidget); // VerificationStatusPanel header
    expect(find.text('Pending Review'), findsOneWidget); // StatusChip — not "Approved"

    // Back to the tab bar.
    await tester.pageBack();
    await tester.pumpAndSettle();

    await _openService(tester, 'Dokyu');
    await _dismissWelcomeBanner(tester); // Dokyu's own promotional popup

    // 5. Dokyu opens with the approval notice, as on the website: the
    // requests show, and filing waits for verification (2026-10-26).
    expect(find.text('Your account is waiting for approval · Pending Review'), findsOneWidget);
    expect(find.text('New Request'), findsNothing);
    expect(find.text('Create Account'), findsNothing); // guest-only copy must not appear

    // Emergency only requires being signed in (not verified) — Nicanor
    // must reach the real screen, not another notice.
    await tester.tap(find.text('Emergency'));
    await tester.pumpAndSettle();
    await _dismissWelcomeBanner(tester); // Emergency's own promotional popup
    // The page is named as in the menu (flow guide 2026-11-13, MDRRMO bug 9).
    expect(find.widgetWithText(AppBar, 'Emergency'), findsOneWidget);
    expect(find.text('Report an Incident'), findsOneWidget); // real Sakuna content
  });

  testWidgets('Scenario C — Perlita Quiambao: fully verified, full access, no guest/verification warnings', (tester) async {
    // Onboarding-complete pre-seeded: these scenarios exercise the normal
    // returning-user flow, not the first-run Onboarding screens — see
    // onboarding_flow_test.dart for that.
    SharedPreferences.setMockInitialValues({});
    // Scenarios A and B never reach the real DokyuScreen/TulongScreen (both
    // are blocked by RestrictedFeatureNotice first), but Perlita is fully
    // verified and does -- and both screens fetch their catalog/request
    // list for real now (production-readiness programme, 2026-09-25), so
    // this scenario needs a fake backend where A/B didn't.
    DokyuTulongFixtures.install();
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    // 1. Sign in as Perlita Quiambao — fully verified
    // (MockCatalog.demoAccounts.last, status 'Approved').
    await _loginAs(tester, MockCatalog.demoAccounts.last);
    await _dismissWelcomeBanner(tester);

    // 2. Confirm recognized as fully verified.
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Approved'), findsOneWidget); // StatusChip via VerificationStatusPanel
    await tester.pageBack();
    await tester.pumpAndSettle();

    // 3. Confirm verified-user features (Dokyu, Tulong) are available —
    // real screens render, not RestrictedFeatureNotice.
    await _openService(tester, 'Dokyu');
    await _dismissWelcomeBanner(tester); // Dokyu's own promotional popup
    expect(find.text('Dokyu'), findsWidgets); // AppBar title among other things
    expect(find.text('Complete your account verification to access this service.'), findsNothing);
    expect(find.text('This feature is available to registered Camalig users. Create an account or sign in to continue.'), findsNothing);

    await _openService(tester, 'Tulong');
    await _dismissWelcomeBanner(tester); // Tulong's own promotional popup
    expect(find.text('Tulong'), findsWidgets); // AppBar title — confirms we actually reached Tulong
    expect(find.text('Complete your account verification to access this service.'), findsNothing);

    // 4. No unnecessary Guest or verification warnings anywhere on Home.
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Welcome, Guest'), findsNothing);
    expect(find.textContaining('Magandang araw, Perlita'), findsOneWidget);
    // On this 390pt phone the greeting used to be cut at "Magandang
    // araw,…", so the name never showed.
    final greeting = tester.renderObject<RenderParagraph>(find.textContaining('Magandang araw, Perlita'));
    expect(greeting.didExceedMaxLines, isFalse);
  });
}
