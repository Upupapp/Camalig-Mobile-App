// The clay status pop-ups, the Camalig version of the Milagros app's (owner,
// 2026-12-01): which status each pop-up belongs to, the rule that a pop-up
// shows only while what it says is still true, what each one says (every
// value from the request), the Camalig palette's contrast, and that every scene
// paints at its keyframes on a phone and a small phone, with reduced motion
// showing the final frame at once. All requests here are synthetic.
//
// The page that shows them (opened from a notification, once per request and
// step, and the buttons) is status_popup_flow_test.dart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:camalig_mobile/models/attachment.dart';
import 'package:camalig_mobile/models/request_release.dart';
import 'package:camalig_mobile/models/service_request.dart';
import 'package:camalig_mobile/services/status_popup.dart';
import 'package:camalig_mobile/theme/app_colors.dart';
import 'package:camalig_mobile/theme/app_status.dart';
import 'package:camalig_mobile/theme/tulong_status.dart';
import 'package:camalig_mobile/theme/app_typography.dart';
import 'package:camalig_mobile/theme/status_popup_colors.dart';
import 'package:camalig_mobile/widgets/status_popup/status_popup_overlay.dart';
import 'package:camalig_mobile/widgets/status_popup/status_popup_scenes.dart';

const _id = 'One (1) valid government-issued ID';
const _proof = 'Proof of residency';

Attachment _file(String label) => Attachment(
  id: label,
  fileName: '${label.length}.jpg',
  category: AttachmentCategoryX.fromExtension('jpg'),
  sizeBytes: 1000,
  addedAt: DateTime(2026, 11, 20),
  documentTypeLabel: label,
);

ServiceRequest _request(
  String status, {
  ServiceCategory category = ServiceCategory.dokyu,
  String typeName = 'Certificate of Residency',
  String office = 'Barangay Hall',
  List<String> files = const [_id, _proof],
  List<FlaggedRequirement> flags = const [],
  String? remarks,
}) => ServiceRequest(
  id: 'CAM-DOC-2026-000501',
  referenceNumber: 'CAM-DOC-2026-000501',
  applicantId: '',
  applicantName: '',
  typeName: typeName,
  category: category,
  office: office,
  purpose: 'Synthetic purpose',
  submittedAt: DateTime(2026, 11, 20),
  status: status,
  statusHistory: const [],
  attachments: [for (final f in files) _file(f)],
  adminRemarks: remarks,
  flaggedRequirements: flags,
  expectedDays: '',
);

FlaggedRequirement _flag(String label, {String reason = 'The photo is blurred.', bool resolved = false}) =>
    FlaggedRequirement(
      id: 'key-$label',
      requirementLabel: label,
      reason: reason,
      flaggedAt: DateTime(2026, 11, 21),
      resolvedAt: resolved ? DateTime(2026, 11, 22) : null,
    );

double _contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

/// One synthetic request for each pop-up, in the state its pop-up needs.
Map<StatusPopupKind, StatusPopupContent> _contents() => {
  StatusPopupKind.verification: StatusPopupContent.of(_request('Under Verification'), StatusPopupKind.verification),
  StatusPopupKind.approved: StatusPopupContent.of(
    _request('Approved', category: ServiceCategory.tulong, typeName: 'Medical Assistance (AICS)'),
    StatusPopupKind.approved,
  ),
  StatusPopupKind.release: StatusPopupContent.of(_request('Mark to Release'), StatusPopupKind.release),
  StatusPopupKind.released: StatusPopupContent.of(_request('Released'), StatusPopupKind.released),
  StatusPopupKind.flagged: StatusPopupContent.of(
    _request('Under Review', flags: [_flag(_id)]),
    StatusPopupKind.flagged,
  ),
  StatusPopupKind.rejected: StatusPopupContent.of(
    _request('Rejected', remarks: 'The tax declaration is in another owner\'s name.'),
    StatusPopupKind.rejected,
  ),
};

final _title = find.byKey(const ValueKey('status-popup-title'));
final _button = find.byKey(const ValueKey('status-popup-button'));
final _close = find.byKey(const ValueKey('status-popup-close'));

double _opacityOf(WidgetTester tester, Finder f) => tester
    .widgetList<Opacity>(find.ancestor(of: f, matching: find.byType(Opacity)))
    .fold(1.0, (v, o) => v * o.opacity);

void main() {
  group('status -> pop-up: Camalig\'s own labels, Dokyu and Tulong', () {
    test('each step and exception belongs to existing status labels', () {
      expect(statusPopupForStatus('Under Verification'), StatusPopupKind.verification);
      expect(statusPopupForStatus('Initial Screening'), StatusPopupKind.verification);
      expect(statusPopupForStatus('Assessment'), StatusPopupKind.verification);
      expect(statusPopupForStatus('Approved'), StatusPopupKind.approved);
      expect(statusPopupForStatus('Assistance Processing'), StatusPopupKind.approved);
      expect(statusPopupForStatus('Mark to Release'), StatusPopupKind.release);
      expect(statusPopupForStatus('Ready for Release'), StatusPopupKind.release);
      expect(statusPopupForStatus('Released'), StatusPopupKind.released);
      expect(statusPopupForStatus('Completed'), StatusPopupKind.released);
      expect(statusPopupForStatus('Under Review'), StatusPopupKind.flagged);
      expect(statusPopupForStatus('Needs Requirements'), StatusPopupKind.flagged);
      expect(statusPopupForStatus('Rejected'), StatusPopupKind.rejected);
    });

    test('every other status, or none, has no pop-up', () {
      for (final s in [null, '', 'Submitted', 'For Approval', 'Processing', 'Cancelled', 'Verified', 'Event']) {
        expect(statusPopupForStatus(s), isNull, reason: '$s');
      }
    });

    test('remembered once per request and step', () {
      expect(statusPopupKey('CAM-DOC-1', StatusPopupKind.approved), 'CAM-DOC-1|Approved');
      expect(statusPopupKey('CAM-DOC-1', StatusPopupKind.approved), isNot(statusPopupKey('CAM-DOC-1', StatusPopupKind.release)));
      expect(statusPopupKey('CAM-DOC-1', StatusPopupKind.approved), isNot(statusPopupKey('CAM-DOC-2', StatusPopupKind.approved)));
    });
  });

  group('a pop-up shows only while what it says is still true', () {
    bool applies(String status, StatusPopupKind kind, {ServiceCategory c = ServiceCategory.dokyu, List<FlaggedRequirement> flags = const []}) =>
        statusPopupApplies(_request(status, category: c, flags: flags), kind);

    test('being checked: only while the office is still checking it', () {
      expect(applies('Under Verification', StatusPopupKind.verification), isTrue);
      expect(applies('Initial Screening', StatusPopupKind.verification, c: ServiceCategory.tulong), isTrue);
      expect(applies('Assessment', StatusPopupKind.verification, c: ServiceCategory.tulong), isTrue);
      for (final later in ['Approved', 'Under Review', 'Rejected', 'Released']) {
        expect(applies(later, StatusPopupKind.verification), isFalse, reason: later);
      }
    });

    test('approved: while approved, waiting to be claimed, or handed over', () {
      for (final s in ['Approved', 'Mark to Release', 'Released']) {
        expect(applies(s, StatusPopupKind.approved), isTrue, reason: s);
      }
      for (final s in ['Assistance Processing', 'Ready for Release', 'Completed']) {
        expect(applies(s, StatusPopupKind.approved, c: ServiceCategory.tulong), isTrue, reason: s);
      }
      for (final s in ['Under Verification', 'Rejected', 'For Approval', 'Cancelled']) {
        expect(applies(s, StatusPopupKind.approved), isFalse, reason: s);
      }
    });

    test('ready to claim: only while it waits; once handed over it would send the resident for nothing', () {
      expect(applies('Mark to Release', StatusPopupKind.release), isTrue);
      expect(applies('Ready for Release', StatusPopupKind.release, c: ServiceCategory.tulong), isTrue);
      expect(applies('Released', StatusPopupKind.release), isFalse);
      expect(applies('Completed', StatusPopupKind.release, c: ServiceCategory.tulong), isFalse);
    });

    test('released / completed: while it is', () {
      expect(applies('Released', StatusPopupKind.released), isTrue);
      expect(applies('Completed', StatusPopupKind.released, c: ServiceCategory.tulong), isTrue);
      expect(applies('Mark to Release', StatusPopupKind.released), isFalse);
    });

    test('flagged: waiting on a correction with a flag still open; manual verification gets none', () {
      expect(applies('Under Review', StatusPopupKind.flagged, flags: [_flag(_id)]), isTrue);
      expect(applies('Needs Requirements', StatusPopupKind.flagged, c: ServiceCategory.tulong, flags: [_flag(_id)]), isTrue);
      expect(applies('Under Review', StatusPopupKind.flagged), isFalse, reason: 'nothing flagged');
      expect(applies('Under Review', StatusPopupKind.flagged, flags: [_flag(_id, resolved: true)]), isFalse, reason: 'replaced');
      expect(applies('Under Verification', StatusPopupKind.flagged, flags: [_flag(_id)]), isFalse, reason: 'resubmitted');
    });

    test('rejected: while it is', () {
      expect(applies('Rejected', StatusPopupKind.rejected), isTrue);
      expect(applies('Cancelled', StatusPopupKind.rejected), isFalse);
    });

    test('Dokyu and Tulong only: an incident report never gets one', () {
      for (final kind in StatusPopupKind.values) {
        expect(applies('Rejected', kind, c: ServiceCategory.sakunaIncident), isFalse);
        expect(applies('Approved', kind, c: ServiceCategory.unknown), isFalse);
      }
    });
  });

  group('content: every value from the request, Camalig\'s words', () {
    test('the four steps', () {
      final c = _contents();
      expect(c[StatusPopupKind.verification]!.title, "We're checking your papers");
      expect(
        c[StatusPopupKind.verification]!.subtitle,
        'The office is now checking CAM-DOC-2026-000501. No need to call or visit.',
      );
      expect(c[StatusPopupKind.verification]!.buttonLabel, 'View request');

      final approved = c[StatusPopupKind.approved]!;
      expect(approved.title, "It's official: approved!");
      expect(approved.subtitle, 'The office approved your application for Medical Assistance (AICS).');
      expect(approved.paperLine, 'CAM-DOC-2026-000501 · AICS', reason: 'the bracketed abbreviation');
      expect(approved.buttonLabel, 'View status');

      final release = c[StatusPopupKind.release]!;
      expect(release.title, 'Ready to claim!');
      expect(release.subtitle, 'Bring a valid ID and your reference number to Barangay Hall.');
      expect(release.buttonLabel, 'See where to claim it');
      expect(release.primary, StatusPopupPrimary.claimDetails);
      expect(release.ticketCode, 'CAM-DOC-2026-000501', reason: 'Camalig claims by reference and valid ID');
      expect(release.ticketLabel, 'YOUR REFERENCE');

      final released = c[StatusPopupKind.released]!;
      expect(released.title, "Released. You're all set!");
      expect(released.subtitle, 'Handed over to you: Certificate of Residency.');
      expect(released.ribbonText, 'RELEASED');
      expect(released.buttonLabel, 'Done');
      expect(released.primary, StatusPopupPrimary.close);
    });

    test('the claim place is the pickup office when the server names one', () {
      final r = _request('Mark to Release')..pickup = const RequestPickup(office: 'Office of the Municipal Civil Registrar');
      expect(
        StatusPopupContent.of(r, StatusPopupKind.release).subtitle,
        'Bring a valid ID and your reference number to Office of the Municipal Civil Registrar.',
      );
      final nowhere = _request('Mark to Release', office: '');
      expect(
        StatusPopupContent.of(nowhere, StatusPopupKind.release).subtitle,
        'Bring a valid ID and your reference number when you claim it.',
      );
    });

    test('a completed Tulong case reads Completed, not Released', () {
      final c = StatusPopupContent.of(
        _request('Completed', category: ServiceCategory.tulong, typeName: 'Financial Assistance'),
        StatusPopupKind.released,
      );
      expect(c.title, "Completed. You're all set!");
      expect(c.ribbonText, 'COMPLETED');
      expect(c.subtitle, 'Completed for you: Financial Assistance.');
    });

    test('flagged, one document: the office\'s reason and the replace button', () {
      final c = _contents()[StatusPopupKind.flagged]!;
      expect(c.title, 'One document needs attention');
      expect(c.subtitle, 'Your request is on hold until you replace it. The rest are fine.');
      expect(c.buttonLabel, 'Replace the flagged document');
      expect(c.primary, StatusPopupPrimary.replace);
      expect(c.reasonHeading, 'Flagged by the office · $_id');
      expect(c.reasonLines, ['The photo is blurred.']);
      expect(c.focusFlaggedId, 'key-$_id');
      expect(c.checklist, const [ChecklistRow(_id, flagged: true), ChecklistRow(_proof)]);
    });

    test('flagged, three documents on a Tulong case: counted, two reasons and "+1 more"', () {
      final c = StatusPopupContent.of(
        _request(
          'Needs Requirements',
          category: ServiceCategory.tulong,
          files: const ['A', 'B', 'C'],
          flags: [_flag('A', reason: 'Expired'), _flag('B', reason: 'Cut off'), _flag('C', reason: 'Wrong page')],
        ),
        StatusPopupKind.flagged,
      );
      expect(c.title, '3 documents need attention');
      expect(c.subtitle, 'Your application is on hold until you replace them.', reason: 'nothing else to call fine');
      expect(c.buttonLabel, 'Replace the flagged documents');
      expect(c.reasonHeading, 'Flagged by the office · 3 documents');
      expect(c.reasonLines, ['A: Expired', 'B: Cut off', '+1 more']);
    });

    test('many documents: the flagged ones stay, then "+N more"', () {
      final c = StatusPopupContent.of(
        _request('Under Review', files: const ['A', 'B', 'C', 'D', 'E', 'F'], flags: [_flag('F')]),
        StatusPopupKind.flagged,
      );
      expect(c.checklist, const [
        ChecklistRow('A'),
        ChecklistRow('B'),
        ChecklistRow('F', flagged: true),
        ChecklistRow('+3 more', more: true),
      ]);
    });

    test('rejected: the reason card, Apply Again; none without a reason on file', () {
      final c = _contents()[StatusPopupKind.rejected]!;
      expect(c.title, "Your request wasn't approved");
      expect(c.subtitle, 'You can submit a new request.');
      expect(c.buttonLabel, 'Apply Again');
      expect(c.primary, StatusPopupPrimary.applyAgain);
      expect(c.reasonHeading, 'Reason from the office');
      expect(c.reasonLines, ["The tax declaration is in another owner's name."]);
      expect(c.noteText, 'Not approved');

      final bare = StatusPopupContent.of(_request('Rejected', category: ServiceCategory.tulong), StatusPopupKind.rejected);
      expect(bare.title, "Your application wasn't approved");
      expect(bare.reasonHeading, isNull, reason: 'no reason, no card');

      final closeOnly = StatusPopupContent.of(_request('Rejected'), StatusPopupKind.rejected, canApplyAgain: false);
      expect(closeOnly.primary, StatusPopupPrimary.close);
      expect(closeOnly.buttonLabel, 'View request');
    });

    test('the art is the city\'s: stamp and ticket read Camalig; no other place or person', () {
      expect(stampWord, 'APPROVED');
      expect(stampCity, 'BAYAN NG CAMALIG');
      expect(ticketHeader, 'CLAIM TICKET · CAMALIG');
      for (final c in _contents().values) {
        final words = [c.title, c.subtitle, c.buttonLabel, ?c.reasonHeading, ...c.reasonLines].join(' ');
        expect(words, isNot(contains('Milagros')));
        expect(words, isNot(contains('Esperanza')));
        expect(words, isNot(contains('MSWDO')));
        expect(words, isNot(contains('Municipality')));
      }
    });
  });

  group('timings are the design\'s', () {
    test('steps and exceptions', () {
      final v = SceneTiming.of(StatusPopupKind.verification);
      expect([v.textAt, v.buttonAt, v.closeAt, v.total], [2700, 2850, 2700, 3250]);
      final a = SceneTiming.of(StatusPopupKind.approved);
      expect([a.textAt, a.buttonAt, a.closeAt, a.total], [1750, 1900, 2200, 2500]);
      final r = SceneTiming.of(StatusPopupKind.release);
      expect([r.textAt, r.buttonAt, r.closeAt, r.total], [3100, 3250, 3250, 3650]);
      final z = SceneTiming.of(StatusPopupKind.released);
      expect([z.textAt, z.buttonAt, z.closeAt, z.total], [2050, 2200, 2500, 2800]);
      final f = SceneTiming.of(StatusPopupKind.flagged);
      expect([f.textAt, f.cardAt, f.buttonAt, f.closeAt], [2000, 2150, 2300, 2400]);
      expect(f.loopPeriod, 1100);
      final j = SceneTiming.of(StatusPopupKind.rejected);
      expect([j.textAt, j.cardAt, j.buttonAt, j.closeAt], [1850, 2000, 2150, 2200]);
      expect(j.loopPeriod, 2600);
    });
  });

  group('the Camalig palette, readable', () {
    final page = AppColors.softWhite;
    final white = const Color(0xFFFFFFFF);

    test('the scrim is Deep Forest, not the original green', () {
      for (final s in [StatusPopupColors.scrim, StatusPopupColors.scrimException]) {
        expect(s.withValues(alpha: 1), AppColors.navy950);
      }
    });

    test('title and subtitle hold AA on the scrim, even over a white page', () {
      for (final under in [page, white]) {
        final dimmed = Color.alphaBlend(StatusPopupColors.scrim, under);
        expect(_contrast(StatusPopupColors.white, dimmed), greaterThanOrEqualTo(4.5));
        expect(_contrast(StatusPopupColors.subtitle, dimmed), greaterThanOrEqualTo(4.5));
      }
    });

    test('the main button is the app\'s gold action, its navy label AA at every stop', () {
      // AppButton.primary / GoldActionButton: gold300 -> gold500, navy type.
      expect(
        [StatusPopupColors.buttonTop, StatusPopupColors.buttonMid, StatusPopupColors.buttonBottom],
        [AppColors.gold300, AppColors.gold400, AppColors.gold500],
      );
      for (final stop in [StatusPopupColors.buttonTop, StatusPopupColors.buttonMid, StatusPopupColors.buttonBottom]) {
        expect(_contrast(StatusPopupColors.buttonInk, stop), greaterThanOrEqualTo(4.5));
      }
    });

    test('each scene\'s accent is its status badge\'s colour family', () {
      StatusStyle s(AppStatus a) => a.style;
      expect(StatusPopupColors.verify, s(AppStatus.underVerification).foreground);
      expect(StatusPopupColors.verifyLight, s(AppStatus.underVerification).dot);
      expect(StatusPopupColors.ink, s(AppStatus.approved).foreground);
      expect(StatusPopupColors.ringAccent, s(AppStatus.approved).dot);
      expect(StatusPopupColors.release, s(AppStatus.readyForRelease).foreground);
      expect(StatusPopupColors.releaseLight, s(AppStatus.readyForRelease).dot);
      expect(TulongStatus.styleFor(TulongStatus.readyForRelease)!.foreground, StatusPopupColors.release);
      expect(StatusPopupColors.releasedTop, s(AppStatus.released).foreground);
      expect(StatusPopupColors.completedTop, s(AppStatus.completed).foreground);
      expect(StatusPopupColors.flag, s(AppStatus.underReview).dot);
      expect(StatusPopupColors.reasonHeadingFlag, s(AppStatus.underReview).foreground);
      expect(StatusPopupColors.reasonHeadingRed, s(AppStatus.rejected).foreground);
      // "Received / fine" ticks are Ricefield Green, as Verified and accepted documents.
      expect(StatusPopupColors.success, s(AppStatus.verified).foreground);
    });

    test('the reason card\'s headings and words are AA on its darker end', () {
      for (final ink in [StatusPopupColors.reasonHeadingFlag, StatusPopupColors.reasonHeadingRed, StatusPopupColors.reasonInk]) {
        expect(_contrast(ink, StatusPopupColors.reasonBottom), greaterThanOrEqualTo(4.5));
      }
    });

    test('the lettering on the art is AA on what it sits on', () {
      expect(_contrast(StatusPopupColors.flagInk, StatusPopupColors.flagBadge), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.flagInk, StatusPopupColors.flagHighlight), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.noteInk, StatusPopupColors.note), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.ink, StatusPopupColors.paperBottom), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.folderInk, Color.alphaBlend(StatusPopupColors.light55, StatusPopupColors.folderFront)), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.paperInk, StatusPopupColors.paperBottom), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.ticketCode, StatusPopupColors.ticketBottom), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.ticketLabel, StatusPopupColors.ticketBottom), greaterThanOrEqualTo(4.5));
      expect(_contrast(StatusPopupColors.rowInk, StatusPopupColors.sheetBottom), greaterThanOrEqualTo(4.5));
      for (final band in [
        StatusPopupColors.releasedTop,
        StatusPopupColors.releasedBottom,
        StatusPopupColors.completedTop,
        StatusPopupColors.completedBottom,
      ]) {
        expect(_contrast(white, band), greaterThanOrEqualTo(4.5));
      }
    });

    test('the type a resident reads is a whole point, 11 or larger', () {
      for (final s in [
        StatusPopupType.title,
        StatusPopupType.titleException,
        StatusPopupType.subtitle,
        StatusPopupType.button,
        StatusPopupType.reasonHeading,
        StatusPopupType.reasonBody,
        StatusPopupType.checklistRow,
        StatusPopupType.checklistRowFlagged,
      ]) {
        expect(s.fontSize! % 1, 0);
        expect(s.fontSize, greaterThanOrEqualTo(11));
      }
    });
  });

  group('every scene paints at its keyframes', () {
    const frames = <double>[0, 250, 450, 700, 950, 1150, 1400, 1600, 1800, 2050, 2300, 2550, 2800, 3100, 3400, 3650, 4800, 7000];
    for (final size in const [Size(390, 844), Size(320, 568)]) {
      for (final kind in StatusPopupKind.values) {
        testWidgets('${kind.name} at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final content = _contents()[kind]!;
          for (final ms in frames) {
            await tester.pumpWidget(
              MaterialApp(
                home: StatusPopupOverlay(key: ValueKey(ms), content: content, frozenAt: ms),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: '${kind.name} at ${ms}ms');
          }
          // The last frame: everything in place.
          expect(_title, findsOneWidget);
          expect(find.text(content.title), findsOneWidget);
          expect(_opacityOf(tester, _button), 1);
          expect(_opacityOf(tester, _close), 1);
          // The touch targets are at least 44pt.
          expect(tester.getSize(_close).height, greaterThanOrEqualTo(44));
          expect(tester.getSize(_button).height, greaterThanOrEqualTo(44));
        });
      }
    }

    testWidgets('the stamp inks the city\'s imprint, the ticket the city\'s name', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = _contents();
      await tester.pumpWidget(MaterialApp(home: StatusPopupOverlay(content: c[StatusPopupKind.approved]!, frozenAt: 3000)));
      await tester.pump();
      expect(find.text('APPROVED'), findsOneWidget);
      expect(find.text('BAYAN NG CAMALIG'), findsOneWidget);
      await tester.pumpWidget(MaterialApp(home: StatusPopupOverlay(content: c[StatusPopupKind.released]!, frozenAt: 3000)));
      await tester.pump();
      expect(find.text('CLAIM TICKET · CAMALIG'), findsOneWidget);
      expect(find.text('RELEASED'), findsOneWidget);
    });
  });

  group('reduced motion: the final frame at once, nothing keeps moving', () {
    for (final kind in StatusPopupKind.values) {
      testWidgets(kind.name, (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final content = _contents()[kind]!;
        StatusPopupAction? chosen;
        await tester.pumpWidget(
          MaterialApp(
            builder: (context, child) =>
                MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    onPressed: () async => chosen = await showStatusPopup(context, content),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(_opacityOf(tester, _title), 1);
        expect(_opacityOf(tester, _button), 1);
        expect(_opacityOf(tester, _close), 1);
        if (kind.isException) {
          expect(find.byKey(const ValueKey('status-popup-reason')), findsOneWidget);
        }
        // No loop (the float, the flag, the note) keeps the tree busy.
        await tester.pumpAndSettle();
        expect(_title, findsOneWidget);
        await tester.tap(_button);
        await tester.pumpAndSettle();
        expect(_title, findsNothing);
        expect(chosen, switch (content.primary) {
          StatusPopupPrimary.close => StatusPopupAction.primary,
          StatusPopupPrimary.claimDetails => StatusPopupAction.claimDetails,
          StatusPopupPrimary.replace => StatusPopupAction.replace,
          StatusPopupPrimary.applyAgain => StatusPopupAction.applyAgain,
        });
      });
    }
  });

  testWidgets('semantics: the title names the route; Close and the button are labelled buttons', (tester) async {
    final handle = tester.ensureSemantics();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final content = _contents()[StatusPopupKind.released]!;
    await tester.pumpWidget(MaterialApp(home: StatusPopupOverlay(content: content, frozenAt: 4000)));
    await tester.pump();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Close')),
      matchesSemantics(label: 'Close', isButton: true, hasTapAction: true),
    );
    expect(find.bySemanticsLabel('Done'), findsOneWidget);
    expect(find.bySemanticsLabel("Released. You're all set!"), findsWidgets);
    handle.dispose();
  });
}
