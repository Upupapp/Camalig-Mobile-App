import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/app_notification.dart';
import '../models/notification_kind.dart';
import '../theme/tulong_status.dart';
import '../screens/balita/balita_post_screen.dart';
import '../screens/events/event_detail_screen.dart';
import '../screens/notifications/duplicate_account_details_screen.dart';
import '../screens/notifications/unverified_duplicate_resolution_screen.dart';
import '../screens/profile/resident_profile/resident_profile_overview_screen.dart';
import '../screens/shared/request_detail_screen.dart';
import 'citizen_session_service.dart';
import 'mock_catalog.dart';
import 'notifications_service.dart';
import '../utils/date_text.dart';
import '../screens/shared/my_requests_screen.dart';
import '../screens/profile/profile_screen.dart';
import '../screens/support/help_support_screen.dart';
import '../screens/appointments/appointments_screen.dart';
import '../screens/profile/data_requests_screen.dart';
import '../screens/home/root_shell.dart';
import '../screens/support/support_tickets_screen.dart';
import '../screens/sakuna/my_shelter_screen.dart';
import '../screens/tulong/certificates_screen.dart';

/// Timestamp for evergreen/contextual notifications that have no real event
/// of their own (a profile-completion reminder, a duplicate-account alert)
/// — recomputed relative to wall-clock time on every call (not a fixed
/// date) so these consistently sort as "recent": newer than genuinely old
/// content (yesterday's illustrative announcements, a request update from
/// earlier in the day) but older than anything that just happened moments
/// ago (e.g. a live-demo correction notification just created by flagging a
/// document), so a brand-new event still surfaces above these without them
/// being manually pinned to a fixed list position.
///
/// [priority] gives evergreen items a stable relative order *among
/// themselves* (lower = newer/higher in the list) — without it, each call
/// site independently calling `DateTime.now()` would let ordinary clock
/// jitter (plus List.sort's own lack of a stability guarantee) shuffle
/// their relative order from one rebuild to the next, which previously
/// broke a test's scroll-then-tap targeting since the pixel offset above
/// its target shifted between runs. The separation between priority levels
/// (whole seconds) is far larger than realistic jitter between two calls
/// milliseconds apart, so it stays deterministic regardless of exactly when
/// each call executes.
DateTime _evergreenNotificationTime([int priority = 0]) =>
    DateTime.now().subtract(Duration(minutes: 30, seconds: priority));

/// Builds the same notification feed [NotificationsScreen] shows, as a
/// plain list with stable IDs — shared with [AlertsAction] (the bell icon)
/// so both surfaces agree on exactly what counts as a notification and
/// whether it's read, without keeping two separate copies of this
/// derivation logic.
///
/// What the website's Notifications page lists: the server's notifications
/// (GET /citizen/notifications, loaded by [NotificationsService.loadServer]) —
/// every request status change, flagged document and account review the
/// backend recorded. Tapping one that names a request opens it. The app no
/// longer adds reminders of its own (a profile-completion nudge, one per
/// flagged document), which the website never showed (2026-10-22, app/web
/// parity); the server already says when a document needs replacing.
///
/// Pinned notifications first, then newest first, as on the website.
List<AppNotification> buildNotificationFeed(BuildContext context) {
  final session = context.watch<CitizenSessionService>();
  final account = session.account;

  final items = <AppNotification>[];

  if (account != null) {
    final duplicateAlerts = context.watch<NotificationsService>();
    items.addAll(_duplicateAccountNotifications(context, account.id, duplicateAlerts));
    items.addAll(_unverifiedDuplicateNotifications(context, account.id, duplicateAlerts));
  }

  // Server notifications: every request status change, flagged document and
  // account review the backend recorded for this citizen. They replaced two
  // on-device sources -- a derivation from each request's status history
  // (which duplicated these once the server wrote them) and a list of
  // illustrative samples ("Typhoon Advisory", "Evacuation Center Update")
  // that were never real and must not reach a resident as though they were.
  if (account != null) {
    for (final n in context.watch<NotificationsService>().serverNotifications) {
      final ref = n.ref;
      items.add(
        AppNotification(
          id: n.feedId,
          kind: n.pill != null ? _kindFor(n.pill!) : NotificationKind.info,
          icon: n.pill != null ? _iconFor(n.pill!) : Icons.notifications_none_rounded,
          title: n.title,
          body: n.body,
          time: [timeAgo(n.at), ?ref].join(' · '),
          at: n.at,
          status: n.pill,
          category: n.category,
          pinned: n.pinned,
          ref: ref,
          onTap: switch (serverNotificationDestination(n)) {
            final destination? => () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => destination)),
            null => null,
          },
        ),
      );
    }
  }

  // Pinned first, then newest first, as on the website.
  items.sort((a, b) => a.pinned != b.pinned ? (a.pinned ? -1 : 1) : b.at.compareTo(a.at));
  return items;
}

/// Phase 6 — "One Person, One Account" duplicate-account demo (FRONTEND
/// SIMULATION ONLY, see duplicate_account_details_screen.dart). Two
/// alert scenarios ('a'/'b') on the real Perlita Quiambao's own account so
/// both the "Yes, this is me" and "No, this is not me" resolutions can be
/// demonstrated without resetting the app, plus one informational entry
/// on the duplicate account itself. Every id is unique and unrelated to
/// any real request/profile state, so this can never collide with or
/// affect the notification sources above.
List<AppNotification> _duplicateAccountNotifications(
  BuildContext context,
  String accountId,
  NotificationsService duplicateAlerts,
) {
  const originalId = 'CAM-RES-2024-9002';
  final duplicateId = MockCatalog.duplicateVerifiedDemoAccount.id;

  if (accountId == originalId) {
    const scenarioIds = ['a', 'b'];
    return [
      for (var i = 0; i < scenarioIds.length; i++)
        _duplicateAlertFor(context, scenarioIds[i], duplicateAlerts, priority: i + 1),
    ];
  }

  if (accountId == duplicateId) {
    // No resolution choice on this side — see the class doc comment on
    // DuplicateAccountDetailsScreen for why (only enough information for
    // the *original* resident to confirm ownership, nothing exposed here).
    final resolvedAsSameOwner =
        duplicateAlerts.duplicateResolutionFor('a') == 'confirmed' ||
        duplicateAlerts.duplicateResolutionFor('b') == 'confirmed';
    final resolvedAsReported =
        duplicateAlerts.duplicateResolutionFor('a') == 'reported' ||
        duplicateAlerts.duplicateResolutionFor('b') == 'reported';
    return [
      AppNotification(
        id: 'duplicate-under-review-status',
        kind: resolvedAsSameOwner ? NotificationKind.warning : NotificationKind.actionRequired,
        icon: Icons.person_search_rounded,
        title: resolvedAsSameOwner
            ? 'Duplicate / Verification Blocked'
            : resolvedAsReported
            ? 'Duplicate Account Flagged for Investigation'
            : 'Duplicate Account Under Review',
        body: resolvedAsSameOwner
            ? 'The original resident confirmed this registration is theirs. Camalig allows one account per '
                  'resident, so verification cannot continue on this account — sign in with your original account '
                  'instead.'
            : resolvedAsReported
            ? 'This registration has been flagged for administrative investigation. Verification remains on '
                  'hold while it is reviewed.'
            : 'An existing Camalig account appears to match the information submitted for this account. '
                  'Verification is temporarily restricted while the account is reviewed.',
        at: _evergreenNotificationTime(1),
      ),
    ];
  }

  return const [];
}

/// The Unverified+Unverified duplicate demo — independent of
/// [_duplicateAccountNotifications] above, see
/// screens/notifications/unverified_duplicate_resolution_screen.dart.
List<AppNotification> _unverifiedDuplicateNotifications(
  BuildContext context,
  String accountId,
  NotificationsService duplicateAlerts,
) {
  final aId = MockCatalog.unverifiedDuplicateAccountA.id;
  final bId = MockCatalog.unverifiedDuplicateAccountB.id;
  if (accountId != aId && accountId != bId) return const [];

  final thisLabel = accountId == aId ? 'A' : 'B';
  final kept = duplicateAlerts.unverifiedDuplicateKeptAccountId;

  final String title;
  final String body;
  final NotificationKind kind;
  if (kept == null) {
    title = 'Possible Duplicate Registration Detected';
    body =
        'Two unverified Camalig registrations appear to contain matching resident information. Choose which '
        'one to continue using for verification.';
    kind = NotificationKind.warning;
  } else if (kept == thisLabel) {
    title = 'Unverified — Continue Verification';
    body =
        'You chose to continue verification with this account. It is still Pending Review — an LGU officer '
        'still has to approve it; this did not make it Verified automatically.';
    kind = NotificationKind.info;
  } else {
    title = 'Duplicate Registration — Verification Cancelled';
    body =
        'This registration was marked as a duplicate after the other account was chosen. Its verification has '
        'been cancelled.';
    kind = NotificationKind.warning;
  }

  return [
    AppNotification(
      id: 'unverified-duplicate-$thisLabel',
      kind: kind,
      icon: Icons.person_search_rounded,
      title: title,
      body: body,
      at: _evergreenNotificationTime(thisLabel == 'A' ? 3 : 4),
      onTap: () =>
          Navigator.of(context).push(MaterialPageRoute(builder: (_) => const UnverifiedDuplicateResolutionScreen())),
    ),
  ];
}

AppNotification _duplicateAlertFor(
  BuildContext context,
  String scenarioId,
  NotificationsService duplicateAlerts, {
  required int priority,
}) {
  final resolution = duplicateAlerts.duplicateResolutionFor(scenarioId);
  final label = scenarioId == 'a' ? 'Scenario A' : 'Scenario B';
  return AppNotification(
    id: 'duplicate-alert-$scenarioId',
    kind: resolution == null ? NotificationKind.warning : NotificationKind.info,
    icon: Icons.person_search_rounded,
    title: resolution == null
        ? 'Possible Duplicate Account Detected'
        : 'Possible Duplicate Account Detected ($label — Resolved)',
    body: resolution == null
        ? 'Another Camalig account was created using information that appears to match your identity. Please '
              'confirm whether the account belongs to you.'
        : resolution == 'confirmed'
        ? 'You confirmed this duplicate account is yours — it remains blocked from verification. Tap to view details.'
        : 'You reported this duplicate account does not belong to you — it has been flagged for '
              'administrative investigation. Tap to view details.',
    at: _evergreenNotificationTime(priority),
    onTap: () => Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => DuplicateAccountDetailsScreen(scenarioId: scenarioId))),
  );
}

NotificationKind _kindFor(String status) => switch (status) {
  'Approved' || 'Mark to Release' || 'Released' || 'Completed' => NotificationKind.success,
  // A Tulong case's approval and its release (TulongStatus).
  TulongStatus.assistanceProcessing || TulongStatus.readyForRelease => NotificationKind.success,
  'Rejected' => NotificationKind.warning,
  // The backend's "your application needs correction" transition, and
  // Tulong's own.
  'Under Review' || 'Waiting Requirements' || TulongStatus.needsRequirements => NotificationKind.actionRequired,
  _ => NotificationKind.info,
};

IconData _iconFor(String status) => switch (status) {
  'Approved' || TulongStatus.assistanceProcessing => Icons.check_circle_outline_rounded,
  'Rejected' => Icons.cancel_outlined,
  'Released' || 'Completed' => Icons.task_alt_rounded,
  'Under Review' || 'Waiting Requirements' || TulongStatus.needsRequirements => Icons.warning_amber_rounded,
  // Ready for Release is a Tulong case's own stage (TulongStatus); Dokyu's
  // is Mark to Release.
  'Mark to Release' || TulongStatus.readyForRelease => Icons.inventory_2_outlined,
  'Balita' => Icons.campaign_outlined,
  'Event' => Icons.event_outlined,
  _ => Icons.info_outline_rounded,
};

/// Where tapping a server notification leads, read from the backend's own
/// `link` (the backend NotificationService and its callers).
///
/// Every notification with a `ref` used to open that ref as a request, but
/// the ref is not always a request: "Your account is verified" carries the
/// account number, a support reply its ticket number, a rejected payment its
/// payment number. Each of those opened a request page for something that
/// is not a request. A link the app does not know leads nowhere rather than
/// somewhere wrong.
Widget? serverNotificationDestination(ServerNotification n) {
  final link = n.link;
  if (link == null) {
    // Rows written before links existed: only a Dokyu/Tulong ref is a request.
    // An incident's updates ("Papunta na ang tulong") carry its INC- ref and
    // no link, so tapping one did nothing, read or not (Camalig bugs QA,
    // 2026-10-06); RequestDetailScreen loads an incident by that ref.
    final ref = n.ref;
    if (ref != null && ref.startsWith('INC-')) return RequestDetailScreen(requestId: ref);
    return ref != null && (n.category == 'dokyu' || n.category == 'tulong')
        ? RequestDetailScreen(requestId: ref, popupStatus: n.pill)
        : null;
  }
  // A new Balita post ("New in Balita: ..."): opens that post.
  final post = RegExp(r'^/citizen/announcements\?post=(\d+)$').firstMatch(link);
  if (post != null) return BalitaPostScreen(announcementId: int.parse(post.group(1)!));
  // `?community=ID` (a resident's own post) is no longer sent: only the LGU
  // posts to Balita (owner, 2026-10-20). An older one leads nowhere.
  // An event: published, changed, cancelled, or the reminder the resident
  // asked for (2026-10-21). Opens it; a cancelled one says it is gone.
  final event = RegExp(r'^/citizen/events\?event=([^&#]+)$').firstMatch(link);
  if (event != null) return EventLinkScreen(eventKey: Uri.decodeComponent(event.group(1)!));
  final incident = RegExp(r'^/citizen/incidents/([^/?#]+)$').firstMatch(link);
  if (incident != null) return RequestDetailScreen(requestId: Uri.decodeComponent(incident.group(1)!));
  // An incident's update, as the server links it (IncidentLifecycle): the
  // website's Emergency page with that report open.
  final emergencyIncident = RegExp(r'^/citizen/emergency\?incident=([^&#]+)$').firstMatch(link);
  if (emergencyIncident != null) {
    return RequestDetailScreen(requestId: Uri.decodeComponent(emergencyIncident.group(1)!));
  }
  // A certificate naming them (Sessions::tell): a partner's copy links the
  // Tulong page with `?certificate=CONTROL` (owner, 2026-11-05). Opens that
  // certificate from My certificates; the list says so when it is not there.
  final certificate = RegExp(r'^/citizen/assistance-requests\?(?:[^#]*&)?certificate=([^&#]*)').firstMatch(link);
  if (certificate != null) {
    final control = Uri.decodeQueryComponent(certificate.group(1)!).trim();
    return CertificatesScreen(openControlNumber: control.isEmpty ? null : control);
  }
  final request = RegExp(r'^/citizen/(?:document|assistance)-requests/([^/?#]+)$').firstMatch(link);
  // A Dokyu or Tulong request: opens it, with the status pop-up for the step
  // the notification announces (its pill), the first time (status_popup.dart).
  if (request != null) {
    return RequestDetailScreen(requestId: Uri.decodeComponent(request.group(1)!), popupStatus: n.pill);
  }
  return switch (link) {
    '/citizen/document-requests' || '/citizen/assistance-requests' => const MyRequestsScreen(),
    '/citizen/profile' => const ProfileScreen(),
    // The barangay verified the Resident Profile, or sent it back.
    '/citizen/profile#resident-profile' => const ResidentProfileOverviewScreen(),
    // A Sakuna alert (AlertService) and appointment changes (AppointmentBook)
    // led nowhere in the app (parity check, 2026-10-22).
    '/citizen/emergency' => const ShellTabLink(tab: 3),
    // "Your certificate is ready" for an event attended (round 2,
    // 2026-10-30) when it names no one event: the Events tab.
    '/citizen/events' => const ShellTabLink(tab: 2),
    // Relief released to the family: confirm whether it came (2026-10-27).
    '/citizen/emergency#my-records' => const MyShelterScreen(),
    '/citizen/appointments' => const AppointmentsScreen(),
    // A data or name-change request answered (RecordsController): the
    // website keeps them in Settings; the app, in My data requests. The
    // backend links a resolved request to `/citizen/settings?tab=privacy`
    // (Sprint 4, 2026-11-06); a plain `/citizen/settings` still comes from
    // older rows.
    _ when RegExp(r'^/citizen/settings(?:[?#].*)?$').hasMatch(link) => const DataRequestsScreen(),
    // An office's reply to a ticket (FeedbackDesk): the tickets, not the FAQs.
    _ when link.startsWith('/citizen/help/support') => const SupportTicketsScreen(),
    _ when link.startsWith('/citizen/help') => const HelpSupportScreen(),
    _ => null,
  };
}
