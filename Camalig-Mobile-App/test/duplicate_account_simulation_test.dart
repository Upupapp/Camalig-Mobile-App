// Functional coverage for Phase 6 — the "One Person, One Account"
// duplicate-account demo. FRONTEND SIMULATION ONLY: no real identity
// matching happens; the duplicate is preconfigured demo data. Verifies the
// demo login button, both scenario alerts on the real Perlita account
// (repeatable — one resolved "Yes", the other "No", without resetting the
// app), and the duplicate account's own read-only status notification.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/citizen_account.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/mock_catalog.dart';
import 'support/start_app.dart';

/// The demo-account login cards (including the dedicated "Demo: Duplicate
/// Perlita Account" button this file's premise used to rely on) were
/// removed from LoginScreen (see PRODUCTION_READINESS.md 4(d)) as a
/// credential-enumeration surface once the screen talks to a real backend.
/// These tests exist to drive the duplicate-account scenario itself, not
/// the on-ramp, so they sign in the same way the removed cards used to --
/// by calling CitizenSessionService.login() directly.
Future<void> _loginAs(WidgetTester tester, CitizenAccount account) async {
  final ctx = tester.element(find.byType(MaterialApp));
  await ctx.read<CitizenSessionService>().login(account);
  await tester.pumpAndSettle();
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<void> _dismissWelcomeBanner(WidgetTester tester) async {
  final closeButton = find.byIcon(Icons.close_rounded);
  if (closeButton.evaluate().isNotEmpty) {
    await tester.tap(closeButton, warnIfMissed: false);
    await tester.pumpAndSettle();
  }
}

Future<void> _openBell(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.notifications_outlined).first);
  await tester.pumpAndSettle();
}

/// NotificationsScreen is a lazily-built ListView.builder — a target
/// further down the (growing) feed may not be mounted yet at the initial
/// scroll position, so scroll it into view before asserting/tapping.
Future<void> _scrollToAndTap(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Sign In screen no longer offers any demo-account login, duplicate-Perlita included', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    // Inverted from this file's original premise: a one-tap
    // sign-in-as-anyone card (including this one, labeled as a *duplicate*
    // registration of a real account) is a credential-enumeration surface
    // now that this screen talks to a real backend, so its absence is the
    // correct behavior to assert for, not its presence.
    expect(find.text('Perlita Quiambao'), findsNothing); // the real account's former demo card
    expect(find.text('Demo: Duplicate Perlita Account'), findsNothing);
    // The two accounts remain distinct at the model level regardless.
    expect(MockCatalog.duplicateVerifiedDemoAccount.id, isNot(MockCatalog.demoAccounts.last.id));
    expect(MockCatalog.duplicateVerifiedDemoAccount.email, isNot(MockCatalog.demoAccounts.last.email));
  });

  testWidgets('Logging in as the duplicate never grants Verified access, and shows the under-review warning', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    await _loginAs(tester, MockCatalog.duplicateVerifiedDemoAccount);
    await _dismissWelcomeBanner(tester);

    expect(MockCatalog.duplicateVerifiedDemoAccount.status, isNot('Approved'));

    await _openBell(tester);
    await tester.scrollUntilVisible(
      find.text('Duplicate Account Under Review'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Duplicate Account Under Review'), findsOneWidget);
    expect(
      find.textContaining('Verification is temporarily restricted while the account is reviewed'),
      findsOneWidget,
    );
  });

  testWidgets(
    'Real Perlita receives both duplicate-alert scenarios; resolving A as "Yes" and B as "No" works independently, repeatably',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      _setPhoneViewport(tester);
      await pumpAppToSignIn(tester);

      await _loginAs(tester, MockCatalog.demoAccounts.last); // real Perlita Quiambao
      await _dismissWelcomeBanner(tester);

      await _openBell(tester);
      await tester.scrollUntilVisible(
        find.text('Possible Duplicate Account Detected').first,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Possible Duplicate Account Detected'), findsNWidgets(2)); // scenario A + B, both unresolved

      // --- Scenario A: "Yes, this is me" ---
      await _scrollToAndTap(tester, find.text('Possible Duplicate Account Detected').first);
      expect(find.text('Duplicate Account Detected'), findsOneWidget); // details screen header
      expect(find.text('Yes, this is me'), findsOneWidget);
      expect(find.text('No, this is not me'), findsOneWidget);

      await tester.tap(find.text('Yes, this is me'));
      await tester.pumpAndSettle();
      expect(find.text('Duplicate Account Confirmed'), findsOneWidget);
      // Exact match, not a substring — the resolved card behind the dialog
      // (resolution is recorded before the dialog opens) independently
      // contains an overlapping "cannot be upgraded to Verified status" phrase.
      expect(
        find.text(
          'Thank you for confirming that the other account also belongs to you. You may still access the account, '
          'but it cannot be upgraded to Verified status because Camalig follows a one-person, '
          'one-verified-account policy. Please continue using your existing verified account for Dokyu, Tulong, '
          'and other verified resident services.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      // Back on the details screen — now shows the resolved outcome, not
      // the Yes/No choice again.
      expect(find.text('Yes, this is me'), findsNothing);
      expect(find.textContaining('Duplicate Stays Unverified'), findsOneWidget);
      Navigator.of(tester.element(find.text('Duplicate Account Details'))).pop();
      await tester.pumpAndSettle();

      // --- Scenario B: "No, this is not me" — still available, independent of A ---
      await tester.scrollUntilVisible(
        find.text('Possible Duplicate Account Detected'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Possible Duplicate Account Detected'), findsOneWidget); // only B still unresolved
      await _scrollToAndTap(tester, find.text('Possible Duplicate Account Detected'));
      await tester.tap(find.text('No, this is not me'));
      await tester.pumpAndSettle();
      expect(find.text('Report Submitted'), findsOneWidget);
      // The dialog's own message — not a substring match, since the
      // resolved card behind it (already rebuilt, resolution is recorded
      // before the dialog opens) independently contains overlapping text.
      expect(
        find.text('Thank you for confirming. The duplicate account has been flagged for administrative investigation.'),
        findsOneWidget,
      );
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Flagged for Investigation'), findsOneWidget);

      // Neither scenario silently changed the real Perlita's own account.
      final realVerifiedDemo = MockCatalog.demoAccounts.last;
      expect(realVerifiedDemo.status, 'Approved');

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Duplicate account tapping Dokyu via the "+" launcher gets the dedicated verified-account popup, '
    'and "Go to My Verified Account" switches the session and lands on Home',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      _setPhoneViewport(tester);
      await pumpAppToSignIn(tester);

      await _loginAs(tester, MockCatalog.duplicateVerifiedDemoAccount);
      await _dismissWelcomeBanner(tester);

      await tester.tap(find.byKey(const ValueKey('nav-center-action')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dokyu'));
      await tester.pumpAndSettle();

      // Not the generic AccessGuard/RestrictedFeatureNotice message — the
      // dedicated duplicate-account popup instead.
      expect(find.text('Use Your Verified Account'), findsOneWidget);
      expect(find.textContaining('Dokyu and Tulong are only available'), findsOneWidget);

      await tester.tap(find.text('Go to My Verified Account'));
      await tester.pumpAndSettle();

      expect(find.text('Switched to your verified Camalig account.'), findsOneWidget);
      // Landed on Home, not straight into Dokyu — the signed-in hero
      // greeting is visible without scrolling and only renders for a
      // real (non-guest) account, confirming both "on Home" and "signed
      // in as the real Perlita now".
      expect(find.textContaining('Magandang araw, Perlita'), findsOneWidget);

      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Duplicate account: "Not Now" on the verified-account popup leaves the session and screen unchanged', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    await _loginAs(tester, MockCatalog.duplicateVerifiedDemoAccount);
    await _dismissWelcomeBanner(tester);

    await tester.tap(find.byKey(const ValueKey('nav-center-action')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tulong'));
    await tester.pumpAndSettle();

    expect(find.text('Use Your Verified Account'), findsOneWidget);
    await tester.tap(find.text('Not Now'));
    await tester.pumpAndSettle();

    expect(find.text('Use Your Verified Account'), findsNothing);
    expect(find.text('Switched to your verified Camalig account.'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
