import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';
import 'json_read.dart';
import 'persistence_recovery.dart';
import 'message_language.dart';

/// Tracks which notifications a citizen has already opened/viewed — the
/// notification feed itself is entirely *derived* live from other services
/// (request status history, profile completion, illustrative sample
/// content — see notification_feed.dart), so there's no stored "list of
/// notifications" anywhere; this service only remembers a set of stable
/// notification IDs the citizen has already seen, same SharedPreferences
/// persistence pattern as every other local "database" in this app
/// (RequestsService, BalitaService, etc).
///
/// Also carries the Phase 6 duplicate-account demo's resolution state
/// ('confirmed' / 'reported', keyed by scenario id 'a'/'b') — folded into
/// this existing service rather than a new provider, since
/// [NotificationsService] is already threaded through every screen via
/// `AlertsAction`'s bell icon, so nothing else needs a new provider
/// registered just to read/react to it.
class NotificationsService extends ChangeNotifier {
  static const _readKey = 'camalig_read_notification_ids';
  static const _duplicateKey = 'camalig_duplicate_alert_resolutions';
  static const _unverifiedDuplicateKey = 'camalig_unverified_duplicate_kept_account';
  static const _shownAlertsKey = 'camalig_shown_alert_ids';

  /// Status pop-ups already shown, as `<request ref>|<status>` (services/
  /// status_popup.dart): a pop-up shows the first time the resident opens the
  /// notification for that step of that request, never again on this phone.
  static const _statusPopupsKey = 'camalig_status_popups_seen';

  Set<String> _readIds = {};
  Map<String, String> _duplicateResolutions = {};
  String? _unverifiedDuplicateKeptAccountId;
  Set<int> _shownAlerts = {};
  Set<String> _statusPopupsSeen = {};
  bool _loaded = false;

  bool get loaded => _loaded;

  NotificationsService() {
    ApiClient.addSessionExpiredListener(_clearServer);
    _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawRead = prefs.getString(_readKey);
      if (rawRead != null) {
        _readIds = (jsonDecode(rawRead) as List).cast<String>().toSet();
      }
      final rawDuplicate = prefs.getString(_duplicateKey);
      if (rawDuplicate != null) {
        _duplicateResolutions = Map<String, String>.from(jsonDecode(rawDuplicate) as Map);
      }
      _unverifiedDuplicateKeptAccountId = prefs.getString(_unverifiedDuplicateKey);
      final rawShown = prefs.getString(_shownAlertsKey);
      if (rawShown != null) {
        _shownAlerts = (jsonDecode(rawShown) as List).cast<int>().toSet();
      }
      final rawPopups = prefs.getString(_statusPopupsKey);
      if (rawPopups != null) {
        _statusPopupsSeen = (jsonDecode(rawPopups) as List).cast<String>().toSet();
      }
    } catch (error) {
      // A payload persisted by an earlier build can fail to decode after a
      // model or enum changes shape. Before this guard that throw escaped an
      // un-awaited future started in the constructor, so notifyListeners()
      // never fired and AuthGate spun on the splash forever - recoverable
      // only by clearing app data. Discard the unreadable state instead; the
      // migrations here already exist for exactly this class of change.
      _readIds = {};
      _duplicateResolutions = {};
      _unverifiedDuplicateKeptAccountId = null;
      _statusPopupsSeen = {};
      // This service owns several keys and cannot tell which one failed, so
      // all of them go. Splitting the restore per key would narrow it further;
      // that is a deliberate follow-up, not an oversight.
      await PersistenceRecovery.discardUnreadable(
        service: 'NotificationsService',
        keys: const [_readKey, _duplicateKey, _unverifiedDuplicateKey, _shownAlertsKey, _statusPopupsKey],
        error: error,
      );
    } finally {
      _loaded = true;
      notifyListeners();
    }
  }

  /// Clears read-state and duplicate-resolution bookkeeping on sign-out.
  ///
  /// Unlike the other services this is not keyed by account: read ids point at
  /// notifications derived from the requests being erased alongside them, so
  /// keeping them would leave orphaned references to a citizen who has signed
  /// out. Clearing all of it is both the private and the correct choice.
  Future<void> forgetAccount(String accountId) async {
    _generation++;
    _server = [];
    _readIds = {};
    _duplicateResolutions = {};
    _unverifiedDuplicateKeptAccountId = null;
    _shownAlerts = {};
    _statusPopupsSeen = {};
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_shownAlertsKey);
    await prefs.remove(_statusPopupsKey);
    await prefs.remove(_readKey);
    await prefs.remove(_duplicateKey);
    await prefs.remove(_unverifiedDuplicateKey);
    notifyListeners();
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_readKey, jsonEncode(_readIds.toList()));
    await prefs.setString(_duplicateKey, jsonEncode(_duplicateResolutions));
    if (_unverifiedDuplicateKeptAccountId != null) {
      await prefs.setString(_unverifiedDuplicateKey, _unverifiedDuplicateKeptAccountId!);
    }
  }

  // ---- Server notifications (GET /citizen/notifications) ----------------
  //
  // The backend writes one for every request status change, flagged document
  // and account review (the backend NotificationService). They are the
  // source of truth for "what happened"; read state lives on the server too.

  List<ServerNotification> _server = [];
  List<ServerNotification> get serverNotifications => List.unmodifiable(_server);

  /// Newest first, pinned first (the server's order). Failures leave the
  /// previous list in place: a flaky connection must not blank the bell.
  Future<void> loadServer() {
    final load = _loadServer();
    _inFlight = load;
    return load.whenComplete(() {
      if (identical(_inFlight, load)) _inFlight = null;
    });
  }

  /// Bumped by [forgetAccount] (sign-out) and when the session expires: a
  /// load that was under way then must not bring the previous resident's
  /// notifications back (QA sweep 2026-11-18). Sign-out forgets the account
  /// again once the session is cleared (SignOut.signOut), so a bell reload
  /// that went out in between is dropped too.
  int _generation = 0;

  Future<void> _loadServer() async {
    final generation = _generation;
    final rows = await api.getAllPages('/citizen/notifications', query: {'per_page': 100}, maxPages: 3);
    if (generation != _generation) return;
    _server = JsonRead.rows(rows, ServerNotification.fromApi);
    notifyListeners();
  }

  Future<void>? _inFlight;

  /// Waits for a load already under way, up to [limit], so a pop-up can see
  /// a pending alert or welcome first (the website waits up to 10 s). Returns
  /// at once when nothing is loading.
  Future<void> settled({Duration limit = const Duration(seconds: 10)}) async {
    final load = _inFlight;
    if (load == null) return;
    try {
      await load.timeout(limit);
    } catch (_) {
      // Slow or failed: the pop-up goes ahead with what is known.
    }
  }

  /// A Sakuna alert that arrived since the resident last looked and has not
  /// been shown as a pop-up on this phone yet.
  ServerNotification? get pendingAlert {
    for (final n in _server) {
      if (n.category == 'sakuna' && n.popup && n.unread && !_shownAlerts.contains(n.id) && !isRead(n.feedId)) return n;
    }
    return null;
  }

  /// The LGU's "your account is verified" notice, not yet shown as the
  /// welcome pop-up on this phone (the website's `pendingWelcome`).
  ServerNotification? get pendingWelcome {
    for (final n in _server) {
      if (n.category == 'account' && n.pill == 'Verified' && n.unread && !_shownAlerts.contains(n.id) && !isRead(n.feedId)) {
        return n;
      }
    }
    return null;
  }

  /// The pop-up was shown: never again on this phone, and the notification is read.
  Future<void> alertShown(ServerNotification alert) async {
    _shownAlerts = {..._shownAlerts, alert.id};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shownAlertsKey, jsonEncode(_shownAlerts.toList()));
    await markRead(alert.feedId);
  }

  void _clearServer() {
    _generation++;
    if (_server.isEmpty) return;
    _server = [];
    notifyListeners();
  }

  @override
  void dispose() {
    ApiClient.removeSessionExpiredListener(_clearServer);
    super.dispose();
  }

  ServerNotification? _serverById(String id) {
    for (final n in _server) {
      if (n.feedId == id) return n;
    }
    return null;
  }

  bool isRead(String id) => _readIds.contains(id) || (_serverById(id)?.unread == false);

  /// Whether the status pop-up [key] (services/status_popup.dart's
  /// `statusPopupKey`) was already shown on this phone.
  bool statusPopupSeen(String key) => _statusPopupsSeen.contains(key);

  /// Remembers that the status pop-up [key] was shown, across restarts. Like
  /// the read ids, it is forgotten at sign-out ([forgetAccount]): the keys
  /// name the signed-out resident's requests.
  Future<void> markStatusPopupSeen(String key) async {
    if (_statusPopupsSeen.contains(key)) return;
    _statusPopupsSeen = {..._statusPopupsSeen, key};
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_statusPopupsKey, jsonEncode(_statusPopupsSeen.toList()));
  }

  /// Whether any of [ids] (the notification feed's current full ID set)
  /// is still unread — what the bell's red dot and the notification list
  /// both key off of.
  bool hasUnread(Iterable<String> ids) => ids.any((id) => !isRead(id));

  /// How many of [ids] are unread: the number on the bell.
  int unreadCount(Iterable<String> ids) => ids.where((id) => !isRead(id)).length;

  /// "Mark all as read": every item in [ids] (the feed on screen) is read
  /// here at once, and the server's are cleared in one call
  /// (POST /citizen/notifications/read-all) so it holds after a refresh.
  Future<void> markAllRead(Iterable<String> ids) async {
    final unread = ids.where((id) => !isRead(id)).toList();
    if (unread.isEmpty) return;
    final server = [for (final id in unread) ?_serverById(id)];
    _readIds = {..._readIds, ...unread};
    for (final n in server) {
      n.unread = false;
    }
    notifyListeners();
    await _persist();
    if (server.isEmpty) return;
    try {
      await api.post('/citizen/notifications/read-all');
    } on ApiException {
      // Kept read locally; the next load re-syncs from the server.
    }
  }

  Future<void> markRead(String id) async {
    if (isRead(id)) return;
    _readIds = {..._readIds, id};
    final server = _serverById(id);
    if (server != null) server.unread = false;
    notifyListeners();
    await _persist();
    if (server != null) {
      try {
        await api.post('/citizen/notifications/${server.id}/read');
      } on ApiException {
        // Kept read locally; the next load re-syncs from the server.
      }
    }
  }

  /// 'confirmed' (Yes, this is me), 'reported' (No, this is not me), or
  /// null if [scenarioId] hasn't been resolved yet — see
  /// screens/notifications/duplicate_account_details_screen.dart.
  String? duplicateResolutionFor(String scenarioId) => _duplicateResolutions[scenarioId];

  Future<void> resolveDuplicateAlert(String scenarioId, String resolution) async {
    _duplicateResolutions = {..._duplicateResolutions, scenarioId: resolution};
    notifyListeners();
    await _persist();
  }

  /// The Unverified+Unverified duplicate demo's own resolution — 'A', 'B',
  /// or null if the citizen hasn't chosen which registration to keep yet.
  /// Independent of [duplicateResolutionFor]/[resolveDuplicateAlert] above
  /// (the Verified-Perlita scenario's own state) — see
  /// MockCatalog.unverifiedDuplicateAccountA's doc comment.
  String? get unverifiedDuplicateKeptAccountId => _unverifiedDuplicateKeptAccountId;

  Future<void> resolveUnverifiedDuplicate(String keptAccountId) async {
    _unverifiedDuplicateKeptAccountId = keptAccountId;
    notifyListeners();
    await _persist();
  }
}

/// One row of GET /citizen/notifications (ModuleController::notifications()).
class ServerNotification {
  ServerNotification({
    required this.id,
    required this.category,
    required this.title,
    required this.body,
    required this.pill,
    required this.ref,
    this.link,
    required this.unread,
    required this.pinned,
    required this.at,
    this.popup = false,
  });

  final int id;
  final String? category;
  final String title;
  final String body;

  /// The status the notification is about (`Approved`, `Under Review`, ...),
  /// when it is about one.
  final String? pill;

  /// The reference it concerns: a request, but also an account number, a
  /// support ticket or a payment. Never assume it is a request: [link] says
  /// what it is.
  final String? ref;

  /// Where the backend says it leads (`/citizen/document-requests/DR-...`,
  /// `/citizen/profile`, `/citizen/help/support`, ...).
  final String? link;
  bool unread;
  final bool pinned;
  final DateTime at;

  /// A Sakuna alert: shown as a pop-up once (see [NotificationsService.pendingAlert]).
  final bool popup;

  String get feedId => 'srv-$id';

  /// Bilingual on the wire (`{fil, en}`); in the language chosen in
  /// Settings, like every other server message the app shows
  /// (ApiException.message(), [MessageLanguage]).
  static String _text(Object? v) {
    final m = JsonRead.map(v);
    if (m != null) return MessageLanguage.pick(fil: JsonRead.nonEmpty(m['fil']), en: JsonRead.nonEmpty(m['en'])) ?? '';
    return JsonRead.string(v) ?? '';
  }

  static ServerNotification? fromApi(Map<String, dynamic> json) {
    final id = JsonRead.integer(json['id']);
    final title = _text(json['title']);
    if (id == null || title.isEmpty) return null;
    return ServerNotification(
      id: id,
      category: JsonRead.nonEmpty(json['category']),
      title: title,
      body: _text(json['body']),
      pill: JsonRead.nonEmpty(json['pill']),
      ref: JsonRead.nonEmpty(json['ref']),
      link: JsonRead.nonEmpty(json['link']),
      unread: JsonRead.boolean(json['unread']) ?? true,
      pinned: JsonRead.boolean(json['pinned']) ?? false,
      at: JsonRead.date(json['time'])?.toLocal() ?? DateTime.now(),
      popup: JsonRead.boolean(json['popup']) ?? false,
    );
  }
}
