import 'geo_point.dart';
import 'incident_status.dart';
import 'request_workflow.dart';
import 'request_release.dart';
import 'attachment.dart';

enum ServiceCategory {
  dokyu,
  tulong,
  sakunaIncident,

  /// A persisted request whose service category this build cannot read.
  ///
  /// **Never generated** — it exists only so [ServiceRequest.fromJson] has
  /// something honest to decode into. The previous fallback was [dokyu], which
  /// silently re-filed a citizen's Tulong (assistance) or Sakuna (incident)
  /// application as a document request: wrong tab, wrong catalogue, wrong flow,
  /// and no indication anything was amiss.
  ///
  /// The record is kept rather than dropped, because the reference number,
  /// dates, status history and attachments on it are all still true and the
  /// citizen cannot reconstruct them. It is excluded from the Dokyu and Tulong
  /// tabs and counts, and labelled as unrecognised wherever it does appear.
  unknown,
}

extension ServiceCategoryX on ServiceCategory {
  /// The citizen-facing name of this category.
  ///
  /// Lives here rather than in each screen because the screens used to derive
  /// it with `category == dokyu ? 'Dokyu' : 'Tulong'`, which labels anything
  /// that is not Dokyu as Tulong — including [ServiceCategory.unknown], which
  /// is precisely the mislabelling `unknown` exists to prevent.
  String get label => switch (this) {
    ServiceCategory.dokyu => 'Dokyu',
    ServiceCategory.tulong => 'Tulong',
    ServiceCategory.sakunaIncident => 'Sakuna',
    ServiceCategory.unknown => 'Unrecognised',
  };
}

/// One "Flagged for Replacement" event on a single requirement — created by
/// [RequestsService.flagAdditionalDocuments] and never mutated except to set
/// [resolvedAt] once the citizen replaces that exact document (see
/// [RequestsService.replaceFlaggedRequirement]). Kept in
/// [ServiceRequest.flaggedRequirements] permanently (never removed) so:
/// - a still-unresolved entry ([isResolved] false) drives the correction UI
///   and the "Application Needs Correction" notification for that
///   requirement, keyed by [id] so it never regenerates a duplicate
///   notification just because the app reopened;
/// - a resolved entry stays as read-only history (its own notification, if
///   already seen, simply stops offering a replacement action);
/// - flagging the *same* requirement again later (a new verification cycle)
///   creates a brand-new entry with its own [id]/[flaggedAt], which is
///   exactly what makes that a genuinely new, unread notification.
class FlaggedRequirement {
  final String id;
  final String requirementLabel;
  final String reason;
  final DateTime flaggedAt;
  DateTime? resolvedAt;

  FlaggedRequirement({
    required this.id,
    required this.requirementLabel,
    required this.reason,
    required this.flaggedAt,
    this.resolvedAt,
  });

  bool get isResolved => resolvedAt != null;

  Map<String, dynamic> toJson() => {
        'id': id,
        'requirementLabel': requirementLabel,
        'reason': reason,
        'flaggedAt': flaggedAt.toIso8601String(),
        'resolvedAt': resolvedAt?.toIso8601String(),
      };

  factory FlaggedRequirement.fromJson(Map<String, dynamic> json) => FlaggedRequirement(
        id: json['id'],
        requirementLabel: json['requirementLabel'],
        reason: json['reason'],
        flaggedAt: DateTime.parse(json['flaggedAt']),
        resolvedAt: json['resolvedAt'] != null ? DateTime.parse(json['resolvedAt']) : null,
      );
}

/// One entry in a request's audit trail — what the Web Admin's "Admin
/// Actions" produce and what the mobile app's "Mobile Reflection" reads.
/// See CAMALIG_MOBILE_WEB_ALIGNMENT.md Section 3 (Flow Matrix).
class StatusHistoryEntry {
  final String status;
  final DateTime at;
  final String? remarks;
  final String actor; // 'Citizen' or an admin role label, e.g. 'MSWDO Staff'

  StatusHistoryEntry({
    required this.status,
    required this.at,
    this.remarks,
    required this.actor,
  });

  Map<String, dynamic> toJson() => {
        'status': status,
        'at': at.toIso8601String(),
        'remarks': remarks,
        'actor': actor,
      };

  factory StatusHistoryEntry.fromJson(Map<String, dynamic> json) => StatusHistoryEntry(
        status: json['status'],
        at: DateTime.parse(json['at']),
        remarks: json['remarks'],
        actor: json['actor'],
      );
}

/// A citizen-submitted Dokyu (document) or Tulong (assistance) request.
/// Field names deliberately match the shape a future Laravel API resource
/// would return (id, referenceNumber, applicantId, type, category,
/// submittedAt, status, statusHistory, attachments, remarks, adminRemarks)
/// so swapping the mock DataService for real HTTP calls later only touches
/// the service layer, never these models or the screens that use them.
/// A requirement the office has not decided yet, which the citizen can still
/// attach a document to (POST /citizen/requests/{ref}/requirements/{key}/attach):
/// the detail's per-requirement `attachable`, true while the request is being
/// verified and that requirement is still Pending Review.
class PendingRequirement {
  final String key;
  final String label;
  const PendingRequirement({required this.key, required this.label});
}

/// Every requirement on a request as the server holds it (the detail's
/// `requirements`), so the documents card can show the ones the office has
/// already accepted instead of dropping them (Camalig bugs QA, 2026-10-06:
/// a resident could not tell which of their documents were approved).
class RequirementRow {
  final String key;
  final String label;

  /// The server's own: Pending Review, Approved, Flagged for Replacement,
  /// Rejected or Resubmitted.
  final String status;
  final bool attachable;
  final String? fileName;

  /// Why the office flagged or rejected it (the server's `reason`, then its
  /// longer `remarks` for the resident), when it says.
  final String? reason;
  final String? remarks;

  /// The server's `replaceable`: flagged, or rejected while the office can
  /// still review a replacement (Camalig QA, 2026-10-07).
  final bool replaceable;

  const RequirementRow({
    required this.key,
    required this.label,
    required this.status,
    required this.attachable,
    this.fileName,
    this.reason,
    this.remarks,
    this.replaceable = false,
  });

  bool get isAccepted => status == 'Approved';
  bool get isRejected => status == 'Rejected';
}

/// What was approved for a Tulong case and what the resident received (the
/// detail's `assistance`). The office's assessment and recommendation stay on
/// the staff side and never reach the app.
class TulongAssistance {
  final String? approvedAmount;
  final String? releasedAmount;
  final String? releaseReference;
  final DateTime? releasedAt;

  /// Where to claim it: the request's own office, copied in by the parser.
  final String? office;

  /// How the service is worked (the server's `processing_kind`): a session,
  /// counseling or referral is completed, not received (bug hunt 25 Nov, C4).
  final String? processingKind;

  const TulongAssistance({this.approvedAmount, this.releasedAmount, this.releaseReference, this.releasedAt, this.office, this.processingKind});

  bool get isServiceKind => const ['session', 'counseling', 'referral'].contains(processingKind);
}

/// A request's fee (the detail's `payment`). It is paid at the office, which
/// issues the official receipt; the server's status "Approved" means paid.
/// A free request has none.
class RequestPayment {
  final double amount;
  final String status;
  final String? receiptNo;

  const RequestPayment({required this.amount, required this.status, this.receiptNo});

  bool get isPaid => status == 'Approved';
  bool get isRejected => status == 'Rejected';
}

class ServiceRequest {
  final String id;
  final String referenceNumber;
  final String applicantId;
  final String applicantName;
  final String typeName;
  final ServiceCategory category;
  final String office;
  final String purpose;
  final DateTime submittedAt;
  String status;
  final List<StatusHistoryEntry> statusHistory;
  final List<Attachment> attachments;
  String? citizenRemarks;
  String? adminRemarks;

  /// Optional "what you can do about it" hint shown alongside [adminRemarks]
  /// when a request is Rejected (see RequestDetailScreen's Application
  /// Rejected panel) — null for every request that doesn't have a specific
  /// suggested next step, in which case the panel falls back to a generic
  /// "submit a new application" message built from [typeName] instead.
  /// Mutable (not final) for the same reason [adminRemarks] is — a stale
  /// seeded copy from before this field existed gets backfilled in place,
  /// see RequestsService._migrateEducationalRejectionReason.
  String? rejectionGuidance;

  /// Every "Flagged for Replacement" event ever recorded on this request
  /// (see [FlaggedRequirement]'s own doc comment) — supports more than one
  /// requirement being flagged at once (see
  /// RequestsService.flagAdditionalDocuments), and is never cleared/removed,
  /// only ever appended to or marked resolved, so it doubles as this
  /// request's own correction history. An entry with [FlaggedRequirement.
  /// isResolved] false is still awaiting a citizen re-upload; the request is
  /// Under Review with at least one unresolved entry here, or Under Review
  /// with this list either empty or fully resolved (the "Needs Manual
  /// Verification" flavor — see RequestsService.flagManualVerification).
  final List<FlaggedRequirement> flaggedRequirements;

  /// The server's own computed answer (GET /citizen/requests/{ref}'s
  /// `can_resubmit`): true only when Under Review and every flagged
  /// requirement has been resolved. Not persisted/decoded -- always
  /// re-fetched with the rest of a request's detail, since it can change
  /// server-side between one detail fetch and the next.
  bool canResubmit = false;

  /// The server's `can_withdraw`: a Tulong request the office has not
  /// recommended yet, which the resident may take back (end-to-end test
  /// 2026-10-07). Re-fetched with every detail, like [canResubmit].
  bool canWithdraw = false;

  /// Requirements still open for a document (see [PendingRequirement]).
  /// Re-fetched with every detail, like [canResubmit]; empty on a list row.
  List<PendingRequirement> attachableRequirements = const [];

  /// Required documents not uploaded yet (the detail's `missing_required`).
  /// A correction is not resubmittable until they are attached: the app let a
  /// resident resubmit without the ID (QA run 2026-10-05).
  List<PendingRequirement> missingRequired = const [];

  /// Every requirement with its status (see [RequirementRow]).
  List<RequirementRow> requirementRows = const [];

  /// Tulong only; re-fetched with every detail, like [canResubmit].
  TulongAssistance? assistance;

  /// The photo or scan the office took when it released the request (the
  /// detail's `proof_of_release.file`), once released; null before that.
  /// Re-fetched with every detail; its URL is signed and short-lived.
  Attachment? releaseProof;

  /// Where and how to claim it while it waits to be claimed; null otherwise
  /// (owner, 2026-10-15). Re-fetched with every detail.
  RequestPickup? pickup;

  /// The documents issued for it: control number, verification link, and the
  /// scan of the signed paper once attached. Re-fetched with every detail.
  List<IssuedDocumentInfo> issuedDocuments = const [];

  /// The service's key (the detail's `service_key`): which document a Dokyu
  /// request is for. Null on a list row.
  String? serviceKey;

  /// An incident's photos as the resident sent them: each a short-lived
  /// signed link, or null while the server is still checking the file.
  /// Re-fetched with every detail; empty on a list row.
  List<String?> incidentPhotos = const [];

  /// For each of [incidentPhotos]: the upload check refused it (`scan`
  /// infected or error). It said "Being checked" for ever (parity check,
  /// 2026-10-26).
  List<bool> incidentPhotoRefused = const [];

  /// Where the resident pinned the incident on the map (2026-10-26), or
  /// null when they did not. Read with every detail; null on a list row.
  GeoPoint? incidentLocation;

  /// The fee, if the service has one; re-fetched with every detail, like
  /// [canResubmit]. The resident saw neither the fee nor the receipt before.
  RequestPayment? payment;

  /// "Steps of your request": the service's own process on this request,
  /// when it publishes one. Re-fetched with every detail, never stored.
  RequestWorkflow? workflow;

  /// The status as a resident reads it: an incident's in residents' words
  /// (Dispatched, Resolved), as on the website; any other request's as is.
  String get statusLabel => category == ServiceCategory.sakunaIncident ? incidentStatusLabel(status) : status;

  final String expectedDays;
  final Map<String, dynamic> formFields;

  ServiceRequest({
    required this.id,
    required this.referenceNumber,
    required this.applicantId,
    required this.applicantName,
    required this.typeName,
    required this.category,
    required this.office,
    required this.purpose,
    required this.submittedAt,
    required this.status,
    required this.statusHistory,
    required List<Attachment> attachments,
    this.citizenRemarks,
    this.adminRemarks,
    this.rejectionGuidance,
    List<FlaggedRequirement>? flaggedRequirements,
    required this.expectedDays,
    this.formFields = const {},
  }) : attachments = List<Attachment>.of(attachments),
       flaggedRequirements = List<FlaggedRequirement>.of(flaggedRequirements ?? const []);

  Map<String, dynamic> toJson() => {
        'id': id,
        'referenceNumber': referenceNumber,
        'applicantId': applicantId,
        'applicantName': applicantName,
        'typeName': typeName,
        'category': category.name,
        'office': office,
        'purpose': purpose,
        'submittedAt': submittedAt.toIso8601String(),
        'status': status,
        'statusHistory': statusHistory.map((e) => e.toJson()).toList(),
        'attachments': attachments.map((e) => e.toJson()).toList(),
        'citizenRemarks': citizenRemarks,
        'adminRemarks': adminRemarks,
        'rejectionGuidance': rejectionGuidance,
        'flaggedRequirements': flaggedRequirements.map((f) => f.toJson()).toList(),
        'expectedDays': expectedDays,
        'formFields': formFields,
      };

  factory ServiceRequest.fromJson(Map<String, dynamic> json) => ServiceRequest(
        id: json['id'],
        referenceNumber: json['referenceNumber'],
        applicantId: json['applicantId'],
        applicantName: json['applicantName'],
        typeName: json['typeName'],
        // Falls back to `unknown`, never to a real service: see
        // ServiceCategory.unknown. Guessing re-files the citizen's request.
        category: ServiceCategory.values
            .firstWhere((c) => c.name == json['category'], orElse: () => ServiceCategory.unknown),
        office: json['office'],
        purpose: json['purpose'],
        submittedAt: DateTime.parse(json['submittedAt']),
        status: json['status'],
        // These two were the only unguarded list casts left in any model —
        // `flaggedRequirements` and `formFields` below already default, as does
        // every list in Announcement and ResidentProfile. A record written
        // before either field existed threw on a bare `as List`, and because
        // nothing awaits the restore that throw used to strand the app; it now
        // costs the whole record instead. Neither is a good price for a field
        // whose absence simply means "none recorded".
        //
        // Empty is the honest default: a missing history means the history is
        // unknown, and it must not be invented from `status` + `submittedAt`,
        // which would assert a time the status was reached. Consumers that
        // read the latest entry handle empty explicitly rather than assuming.
        statusHistory: (json['statusHistory'] as List? ?? []).map((e) => StatusHistoryEntry.fromJson(e)).toList(),
        attachments: (json['attachments'] as List? ?? []).map((e) => Attachment.fromJson(e)).toList(),
        citizenRemarks: json['citizenRemarks'],
        adminRemarks: json['adminRemarks'],
        rejectionGuidance: json['rejectionGuidance'],
        // Backward-compatible with the older single-flag shape
        // ('flaggedRequirementLabel', a plain string) for any request
        // already persisted locally before this became a list — migrated
        // in place as a single unresolved entry rather than lost.
        flaggedRequirements: json['flaggedRequirements'] != null
            ? (json['flaggedRequirements'] as List).map((e) => FlaggedRequirement.fromJson(e)).toList()
            : json['flaggedRequirementLabel'] != null
                ? [
                    FlaggedRequirement(
                      id: '${json['id']}-legacy-flag',
                      requirementLabel: json['flaggedRequirementLabel'],
                      reason: json['adminRemarks'] ?? 'Please provide an updated copy of the flagged requirement.',
                      flaggedAt: DateTime.parse(json['submittedAt']),
                    ),
                  ]
                : const [],
        expectedDays: json['expectedDays'],
        formFields: Map<String, dynamic>.from(json['formFields'] ?? {}),
      );
}
