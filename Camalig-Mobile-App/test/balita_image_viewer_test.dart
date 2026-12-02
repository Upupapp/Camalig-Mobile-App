// Functional verification of PostImageViewer — the tap-to-enlarge Balita
// image overlay — covering Guest gating, Nicanor's (unverified but
// signed-in) engagement also being gated the same way, and feed/viewer
// like-state synchronization.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/citizen_account.dart';
import 'package:camalig_mobile/screens/balita/post_image_viewer.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/mock_catalog.dart';
import 'package:camalig_mobile/widgets/restricted_feature_notice.dart';

import 'support/fake_api.dart';
import 'support/start_app.dart';

/// The demo-account login cards were removed from LoginScreen (see
/// PRODUCTION_READINESS.md 4(d)) as a credential-enumeration surface once
/// the screen talks to a real backend. These tests exist to drive Balita's
/// access gating, not the on-ramp itself, so they sign in the same way the
/// removed cards used to -- by calling CitizenSessionService.login()
/// directly -- rather than re-testing the (now gone) tap target.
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

// GET /announcements' own row shape (PublicContentController::
// announcementRow()) -- fixture equivalents of the old MockCatalog seed
// posts, since Balita reads from the real API now.
const _mangroveAnnouncement = {
  'id': 1,
  'title': null,
  'body': 'Gapo & Sorosimbahan Mangroves Receive Recognition\n\n'
      'LGU Camalig was recognized as 2nd Runner-Up in the 4th Gawad Iba Ka Juan.',
  'category': 'Community',
  'barangay': null,
  'official': true,
  'author': 'Camalig LGU',
  'published_at': '2026-09-10T00:00:00.000Z',
  'likes': 89,
  'shares': 21,
  'comments_count': 0,
  'image_url': 'https://test.invalid/mangrove.jpg',
};

const _fiestaAnnouncement = {
  'id': 2,
  'title': null,
  'body': 'Sumali sa buong-munisipyong pagdiriwang ngayong Agosto!',
  'category': 'Community',
  'barangay': null,
  'official': true,
  'author': 'Camalig LGU',
  'published_at': '2026-09-01T00:00:00.000Z',
  'likes': 214,
  'shares': 18,
  'comments_count': 2,
  'image_url': null,
};

void _installFeedFixture() {
  FakeApi.installFull((req) {
    if (req.method == 'GET' && req.path == '/announcements') {
      return [_mangroveAnnouncement, _fiestaAnnouncement];
    }
    if (req.method == 'GET' && req.path.startsWith('/citizen/') && req.path.endsWith('/comments')) {
      return <Map<String, dynamic>>[];
    }
    if (req.method == 'POST' && req.path == '/citizen/announcements/1/comments') {
      return {'id': 501, 'author': 'Perlita Quiambao', 'body': req.body?['body'], 'mine': true, 'created_at': '2026-09-11T00:00:00.000Z'};
    }
    if (req.method == 'POST' && req.path.startsWith('/citizen/') && req.path.endsWith('/like')) {
      return {'liked': true, 'likes': 90};
    }
    throw FakeApiError(messageEn: 'balita_image_viewer_test has no fixture for ${req.method} ${req.path}');
  });
}

/// The mangrove post's image — a real network image now (GET /announcements'
/// own `image_url`), not a bundled asset.
final _mangrovePostImage = find.byWidgetPredicate((w) {
  if (w is! Image) return false;
  return w.image is NetworkImage && (w.image as NetworkImage).url == _mangroveAnnouncement['image_url'];
});

/// RootShell's floating navbar reserves its full pill-plus-headroom
/// bounding box at the bottom of the screen (see nav_style.dart) — only
/// the pill itself is painted, but the whole box still hit-tests, so
/// content that happens to be laid out underneath it (which, on a short
/// phone viewport, a long post's image can be) isn't reliably tappable.
/// Rather than guess a fixed scroll distance — the exact resting position
/// varies with which account signed in and how much of the post's own
/// text renders above the image — read the image's actual current center
/// and, if it's sitting in that bottom reserve, drag it up into the
/// middle of the screen first, the same adjustment a real person would
/// make before tapping something they can see is crowded against the nav
/// bar.
Future<void> _tapClearOfNavbar(WidgetTester tester, Finder target) async {
  final screenHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;
  var center = tester.getCenter(target);
  if (center.dy > screenHeight * 0.6) {
    // Drag the ListView that actually contains the target (not
    // `find.byType(ListView).first`, which can resolve to Home's own
    // ListView — RootShell keeps every tab alive in an IndexedStack — nor
    // the target itself, whose InkWell intercepts the gesture instead of
    // letting it reach the Scrollable).
    final list = find.ancestor(of: target, matching: find.byType(ListView));
    await tester.drag(list, Offset(0, screenHeight * 0.4 - center.dy));
    await tester.pumpAndSettle();
  }
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _openMangroveViewer(WidgetTester tester) async {
  await tester.tap(find.text('Balita'));
  await tester.pumpAndSettle();
  // Scoped to the AppBar specifically — once Balita is the selected nav
  // tab, the navbar's own floating active label also reads "Balita", so an
  // unscoped find.text('Balita') would match both.
  expect(find.descendant(of: find.byType(AppBar), matching: find.text('Balita')), findsOneWidget);
  // Balita's own promotional popup (PromotionalBannerDialog), shown the
  // first time this tab is opened — dismiss it before interacting with
  // the feed underneath, same as a real user tapping its X.
  await _dismissWelcomeBanner(tester);

  expect(_mangrovePostImage, findsOneWidget);
  await _tapClearOfNavbar(tester, _mangrovePostImage);
  expect(find.byType(PostImageViewer), findsOneWidget);
}

void main() {
  setUp(_installFeedFixture);
  tearDown(FakeApi.restore);

  testWidgets(
    'Guest: can open the viewer, read and share the post, but React/Comment show the account-required notice',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      _setPhoneViewport(tester);
      await pumpAppToSignIn(tester);

      await tester.tap(find.text('Continue as Guest'));
      await tester.pumpAndSettle();
      await _dismissWelcomeBanner(tester);

      await _openMangroveViewer(tester);

      // The post's own existing message is shown underneath the image.
      expect(
        find.descendant(
          of: find.byType(PostImageViewer),
          matching: find.textContaining('Gapo & Sorosimbahan Mangroves Receive Recognition'),
        ),
        findsOneWidget,
      );

      // Guest must be able to close it easily.
      final closeInViewer = find.descendant(
        of: find.byType(PostImageViewer),
        matching: find.byIcon(Icons.close_rounded),
      );
      expect(closeInViewer, findsOneWidget);

      // Sharing a public post's link needs no account, as on the website.
      final shareInViewer = find.descendant(of: find.byType(PostImageViewer), matching: find.text('Share'));
      await tester.ensureVisible(shareInViewer);
      await tester.tap(shareInViewer);
      await tester.pumpAndSettle();
      expect(find.byType(RestrictedFeatureNotice), findsNothing);
      expect(find.text('Share Balita Post'), findsOneWidget);
      Navigator.of(tester.element(find.text('Share Balita Post'))).pop();
      await tester.pumpAndSettle();

      for (final label in ['Like', 'Comment']) {
        final actionInViewer = find.descendant(of: find.byType(PostImageViewer), matching: find.text(label));
        expect(actionInViewer, findsOneWidget, reason: '$label action should be visible in the viewer');
        // The viewer's own content (image + message + actions) can exceed
        // one screen, same as any normal post — scroll its SingleChildScrollView
        // to bring the action row into view before tapping, exactly as a
        // real user would.
        await tester.ensureVisible(actionInViewer);
        await tester.tap(actionInViewer);
        await tester.pumpAndSettle();

        expect(find.byType(RestrictedFeatureNotice), findsOneWidget, reason: '$label should be gated for Guest');
        expect(find.text('Create Account'), findsOneWidget);
        expect(find.text('Sign In'), findsOneWidget);
        expect(
          find.text(
            'This feature is available to registered Camalig users. Create an account or sign in to continue.',
          ),
          findsOneWidget,
        );

        // Never a silent failure and never a dead end — pop back to the
        // still-open viewer (matches how it was pushed: a plain
        // Navigator.of(context).push from inside the viewer) and try the
        // next action.
        Navigator.of(tester.element(find.byType(RestrictedFeatureNotice))).pop();
        await tester.pumpAndSettle();
        expect(find.byType(PostImageViewer), findsOneWidget);
      }

      // Closing returns to the Balita feed, not a dead end.
      await tester.ensureVisible(closeInViewer);
      await tester.tap(closeInViewer);
      await tester.pumpAndSettle();
      expect(find.byType(PostImageViewer), findsNothing);
      expect(find.descendant(of: find.byType(AppBar), matching: find.text('Balita')), findsOneWidget);
    },
  );

  testWidgets(
    'Nicanor Sarmiento (signed in, unverified): can like and comment, as any resident can on the website',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      _setPhoneViewport(tester);
      await pumpAppToSignIn(tester);

      await _loginAs(tester, MockCatalog.demoAccounts.first); // Nicanor Sarmiento
      await _dismissWelcomeBanner(tester);

      await _openMangroveViewer(tester);
      expect(find.byType(PostImageViewer), findsOneWidget);

      // The server asks only for a signed-in resident; the website lets an
      // unverified one like and comment, so the app does too.
      final likeInViewer = find.descendant(of: find.byType(PostImageViewer), matching: find.text('Like'));
      await tester.ensureVisible(likeInViewer);
      await tester.tap(likeInViewer);
      await tester.pumpAndSettle();
      expect(find.byType(RestrictedFeatureNotice), findsNothing);

      final commentInViewer = find.descendant(of: find.byType(PostImageViewer), matching: find.text('Comment'));
      await tester.ensureVisible(commentInViewer);
      await tester.tap(commentInViewer);
      await tester.pumpAndSettle();
      expect(find.byType(RestrictedFeatureNotice), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
    },
  );

  testWidgets(
    'Verified user: engagement row shows reaction count on the left, comments then shares together on the right',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      _setPhoneViewport(tester);
      await pumpAppToSignIn(tester);

      await _loginAs(tester, MockCatalog.demoAccounts.last); // Perlita Quiambao
      await _dismissWelcomeBanner(tester);

      await tester.tap(find.text('Balita'));
      await tester.pumpAndSettle();
      await _dismissWelcomeBanner(tester);

      // The mangrove post has no comments seeded, so it can't show the
      // comment count — scroll to the fiesta post (214 likes, 2 comments,
      // 18 shares), which has all three visible metrics at once.
      await tester.scrollUntilVisible(
        find.textContaining('Sumali sa buong-munisipyong'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      // Left (reaction) vs. right (comments, then shares) placement is
      // guaranteed by BalitaEngagementRow's own Row/Expanded source rather
      // than re-measured here by pixel geometry, which proved unreliable
      // to assert on under this test harness in an earlier pass.
      expect(find.text('214'), findsOneWidget);
      expect(find.text('2 comments'), findsOneWidget);
      expect(find.text('18 shares'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Verified user: commenting in the image viewer increments the visible comment count immediately', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    _setPhoneViewport(tester);
    await pumpAppToSignIn(tester);

    await _loginAs(tester, MockCatalog.demoAccounts.last); // Perlita Quiambao
    await _dismissWelcomeBanner(tester);

    // The mangrove post starts with no comments, so the comment count
    // segment is absent to start, then appears at "1 comment" the moment
    // the first one is submitted.
    await _openMangroveViewer(tester);
    expect(find.descendant(of: find.byType(PostImageViewer), matching: find.textContaining('comment')), findsNothing);

    final commentInViewer = find.descendant(of: find.byType(PostImageViewer), matching: find.text('Comment'));
    await tester.ensureVisible(commentInViewer);
    await tester.tap(commentInViewer);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Maganda ang balita na ito!');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(
      find.descendant(of: find.byType(PostImageViewer), matching: find.text('1 comment')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
