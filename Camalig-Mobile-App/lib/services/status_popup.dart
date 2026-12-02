import '../l10n/tr.dart';
import '../models/request_milestones.dart';
import '../models/service_request.dart';
import '../theme/tulong_status.dart';

/// The clay status pop-ups (owner, 2026-12-01: "add animations for the
/// process steps like when they are approved or validated ... make a Camalig
/// version of" the Milagros app's pop-ups). Four for the steps and two for
/// the exceptions. Each belongs to existing status labels, Dokyu's
/// ([RequestMilestones]) and Tulong's ([TulongStatus]); none invents one.
enum StatusPopupKind {
  /// "Case file search": the office is checking the papers. Dokyu's
  /// `Under Verification`; Tulong's `Initial Screening` and `Assessment`.
  verification,

  /// "The official stamp": Dokyu's `Approved`; Tulong's `Assistance
  /// Processing` (approved, and being prepared).
  approved,

  /// "Claim ticket": Dokyu's `Mark to Release`; Tulong's `Ready for
  /// Release`.
  release,

  /// "Ticket punched": Dokyu's `Released`; `Completed` (Tulong's last step,
  /// and Dokyu's after release).
  released,

  /// "Flagged checklist": Dokyu's `Under Review` and Tulong's `Needs
  /// Requirements`, while the office has flagged at least one document for
  /// replacement. There is no "Flagged" status; one waiting on the office's
  /// own manual check (nothing flagged) gets no pop-up.
  flagged,

  /// "Fix-it note": `Rejected`.
  rejected,
}

extension StatusPopupKindX on StatusPopupKind {
  /// The status the pop-up is remembered under (one per request and kind).
  String get status => switch (this) {
    StatusPopupKind.verification => RequestMilestones.underVerification,
    StatusPopupKind.approved => RequestMilestones.approved,
    StatusPopupKind.release => RequestMilestones.markToRelease,
    StatusPopupKind.released => RequestMilestones.released,
    StatusPopupKind.flagged => RequestMilestones.underReview,
    StatusPopupKind.rejected => RequestMilestones.rejected,
  };

  /// The two pop-ups for something that went wrong: a reason card, a
  /// darker scrim and a loop that keeps going (the flag, the note).
  bool get isException => this == StatusPopupKind.flagged || this == StatusPopupKind.rejected;
}

/// The pop-up a notification's status announces (its `pill`), or null for
/// every other status. A notification carries the status the request moved
/// to; which pop-up shows is then checked against the request as it is now
/// ([statusPopupApplies]).
StatusPopupKind? statusPopupForStatus(String? status) => switch (status) {
  RequestMilestones.underVerification || TulongStatus.initialScreening || TulongStatus.assessment =>
    StatusPopupKind.verification,
  RequestMilestones.approved || TulongStatus.assistanceProcessing => StatusPopupKind.approved,
  RequestMilestones.markToRelease || TulongStatus.readyForRelease => StatusPopupKind.release,
  RequestMilestones.released || TulongStatus.completed => StatusPopupKind.released,
  RequestMilestones.underReview || TulongStatus.needsRequirements => StatusPopupKind.flagged,
  RequestMilestones.rejected => StatusPopupKind.rejected,
  _ => null,
};

/// The requirements the office flagged on [request] that still wait for a
/// replacement, in the order the office listed them.
List<FlaggedRequirement> openFlags(ServiceRequest request) => [
  for (final f in request.flaggedRequirements)
    if (!f.isResolved) f,
];

const _checking = {
  RequestMilestones.underVerification,
  TulongStatus.initialScreening,
  TulongStatus.assessment,
  TulongStatus.returnedForReassessment,
};

const _approvedOrLater = {
  RequestMilestones.approved,
  RequestMilestones.markToRelease,
  RequestMilestones.released,
  TulongStatus.assistanceProcessing,
  TulongStatus.readyForRelease,
  TulongStatus.completed,
};

const _waitingToBeClaimed = {RequestMilestones.markToRelease, TulongStatus.readyForRelease};

const _handedOver = {RequestMilestones.released, TulongStatus.completed};

const _correction = {RequestMilestones.underReview, TulongStatus.needsRequirements};

/// Whether opening the notification for [kind] should show its pop-up over
/// [request] now. Dokyu requests and Tulong cases only, and only while what
/// the pop-up says is still true of the request:
///
/// * Checking: only while the office is still checking it. "We're checking
///   your papers" is false once it is approved, rejected or sent back.
/// * Approved: while approved, waiting to be claimed, or handed over. It was
///   approved; the stamp says nothing about what came after.
/// * Ready to claim: only while it waits to be claimed. Once handed over, it
///   would send the resident for something they already have.
/// * Released / Completed: while it is.
/// * Flagged: while it waits on a correction with at least one flag open.
/// * Rejected: while it is.
bool statusPopupApplies(ServiceRequest request, StatusPopupKind kind) {
  if (request.category != ServiceCategory.tulong && request.category != ServiceCategory.dokyu) {
    return false;
  }
  final current = request.status;
  return switch (kind) {
    StatusPopupKind.verification => _checking.contains(current),
    StatusPopupKind.approved => _approvedOrLater.contains(current),
    StatusPopupKind.release => _waitingToBeClaimed.contains(current),
    StatusPopupKind.released => _handedOver.contains(current),
    StatusPopupKind.flagged => _correction.contains(current) && openFlags(request).isNotEmpty,
    StatusPopupKind.rejected => current == RequestMilestones.rejected,
  };
}

/// The key a shown pop-up is remembered by: one per request and kind.
String statusPopupKey(String requestId, StatusPopupKind kind) => '$requestId|${kind.status}';

/// What the main button of a pop-up does.
enum StatusPopupPrimary {
  /// Close onto the request page ("View request", "View status", "Done").
  close,

  /// Ready to claim: close onto the page's where-and-how-to-claim card.
  claimDetails,

  /// Flagged: go to the flagged document's replace control.
  replace,

  /// Rejected: start a new application for the same service.
  applyAgain,
}

/// One line of the flagged checklist.
class ChecklistRow {
  final String label;

  /// An open flag: gold, the "!" and a clay flag beside it.
  final bool flagged;

  /// "+2 more": the requirements that did not fit.
  final bool more;

  const ChecklistRow(this.label, {this.flagged = false, this.more = false});

  @override
  bool operator ==(Object other) =>
      other is ChecklistRow && other.label == label && other.flagged == flagged && other.more == more;

  @override
  int get hashCode => Object.hash(label, flagged, more);

  @override
  String toString() => flagged ? '[!] $label' : label;
}

/// The clipboard holds four rows.
const checklistCapacity = 4;

/// The flagged checklist for [request]: every document it carries (its
/// attachments' requirement labels, and any flagged one not among them), in
/// order, green unless a flag on it is still open. When they do not fit, the
/// flagged ones stay and the others fill what is left, with a last "+N more"
/// row.
List<ChecklistRow> checklistFor(ServiceRequest request) {
  final open = {for (final f in openFlags(request)) f.requirementLabel.trim()};
  final labels = <String>[];
  void add(String label) {
    final l = label.trim();
    if (l.isNotEmpty && !labels.contains(l)) labels.add(l);
  }

  for (final a in request.attachments) {
    add(a.documentTypeLabel);
  }
  for (final f in openFlags(request)) {
    add(f.requirementLabel);
  }
  final rows = [for (final l in labels) ChecklistRow(l, flagged: open.contains(l))];
  if (rows.length <= checklistCapacity) return rows;
  const room = checklistCapacity - 1;
  final keep = <ChecklistRow>{...rows.where((r) => r.flagged).take(room)};
  for (final r in rows) {
    if (keep.length >= room) break;
    keep.add(r);
  }
  final shown = [
    for (final r in rows)
      if (keep.contains(r)) r,
  ];
  return [...shown, ChecklistRow('+${rows.length - shown.length} ${tr('more')}', more: true)];
}

/// The lettering on the claim ticket: the city's, in its own name.
const ticketHeader = 'CLAIM TICKET · CAMALIG';

/// The stamp's imprint and the city line under it.
const stampWord = 'APPROVED';
const stampCity = 'BAYAN NG CAMALIG';

/// What one pop-up says, every value from the request itself.
class StatusPopupContent {
  final StatusPopupKind kind;
  final String reference;
  final String title;
  final String subtitle;
  final String buttonLabel;

  /// The approved paper's line: "CAM-DOC-2026-000131 · AICS" when the
  /// service's name ends in a bracketed abbreviation, else the reference.
  final String paperLine;

  /// The code printed on the ticket: the reference number (the Municipality of
  /// Camalig claims by reference and valid ID; there is no separate claim
  /// code).
  final String ticketCode;

  /// "YOUR REFERENCE" while it waits to be claimed, "REFERENCE" after.
  final String ticketLabel;

  /// The band across the punched ticket: RELEASED, or COMPLETED for a case
  /// that is completed rather than handed over.
  final String ribbonText;

  /// What the main button does.
  final StatusPopupPrimary primary;

  /// The exceptions' reason card heading ("Flagged by the office · Valid
  /// ID", "Reason from the office"); null when the office gave no reason
  /// (no card).
  final String? reasonHeading;

  /// The office's own words, one entry per line (a flag's reason, or the
  /// rejection's remarks). Several flags: "Label: reason" each.
  final List<String> reasonLines;

  /// Flagged: the clipboard's rows.
  final List<ChecklistRow> checklist;

  /// Flagged: the first open flag, where "Replace" takes the resident.
  final String? focusFlaggedId;

  /// Rejected: the words on the sticky note.
  final String noteText;

  const StatusPopupContent({
    required this.kind,
    required this.reference,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    String? paperLine,
    String? ticketCode,
    this.ticketLabel = 'REFERENCE',
    this.ribbonText = 'RELEASED',
    this.primary = StatusPopupPrimary.close,
    this.reasonHeading,
    this.reasonLines = const [],
    this.checklist = const [],
    this.focusFlaggedId,
    this.noteText = 'Not approved',
  }) : paperLine = paperLine ?? reference,
       ticketCode = ticketCode ?? reference;

  /// The pop-up for [request]. [canApplyAgain]: the page can start a new
  /// application for the same service (the Rejected card's Apply Again).
  factory StatusPopupContent.of(ServiceRequest request, StatusPopupKind kind, {bool canApplyAgain = true}) {
    final ref = request.referenceNumber;
    final program = request.typeName.trim();
    final dokyu = request.category == ServiceCategory.dokyu;
    switch (kind) {
      case StatusPopupKind.verification:
        return StatusPopupContent(
          kind: kind,
          reference: ref,
          title: tr("We're checking your papers"),
          subtitle: '${tr('The office is now checking')} $ref. ${tr('No need to call or visit.')}',
          buttonLabel: tr('View request'),
        );
      case StatusPopupKind.approved:
        final abbr = _abbreviation(program);
        return StatusPopupContent(
          kind: kind,
          reference: ref,
          title: tr("It's official: approved!"),
          subtitle: program.isEmpty
              ? '$ref: ${tr('approved by the office.')}'
              : dokyu
              ? '${tr('The office approved your request for')} $program.'
              : '${tr('The office approved your application for')} $program.',
          buttonLabel: tr('View status'),
          paperLine: abbr == null ? ref : '$ref · $abbr',
        );
      case StatusPopupKind.release:
        final place = (request.pickup?.office ?? request.office).trim();
        return StatusPopupContent(
          kind: kind,
          reference: ref,
          title: tr('Ready to claim!'),
          subtitle: place.isEmpty
              ? tr('Bring a valid ID and your reference number when you claim it.')
              : '${tr('Bring a valid ID and your reference number to')} $place.',
          buttonLabel: tr('See where to claim it'),
          ticketLabel: 'YOUR REFERENCE',
          primary: StatusPopupPrimary.claimDetails,
        );
      case StatusPopupKind.released:
        final completed = request.status == TulongStatus.completed;
        return StatusPopupContent(
          kind: kind,
          reference: ref,
          title: completed ? tr("Completed. You're all set!") : tr("Released. You're all set!"),
          subtitle: completed
              ? (program.isEmpty ? tr('Your request is complete.') : '${tr('Completed for you:')} $program.')
              : (program.isEmpty ? tr('Your request was handed over to you.') : '${tr('Handed over to you:')} $program.'),
          buttonLabel: tr('Done'),
          ribbonText: completed ? 'COMPLETED' : 'RELEASED',
        );
      case StatusPopupKind.flagged:
        return _flagged(request);
      case StatusPopupKind.rejected:
        return _rejected(request, canApplyAgain: canApplyAgain);
    }
  }

  static StatusPopupContent _flagged(ServiceRequest request) {
    final flags = openFlags(request);
    final n = flags.length;
    final dokyu = request.category == ServiceCategory.dokyu;
    // Every document on the request that is not flagged was received and is
    // not in question; only then does "The rest are fine" hold.
    final others = {for (final a in request.attachments) a.documentTypeLabel.trim()}
      ..removeAll(flags.map((f) => f.requirementLabel.trim()))
      ..remove('');
    final first = n == 0 ? null : flags.first;
    final onHold = switch ((dokyu, n == 1)) {
      (true, true) => tr('Your request is on hold until you replace it.'),
      (true, false) => tr('Your request is on hold until you replace them.'),
      (false, true) => tr('Your application is on hold until you replace it.'),
      (false, false) => tr('Your application is on hold until you replace them.'),
    };
    String reasonOf(FlaggedRequirement f) => f.reason.trim();
    return StatusPopupContent(
      kind: StatusPopupKind.flagged,
      reference: request.referenceNumber,
      title: n == 1 ? tr('One document needs attention') : '$n ${tr('documents need attention')}',
      subtitle: others.isEmpty ? onHold : '$onHold ${tr('The rest are fine.')}',
      buttonLabel: n == 1 ? tr('Replace the flagged document') : tr('Replace the flagged documents'),
      primary: StatusPopupPrimary.replace,
      reasonHeading: first == null
          ? null
          : '${tr('Flagged by the office')} · ${n == 1 ? first.requirementLabel.trim() : '$n ${tr('documents')}'}',
      reasonLines: n == 1
          ? [if (reasonOf(first!).isNotEmpty) reasonOf(first)]
          : [
              for (final f in flags.take(2))
                reasonOf(f).isEmpty ? f.requirementLabel.trim() : '${f.requirementLabel.trim()}: ${reasonOf(f)}',
              if (n > 2) '+${n - 2} ${tr('more')}',
            ],
      checklist: checklistFor(request),
      focusFlaggedId: first?.id,
    );
  }

  static StatusPopupContent _rejected(ServiceRequest request, {required bool canApplyAgain}) {
    final dokyu = request.category == ServiceCategory.dokyu;
    final reason = request.adminRemarks?.trim() ?? '';
    final guidance = request.rejectionGuidance?.trim() ?? '';
    return StatusPopupContent(
      kind: StatusPopupKind.rejected,
      reference: request.referenceNumber,
      title: dokyu ? tr("Your request wasn't approved") : tr("Your application wasn't approved"),
      subtitle: !canApplyAgain
          ? tr('Visit the office below for details.')
          : dokyu
          ? tr('You can submit a new request.')
          : tr('You can submit a new application.'),
      buttonLabel: canApplyAgain ? tr('Apply Again') : tr('View request'),
      primary: canApplyAgain ? StatusPopupPrimary.applyAgain : StatusPopupPrimary.close,
      reasonHeading: reason.isEmpty ? null : tr('Reason from the office'),
      reasonLines: [
        if (reason.isNotEmpty) reason,
        if (reason.isNotEmpty && guidance.isNotEmpty && guidance != reason) guidance,
      ],
      noteText: tr('Not approved'),
    );
  }
}

/// "AICS" from "Medical Assistance (AICS)", else null.
String? _abbreviation(String name) {
  final m = RegExp(r'\(([A-Z][A-Z0-9&-]{1,9})\)\s*$').firstMatch(name.trim());
  return m?[1];
}
