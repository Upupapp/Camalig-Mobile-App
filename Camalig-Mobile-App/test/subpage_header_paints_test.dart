import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:camalig_mobile/theme/app_theme.dart';
import 'package:camalig_mobile/widgets/subpage_chrome.dart';

/// The sidebar pages' header is white type on a deep green gradient. The
/// gradient sat in a childless DecoratedBox that AppBar laid out loosely, so
/// it shrank to nothing and every sidebar page showed its title white on
/// the light page, all but invisible (found walking the app, 2026-12-02).
void main() {
  testWidgets('the header paints its green across the whole bar', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          appBar: CamaligAppBar(title: 'Profile', subtitle: 'Your account, verification and records'),
          body: SizedBox(),
        ),
      ),
    );
    final gradient = find.descendant(
      of: find.byType(AppBar),
      matching: find.byWidgetPredicate((w) => w is DecoratedBox && (w.decoration as BoxDecoration).gradient != null),
    );
    expect(gradient, findsOneWidget);
    final bar = tester.getSize(find.byType(AppBar));
    final paint = tester.getSize(gradient);
    expect(paint.width, bar.width);
    expect(paint.height, greaterThanOrEqualTo(64));
  });
}
