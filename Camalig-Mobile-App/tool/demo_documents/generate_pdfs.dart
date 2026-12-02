// Generates the sample PDFs the in-app demo opens (assets/demo_files/).
//
//   dart run tool/demo_documents/generate_pdfs.dart
//
// SYNTHETIC. Every paper is made out to the demo resident (lib/demo/
// demo_identity.dart) and stamped "SAMPLE · DEMO ONLY" across the page; the
// names of officials are roles, not people. Never replace these with scans
// of real documents: this repository is public.
import 'dart:io';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _navy = PdfColor.fromInt(0xFF09295F);
const _gold = PdfColor.fromInt(0xFFD9A13D);
const _ink = PdfColor.fromInt(0xFF334155);

class _Paper {
  const _Paper(this.file, this.office, this.title, this.body, {this.fields = const []});
  final String file;
  final String office;
  final String title;
  final List<String> body;
  final List<(String, String)> fields;
}

const _resident = 'JUAN SANTOS DELA CRUZ';
const _address = 'Purok 3, Barangay Tumpa, Camalig, Albay';

final _papers = [
  _Paper('barangay-clearance.pdf', 'Office of the Punong Barangay, Barangay Tumpa', 'BARANGAY CLEARANCE', [
    'This is to certify that $_resident, of legal age, married, a resident of $_address, is known to this office '
        'to be of good moral character and has no derogatory record on file in this barangay.',
    'This clearance is issued upon the request of the above-named person for whatever legal purpose it may serve.',
  ], fields: [('Control No.', 'BC-2026-00431'), ('Purpose', 'Employment'), ('Valid until', '90 days from issue')]),
  _Paper('certificate-of-residency.pdf', 'Office of the Punong Barangay, Barangay Tumpa', 'CERTIFICATE OF RESIDENCY', [
    'This is to certify that $_resident is a bona fide resident of $_address, and has resided in this barangay '
        'for more than ten (10) years.',
    'Issued upon request for whatever legal purpose it may serve.',
  ], fields: [('Control No.', 'CR-2026-00127'), ('Years of residency', '12')]),
  _Paper('barangay-indigency.pdf', 'Office of the Punong Barangay, Barangay Tumpa', 'CERTIFICATE OF INDIGENCY', [
    'This is to certify that $_resident, a resident of $_address, belongs to an indigent family of this barangay '
        'whose income is not enough for its basic needs.',
    'Issued upon request in support of an application for assistance.',
  ], fields: [('Control No.', 'BI-2026-00087'), ('Occupation', 'Farmer')]),
  _Paper('barangay-certification.pdf', 'Office of the Punong Barangay, Barangay Tumpa', 'BARANGAY CERTIFICATION', [
    'This is to certify that $_resident, a resident of $_address, is personally known to this office and is a '
        'registered member of the farmers\' association of this barangay.',
  ], fields: [('Control No.', 'BCT-2026-00052')]),
  _Paper('medical-abstract.pdf', 'Camalig Rural Health Unit', 'MEDICAL ABSTRACT', [
    'Patient: $_resident, 36, male. Admitted for observation for a fever of three days. Treated and discharged '
        'in stable condition with home medication and a follow-up visit in one week.',
    'This abstract is issued upon the request of the patient for financial assistance.',
  ], fields: [('Attending physician', 'Municipal Health Officer'), ('Case No.', 'RHU-2026-1184')]),
  _Paper('medical-certificate.pdf', 'Camalig Rural Health Unit', 'MEDICAL CERTIFICATE', [
    'This is to certify that $_resident was seen and examined at this unit and was advised rest for three (3) days.',
  ], fields: [('Attending physician', 'Municipal Health Officer')]),
  _Paper('certificate-of-enrollment.pdf', 'Camalig National High School', 'CERTIFICATE OF ENROLLMENT', [
    'This is to certify that JOSE DELA CRUZ, son of $_resident, is officially enrolled in Grade 9 for the current '
        'school year.',
  ], fields: [('LRN', '1234-5678-9012 (sample)'), ('Grade level', '9')]),
  _Paper('tax-declaration.pdf', 'Office of the Municipal Assessor, Municipality of Camalig', 'TAX DECLARATION OF REAL PROPERTY', [
    'Declared owner: as shown in the assessment roll. Location: $_address. Kind: residential lot.',
  ], fields: [('ARP No.', '2026-0013-00451'), ('Assessed value', 'PHP 48,000.00')]),
  _Paper('market-stall-lease.pdf', 'Municipal Economic Enterprise Office, Municipality of Camalig', 'MARKET STALL LEASE CONTRACT', [
    'The Municipality of Camalig, as lessor, leases Stall No. 14 of the Camalig Public Market to $_resident, as lessee, for '
        'the sale of pinangat and other native food, under the terms of the Municipality market code.',
  ], fields: [('Stall No.', '14'), ('Term', 'One (1) year')]),
  _Paper('record-details.pdf', 'Office of the Municipal Civil Registrar, Municipality of Camalig', 'DETAILS OF THE RECORD REQUESTED', [
    'Requested by $_resident. The details below identify the civil registry record to be searched and copied.',
  ], fields: [('Kind of record', 'Certificate of Live Birth'), ('Registry No.', '2018-0821 (sample)')]),
  _Paper('income-declaration.pdf', 'Municipal Social Welfare and Development Office', 'DECLARATION OF INCOME', [
    'I, $_resident, declare that my family\'s monthly income from farming and our market stall is about PHP 9,000.00, and that I have '
        'no other regular source of income.',
  ], fields: [('Household members', '4')]),
  _Paper('civil-registry-copy.pdf', 'Office of the Municipal Civil Registrar, Municipality of Camalig', 'CERTIFIED TRUE COPY', [
    'This is a certified true copy of a record kept in the civil registry of the Municipality of Camalig, issued upon the '
        'request of $_resident.',
  ], fields: [('O.R. No.', '4471203 (sample)')]),
  _Paper('issued-document.pdf', 'Municipal Government of Camalig', 'CERTIFICATE', [
    'This certificate is issued to $_resident, of $_address, upon request, for whatever legal purpose it may serve.',
  ], fields: [('Verify at', 'camaligalbay.gov.ph/verify')]),
];

pw.Widget _page(_Paper p) => pw.Stack(
  children: [
    pw.Center(
      child: pw.Transform.rotate(
        angle: 0.6,
        child: pw.Text(
          'SAMPLE - DEMO ONLY',
          style: pw.TextStyle(fontSize: 54, color: PdfColor.fromInt(0x22D93636), fontWeight: pw.FontWeight.bold),
        ),
      ),
    ),
    pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Center(
          child: pw.Column(
            children: [
              pw.Text('Republic of the Philippines', style: const pw.TextStyle(fontSize: 10, color: _ink)),
              pw.Text('Province of Albay - Municipality of Camalig', style: const pw.TextStyle(fontSize: 10, color: _ink)),
              pw.SizedBox(height: 4),
              pw.Text(p.office, style: pw.TextStyle(fontSize: 12, color: _navy, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 10),
              pw.Container(height: 2, width: 420, color: _gold),
              pw.SizedBox(height: 22),
              pw.Text(p.title, style: pw.TextStyle(fontSize: 18, color: _navy, fontWeight: pw.FontWeight.bold, letterSpacing: 1)),
            ],
          ),
        ),
        pw.SizedBox(height: 26),
        pw.Text('TO WHOM IT MAY CONCERN:', style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 12),
        for (final para in p.body) ...[
          pw.Text(para, style: const pw.TextStyle(fontSize: 11, lineSpacing: 4), textAlign: pw.TextAlign.justify),
          pw.SizedBox(height: 10),
        ],
        if (p.fields.isNotEmpty) ...[
          pw.SizedBox(height: 8),
          for (final (k, v) in p.fields)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 4),
              child: pw.Row(
                children: [
                  pw.SizedBox(width: 140, child: pw.Text(k, style: const pw.TextStyle(fontSize: 10, color: _ink))),
                  pw.Text(v, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ],
              ),
            ),
        ],
        pw.Spacer(),
        pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Column(
            children: [
              pw.Container(width: 180, height: 1, color: _ink),
              pw.SizedBox(height: 4),
              pw.Text('Authorized signatory', style: const pw.TextStyle(fontSize: 10, color: _ink)),
            ],
          ),
        ),
        pw.SizedBox(height: 24),
        pw.Text(
          'Sample document for the Camalig Mobile demo. Not a valid government document.',
          style: const pw.TextStyle(fontSize: 8, color: _ink),
        ),
      ],
    ),
  ],
);

Future<void> main() async {
  final out = Directory('assets/demo_files');
  if (!out.existsSync()) out.createSync(recursive: true);
  for (final p in _papers) {
    final doc = pw.Document(title: p.title, author: 'Camalig Mobile demo');
    doc.addPage(pw.Page(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(48), build: (_) => _page(p)));
    final file = File('${out.path}/${p.file}');
    await file.writeAsBytes(await doc.save());
    stdout.writeln('${file.path}  ${file.lengthSync()} bytes');
  }
}
