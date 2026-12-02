// One date style for citizens, always in the phone's local time
// (lib/utils/date_text.dart).
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:camalig_mobile/services/message_language.dart';
import 'package:camalig_mobile/utils/date_text.dart';

void main() {
  test('month-name style, date and time', () {
    final local = DateTime(2026, 9, 24, 8, 30);
    expect(shortDate(local), 'Sep 24, 2026');
    expect(dateAndTime(local), 'Sep 24, 2026, 8:30 AM');
  });

  test('a server UTC timestamp is shown in local time', () {
    final utc = DateTime.utc(2026, 9, 24, 0, 30);
    expect(dateAndTime(utc), dateAndTime(utc.toLocal()));
    expect(shortDate(utc), shortDate(utc.toLocal()));
  });

  test('no screen prints its own numeric M/D/Y date any more', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      if (f.readAsStringSync().contains(r'${d.month}/${d.day}/${d.year}')) offenders.add(f.path);
    }
    expect(offenders, isEmpty);
  });

  test('timeAgo matches the Web Admin thresholds', () {
    final now = DateTime(2026, 9, 28, 12);
    expect(timeAgo(now.subtract(const Duration(seconds: 30)), now: now), 'Just now');
    expect(timeAgo(now.subtract(const Duration(minutes: 1)), now: now), '1 min ago');
    expect(timeAgo(now.subtract(const Duration(minutes: 12)), now: now), '12 mins ago');
    expect(timeAgo(now.subtract(const Duration(hours: 3)), now: now), '3 hrs ago');
    expect(timeAgo(DateTime(2026, 9, 20, 9), now: now), 'Sep 20, 2026');
  });

  test('timeAgo is in Filipino when the app is (20 Nov)', () {
    final now = DateTime(2026, 11, 20, 20);
    MessageLanguage.filipino.value = true;
    addTearDown(() => MessageLanguage.filipino.value = false);
    expect(timeAgo(now.subtract(const Duration(seconds: 30)), now: now), 'Ngayon lang');
    expect(timeAgo(now.subtract(const Duration(minutes: 12)), now: now), '12 minuto ang nakalipas');
    expect(timeAgo(now.subtract(const Duration(hours: 10)), now: now), '10 oras ang nakalipas');
  });
}
