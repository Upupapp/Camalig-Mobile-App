import '../utils/barangay_name.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'json_read.dart';
import '../models/geo_point.dart';
import '../models/incident_status.dart';
import '../models/incident_types.dart';
import '../models/request_release.dart';
import '../models/request_workflow.dart';
import '../models/attachment.dart';
import '../models/catalog_item.dart';
import '../models/resident_record.dart';
import '../models/service_request.dart';
import 'service_form_specs.dart';
import '../l10n/tr.dart';

/// What [RequestsService] notes as a load begins: the sign-out count, and
/// the token cleared last with the token the load went out under.
typedef _LoadStart = ({int generation, Future<String?>? cleared, String? token});

/// Dokyu + Tulong: catalog, submission and tracking, against the real
/// backend (production-readiness programme, 2026-09-25). Previously a
/// local, frontend-only "database" persisted to SharedPreferences,
/// simulating every status change itself -- the server is now the only
/// source of truth for a request's own state, so nothing here is persisted
/// locally anymore; [loadRequests] re-fetches on demand instead.
///
/// Two real backend gaps were found and deliberately left unconverted
/// rather than guessed at (see PRODUCTION_READINESS.md's mobile section):
/// there is no endpoint for a citizen to attach requirement files at
/// submission time (only after a specific requirement is flagged for
/// replacement, via [replaceRequirement]), and receipt issuance is
/// admin-only, so no citizen payment/receipt flow exists to wire up. The
/// wizard's old Payment Method and Requirements-at-creation steps were
/// removed rather than kept pointed at nothing.
class RequestsService extends ChangeNotifier {
  List<ServiceRequest> _requests = [];
  List<CatalogItem> _dokyuCatalog = [];
  List<CatalogItem> _tulongCatalog = [];
  bool _loaded = false;

  /// Citizen-reported Sakuna incidents. A separate backend resource
  /// (GET/POST /citizen/incidents, `INC-YYYY-#####` refs) with no detail,
  /// resubmit or requirement endpoints, so it is kept apart from
  /// [_requests] and only merged for display.
  List<ServiceRequest> _incidents = [];

  List<ServiceRequest> get all => List.unmodifiable([..._requests, ..._incidents]);

  /// The Dokyu and Tulong on the resident's record, the offices' included
  /// (GET /citizen/records, 2026-10-13); see [loadRecords].
  List<ResidentRecord> _records = [];
  bool _recordsPending = false;
  bool _recordsFailed = false;

  List<ResidentRecord> get records => List.unmodifiable(_records);

  /// The barangay has not yet confirmed the record is theirs: nothing of it
  /// shows until it does.
  bool get recordsPending => _recordsPending;
  bool get recordsFailed => _recordsFailed;

  /// What an office recorded for the resident, of one kind - the Dokyu and
  /// Tulong lists show these under "From the office".
  List<ResidentRecord> officeRecords(ServiceCategory category) =>
      _records.where((r) => r.fromOffice && r.category == category).toList();

  /// The assistance they received in all: completed Tulong with an amount.
  double get assistanceReceived => _records
      .where((r) => r.category == ServiceCategory.tulong && r.status == 'Completed')
      .fold(0, (sum, r) => sum + (r.amountValue ?? 0));

  List<ServiceRequest> byCategory(ServiceCategory category) =>
      all.where((r) => r.category == category).toList()..sort((a, b) => b.submittedAt.compareTo(a.submittedAt));

  List<CatalogItem> get dokyuCatalog => List.unmodifiable(_dokyuCatalog);

  /// The service's processing time ("3 working days"), for the expected
  /// release date; null until the catalogue is loaded or when it names none.
  String? processingDays(String? serviceKey) {
    if (serviceKey == null) return null;
    for (final c in [..._dokyuCatalog, ..._tulongCatalog]) {
      if (c.key == serviceKey) return c.days.trim().isEmpty ? null : c.days;
    }
    return null;
  }
  List<CatalogItem> get tulongCatalog => List.unmodifiable(_tulongCatalog);

  bool get loaded => _loaded;

  RequestsService() {
    ApiClient.addSessionExpiredListener(clear);
  }

  @override
  void dispose() {
    ApiClient.removeSessionExpiredListener(clear);
    super.dispose();
  }

  /// GET /services?type=dokyu|tulong (CatalogController::serialize()) --
  /// [ServiceFormSpecs] augments each real item with its locally-authored
  /// wizard question set, looked up by the same `key`.
  Future<void> loadCatalog() async {
    final results = await Future.wait([
      api.get('/services', query: {'type': 'dokyu'}),
      api.get('/services', query: {'type': 'tulong'}),
    ]);
    _dokyuCatalog = _parseCatalog(results[0].list);
    _tulongCatalog = _parseCatalog(results[1].list);
    notifyListeners();
  }

  List<CatalogItem> _parseCatalog(List<dynamic> raw) => JsonRead.rows(raw, (json) {
    final key = JsonRead.nonEmpty(json['key']);
    // A service with no key cannot be submitted (POST /citizen/requests
    // takes service_key), so it is not offered at all.
    if (key == null) return null;
    return CatalogItem.fromApi(
      json,
      formSpec: ServiceFormSpecs.formSpecFor(key),
      demoDefaults: ServiceFormSpecs.demoDefaultsFor(key),
      demoPurpose: ServiceFormSpecs.demoPurposeFor(key),
      icon: ServiceFormSpecs.iconFor(key),
    );
  });

  /// GET /citizen/requests (CitizenRequestController::index()) -- a thinner
  /// shape than [ServiceRequest] (ref/type/service/status/submitted only);
  /// call [detail] for everything else once a specific request is opened.
  Future<void> loadRequests() async {
    _loaded = false;
    // Deferred, not synchronous: a caller kicking this off from a
    // StatefulWidget's initState (see AsyncStateView) is still inside
    // Flutter's build phase at this point, and a synchronous notifyListeners
    // here throws ("setState() or markNeedsBuild() called during build")
    // the moment a Provider ancestor is still being built too.
    scheduleMicrotask(notifyListeners);
    final load = _begin();
    try {
      final requests = await _fetchRequests();
      // Overtaken by [clear]: the cleared state stays, [loaded] included.
      if (await _stale(load)) return;
      _requests = requests;
      _loaded = true;
    } catch (_) {
      if (!await _stale(load)) _loaded = true;
      rethrow;
    } finally {
      notifyListeners();
    }
  }

  Future<List<ServiceRequest>> _fetchRequests() async {
    final rows = await api.getAllPages('/citizen/requests', query: {'per_page': 100});
    return JsonRead.rows(rows, (json) => JsonRead.nonEmpty(json['ref']) == null ? null : _requestFromSummary(json));
  }

  /// Bumped by [clear] (sign-out): a background reload that was under way
  /// then must not bring the previous resident's list back.
  int _generation = 0;

  /// The sign-in token [clear] ran under. Sign-out clears these lists first
  /// and forgets the token only after its own network calls (SignOut.signOut,
  /// CitizenSessionService.logout), while live updates keep reloading every
  /// second: a load that starts in that window still goes out, and comes
  /// back, as the resident who signed out, so it carries their requests
  /// back onto the phone for the next one (QA sweep 2026-11-18). Null until
  /// the first [clear].
  Future<String?>? _clearedToken;

  /// Taken as a load begins (its synchronous part runs at the call): the
  /// [clear] count, and the token the load goes out under once a token was
  /// ever cleared. Read beside the request, so it adds no wait before it.
  Future<_LoadStart> _begin() async {
    final generation = _generation;
    final cleared = _clearedToken;
    final token = cleared == null ? null : await api.getToken().catchError((Object _) => null);
    return (generation: generation, cleared: cleared, token: token);
  }

  /// Whether a load must not write what it fetched: [clear] ran after it
  /// began, or it went out as the account [clear] signed out.
  Future<bool> _stale(Future<_LoadStart> began) async {
    final load = await began;
    if (load.generation != _generation) return true;
    final cleared = load.cleared;
    if (cleared == null || load.token == null) return false;
    return load.token == await cleared;
  }

  /// [loadRequests] in the background (live updates, 2026-11-15): the list
  /// on screen stays as it is until the new one arrives, and stays if this
  /// fails (it throws); [loaded] is not reset on the way.
  Future<void> refreshRequests() async {
    final load = _begin();
    final requests = await _fetchRequests();
    if (await _stale(load)) return;
    _requests = requests;
    _loaded = true;
    notifyListeners();
  }

  /// [loadRecords] in the background: a failure keeps the records shown
  /// (and throws) instead of emptying the list.
  Future<void> refreshRecords() async {
    final load = _begin();
    final res = await api.get('/citizen/records');
    if (await _stale(load)) return;
    _records = JsonRead.rows(res.list, ResidentRecord.fromApi);
    _recordsPending = JsonRead.boolean(res.meta?['pending']) ?? false;
    _recordsFailed = false;
    notifyListeners();
  }

  /// GET /citizen/records: what the offices recorded for the resident -
  /// imported from an office's own files, or encoded at its counter - and
  /// what they filed, newest first. Read only, and never in the way: a
  /// failure leaves the list empty (and [recordsFailed] set) rather than
  /// failing the Dokyu or Tulong screen that asked for it.
  Future<void> loadRecords() async {
    final load = _begin();
    try {
      final res = await api.get('/citizen/records');
      if (await _stale(load)) return;
      _records = JsonRead.rows(res.list, ResidentRecord.fromApi);
      _recordsPending = JsonRead.boolean(res.meta?['pending']) ?? false;
      _recordsFailed = false;
    } catch (_) {
      if (await _stale(load)) return;
      _records = [];
      _recordsPending = false;
      _recordsFailed = true;
    }
    notifyListeners();
  }

  /// GET /citizen/requests/{ref} -- office, decision remarks, real per-
  /// requirement status, real flagged-requirement reasons, and the real
  /// transition history (backend commit 12f5e95). Updates the matching row
  /// in [_requests] in place, so a detail screen already open on this
  /// request via [all]/[byCategory] sees the fuller record immediately.
  /// One that [clear] overtook is returned to its caller but kept out of
  /// the lists.
  Future<ServiceRequest> loadDetail(String ref) async {
    final load = _begin();
    // B-052: GET /citizen/incidents/{ref} now exists -- description, sitio
    // and a real timeline, not just the list row. Still routed off the ref
    // prefix rather than a server round-trip: an INC- ref was never going
    // to resolve against /citizen/requests/{ref} anyway.
    if (ref.startsWith('INC-')) {
      final res = await api.get('/citizen/incidents/${ApiClient.segment(ref)}');
      final full = _incidentDetailFrom(res.map);
      if (await _stale(load)) return full;
      final idx = _incidents.indexWhere((i) => i.referenceNumber == ref);
      if (idx != -1) {
        _incidents[idx] = full;
      } else {
        _incidents.add(full);
      }
      notifyListeners();
      return full;
    }
    final res = await api.get('/citizen/requests/${ApiClient.segment(ref)}');
    _requireRef(res);
    final full = _requestFromDetail(res.map);
    if (await _stale(load)) return full;
    final idx = _requests.indexWhere((r) => r.referenceNumber == ref);
    if (idx != -1) {
      _requests[idx] = full;
    } else {
      _requests.add(full);
    }
    notifyListeners();
    return full;
  }

  /// GET /citizen/incidents (CitizenRequestController::incidents()) -- the
  /// citizen's own reports, newest first.
  Future<void> loadIncidents() async {
    final load = _begin();
    final rows = await api.getAllPages('/citizen/incidents', query: {'per_page': 100});
    if (await _stale(load)) return;
    _incidents = JsonRead.rows(rows, (json) => JsonRead.nonEmpty(json['ref']) == null ? null : _incidentFrom(json));
    notifyListeners();
  }

  /// POST /citizen/incidents (CitizenRequestController::reportIncident()).
  /// Open to unverified citizens by design. [clientUuid] makes a retry after
  /// a dropped connection return the incident already filed (200) instead of
  /// filing a second one (201), so the caller must reuse it across retries of
  /// the same report. [barangay] must be one of the backend's canonical
  /// barangays (validated with `exists:barangays,name`). [photos], up to
  /// three, go with it as a form (scope round 2026-10-15). [location] is
  /// where the emergency is on the map (2026-10-26): `lat` and `lng` go
  /// together, or neither does.
  Future<ServiceRequest> reportIncident({
    required String type,
    required String title,
    required String severity,
    required String barangay,
    String? sitio,
    String? description,
    GeoPoint? location,
    required String clientUuid,
    List<({List<int> bytes, String filename})> photos = const [],
  }) async {
    final fields = {
      'type': type,
      'title': title,
      'severity': severity,
      'barangay': barangay,
      if (sitio != null && sitio.trim().isNotEmpty) 'sitio': sitio.trim(),
      if (description != null && description.trim().isNotEmpty) 'description': description.trim(),
      ...?location?.toFields(),
      'client_uuid': clientUuid,
      // Staff see where a report came from: "Mobile App", not the website's
      // "Citizen Portal" (flow guide 2026-11-13, MDRRMO bug 8).
      'channel': 'app',
    };
    final res = photos.isEmpty
        ? await api.post('/citizen/incidents', body: fields)
        : await api.postMultipart(
            '/citizen/incidents',
            fields: fields,
            bytesFiles: {for (var i = 0; i < photos.length; i++) 'photos[$i]': photos[i]},
          );
    _requireRef(res);
    final incident = _incidentFrom(res.map);
    _incidents = [incident, ..._incidents.where((i) => i.referenceNumber != incident.referenceNumber)];
    notifyListeners();
    return incident;
  }

  /// B-052: GET /citizen/incidents/{ref}'s fuller shape -- adds description,
  /// sitio and a real timeline on top of what [_incidentFrom] reads from the
  /// list row. The timeline is already citizen-safe server-side (verb and
  /// when, never the staff note or who acted), so no field here needs
  /// hiding; 'actor' is a fixed label because the server does not send one.
  ServiceRequest _incidentDetailFrom(Map<String, dynamic> json) {
    final base = _incidentFrom(json);
    final severity = JsonRead.nonEmpty(json['severity']);
    final description = JsonRead.nonEmpty(json['description']);
    final sitio = JsonRead.nonEmpty(json['sitio']);
    final timeline = JsonRead.list(json['timeline']);
    return ServiceRequest(
      id: base.id,
      referenceNumber: base.referenceNumber,
      applicantId: base.applicantId,
      applicantName: base.applicantName,
      typeName: base.typeName,
      category: base.category,
      // Reuses the slot the type name's own subtitle already renders
      // (RequestDetailScreen shows `request.office` right under the title),
      // rather than adding a new one just for this category.
      office: [
        JsonRead.nonEmpty(json['barangay']),
        if (sitio != null) 'Sitio $sitio',
      ].whereType<String>().join(' · '),
      // RequestDetailScreen renders this as the incident's one free-text
      // block (see its `usesMilestones` branch) -- severity stays visible
      // here too, not only in the list row's own copy, which this replaces.
      purpose: [
        if (severity != null) '${tr('Severity')}: ${severityLabel(severity)}',
        description,
      ].whereType<String>().join('\n\n'),
      submittedAt: base.submittedAt,
      status: base.status,
      // In residents' words, as the website's timeline: the report itself,
      // then each step by the office's action ("Responders on the way").
      statusHistory: [
        StatusHistoryEntry(status: incidentStepLabel(verb: 'report'), at: base.submittedAt, actor: 'You'),
        ...JsonRead.rows(timeline, (row) {
          final status = JsonRead.nonEmpty(row['status']);
          final verb = JsonRead.nonEmpty(row['verb']);
          final at = JsonRead.date(row['at']);
          if ((status == null && verb == null) || at == null) return null;
          return StatusHistoryEntry(
            status: incidentStepLabel(verb: verb, status: status),
            at: at,
            actor: 'Camalig LGU',
          );
        }),
      ],
      attachments: const [],
      expectedDays: base.expectedDays,
    )
      ..incidentPhotos = [
        for (final photo in JsonRead.list(json['photos']))
          if (photo is Map) JsonRead.nonEmpty(photo['url']),
      ]
      // DescribesFiles::describeFile names the scan `scan_status`; this read
      // `scan`, which the server never sends, so a refused photo showed
      // "Being checked" for ever (QA sweep 2026-11-18).
      ..incidentPhotoRefused = [
        for (final photo in JsonRead.list(json['photos']))
          if (photo is Map)
            const {'infected', 'error'}.contains(JsonRead.string(photo['scan_status'] ?? photo['scan'])),
      ]
      ..incidentLocation = GeoPoint.fromJson(json);
  }

  /// incident(): ref/title/type/severity/barangay/status/source/reported.
  /// Statuses are the canonical vocabulary (IncidentLifecycle: Submitted,
  /// Under Verification, Assigned, Processing, Completed, Archived).
  ServiceRequest _incidentFrom(Map<String, dynamic> json) {
    final ref = JsonRead.nonEmpty(json['ref']) ?? '';
    final severity = JsonRead.nonEmpty(json['severity']);
    final barangay = JsonRead.nonEmpty(json['barangay']);
    return ServiceRequest(
      id: ref,
      referenceNumber: ref,
      applicantId: '',
      applicantName: '',
      // An older report keeps the app's old name; read it under the shared one.
      typeName: incidentTypeName(JsonRead.nonEmpty(json['type']) ?? JsonRead.nonEmpty(json['title']) ?? 'Incident'),
      category: ServiceCategory.sakunaIncident,
      office: '',
      purpose: [
        JsonRead.nonEmpty(json['title']),
        if (severity != null) '${tr('Severity')}: ${severityLabel(severity)}',
        if (barangay != null) barangayLong(barangay),
      ].whereType<String>().join(' · '),
      submittedAt: JsonRead.date(json['reported']) ?? DateTime.now(),
      status: JsonRead.nonEmpty(json['status']) ?? 'Submitted',
      statusHistory: const [],
      attachments: const [],
      expectedDays: '',
    );
  }

  /// A 2xx whose body carries no reference number is not a request the
  /// citizen can track, open, or resubmit -- surfaced as an error rather
  /// than inserted as a blank row that every later call would 404 on.
  void _requireRef(ApiResult res) {
    if (JsonRead.nonEmpty(res.map['ref']) == null) {
      throw const ApiException(
        messageEn: 'The server response was incomplete. Please refresh and try again.',
        messageFil: 'Kulang ang tugon ng server. I-refresh at subukang muli.',
      );
    }
  }

  /// The purpose the resident filed: text, or a list of choices (the
  /// server joins those with commas, CitizenRequestController::purposeText).
  /// It was always left blank here, so the app never showed it (parity
  /// check, 2026-10-22).
  static String _purposeOf(Object? raw) {
    final list = JsonRead.strings(raw);
    if (list.isNotEmpty) return list.where((s) => s.trim().isNotEmpty).join(', ');
    return JsonRead.nonEmpty(raw) ?? '';
  }

  ServiceRequest _requestFromSummary(Map<String, dynamic> json) {
    final ref = JsonRead.nonEmpty(json['ref']) ?? '';
    return ServiceRequest(
      id: ref,
      referenceNumber: ref,
      applicantId: '',
      applicantName: '',
      typeName: JsonRead.string(json['service']) ?? '',
      category: _categoryFromType(JsonRead.string(json['type'])),
      office: JsonRead.string(json['office']) ?? '',
      purpose: _purposeOf(json['purpose']),
      submittedAt: JsonRead.date(json['submitted']) ?? DateTime.now(),
      status: JsonRead.nonEmpty(json['status']) ?? 'Submitted',
      statusHistory: const [],
      attachments: const [],
      expectedDays: '',
    );
  }

  ServiceRequest _requestFromDetail(Map<String, dynamic> json) {
    final ref = JsonRead.nonEmpty(json['ref']) ?? '';
    final recorded = JsonRead.rows(json['history'], (t) {
      final to = JsonRead.nonEmpty(t['to']);
      if (to == null) return null;
      return StatusHistoryEntry(
        status: to,
        at: JsonRead.date(t['at']) ?? DateTime.now(),
        actor: JsonRead.nonEmpty(t['actor_name']) ?? JsonRead.nonEmpty(t['trigger']) ?? 'System',
        // The history rows carry no remarks (CitizenRequestController::
        // detail(): from/to/trigger/actor_name/at); the clerk's words arrive
        // as decision_remarks and per-requirement remarks instead.
        remarks: null,
      );
    });
    // Filing is not a transition on the server (a request is created
    // Submitted), so the history starts at the first change: a new request
    // read "No history recorded yet", and the correction and rejection views
    // began at Initial Screening. The filing step comes from the request.
    final filedAt = JsonRead.date(json['submitted']);
    final history = [
      if (filedAt != null && !recorded.any((h) => h.status == 'Submitted'))
        StatusHistoryEntry(status: 'Submitted', at: filedAt, actor: 'Citizen'),
      ...recorded,
    ];
    final needsCorrection = JsonRead.rows(json['needs_correction'], (q) {
      final key = JsonRead.nonEmpty(q['key']);
      // The key addresses the replace endpoint; without it there is nothing
      // the citizen could upload against.
      if (key == null) return null;
      final at = history.isNotEmpty ? history.last.at : DateTime.now();
      return FlaggedRequirement(
        id: key,
        requirementLabel: JsonRead.string(q['label']) ?? key,
        reason: JsonRead.nonEmpty(q['remarks']) ?? JsonRead.nonEmpty(q['reason']) ?? '',
        flaggedAt: at,
        // Already replaced while the request still waits on the resident: it
        // stays on the list (with Resubmit) and reads as done. Before the
        // server said so, the list emptied and the app lost its Resubmit.
        resolvedAt: JsonRead.boolean(q['resolved']) == true ? at : null,
      );
    });
    // Each requirement's file as the server holds it, so the detail shows what
    // was actually attached (it showed nothing: attachments was always empty).
    final files = JsonRead.rows(json['requirements'], (q) {
      final file = JsonRead.map(q['file']);
      final name = file == null ? null : JsonRead.nonEmpty(file['name']);
      if (file == null || name == null) return null;
      return Attachment(
        id: JsonRead.nonEmpty(q['key']) ?? name,
        fileName: name,
        category: AttachmentCategoryX.fromExtension(name.contains('.') ? name.split('.').last : ''),
        sizeBytes: JsonRead.integer(file['bytes']) ?? 0,
        remoteUrl: JsonRead.nonEmpty(file['url']),
        addedAt: JsonRead.date(file['uploaded_at']) ?? DateTime.now(),
        documentTypeLabel: JsonRead.string(q['label']) ?? name,
      );
    });
    final attachable = JsonRead.rows(json['requirements'], (q) {
      final key = JsonRead.nonEmpty(q['key']);
      if (key == null || JsonRead.boolean(q['attachable']) != true) return null;
      return PendingRequirement(key: key, label: JsonRead.string(q['label']) ?? key);
    });
    final requirementRows = JsonRead.rows(json['requirements'], (q) {
      final key = JsonRead.nonEmpty(q['key']);
      if (key == null) return null;
      final file = JsonRead.map(q['file']);
      return RequirementRow(
        key: key,
        label: JsonRead.string(q['label']) ?? key,
        status: JsonRead.nonEmpty(q['status']) ?? 'Pending Review',
        attachable: JsonRead.boolean(q['attachable']) == true,
        fileName: file == null ? null : JsonRead.nonEmpty(file['name']),
        reason: JsonRead.nonEmpty(q['reason']),
        remarks: JsonRead.nonEmpty(q['remarks']),
        replaceable: JsonRead.boolean(q['replaceable']) == true,
      );
    });
    final missingRequired = JsonRead.rows(json['missing_required'], (q) {
      final key = JsonRead.nonEmpty(q['key']);
      if (key == null) return null;
      return PendingRequirement(key: key, label: JsonRead.string(q['label']) ?? key);
    });
    return ServiceRequest(
      id: ref,
      referenceNumber: ref,
      applicantId: '',
      applicantName: '',
      typeName: JsonRead.string(json['service']) ?? '',
      category: _categoryFromType(JsonRead.string(json['type'])),
      office: JsonRead.string(json['office']) ?? '',
      purpose: _purposeOf(json['purpose']),
      submittedAt: JsonRead.date(json['submitted']) ?? DateTime.now(),
      status: JsonRead.nonEmpty(json['status']) ?? 'Submitted',
      statusHistory: history,
      attachments: files,
      adminRemarks: JsonRead.nonEmpty(json['decision_remarks']),
      flaggedRequirements: needsCorrection,
      expectedDays: '',
      // What was filed, for "Your Document" (as the website's formSnapshot).
      formFields: JsonRead.map(json['form_data']) ?? const {},
    )
      ..serviceKey = JsonRead.nonEmpty(json['service_key'])
      ..canResubmit = JsonRead.boolean(json['can_resubmit']) ?? false
      ..canWithdraw = JsonRead.boolean(json['can_withdraw']) ?? false
      ..attachableRequirements = attachable
      ..missingRequired = missingRequired
      ..requirementRows = requirementRows
      ..releaseProof = _releaseProofFrom(JsonRead.map(JsonRead.map(json['proof_of_release'])?['file']))
      ..assistance = _assistanceFrom(JsonRead.map(json['assistance']), JsonRead.nonEmpty(json['office']))
      ..payment = _paymentFrom(JsonRead.map(json['payment']))
      ..pickup = RequestPickup.fromApi(JsonRead.map(json['pickup']))
      ..issuedDocuments = JsonRead.rows(json['issued_documents'], IssuedDocumentInfo.fromApi)
      ..workflow = RequestWorkflow.fromApi(JsonRead.map(json['workflow']));
  }

  /// A detail's `payment` (DescribesPayment): amount, status, receipt_no.
  RequestPayment? _paymentFrom(Map<String, dynamic>? json) {
    if (json == null) return null;
    final amount = num.tryParse('${json['amount']}')?.toDouble() ?? 0;
    return RequestPayment(
      amount: amount,
      status: JsonRead.nonEmpty(json['status']) ?? 'Pending Review',
      receiptNo: JsonRead.nonEmpty(json['receipt_no']),
    );
  }

  /// A Tulong detail's `assistance` (CitizenRequestController::detail()).
  /// The proof of release the server shows the resident once a request is
  /// released (`proof_of_release.file`); null when there is none.
  Attachment? _releaseProofFrom(Map<String, dynamic>? file) {
    final name = file == null ? null : JsonRead.nonEmpty(file['name']);
    final url = file == null ? null : JsonRead.nonEmpty(file['url']);
    if (name == null || url == null) return null;
    return Attachment(
      id: 'proof-of-release',
      fileName: name,
      category: AttachmentCategoryX.fromExtension(name.contains('.') ? name.split('.').last : ''),
      sizeBytes: JsonRead.integer(file!['bytes']) ?? 0,
      remoteUrl: url,
      addedAt: JsonRead.date(file['uploaded_at']) ?? DateTime.now(),
      documentTypeLabel: 'Proof of release',
    );
  }

  TulongAssistance? _assistanceFrom(Map<String, dynamic>? json, String? office) {
    if (json == null) return null;
    return TulongAssistance(
      approvedAmount: JsonRead.nonEmpty(json['approved_amount']),
      releasedAmount: JsonRead.nonEmpty(json['released_amount']),
      releaseReference: JsonRead.nonEmpty(json['release_reference']),
      releasedAt: JsonRead.date(json['released_at']),
      office: office,
      processingKind: JsonRead.nonEmpty(json['processing_kind']),
    );
  }

  ServiceCategory _categoryFromType(String? type) => switch (type) {
    'dokyu' => ServiceCategory.dokyu,
    'tulong' => ServiceCategory.tulong,
    'sakuna' => ServiceCategory.sakunaIncident,
    _ => ServiceCategory.unknown,
  };

  /// POST /citizen/requests (CitizenRequestController::store()) --
  /// service_key + form_data, plus `fee_inputs` when the service's fee is
  /// assessed on a declared amount ([CatalogItem.feeInputs]; the server
  /// refuses the filing without them). No attachments: no submission-time
  /// upload endpoint exists. [clientUuid], made once per form
  /// ([newClientUuid]), makes a repeated Submit get the same request back
  /// instead of a second one (flows review, 2026-11-20).
  Future<ServiceRequest> submit({
    required String serviceKey,
    required Map<String, dynamic> formData,
    Map<String, num> feeInputs = const {},
    String? clientUuid,
  }) async {
    final res = await api.post(
      '/citizen/requests',
      body: {
        'service_key': serviceKey,
        'form_data': formData,
        if (feeInputs.isNotEmpty) 'fee_inputs': feeInputs,
        'client_uuid': ?clientUuid,
      },
    );
    _requireRef(res);
    final request = _requestFromDetail(res.map);
    _requests.insert(0, request);
    notifyListeners();
    return request;
  }

  /// POST /citizen/requests/{ref}/resubmit (RequestLifecycle::
  /// citizenResubmit()) -- real guard: only once every flagged requirement
  /// is resolved. Lands on Resubmitted, not back at Under Verification --
  /// the old local simulation re-entered at Under Verification directly,
  /// which was never the real vocabulary (see PRODUCTION_READINESS.md).
  Future<ServiceRequest> resubmit(String ref) async {
    final res = await api.post('/citizen/requests/${ApiClient.segment(ref)}/resubmit');
    _requireRef(res);
    final request = _requestFromDetail(res.map);
    final idx = _requests.indexWhere((r) => r.referenceNumber == ref);
    if (idx != -1) _requests[idx] = request;
    notifyListeners();
    return request;
  }

  /// POST /citizen/requests/{ref}/withdraw (TulongCaseLifecycle::withdraw())
  /// -- the resident takes back a Tulong request the office has not
  /// recommended yet; it becomes Cancelled and whoever handles it is told.
  /// The server refuses anything its `can_withdraw` did not allow.
  Future<ServiceRequest> withdraw(String ref, {String? reason}) async {
    final res = await api.post(
      '/citizen/requests/${ApiClient.segment(ref)}/withdraw',
      body: {if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim()},
    );
    _requireRef(res);
    final request = _requestFromDetail(res.map);
    final idx = _requests.indexWhere((r) => r.referenceNumber == ref);
    if (idx != -1) _requests[idx] = request;
    notifyListeners();
    return request;
  }

  /// POST /citizen/requests/{ref}/requirements/{key}/replace (multipart) --
  /// the one real file-upload endpoint that exists, but only once that
  /// specific requirement has been flagged (`FlaggedRequirement.id` is the
  /// requirement's own `key`, see [_requestFromDetail]). Calling this
  /// before a requirement is flagged fails with the server's own
  /// NOT_FLAGGED error, surfaced as an ordinary ApiException.
  Future<ServiceRequest> replaceRequirement(String ref, {required String requirementKey, required String filePath}) =>
      _uploadRequirement(ref, requirementKey, filePath, 'replace');

  /// POST /citizen/requests/{ref}/requirements/{key}/attach (multipart) --
  /// the document for a requirement the office has not decided yet, while the
  /// request is Submitted, Under Verification, Under Review or Resubmitted
  /// ([PendingRequirement]). Attaching again keeps the earlier file in that
  /// requirement's history; a decided requirement is refused (409), and is
  /// corrected through [replaceRequirement] once flagged.
  ///
  /// With [papelesId], a document already in the resident's Papeles is
  /// attached by reference (`{"papeles_id": ...}`), as the web portal does:
  /// nothing is uploaded again and the file need not be on this phone. Only
  /// attach takes a reference; a replacement is always a new file.
  Future<ServiceRequest> attachRequirement(String ref, {required String requirementKey, String? filePath, int? papelesId}) async {
    if (papelesId == null) {
      if (filePath == null) throw ArgumentError('attachRequirement needs a filePath or a papelesId');
      return _uploadRequirement(ref, requirementKey, filePath, 'attach');
    }
    final res = await api.post(
      '/citizen/requests/${ApiClient.segment(ref)}/requirements/${ApiClient.segment(requirementKey)}/attach',
      body: {'papeles_id': papelesId},
    );
    return _applyDetail(ref, res);
  }

  /// The documents picked while filling in a request, uploaded to it right
  /// after it is filed: each through [attachRequirement], matched to the
  /// request's own requirement rows by label. Returns the labels that could
  /// not be uploaded (no matching row, no readable file, or refused), which
  /// the resident can still attach from the request.
  Future<List<String>> attachPicked(ServiceRequest request, Map<String, Attachment> picked) async {
    final failed = <String>[];
    for (final entry in picked.entries) {
      final path = entry.value.localPath;
      final papelesId = entry.value.papelesId;
      RequirementRow? row;
      for (final r in request.requirementRows) {
        if (r.label == entry.key) row = r;
      }
      if (row == null || (path == null && papelesId == null)) {
        failed.add(entry.key);
        continue;
      }
      try {
        await attachRequirement(request.referenceNumber, requirementKey: row.key, filePath: path, papelesId: papelesId);
      } on ApiException {
        failed.add(entry.key);
      }
    }
    return failed;
  }

  Future<ServiceRequest> _uploadRequirement(String ref, String requirementKey, String filePath, String action) async {
    final res = await api.postMultipart(
      '/citizen/requests/${ApiClient.segment(ref)}/requirements/${ApiClient.segment(requirementKey)}/$action',
      filePath: filePath,
      fileField: 'file',
    );
    return _applyDetail(ref, res);
  }

  ServiceRequest _applyDetail(String ref, ApiResult res) {
    _requireRef(res);
    final request = _requestFromDetail(res.map);
    final idx = _requests.indexWhere((r) => r.referenceNumber == ref);
    if (idx != -1) _requests[idx] = request;
    notifyListeners();
    return request;
  }

  /// In-memory only now -- there is nothing left to erase from disk once
  /// requests stopped being persisted to SharedPreferences. Called on
  /// sign-out so a shared/family handset never shows the previous
  /// citizen's request list for even a moment before the next sign-in's
  /// own [loadRequests] replaces it.
  void clear() {
    _generation++;
    // Still the signed-out resident's token here: see [_clearedToken].
    _clearedToken = api.getToken().catchError((Object _) => null);
    _requests = [];
    _incidents = [];
    _records = [];
    _recordsPending = false;
    _recordsFailed = false;
    _loaded = false;
    notifyListeners();
  }
}
