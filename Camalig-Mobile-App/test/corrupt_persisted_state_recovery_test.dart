// Regression coverage for the permanent-splash-hang class of failure.
//
// Every service restores its state from SharedPreferences in a future kicked
// off by its own constructor, and nothing awaits that future. Before the
// guards this file covers, an undecodable payload threw *inside* that
// un-awaited future: the `_loaded`/`_loading` flag was never flipped and
// `notifyListeners()` never fired, so `AuthGate` (main.dart) rendered its
// `CircularProgressIndicator` forever. The only user-facing recovery was
// clearing app data.
//
// That is not a hypothetical for this codebase — it already ships five
// separate migrations for persisted data that changed shape
// (`_migrateStaleDemoIdentity`, `_migrateSeniorCitizenIdCategory`,
// `_migrateObsoleteTrackingLabels`, ...), and every one of them runs *after*
// the decode that would have thrown. A model or enum renamed in a future
// build is exactly the trigger.
//
// Each case below asserts the weaker, correct contract: whatever the stored
// bytes are, the service must finish loading and expose empty//default state
// rather than never finishing. `_settle` is what actually encodes "must not
// hang" — it gives up after 100 pumps, which is precisely what the
// unguarded code did.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/master_file_service.dart';
import 'package:camalig_mobile/services/notifications_service.dart';
import 'package:camalig_mobile/services/persistence_recovery.dart';
import 'package:camalig_mobile/services/resident_profile_service.dart';

/// Pumps until [isLoaded] reports true, failing loudly instead of hanging the
/// suite. Before the restore guards this threw for every payload below.
Future<void> _settle(WidgetTester tester, bool Function() isLoaded, String what) async {
  var attempts = 0;
  while (!isLoaded()) {
    attempts++;
    if (attempts > 100) {
      throw StateError('$what never finished loading — the splash would spin forever.');
    }
    await tester.pump(const Duration(milliseconds: 1));
  }
}

/// Three shapes of unreadable payload, each a real way persisted state goes
/// bad: bytes that are not JSON at all, valid JSON of the wrong type, and
/// valid JSON of the right type naming an enum value this build no longer has.
const _notJson = '{this is not json';
const _wrongType = '{"unexpected":"object where a list belongs"}';

void main() {
  setUp(PersistenceRecovery.resetForTest);

  group('A corrupt or incompatible persisted payload never bricks the splash', () {
    testWidgets('CitizenSessionService falls back to signed-out', (tester) async {
      SharedPreferences.setMockInitialValues({'camalig_citizen_session': _notJson});

      final session = CitizenSessionService();
      await _settle(tester, () => !session.loading, 'CitizenSessionService');

      expect(session.isSignedIn, isFalse);
      expect(session.account, isNull);
    });

    testWidgets('CitizenSessionService clears only the session key, not the guest flag', (tester) async {
      // The guest flag is a separate, perfectly readable key. Clearing it too
      // would be a wider data loss than the failure requires.
      SharedPreferences.setMockInitialValues({
        'camalig_citizen_session': _notJson,
        'camalig_guest_mode': true,
      });

      final session = CitizenSessionService();
      await _settle(tester, () => !session.loading, 'CitizenSessionService');
      await tester.pump(const Duration(milliseconds: 1));

      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      expect(prefs.getString('camalig_citizen_session'), isNull, reason: 'the unreadable key must go');
      expect(prefs.getBool('camalig_guest_mode'), isTrue, reason: 'the readable neighbour must survive');
    });

    testWidgets('the discard is logged, never silent', (tester) async {
      // Clearing a key destroys whatever that citizen had saved. It must be
      // observable — a silent wipe is its own defect.
      SharedPreferences.setMockInitialValues({'camalig_citizen_session': _notJson});

      final session = CitizenSessionService();
      await _settle(tester, () => !session.loading, 'CitizenSessionService');
      await tester.pump(const Duration(milliseconds: 1));

      expect(PersistenceRecovery.discards, hasLength(1));
      expect(PersistenceRecovery.discards.single.service, 'CitizenSessionService');
      expect(PersistenceRecovery.discards.single.keys, ['camalig_citizen_session']);
    });

    testWidgets('MasterFileService survives a payload of the wrong type', (tester) async {
      SharedPreferences.setMockInitialValues({'camalig_master_file_documents': '["a list, not a map"]'});

      final masterFile = MasterFileService();
      await _settle(tester, () => masterFile.loaded, 'MasterFileService');
    });

    testWidgets('NotificationsService survives a non-JSON payload', (tester) async {
      SharedPreferences.setMockInitialValues({
        'camalig_read_notification_ids': _notJson,
        'camalig_duplicate_alert_resolutions': _notJson,
      });

      final notifications = NotificationsService();
      await _settle(tester, () => notifications.loaded, 'NotificationsService');
    });

    testWidgets('ResidentProfileService survives a payload of the wrong type', (tester) async {
      SharedPreferences.setMockInitialValues({'camalig_resident_profiles': _wrongType});

      final profiles = ResidentProfileService();
      await _settle(tester, () => profiles.loaded, 'ResidentProfileService');
    });
  });

  // The "unknown ServiceCategory" fallback used to be covered here too, via
  // a persisted-request payload feeding RequestsService's old SharedPreferences
  // restore path. RequestsService no longer persists or restores anything
  // (production-readiness programme, 2026-09-25 -- the server is now the
  // only source of truth for a request's own state), so that restore path
  // no longer exists to regression-test. ServiceRequest.fromJson's own
  // fallback behavior is still covered directly, unit-level, in
  // service_category_unknown_test.dart.
  //
  // BalitaService's own case here was removed the same way -- it no longer
  // persists or restores anything either (same programme), so there is
  // nothing left for a corrupt camalig_balita_posts payload to threaten.
}
