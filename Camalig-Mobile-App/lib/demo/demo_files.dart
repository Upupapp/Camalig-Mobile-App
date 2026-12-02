/// The files behind the demo's documents (owner, 2026-12-02: "make sure that
/// the documents ... are viewable").
///
/// The demo has no file store, so each document links to a sample bundled
/// in assets/demo_files/ (made by tool/demo_documents/): a PDF for a paper,
/// a picture for an ID, bill or receipt, chosen by what the document is.
/// Every one is SYNTHETIC, made out to the demo resident, with zeros for
/// its numbers; since 2026-12-02 none is stamped (owner: no dev notes in the
/// demo). The link is an `asset:` URL, which the app's
/// viewers read from the app (utils/app_image.dart, PdfViewerScreen.fetch).
library;

const _dir = 'assets/demo_files';

/// The link for a document named [name] (a file name such as
/// "barangay-clearance.pdf", or a title such as "Barangay Clearance").
/// [picture] picks a picture over a PDF when the name has no extension.
String demoFileUrl(String name, {bool? picture}) {
  final n = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9.]+'), '-');
  final isPicture = picture ?? RegExp(r'\.(jpe?g|png|webp|heic)$').hasMatch(n);
  final file = isPicture ? _picture(n) : _pdf(n);
  return 'asset:${file.startsWith('assets/') ? file : '$_dir/$file'}';
}

String _picture(String n) {
  if (n.contains('id-photo') || n.contains('portrait')) return 'assets/images/demo/resident.jpg';
  if (n.contains('statement') || n.contains('hospital')) return 'statement-of-account.jpg';
  if (n.contains('bill')) return 'utility-bill.jpg';
  if (n.contains('receipt')) return 'official-receipt.jpg';
  if (n.contains('cedula') || n.contains('community-tax')) return 'cedula.jpg';
  if (n.contains('rsbsa')) return 'rsbsa-registration.jpg';
  return 'sample-id.jpg';
}

String _pdf(String n) {
  if (n.contains('clearance')) return 'barangay-clearance.pdf';
  if (n.contains('residency')) return 'certificate-of-residency.pdf';
  if (n.contains('indigency')) return 'barangay-indigency.pdf';
  if (n.contains('certification')) return 'barangay-certification.pdf';
  if (n.contains('abstract')) return 'medical-abstract.pdf';
  if (n.contains('medical')) return 'medical-certificate.pdf';
  if (n.contains('enrollment')) return 'certificate-of-enrollment.pdf';
  if (n.contains('tax')) return 'tax-declaration.pdf';
  if (n.contains('lease')) return 'market-stall-lease.pdf';
  if (n.contains('record-details')) return 'record-details.pdf';
  if (n.contains('income')) return 'income-declaration.pdf';
  if (n.contains('birth') || n.contains('marriage') || n.contains('death') || n.contains('psa')) {
    return 'civil-registry-copy.pdf';
  }
  return 'issued-document.pdf';
}
