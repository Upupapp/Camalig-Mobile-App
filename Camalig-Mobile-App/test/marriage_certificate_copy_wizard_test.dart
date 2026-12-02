// Verifies the new Certified Copy of Marriage Certificate Dokyu service: it
// appears in the catalog under Office of the Municipal Civil Registrar right next to the
// pre-existing Application for Marriage License item, opens the
// data-driven wizard with the right (lean, lookup-only) step count, and a
// full fill-through run reaches the same request-submission gate every
// other Dokyu service uses.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/service_request.dart';
import 'package:camalig_mobile/screens/shared/service_catalog_screen.dart';
import 'package:camalig_mobile/screens/shared/service_request_wizard_screen.dart';
import 'package:camalig_mobile/services/citizen_session_service.dart';
import 'package:camalig_mobile/services/master_file_service.dart';
import 'package:camalig_mobile/services/mock_catalog.dart';
import 'package:camalig_mobile/services/notifications_service.dart';
import 'package:camalig_mobile/services/requests_service.dart';
import 'package:camalig_mobile/services/resident_profile_service.dart';
import 'package:camalig_mobile/theme/app_colors.dart';
import 'package:camalig_mobile/widgets/app_button.dart';

Future<void> _pumpDokyuAsVerifiedDemo(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  SharedPreferences.setMockInitialValues({});
  final session = CitizenSessionService();
  await session.login(MockCatalog.demoAccounts.last); // Perlita — verified
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<CitizenSessionService>.value(value: session),
        ChangeNotifierProvider(create: (_) => RequestsService()),
        ChangeNotifierProvider(create: (_) => ResidentProfileService()),
        ChangeNotifierProvider(create: (_) => MasterFileService()),
        ChangeNotifierProvider(create: (_) => NotificationsService()),
      ],
      child: const MaterialApp(
        home: ServiceCatalogScreen(
          category: ServiceCategory.dokyu,
          title: 'Dokyu',
          catalog: MockCatalog.documentTypes,
          accent: AppColors.brand600,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('LGU / City'));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('Office of the Municipal Civil Registrar'),
    200,
    scrollable: find.byType(Scrollable).first,
  );
  // ensureVisible on top of scrollUntilVisible — the department list grew
  // by one entry (Office for Senior Citizens Affairs moved here from
  // Tulong), so the delta-based scroll above can land this item just
  // outside the tappable viewport; ensureVisible resolves the exact
  // scroll offset needed instead of a fixed-size nudge.
  await tester.ensureVisible(find.text('Office of the Municipal Civil Registrar'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Office of the Municipal Civil Registrar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('appears in Dokyu, positioned next to Application for Marriage License', (tester) async {
    await _pumpDokyuAsVerifiedDemo(tester);

    // Both marriage-related Civil Registrar items are on screen together in the same
    // item list, confirming they sit side by side rather than in separate
    // sections.
    expect(find.text('Application for Marriage License'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Certified Copy of Marriage Certificate'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Certified Copy of Marriage Certificate'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('opens a lean, lookup-only wizard — not the full certificate as a form', (tester) async {
    await _pumpDokyuAsVerifiedDemo(tester);

    await tester.scrollUntilVisible(
      find.text('Certified Copy of Marriage Certificate'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // As for the office above: scrollUntilVisible can stop with the card
    // still just below the viewport; ensureVisible brings it fully in.
    await tester.ensureVisible(find.text('Certified Copy of Marriage Certificate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Certified Copy of Marriage Certificate'));
    await tester.pumpAndSettle();

    expect(find.byType(ServiceRequestWizardScreen), findsOneWidget);
    // Applicant Info -> Marriage Record Information -> Requirements ->
    // Review = 4 steps (no separate Payment step -- the wizard dropped it
    // along with every local receipt/payment simulation, production-
    // readiness programme, 2026-09-25), not a giant multi-step replica of
    // the certificate's full Husband/Wife/parents/witnesses/registrar
    // layout.
    expect(find.text('Step 1 of 4'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Step 2 of 4'), findsOneWidget);
    expect(find.text('Marriage Record Information'), findsWidgets);
    expect(find.text("Husband's Full Name"), findsOneWidget);
    expect(find.text("Wife's Full Name"), findsOneWidget);
    expect(find.text('Date of Marriage'), findsOneWidget);
    expect(find.text('Place of Marriage'), findsOneWidget);
    expect(find.text('Registry Number'), findsOneWidget);
    expect(find.text('Number of Copies'), findsOneWidget);
    // None of the certificate's own admin/official fields ever appear.
    expect(find.textContaining('Solemnizing'), findsNothing);
    expect(find.textContaining('Civil Registrar'), findsNothing);
    expect(find.textContaining('Witness'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('demo prefill (Perlita), editability, and full fill-through to the attachment gate', (tester) async {
    await _pumpDokyuAsVerifiedDemo(tester);
    await tester.scrollUntilVisible(
      find.text('Certified Copy of Marriage Certificate'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // As for the office above: scrollUntilVisible can stop with the card
    // still just below the viewport; ensureVisible brings it fully in.
    await tester.ensureVisible(find.text('Certified Copy of Marriage Certificate'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Certified Copy of Marriage Certificate'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue')); // Applicant Info (prefilled) -> Marriage Record Information
    await tester.pumpAndSettle();

    // All 4 required fields are already prefilled for Perlita (see
    // CatalogItem.demoDefaults on dokyu_marriage_certificate_copy) — no
    // "Please complete" block on a fresh Continue, unlike before this
    // service had demo prefill. Reframed as a request for her PARENTS'
    // marriage certificate (she's Single, so "her own marriage" would be
    // inconsistent) — Anselmo & Lourdes Quiambao, married before her birth.
    expect(find.text('Anselmo Quiambao'), findsOneWidget);
    expect(find.text('Lourdes Quiambao'), findsOneWidget);
    expect(find.text('May 10, 1999'), findsOneWidget); // dateOfMarriage, parsed from the ISO demoDefault
    expect(find.text('Camalig, Albay'), findsOneWidget);

    // Still a normal editable value, not locked — change the date through
    // the real date picker (switched to keyboard-entry for a
    // deterministic result).
    await tester.tap(find.text('May 10, 1999'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).last, '06/12/2010');
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('May 10, 1999'), findsNothing);
    expect(find.text('Jun 12, 2010'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    // Requirements & Attachments — Purpose is already prefilled too
    // (demoPurpose). This step is informational-only now (no per-
    // requirement upload/gate -- the wizard dropped attachment-at-creation
    // along with Payment, see above), so Continue reaches Review directly.
    expect(find.textContaining('Requirements'), findsWidgets);
    expect(find.textContaining('For submission as proof of civil status'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Step 4 of 4'), findsOneWidget); // Review & Submit
    expect(find.widgetWithText(AppButton, 'Submit Request'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
