// The demo's documents open (owner, 2026-12-02): every link the demo hands
// out for a file names a sample that is bundled with the app.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:camalig_mobile/demo/demo_files.dart';

void main() {
  String pathOf(String url) {
    expect(url, startsWith('asset:'));
    return url.substring('asset:'.length);
  }

  final pubspec = File('pubspec.yaml').readAsStringSync();

  // File names and titles as the demo data uses them, of every kind.
  const names = [
    'philsys-id-front.jpg', 'id-photo.jpg', 'electric-bill-october.jpg', 'water-bill-august.jpg',
    'statement-of-account.jpg', 'rpt-receipt.jpg', 'barangay-clearance.pdf', 'barangay-indigency.pdf',
    'barangay-certification.pdf', 'medical-abstract.pdf', 'certificate-of-enrollment.pdf', 'tax-declaration.pdf',
    'market-stall-lease.pdf', 'birth-record-details.pdf', 'income-declaration.pdf', 'marriage-record-details.pdf',
    'CAM-BI-2026-000087',
  ];

  test('every demo file link names a bundled, declared sample', () {
    for (final name in names) {
      final path = pathOf(demoFileUrl(name));
      expect(File(path).existsSync(), isTrue, reason: '$name -> $path is missing');
      expect(pubspec, contains('- $path'), reason: '$path is not declared in pubspec.yaml');
    }
  });

  test('a Papeles title opens a picture or a PDF as its file type says', () {
    expect(pathOf(demoFileUrl('Cedula (Community Tax Certificate)', picture: true)), endsWith('cedula.jpg'));
    expect(pathOf(demoFileUrl('Hospital Bill', picture: true)), endsWith('statement-of-account.jpg'));
    expect(pathOf(demoFileUrl('Barangay Clearance', picture: false)), endsWith('barangay-clearance.pdf'));
    expect(pathOf(demoFileUrl('Certificate of Live Birth: Angela', picture: false)), endsWith('civil-registry-copy.pdf'));
  });
}
