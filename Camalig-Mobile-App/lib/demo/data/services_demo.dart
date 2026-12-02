import '../../models/catalog_item.dart';
import '../../services/mock_catalog.dart';
import '../demo_clock.dart';
import '../demo_files.dart';
import '../demo_identity.dart';
import '../demo_types.dart';

/// Demo data for Dokyu (documents) and Tulong (assistance): the service
/// catalogue, the resident's requests and everything done to them, office
/// appointments, uploaded files, certificates and document verification.
///
/// SYNTHETIC. Every reference, control number and file is invented; staff
/// appear only as roles ("Records Officer"), never as names. Dates come from
/// [DemoClock], so a request filed "3 days ago" stays 3 days old.
///
/// State lives in memory for as long as the app runs: a request filed in the
/// demo shows in the list, can be attached to, resubmitted or withdrawn, and
/// is gone when the app closes.
///
/// Shapes follow the parsers that read them: RequestsService
/// (_parseCatalog/_requestFromSummary/_requestFromDetail), AppointmentsService,
/// UploadedDocument, ResidentCertificate, VerifiedDocument,
/// DocumentTemplatesService, LivelihoodService and the /portal-settings
/// readers. Statuses are the canonical ones (AppStatus for Dokyu,
/// TulongStatus for Tulong cases); appointment statuses are the appointment
/// book's own closed set.
DemoReply? handleServicesDemo(DemoRequest r) {
  final p = r.path;
  final get = r.isGet;

  // Settings and reference lists.
  if (get && p == '/portal-settings') return const DemoReply(_portalSettings);
  if (get && p == '/document-templates') return DemoReply(_documentTemplates());
  if (get && p == '/livelihood-classes') return const DemoReply(_livelihoodClasses);
  if (get && p == '/services') return DemoReply(_catalogue(r.query['type']));

  // Requests.
  if (p == '/citizen/requests') {
    if (get) return _listRequests();
    if (r.method == 'POST') return _fileRequest(r.body ?? const {});
  }
  if (get && r.matches('/citizen/requests/*')) return _requestDetail(r.segments[2]);
  if (r.method == 'POST' && r.matches('/citizen/requests/*/resubmit')) return _resubmit(r.segments[2]);
  if (r.method == 'POST' && r.matches('/citizen/requests/*/withdraw')) return _withdraw(r.segments[2], r.body);
  if (r.method == 'POST' && r.matches('/citizen/requests/*/requirements/*/attach')) {
    return _attachFile(r.segments[2], r.segments[4], r.body, replace: false);
  }
  if (r.method == 'POST' && r.matches('/citizen/requests/*/requirements/*/replace')) {
    return _attachFile(r.segments[2], r.segments[4], r.body, replace: true);
  }

  // Appointments.
  if (get && p == '/citizen/appointments/schedules') return DemoReply(_schedules);
  if (get && r.matches('/citizen/appointments/schedules/*/availability')) {
    return _availability(int.tryParse(r.segments[3]), r.query);
  }
  if (p == '/citizen/appointments') {
    if (get) return DemoReply(_appointments);
    if (r.method == 'POST') return _book(r.body ?? const {});
  }
  if (r.method == 'POST' && r.matches('/citizen/appointments/*/cancel')) return _cancelAppointment(r.segments[2], r.body);

  // Files, certificates, verification.
  if (get && p == '/citizen/uploads') return DemoReply(_uploads());
  if (get && p == '/citizen/certificates') return DemoReply(_certificates, meta: _onePage(_certificates.length));
  if (get && r.matches('/verify/*')) return _verify(r.segments[1]);

  return null;
}

// ---------------------------------------------------------------------------
// Shared helpers
// ---------------------------------------------------------------------------

DemoReply _notFound() => const DemoReply.error(
  404,
  code: 'NOT_FOUND',
  en: 'This request could not be found.',
  fil: 'Hindi mahanap ang hiling na ito.',
);

Map<String, dynamic> _onePage(int total) => {'page': 1, 'last_page': 1, 'per_page': 100, 'total': total};

/// The resident's age today, from the demo birthdate.
String _age() {
  final b = DateTime.parse(DemoIdentity.birthdate);
  final n = DemoClock.now;
  var age = n.year - b.year;
  if (n.month < b.month || (n.month == b.month && n.day < b.day)) age--;
  return '$age';
}

/// "3" from "Purok 3": the papers print "Purok ___" themselves.
String get _purokNo => DemoIdentity.purok.replaceFirst(RegExp(r'^Purok\s*'), '');

String _year() => '${DemoClock.now.year}';

/// The applicant block every request carries (utils/applicant_form_data.dart).
Map<String, dynamic> _applicant() => {
  'applicant_first_name': DemoIdentity.firstName,
  'applicant_last_name': DemoIdentity.lastName,
  'applicant_address': DemoIdentity.address,
  'applicant_mobile': DemoIdentity.mobile,
  'applicant_email': DemoIdentity.email,
};

/// A file as the server describes one (DescribesFiles::describeFile), linked
/// to a bundled sample of its kind (demo_files.dart), so it opens in the
/// app's viewer.
Map<String, dynamic> _file(String name, int bytes, String uploadedAt) => {
  'name': name,
  'mime': name.endsWith('.pdf') ? 'application/pdf' : 'image/jpeg',
  'bytes': bytes,
  'url': demoFileUrl(name),
  'scan_status': 'clean',
  'uploaded_at': uploadedAt,
};

/// One requirement row of a request detail.
Map<String, dynamic> _req(
  int n,
  String label, {
  String status = 'Pending Review',
  Map<String, dynamic>? file,
  bool attachable = true,
  String? reason,
  String? remarks,
  bool replaceable = false,
}) => {
  'key': 'req_$n',
  'label': label,
  'status': status,
  'attachable': attachable,
  'replaceable': replaceable,
  'reason': reason,
  'remarks': remarks,
  'file': file,
};

/// One status change (CitizenRequestController::detail() history row).
Map<String, dynamic> _step(String? from, String to, String at, String actor, {String trigger = 'staff_action'}) => {
  'from': from,
  'to': to,
  'trigger': trigger,
  'actor_name': actor,
  'at': at,
};

/// The service's published steps (ServiceWorkflow::describe), [done] of them
/// finished.
Map<String, dynamic>? _workflow(String serviceKey, int done, {List<String> doneAt = const [], bool stopped = false}) {
  final item = _item(serviceKey);
  if (item == null || item.process.isEmpty) return null;
  final role = _officeRole(item.office);
  return {
    'current': stopped || done >= item.process.length ? null : done + 1,
    'stopped': stopped,
    'steps': [
      for (var i = 0; i < item.process.length; i++)
        {
          'index': i + 1,
          'name': item.process[i],
          'responsible': i == 0 ? 'Applicant' : role,
          'days': null,
          'done': i < done,
          'done_at': i < done && i < doneAt.length ? doneAt[i] : null,
        },
    ],
  };
}

/// Who acts for an office, as a role (never a person's name).
String _officeRole(String office) => switch (office) {
  'Barangay Hall' => 'Barangay Secretary',
  'Office of the Municipal Civil Registrar' => 'Civil Registry Clerk',
  'Municipal Social Welfare and Development Office' => 'Social Welfare Officer',
  "Treasurer's Office" => 'Revenue Collection Clerk',
  'Office of the Municipal Mayor' => 'Scholarship Coordinator',
  _ => 'Records Officer',
};

// ---------------------------------------------------------------------------
// GET /portal-settings, /document-templates, /livelihood-classes
// ---------------------------------------------------------------------------

/// The app's own identity steps (never the hosted Didit screen, which needs
/// a real session) and English as the LGU default.
const Map<String, dynamic> _portalSettings = {
  'lgu_name': 'Municipality of Camalig',
  'province': 'Albay',
  'default_language': 'en',
  'identity_capture': 'own',
};

/// Templates as staff left them in Settings > Templates: the built-in titles,
/// one with a note.
List<Map<String, dynamic>> _documentTemplates() => [
  {
    'doc_key': 'brgy_clearance',
    'cert_title': 'BARANGAY CLEARANCE',
    'cert_subtitle': null,
    'note': 'Not valid without the barangay dry seal.',
    'version': 1,
  },
  {'doc_key': 'brgy_residency', 'cert_title': 'CERTIFICATE OF RESIDENCY', 'cert_subtitle': null, 'note': null, 'version': 1},
  {'doc_key': 'brgy_indigency', 'cert_title': 'BARANGAY INDIGENCY', 'cert_subtitle': null, 'note': null, 'version': 1},
];

/// The DRRM employment and livelihood list (LivelihoodController).
const List<Map<String, dynamic>> _livelihoodClasses = [
  {
    'code': 'A',
    'label': 'Formal Employment',
    'items': [
      {'code': 'A-1', 'label': 'Government Employee', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'A-2', 'label': 'Private Sector Employee', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'A-3', 'label': 'Overseas Filipino Worker', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'A-4', 'label': 'Others', 'heading_code': null, 'heading': null, 'other': true},
    ],
  },
  {
    'code': 'B',
    'label': 'Informal Employment',
    'items': [
      {'code': 'B-1', 'label': 'Sari-sari Store Owner', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'B-2', 'label': 'Vendor / Marketseller', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'B-3-1', 'label': 'Tricycle Driver', 'heading_code': 'B-3', 'heading': 'Transport Worker', 'other': false},
      {'code': 'B-3-2', 'label': 'Jeepney Driver', 'heading_code': 'B-3', 'heading': 'Transport Worker', 'other': false},
      {'code': 'B-3-3', 'label': 'Motorcycle (Habal-habal) Driver', 'heading_code': 'B-3', 'heading': 'Transport Worker', 'other': false},
      {'code': 'B-3-4', 'label': 'Boat Operator', 'heading_code': 'B-3', 'heading': 'Transport Worker', 'other': false},
      {'code': 'B-3-5', 'label': 'Others', 'heading_code': 'B-3', 'heading': 'Transport Worker', 'other': true},
      {'code': 'B-4', 'label': 'Construction Worker', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'B-5', 'label': 'Domestic Helper', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'B-6', 'label': 'Others', 'heading_code': null, 'heading': null, 'other': true},
    ],
  },
  {
    'code': 'C',
    'label': 'Agriculture, Fisheries and Natural Resources',
    'items': [
      {'code': 'C-1', 'label': 'Farmer / Farm Laborer', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'C-2', 'label': 'Fisherfolk', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'C-3', 'label': 'Livestock / Poultry Raiser', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'C-4', 'label': 'Seaweed Farmer', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'C-5', 'label': 'Others', 'heading_code': null, 'heading': null, 'other': true},
    ],
  },
  {
    'code': 'D',
    'label': 'Economic or Non-Economic Roles',
    'items': [
      {'code': 'D-1', 'label': 'Student', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'D-2', 'label': 'Homemaker', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'D-3', 'label': 'Retired / Pensioner', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'D-4', 'label': 'Unemployed', 'heading_code': null, 'heading': null, 'other': false},
      {'code': 'D-5', 'label': 'Others', 'heading_code': null, 'heading': null, 'other': true},
    ],
  },
];

// ---------------------------------------------------------------------------
// GET /services — the catalogue (CatalogController::serialize())
// ---------------------------------------------------------------------------

/// MockCatalog's key -> the key the real catalogue uses for the same service
/// (the inverse of ServiceFormSpecs' alias map). Served under the real key so
/// the app's document drawings (documentMetas) and form specs both find it.
const _serverKeys = <String, String>{
  'dokyu_barangay_clearance': 'brgy_clearance',
  'dokyu_residency': 'brgy_residency',
  'dokyu_indigency': 'brgy_indigency',
  'dokyu_barangay_business_clearance': 'brgy_business_clearance',
  'dokyu_barangay_certification': 'brgy_cert_general',
  'dokyu_first_time_jobseeker': 'brgy_first_time_jobseeker',
  'dokyu_barangay_cert_late_birth': 'brgy_cert_late_registration',
  'dokyu_barangay_cert_death': 'brgy_cert_death_registration',
  'dokyu_senior_citizen_id': 'osca_senior_citizen',
  'dokyu_marriage_license': 'mcro_marriage_license',
  'dokyu_marriage_certificate_copy': 'mcro_marriage',
  'dokyu_pet_registration': 'municipal_pet_registration',
  'dokyu_locational_clearance': 'locational_clearance',
  'tulong_pwd_registration': 'msw_pwd_id',
  'tulong_tesda_registration': 'tulong_tesda',
};

/// Offices the demo states differently from MockCatalog: a residency
/// certificate is a barangay paper (documentMetas draws it as one).
const _officeOverrides = <String, String>{'brgy_residency': 'Barangay Hall'};

/// The declared amounts a fee is assessed on (`fee.required_inputs`).
const _feeInputs = <String, List<String>>{
  'dokyu_cedula': ['income'],
  'dokyu_business_new': ['declared_capital'],
};

/// Every service as the demo serves it: (served key, type, item).
final List<({String key, String type, CatalogItem item})> _services = [
  for (final i in MockCatalog.documentTypes) (key: _serverKeys[i.key] ?? i.key, type: 'dokyu', item: i),
  for (final i in MockCatalog.assistanceTypes) (key: _serverKeys[i.key] ?? i.key, type: 'tulong', item: i),
];

({String key, String type, CatalogItem item})? _service(String key) {
  for (final s in _services) {
    if (s.key == key) return s;
  }
  return null;
}

CatalogItem? _item(String key) => _service(key)?.item;

String _officeOf(String key) => _officeOverrides[key] ?? _item(key)?.office ?? '';

String _nameOf(String key) => _item(key)?.name ?? key;

List<Map<String, dynamic>> _catalogue(String? type) => [
  for (final s in _services)
    if (type == null || type.isEmpty || s.type == type)
      {
        'key': s.key,
        'type': s.type,
        'name': s.item.name,
        'office': _officeOverrides[s.key] ?? s.item.office,
        'fee': {
          'display': s.item.fee,
          'kind': (_feeInputs[s.item.key] ?? const []).isEmpty ? 'fixed' : 'schedule',
          'required_inputs': _feeInputs[s.item.key] ?? const <String>[],
        },
        'days': s.item.days,
        'requirements': s.item.requirements,
        'process': s.item.process,
        'policy_blocked': false,
        'policy_gap_note': null,
        if (s.item.amount != null) 'form_spec': {'entitlement': s.item.amount},
      },
];

/// "₱155.00" -> 155; null for "Free" or a fee assessed on an amount.
double? _flatFee(String display) {
  final m = RegExp(r'^₱\s*([\d,]+(?:\.\d+)?)$').firstMatch(display.trim());
  return m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', ''));
}

// ---------------------------------------------------------------------------
// The resident's requests (seeded once, then kept in memory)
// ---------------------------------------------------------------------------

List<Map<String, dynamic>>? _seeded;

/// Every request, newest first, each held as its full detail.
List<Map<String, dynamic>> get _requests => _seeded ??= _seedRequests();

/// client_uuid -> ref: a repeated Submit gets the same request back.
final Map<String, String> _filedByUuid = {};

/// Files a replacement pushed out of date, for GET /citizen/uploads.
final List<Map<String, dynamic>> _replacedFiles = [];

int _nextDoc = 132;
int _nextAst = 46;

Map<String, dynamic>? _find(String ref) {
  for (final r in _requests) {
    if (r['ref'] == ref) return r;
  }
  return null;
}

/// The base of a detail: what every request carries.
Map<String, dynamic> _base({
  required String ref,
  required String type,
  required String key,
  required String status,
  required String submitted,
  required Object purpose,
  required Map<String, dynamic> form,
  required List<Map<String, dynamic>> requirements,
  required List<Map<String, dynamic>> history,
}) => {
  'ref': ref,
  'type': type,
  'service': _nameOf(key),
  'service_key': key,
  'status': status,
  'submitted': submitted,
  'office': _officeOf(key),
  'purpose': purpose,
  'form_data': {..._applicant(), ...form, 'purpose': purpose},
  'requirements': requirements,
  'needs_correction': <Map<String, dynamic>>[],
  'history': history,
  'decision_remarks': null,
  'can_resubmit': false,
  'can_withdraw': false,
  'assistance': null,
  'payment': null,
  'pickup': null,
  'issued_documents': <Map<String, dynamic>>[],
  'proof_of_release': null,
  'workflow': _workflow(key, 1, doneAt: [submitted]),
};

List<Map<String, dynamic>> _seedRequests() {
  final y = _year();
  final name = DemoIdentity.fullName;
  final paper = {'requester_name': name, 'age': _age(), 'purok': _purokNo, 'residency_type': 'permanent'};
  final id = 'One (1) valid government-issued ID';

  // 1. Barangay Clearance: just filed, one document still to attach.
  final filed = DemoClock.iso(-1, hour: 16, minute: 40);
  final clearance = _base(
    ref: 'CAM-DOC-$y-000131',
    type: 'dokyu',
    key: 'brgy_clearance',
    status: 'Submitted',
    submitted: filed,
    purpose: ['Local Employment'],
    form: paper,
    requirements: [
      _req(1, id, file: _file('philsys-id-front.jpg', 412300, filed)),
      _req(2, 'Proof of residency'),
    ],
    history: [],
  )..['payment'] = {'amount': 50, 'status': 'Pending Review', 'receipt_no': null};

  // 2. Certificate of Residency: being checked by the barangay.
  final resFiled = DemoClock.iso(-3, hour: 9, minute: 12);
  final residency = _base(
    ref: 'CAM-DOC-$y-000127',
    type: 'dokyu',
    key: 'brgy_residency',
    status: 'Under Verification',
    submitted: resFiled,
    purpose: ['Proof of Residency', 'Bank Requirement'],
    form: paper,
    requirements: [
      _req(1, id, status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, resFiled)),
      _req(2, 'Barangay Clearance', file: _file('barangay-clearance.pdf', 188400, resFiled)),
      _req(3, 'Proof of residency (utility bill or lease contract)', file: _file('electric-bill-october.jpg', 296100, resFiled)),
    ],
    history: [
      _step('Submitted', 'Under Verification', DemoClock.iso(-2, hour: 10, minute: 5), 'Barangay Secretary'),
    ],
  )
    ..['payment'] = {'amount': 50, 'status': 'Pending Review', 'receipt_no': null}
    ..['workflow'] = _workflow('brgy_residency', 2, doneAt: [resFiled, DemoClock.iso(-2, hour: 10, minute: 5)]);

  // 3. Barangay Certification: sent back - the ID photo cannot be read.
  final certFiled = DemoClock.iso(-5, hour: 14, minute: 3);
  final flaggedAt = DemoClock.iso(-4, hour: 11, minute: 20);
  final correction = _base(
    ref: 'CAM-DOC-$y-000124',
    type: 'dokyu',
    key: 'brgy_cert_general',
    status: 'Under Review',
    submitted: certFiled,
    purpose: 'Requirement for crop insurance enrollment with the Philippine Crop Insurance Corporation',
    form: {'subject_name': name, 'age': _age(), 'purok': _purokNo},
    requirements: [
      _req(
        1,
        id,
        status: 'Rejected',
        attachable: false,
        replaceable: true,
        reason: 'Unreadable',
        remarks: 'The photo is blurred: the name and ID number cannot be read. Please upload a clearer photo of the front of your ID.',
        file: _file('id-photo.jpg', 98200, certFiled),
      ),
    ],
    history: [
      _step('Submitted', 'Under Verification', DemoClock.iso(-4, hour: 9, minute: 0), 'Barangay Secretary'),
      _step('Under Verification', 'Under Review', flaggedAt, 'Barangay Secretary'),
    ],
  )
    ..['decision_remarks'] = 'Please upload a clearer copy of your valid ID, then resubmit.'
    ..['needs_correction'] = [
      {
        'key': 'req_1',
        'label': id,
        'reason': 'Unreadable',
        'remarks': 'The photo is blurred: the name and ID number cannot be read. Please upload a clearer photo of the front of your ID.',
        'resolved': false,
      },
    ]
    ..['workflow'] = _workflow('brgy_cert_general', 1, doneAt: [certFiled]);

  // 3b. Barangay Business Clearance for the family's pinangat stall: approved,
  // being prepared for release (the Approved status pop-up's demo).
  final bizFiled = DemoClock.iso(-6, hour: 8, minute: 15);
  final bizSteps = [
    bizFiled,
    DemoClock.iso(-5, hour: 10, minute: 40),
    DemoClock.iso(-1, hour: 11, minute: 5),
  ];
  final business = _base(
    ref: 'CAM-DOC-$y-000121',
    type: 'dokyu',
    key: 'brgy_business_clearance',
    status: 'Approved',
    submitted: bizFiled,
    purpose: 'Renewal of the stall permit at the Camalig public market',
    // The keys the clearance's own paper reads (DocumentMeta
    // 'brgy_business_clearance').
    form: {
      'applicant_name': name,
      'age': _age(),
      'purok': _purokNo,
      'business_type': 'retail of pinangat and native delicacies',
      'years_operating': '4',
      'capital_figures': '₱15,000.00',
      'capital_words': 'Fifteen Thousand Pesos',
    },
    requirements: [
      _req(1, id, status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, bizFiled)),
      _req(
        2,
        'Proof of business location (lease contract or land title)',
        status: 'Approved',
        attachable: false,
        file: _file('market-stall-lease.pdf', 233600, bizFiled),
      ),
    ],
    history: [
      _step('Submitted', 'Under Verification', bizSteps[1], 'Barangay Secretary'),
      _step('Under Verification', 'Approved', bizSteps[2], 'Barangay Secretary'),
    ],
  )
    ..['payment'] = {'amount': 100, 'status': 'Approved', 'receipt_no': 'OR-$y-0048377'}
    ..['workflow'] = _workflow('brgy_business_clearance', 3, doneAt: bizSteps);

  // 4. Certified copy of a birth certificate: paid, ready to claim.
  final lbFiled = DemoClock.iso(-8, hour: 8, minute: 47);
  final lbSteps = [
    lbFiled,
    DemoClock.iso(-7, hour: 13, minute: 30),
    DemoClock.iso(-6, hour: 10, minute: 15),
  ];
  final readySince = DemoClock.iso(-1, hour: 15, minute: 10);
  final liveBirth = _base(
    ref: 'CAM-DOC-$y-000118',
    type: 'dokyu',
    key: 'mcro_live_birth',
    status: 'Mark to Release',
    submitted: lbFiled,
    purpose: 'School enrollment requirement for my son',
    form: {
      'requester_name': name,
      'subject_name': '${DemoIdentity.childFirstName} ${DemoIdentity.lastName}',
      'child_name': '${DemoIdentity.childFirstName} ${DemoIdentity.lastName}',
      'sex': 'Male',
      'date_of_birth': DemoIdentity.childBirthdate,
      'place_of_birth': 'Camalig, Albay',
      'mother_maiden_name': 'Maria Reyes Gonzales',
      'mother_citizenship': 'Filipino',
      'father_name': name,
      'father_citizenship': 'Filipino',
      'relationship': 'Father',
      'requester_relationship': 'Father',
      'number_of_copies': '1',
    },
    requirements: [
      _req(1, id, status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, lbFiled)),
      _req(2, 'Details of the record being requested', status: 'Approved', attachable: false, file: _file('birth-record-details.pdf', 64200, lbFiled)),
    ],
    history: [
      _step('Submitted', 'Under Verification', lbSteps[1], 'Civil Registry Clerk'),
      _step('Under Verification', 'Approved', lbSteps[2], 'Civil Registry Clerk'),
      _step('Approved', 'Mark to Release', readySince, 'Records Officer'),
    ],
  )
    ..['payment'] = {'amount': 155, 'status': 'Approved', 'receipt_no': 'OR-$y-0048213'}
    ..['pickup'] = {
      'office': 'Office of the Municipal Civil Registrar',
      'office_hours': 'Mon-Fri, 8:00 AM - 5:00 PM',
      'office_hours_fil': 'Lunes-Biyernes, 8:00 AM - 5:00 PM',
      'ready_since': readySince,
      'fee_due': null,
      'bring': ['valid_id', 'reference_number'],
    }
    ..['workflow'] = _workflow('mcro_live_birth', 3, doneAt: lbSteps);

  // 5. Certificate of Indigency: released, with its issued document.
  final indFiled = DemoClock.iso(-21, hour: 10, minute: 2);
  final indIssued = DemoClock.ymd(-18);
  final indSteps = [
    indFiled,
    DemoClock.iso(-20, hour: 9, minute: 40),
    DemoClock.iso(-19, hour: 14, minute: 0),
    DemoClock.iso(-18, hour: 10, minute: 30),
  ];
  final indigency = _base(
    ref: 'CAM-DOC-$y-000102',
    type: 'dokyu',
    key: 'brgy_indigency',
    status: 'Released',
    submitted: indFiled,
    purpose: ['Medical Assistance/Financial Assistance'],
    form: paper,
    requirements: [
      _req(1, id, status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, indFiled)),
      _req(2, 'Barangay Certification of Indigency', status: 'Approved', attachable: false, file: _file('barangay-certification.pdf', 151800, indFiled)),
      _req(3, 'Brief interview / case assessment with the Municipal Social Welfare and Development Office', status: 'Approved', attachable: false),
    ],
    history: [
      _step('Submitted', 'Under Verification', indSteps[1], 'Barangay Secretary'),
      _step('Under Verification', 'Approved', indSteps[2], 'Social Welfare Officer'),
      _step('Approved', 'Mark to Release', DemoClock.iso(-19, hour: 16, minute: 5), 'Records Officer'),
      _step('Mark to Release', 'Released', indSteps[3], 'Records Officer'),
    ],
  )
    ..['issued_documents'] = [
      {
        'control_number': 'CAM-BI-$y-000087',
        'serial': 'PLR4-7KQM-2XDA',
        'verify_url': '${DemoIdentity.verifyBase}?code=PLR4-7KQM-2XDA',
        'issued_on': indIssued,
        'valid_until': DemoClock.ymd(-18 + 90),
        'expired': false,
        'is_reprint': false,
        'reprint_number': 0,
        'revoked': false,
        'revoked_at': null,
        'revoked_reason': null,
        'has_scan': true,
        'scan_url': demoFileUrl('CAM-BI indigency'),
      },
    ]
    ..['workflow'] = _workflow('brgy_indigency', 4, doneAt: indSteps);

  // 6. Real Property Tax Clearance: rejected, with the reason.
  final rptFiled = DemoClock.iso(-34, hour: 11, minute: 25);
  final rpt = _base(
    ref: 'CAM-DOC-$y-000095',
    type: 'dokyu',
    key: 'dokyu_rpt',
    status: 'Rejected',
    submitted: rptFiled,
    purpose: 'Real property tax clearance for a lot sale',
    form: {'requester_name': name},
    requirements: [
      _req(1, 'Latest Tax Declaration', status: 'Rejected', attachable: false, reason: 'Not the declared owner', file: _file('tax-declaration.pdf', 220500, rptFiled)),
      _req(2, 'Official Receipt of last RPT payment', status: 'Approved', attachable: false, file: _file('rpt-receipt.jpg', 175000, rptFiled)),
      _req(3, 'One (1) valid government-issued ID', status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, rptFiled)),
    ],
    history: [
      _step('Submitted', 'Under Verification', DemoClock.iso(-33, hour: 9, minute: 15), 'Revenue Collection Clerk'),
      _step('Under Verification', 'Rejected', DemoClock.iso(-32, hour: 15, minute: 45), 'Revenue Collection Clerk'),
    ],
  )
    ..['decision_remarks'] =
        'The tax declaration is in another owner\'s name. A clearance is issued only to the declared owner, or to a representative with a Special Power of Attorney.'
    ..['workflow'] = _workflow('dokyu_rpt', 2, doneAt: [rptFiled, DemoClock.iso(-33, hour: 9, minute: 15)], stopped: true);

  // 7. Medical Assistance (AICS): being assessed; can still be withdrawn.
  final medFiled = DemoClock.iso(-4, hour: 7, minute: 55);
  final medical = _base(
    ref: 'CAM-AST-$y-000045',
    type: 'tulong',
    key: 'tulong_medical',
    status: 'Assessment',
    submitted: medFiled,
    purpose: 'Hospital bill after my wife\'s three-day admission for dengue fever',
    form: {'patient_name': '${DemoIdentity.spouseFirstName} ${DemoIdentity.spouseLastName}', 'relationship_to_patient': 'Spouse'},
    requirements: [
      _req(1, 'One (1) valid government-issued ID', status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, medFiled)),
      _req(2, "Medical Abstract or Doctor's prescription", file: _file('medical-abstract.pdf', 344900, medFiled)),
      _req(3, 'Hospital bill or Statement of Account', file: _file('statement-of-account.jpg', 503700, medFiled)),
      _req(4, 'Barangay Certificate of Indigency', file: _file('barangay-indigency.pdf', 151800, medFiled)),
    ],
    history: [
      _step('Submitted', 'Initial Screening', DemoClock.iso(-3, hour: 9, minute: 30), 'Social Welfare Officer'),
      _step('Initial Screening', 'Assessment', DemoClock.iso(-2, hour: 14, minute: 10), 'Social Welfare Officer'),
    ],
  )
    ..['can_withdraw'] = true
    ..['workflow'] = _workflow('tulong_medical', 2, doneAt: [medFiled, DemoClock.iso(-2, hour: 14, minute: 10)]);

  // 8. Educational Assistance for the resident's son: approved, ready to claim.
  final eduFiled = DemoClock.iso(-15, hour: 13, minute: 20);
  final eduReady = DemoClock.iso(-2, hour: 9, minute: 0);
  final eduSteps = [
    eduFiled,
    DemoClock.iso(-12, hour: 10, minute: 0),
    DemoClock.iso(-6, hour: 15, minute: 30),
  ];
  final educational = _base(
    ref: 'CAM-AST-$y-000038',
    type: 'tulong',
    key: 'tulong_educational',
    status: 'Ready for Release',
    submitted: eduFiled,
    purpose: 'School expenses for my son, Grade 9',
    form: {
      'student_name': '${DemoIdentity.childFirstName} ${DemoIdentity.lastName}',
      'yearOrGradeLevel': 'Grade 9',
      'fatherOccupation': DemoIdentity.occupation,
    },
    requirements: [
      _req(1, 'Certificate of Enrollment', status: 'Approved', attachable: false, file: _file('certificate-of-enrollment.pdf', 128300, eduFiled)),
      _req(2, 'Valid Government-Issued ID', status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, eduFiled)),
      _req(3, 'Barangay Certificate of Indigency', status: 'Approved', attachable: false, file: _file('barangay-indigency.pdf', 151800, eduFiled)),
    ],
    history: [
      _step('Submitted', 'Initial Screening', DemoClock.iso(-14, hour: 9, minute: 10), 'Scholarship Coordinator'),
      _step('Initial Screening', 'Assessment', eduSteps[1], 'Scholarship Coordinator'),
      _step('Assessment', 'For Approval', DemoClock.iso(-9, hour: 11, minute: 0), 'Scholarship Coordinator'),
      _step('For Approval', 'Assistance Processing', eduSteps[2], 'Approving Officer'),
      _step('Assistance Processing', 'Ready for Release', eduReady, 'Disbursing Officer'),
    ],
  )
    ..['assistance'] = {
      'approved_amount': '3000.00',
      'released_amount': null,
      'release_reference': null,
      'released_at': null,
      'processing_kind': 'cash',
    }
    ..['pickup'] = {
      'office': 'Office of the Municipal Mayor',
      'office_hours': 'Mon-Fri, 8:00 AM - 5:00 PM',
      'office_hours_fil': 'Lunes-Biyernes, 8:00 AM - 5:00 PM',
      'ready_since': eduReady,
      'fee_due': null,
      'bring': ['valid_id', 'reference_number'],
    }
    ..['workflow'] = _workflow('tulong_educational', 3, doneAt: eduSteps);

  // 9. Financial Assistance (AICS): received.
  final finFiled = DemoClock.iso(-45, hour: 10, minute: 40);
  final finReleased = DemoClock.iso(-37, hour: 14, minute: 15);
  final financial = _base(
    ref: 'CAM-AST-$y-000021',
    type: 'tulong',
    key: 'tulong_financial',
    status: 'Completed',
    submitted: finFiled,
    purpose: 'Livelihood support: replacing farm tools damaged in the last typhoon',
    form: {},
    requirements: [
      _req(1, 'One (1) valid government-issued ID', status: 'Approved', attachable: false, file: _file('philsys-id-front.jpg', 412300, finFiled)),
      _req(2, 'Barangay Certificate of Indigency', status: 'Approved', attachable: false, file: _file('barangay-indigency.pdf', 151800, finFiled)),
      _req(3, 'Brief interview / social case study with the Municipal Social Welfare and Development Office', status: 'Approved', attachable: false),
    ],
    history: [
      _step('Submitted', 'Initial Screening', DemoClock.iso(-44, hour: 9, minute: 0), 'Social Welfare Officer'),
      _step('Initial Screening', 'Assessment', DemoClock.iso(-43, hour: 13, minute: 0), 'Social Welfare Officer'),
      _step('Assessment', 'For Approval', DemoClock.iso(-41, hour: 10, minute: 0), 'Social Welfare Officer'),
      _step('For Approval', 'Assistance Processing', DemoClock.iso(-40, hour: 16, minute: 0), 'Approving Officer'),
      _step('Assistance Processing', 'Ready for Release', DemoClock.iso(-38, hour: 9, minute: 0), 'Disbursing Officer'),
      _step('Ready for Release', 'Completed', finReleased, 'Disbursing Officer'),
    ],
  )
    ..['assistance'] = {
      'approved_amount': '2000.00',
      'released_amount': '2000.00',
      'release_reference': 'DV-$y-0021',
      'released_at': finReleased,
      'processing_kind': 'cash',
    }
    ..['workflow'] = _workflow('tulong_financial', 4, doneAt: [finFiled, DemoClock.iso(-43, hour: 13, minute: 0), DemoClock.iso(-40, hour: 16, minute: 0), finReleased]);

  final all = [clearance, residency, correction, business, liveBirth, medical, educational, indigency, rpt, financial, ..._pastRequests()];
  all.sort((a, b) => (b['submitted'] as String).compareTo(a['submitted'] as String));
  return all;
}

/// A reference numbered in the year the request was filed ([days] from
/// today).
String _refAt(String kind, int days, int seq) => 'CAM-$kind-${DemoClock.year(days)}-${seq.toString().padLeft(6, '0')}';

/// A document the office issued on a request (IssuanceService): valid for
/// [validDays] from [issuedDays] when it expires.
Map<String, dynamic> _issued(String control, String serial, int issuedDays, {int? validDays}) => {
  'control_number': control,
  'serial': serial,
  'verify_url': '${DemoIdentity.verifyBase}?code=$serial',
  'issued_on': DemoClock.ymd(issuedDays),
  'valid_until': validDays == null ? null : DemoClock.ymd(issuedDays + validDays),
  'expired': validDays != null && issuedDays + validDays < 0,
  'is_reprint': false,
  'reprint_number': 0,
  'revoked': false,
  'revoked_at': null,
  'revoked_reason': null,
  'has_scan': true,
  'scan_url': demoFileUrl(control),
};

/// A Dokyu request filed on day [filed], verified, approved, made ready and
/// released on the days after (each [steps] entry is a day offset from
/// [filed] and an hour): the shape every finished request has.
Map<String, dynamic> _releasedDoc({
  required String ref,
  required String key,
  required int filed,
  required int filedHour,
  required Object purpose,
  required Map<String, dynamic> form,
  required List<Map<String, dynamic>> Function(String filedAt) requirements,
  required String checker,
  required List<(int, int)> steps,
  required Map<String, dynamic> issued,
  num? fee,
  String? receipt,
}) {
  final filedAt = DemoClock.iso(filed, hour: filedHour, minute: 12);
  final at = [
    for (var i = 0; i < steps.length; i++)
      DemoClock.iso(filed + steps[i].$1, hour: steps[i].$2, minute: 5 + (i * 17 + steps[i].$1 * 13 + steps[i].$2 * 7) % 50),
  ];
  return _base(
    ref: ref,
    type: 'dokyu',
    key: key,
    status: 'Released',
    submitted: filedAt,
    purpose: purpose,
    form: form,
    requirements: requirements(filedAt),
    history: [
      _step('Submitted', 'Under Verification', at[0], checker),
      _step('Under Verification', 'Approved', at[1], checker),
      _step('Approved', 'Mark to Release', at[2], 'Records Officer'),
      _step('Mark to Release', 'Released', at[3], 'Records Officer'),
    ],
  )
    ..['payment'] = fee == null ? null : {'amount': fee, 'status': 'Approved', 'receipt_no': receipt}
    ..['issued_documents'] = [issued]
    ..['workflow'] = _workflow(key, 4, doneAt: [filedAt, at[0], at[1], at[3]]);
}

/// Requirement rows the office accepted: (label, file name, bytes); a null
/// file name is one done in person (an interview).
List<Map<String, dynamic>> Function(String) _accepted(List<(String, String?, int)> rows) => (filedAt) => [
  for (var i = 0; i < rows.length; i++)
    _req(
      i + 1,
      rows[i].$1,
      status: 'Approved',
      attachable: false,
      file: rows[i].$2 == null ? null : _file(rows[i].$2!, rows[i].$3, filedAt),
    ),
];

/// The resident's history before this month: about a year of documents and
/// assistance, mostly released, one cancelled and one not approved, each
/// with its fees, steps and issued papers.
List<Map<String, dynamic>> _pastRequests() {
  final name = DemoIdentity.fullName;
  const id = 'One (1) valid government-issued ID';
  const philsys = 'philsys-id-front.jpg';
  final son = '${DemoIdentity.childFirstName} ${DemoIdentity.lastName}';
  final daughter = '${DemoIdentity.secondChildFirstName} ${DemoIdentity.lastName}';
  final paper = <String, dynamic>{
    'requester_name': name,
    'age': _age(),
    'purok': _purokNo,
    'residency_type': 'permanent',
    'civil_status': DemoIdentity.civilStatus,
  };

  // Barangay Clearance for a construction job between planting seasons.
  final jobClearance = _releasedDoc(
    ref: _refAt('DOC', -48, 88),
    key: 'brgy_clearance',
    filed: -48,
    filedHour: 7,
    purpose: ['Local Employment'],
    form: paper,
    requirements: _accepted([(id, philsys, 412300), ('Proof of residency', 'electric-bill-september.jpg', 288700)]),
    checker: 'Barangay Secretary',
    steps: [(0, 10), (1, 9), (1, 15), (2, 9)],
    // Reprinted the next morning with the middle name corrected (support
    // ticket 0187).
    issued: {
      ..._issued('CAM-BC-${DemoClock.year(-46)}-000164', 'K3PD-8VNA-QX2M', -45, validDays: 180),
      'is_reprint': true,
      'reprint_number': 1,
    },
    fee: 50,
    receipt: 'OR-${DemoClock.year(-48)}-0041952',
  );

  // Certificate of Residency for a Postal ID application.
  final postalResidency = _releasedDoc(
    ref: _refAt('DOC', -60, 81),
    key: 'brgy_residency',
    filed: -60,
    filedHour: 13,
    purpose: ['Postal I.D'],
    form: paper,
    requirements: _accepted([
      (id, philsys, 412300),
      ('Barangay Clearance', 'barangay-clearance-old.pdf', 176200),
      ('Proof of residency (utility bill or lease contract)', 'water-bill-august.jpg', 241900),
    ]),
    checker: 'Barangay Secretary',
    steps: [(1, 9), (1, 14), (2, 10), (3, 8)],
    issued: _issued('CAM-CR-${DemoClock.year(-57)}-000203', 'R7WM-2HCT-9KBE', -57, validDays: 180),
    fee: 50,
    receipt: 'OR-${DemoClock.year(-60)}-0040311',
  );

  // Barangay Certification, cancelled: the Agriculture Office took the
  // resident's RSBSA registration instead.
  final certFiled = DemoClock.iso(-71, hour: 15, minute: 26);
  final cancelledCert = _base(
    ref: _refAt('DOC', -71, 72),
    type: 'dokyu',
    key: 'brgy_cert_general',
    status: 'Cancelled',
    submitted: certFiled,
    purpose: "Requirement for the fuel subsidy for farmers' hand tractors",
    form: {'subject_name': name, 'age': _age(), 'purok': _purokNo, 'civil_status': DemoIdentity.civilStatus},
    requirements: [
      _req(1, id, status: 'Pending Review', attachable: false, file: _file(philsys, 412300, certFiled)),
    ],
    history: [
      _step('Submitted', 'Under Verification', DemoClock.iso(-70, hour: 9, minute: 20), 'Barangay Secretary'),
      _step('Under Verification', 'Cancelled', DemoClock.iso(-70, hour: 14, minute: 45), 'Barangay Secretary'),
    ],
  )
    ..['decision_remarks'] =
        'Cancelled at your request: the Municipal Agriculture Office accepted your RSBSA registration for the fuel subsidy, '
        'so this certification is no longer needed. No fee was charged.'
    ..['workflow'] = _workflow('brgy_cert_general', 2, doneAt: [certFiled, DemoClock.iso(-70, hour: 9, minute: 20)], stopped: true);

  // Certified copy of the marriage certificate, for the SSS.
  final marriage = _releasedDoc(
    ref: _refAt('DOC', -90, 63),
    key: 'mcro_marriage',
    filed: -90,
    filedHour: 8,
    purpose: 'SSS requirement: naming my wife as my beneficiary',
    form: {
      'requester_name': name,
      'relationship': 'Husband',
      'husband_name': name,
      'wife_name': 'Maria Reyes Gonzales',
      'date_of_marriage': '2010-05-22',
      'place_of_marriage': 'Camalig, Albay',
      'number_of_copies': '1',
    },
    requirements: _accepted([
      (id, philsys, 412300),
      ('Details of the record being requested (names of husband and wife, date of marriage)', 'marriage-record-details.pdf', 58100),
    ]),
    checker: 'Civil Registry Clerk',
    steps: [(1, 10), (2, 15), (3, 9), (4, 14)],
    issued: _issued('CAM-MC-${DemoClock.year(-86)}-000058', 'M4QX-7LRD-2PNA', -86),
    fee: 155,
    receipt: 'OR-${DemoClock.year(-90)}-0037104',
  );

  // Certified copy of the daughter's birth certificate, for school.
  final daughterBirth = _releasedDoc(
    ref: _refAt('DOC', -101, 57),
    key: 'mcro_live_birth',
    filed: -101,
    filedHour: 9,
    purpose: "School enrollment requirement for my daughter (Grade 2)",
    form: {
      'requester_name': name,
      'requester_relationship': 'Father',
      'relationship': 'Father',
      'child_name': daughter,
      'subject_name': daughter,
      'sex': 'Female',
      'date_of_birth': DemoIdentity.secondChildBirthdate,
      'place_of_birth': 'Camalig, Albay',
      'mother_maiden_name': 'Maria Reyes Gonzales',
      'mother_citizenship': 'Filipino',
      'father_name': name,
      'father_citizenship': 'Filipino',
      'number_of_copies': '1',
    },
    requirements: _accepted([
      (id, philsys, 412300),
      ('Details of the record being requested', 'birth-record-details-angela.pdf', 61800),
    ]),
    checker: 'Civil Registry Clerk',
    steps: [(1, 11), (2, 10), (4, 15), (6, 9)],
    issued: _issued('CAM-LB-${DemoClock.year(-95)}-000412', 'B9KD-3TXW-6MQE', -95),
    fee: 155,
    receipt: 'OR-${DemoClock.year(-101)}-0035880',
  );

  // Barangay Certification for the Municipality's seed and fertilizer assistance.
  final farmInputsCert = _releasedDoc(
    ref: _refAt('DOC', -152, 40),
    key: 'brgy_cert_general',
    filed: -152,
    filedHour: 14,
    purpose: "Requirement for the Municipal Agriculture Office's seed and fertilizer assistance for registered farmers",
    form: {'subject_name': name, 'age': _age(), 'purok': _purokNo, 'civil_status': DemoIdentity.civilStatus},
    requirements: _accepted([(id, philsys, 412300)]),
    checker: 'Barangay Secretary',
    steps: [(1, 8), (1, 13), (1, 16), (2, 9)],
    issued: _issued('CAM-BCT-${DemoClock.year(-150)}-000097', 'G2NV-8RKA-5WTD', -150, validDays: 90),
    fee: 50,
    receipt: 'OR-${DemoClock.year(-152)}-0029417',
  );

  // Barangay indigency, for the burial assistance (below).
  final burialIndigency = _releasedDoc(
    ref: _refAt('DOC', -208, 22),
    key: 'brgy_indigency',
    filed: -208,
    filedHour: 8,
    purpose: ['Burial Assistance'],
    form: paper,
    requirements: _accepted([
      (id, philsys, 412300),
      ('Barangay Certification of Indigency', 'barangay-certification-indigency.pdf', 149300),
      ('Brief interview / case assessment with the Municipal Social Welfare and Development Office', null, 0),
    ]),
    checker: 'Barangay Secretary',
    steps: [(0, 13), (1, 10), (1, 15), (2, 8)],
    issued: _issued('CAM-BI-${DemoClock.year(-206)}-000031', 'H6TA-4PQZ-8NVC', -206, validDays: 90),
  );

  // Cedula for the year: assessed on the resident's income, paid and
  // released the same morning.
  final cedulaFiled = DemoClock.year(-300);
  final cedula = _releasedDoc(
    ref: _refAt('DOC', -300, 6),
    key: 'dokyu_cedula',
    filed: -300,
    filedHour: 8,
    purpose: 'Community tax certificate for the year',
    form: {
      'full_name': name,
      'address': DemoIdentity.address,
      'citizenship': 'Filipino',
      'civil_status': DemoIdentity.civilStatus,
      'occupation': DemoIdentity.occupation,
      'employer_or_business': 'Self-employed (farming)',
      'annual_income': '₱120,000.00',
      'or_number': 'OR-$cedulaFiled-0002186',
      'amount_paid': '₱125.00',
    },
    requirements: _accepted([
      (id, philsys, 412300),
      ('Proof of income or Certificate of Employment (if applicable)', 'income-declaration.pdf', 72400),
    ]),
    checker: 'Revenue Collection Clerk',
    steps: [(0, 8), (0, 9), (0, 10), (0, 10)],
    issued: _issued('CTC-$cedulaFiled-01842377', 'C5RW-9DKM-3HXA', -300),
    fee: 125,
    receipt: 'OR-$cedulaFiled-0002186',
  );

  // Last year's Barangay Business Clearance for the pinangat stall.
  const lastYear = -357;
  final oldBusiness = _releasedDoc(
    ref: _refAt('DOC', lastYear, DemoClock.year(lastYear) == DemoClock.now.year ? 2 : 486),
    key: 'brgy_business_clearance',
    filed: lastYear,
    filedHour: 9,
    purpose: 'Renewal of the stall permit at the Camalig public market',
    form: {
      'applicant_name': name,
      'age': '${int.parse(_age()) - 1}',
      'purok': _purokNo,
      'business_type': 'retail of pinangat and native delicacies',
      'years_operating': '3',
      'capital_figures': '₱12,000.00',
      'capital_words': 'Twelve Thousand Pesos',
    },
    requirements: _accepted([
      (id, philsys, 412300),
      ('Proof of business location (lease contract or land title)', 'market-stall-lease.pdf', 233600),
    ]),
    checker: 'Barangay Secretary',
    steps: [(1, 10), (2, 11), (2, 15), (3, 9)],
    issued: _issued('CAM-BBC-${DemoClock.year(lastYear + 3)}-000221', 'Z8LC-5MRQ-1VPW', lastYear + 3, validDays: 365),
    fee: 100,
    receipt: 'OR-${DemoClock.year(lastYear)}-0098815',
  );

  // Medical Assistance for the son's pneumonia admission: released.
  final medFiled = DemoClock.iso(-272, hour: 8, minute: 4);
  final medReleased = DemoClock.iso(-264, hour: 10, minute: 40);
  final sonMedical = _base(
    ref: _refAt('AST', -272, 5),
    type: 'tulong',
    key: 'tulong_medical',
    status: 'Completed',
    submitted: medFiled,
    purpose: "Hospital bill after my son's four-day admission for pneumonia",
    form: {'patient_name': son, 'relationship_to_patient': 'Father'},
    requirements: _accepted([
      (id, philsys, 412300),
      ("Medical Abstract or Doctor's prescription", 'medical-abstract-jose.pdf', 301200),
      ('Hospital bill or Statement of Account', 'statement-of-account-jose.jpg', 488000),
      ('Barangay Certificate of Indigency', 'barangay-indigency-feb.pdf', 150700),
    ])(medFiled),
    history: [
      _step('Submitted', 'Initial Screening', DemoClock.iso(-271, hour: 9, minute: 15), 'Social Welfare Officer'),
      _step('Initial Screening', 'Assessment', DemoClock.iso(-270, hour: 10, minute: 30), 'Social Welfare Officer'),
      _step('Assessment', 'For Approval', DemoClock.iso(-269, hour: 14, minute: 0), 'Social Welfare Officer'),
      _step('For Approval', 'Assistance Processing', DemoClock.iso(-268, hour: 11, minute: 20), 'Approving Officer'),
      _step('Assistance Processing', 'Ready for Release', DemoClock.iso(-266, hour: 9, minute: 0), 'Disbursing Officer'),
      _step('Ready for Release', 'Completed', medReleased, 'Disbursing Officer'),
    ],
  )
    ..['assistance'] = {
      'approved_amount': '2500.00',
      'released_amount': '2500.00',
      'release_reference': 'DV-${DemoClock.year(-264)}-0005',
      'released_at': medReleased,
      'processing_kind': 'cash',
    }
    ..['workflow'] = _workflow('tulong_medical', 4, doneAt: [medFiled, DemoClock.iso(-270, hour: 10, minute: 30), DemoClock.iso(-268, hour: 11, minute: 20), medReleased]);

  // Educational Assistance, first try: filed after the deadline.
  final eduFiled = DemoClock.iso(-236, hour: 19, minute: 48);
  final eduRejected = DemoClock.iso(-228, hour: 10, minute: 10);
  final lateEducational = _base(
    ref: _refAt('AST', -236, 9),
    type: 'tulong',
    key: 'tulong_educational',
    status: 'Rejected',
    submitted: eduFiled,
    purpose: 'School expenses for my son, Grade 8',
    form: {'student_name': son, 'yearOrGradeLevel': 'Grade 8', 'fatherOccupation': DemoIdentity.occupation},
    requirements: _accepted([
      ('Certificate of Enrollment', 'certificate-of-enrollment-g8.pdf', 121700),
      ('Valid Government-Issued ID', philsys, 412300),
      ('Barangay Certificate of Indigency', 'barangay-indigency-feb.pdf', 150700),
    ])(eduFiled),
    history: [
      _step('Submitted', 'Initial Screening', DemoClock.iso(-233, hour: 9, minute: 40), 'Scholarship Coordinator'),
      _step('Initial Screening', 'Rejected', eduRejected, 'Scholarship Coordinator'),
    ],
  )
    ..['decision_remarks'] =
        'Your application arrived after this round had closed, so the committee could not include it. Please apply '
        'again when the next round opens; it will be announced in Balita.'
    ..['workflow'] = _workflow('tulong_educational', 1, doneAt: [eduFiled], stopped: true);

  // Burial Assistance for the resident's late father: released.
  final burialFiled = DemoClock.iso(-205, hour: 9, minute: 22);
  final burialReleased = DemoClock.iso(-199, hour: 14, minute: 5);
  final burial = _base(
    ref: _refAt('AST', -205, 11),
    type: 'tulong',
    key: 'tulong_burial',
    status: 'Completed',
    submitted: burialFiled,
    purpose: 'Funeral expenses of my father',
    form: {
      'deceased_name': 'Rogelio Mercado Dela Cruz',
      'relationship_to_deceased': 'Son',
      'date_of_death': DemoClock.ymd(-210),
      'claimant_name': name,
    },
    requirements: _accepted([
      ('Death Certificate', 'death-certificate.pdf', 204500),
      ('Valid ID of claimant', philsys, 412300),
      ('Proof of relationship to the deceased', 'psa-birth-certificate-juan.pdf', 315392),
      ('Barangay Certificate of Indigency', 'barangay-indigency-burial.pdf', 149300),
    ])(burialFiled),
    history: [
      _step('Submitted', 'Initial Screening', DemoClock.iso(-205, hour: 13, minute: 30), 'Social Welfare Officer'),
      _step('Initial Screening', 'Assessment', DemoClock.iso(-204, hour: 9, minute: 10), 'Social Welfare Officer'),
      _step('Assessment', 'For Approval', DemoClock.iso(-203, hour: 11, minute: 0), 'Social Welfare Officer'),
      _step('For Approval', 'Assistance Processing', DemoClock.iso(-202, hour: 15, minute: 25), 'Approving Officer'),
      _step('Assistance Processing', 'Ready for Release', DemoClock.iso(-200, hour: 9, minute: 0), 'Disbursing Officer'),
      _step('Ready for Release', 'Completed', burialReleased, 'Disbursing Officer'),
    ],
  )
    ..['assistance'] = {
      'approved_amount': '5000.00',
      'released_amount': '5000.00',
      'release_reference': 'DV-${DemoClock.year(-199)}-0011',
      'released_at': burialReleased,
      'processing_kind': 'cash',
    }
    ..['workflow'] = _workflow('tulong_burial', 4, doneAt: [burialFiled, DemoClock.iso(-204, hour: 9, minute: 10), DemoClock.iso(-202, hour: 15, minute: 25), burialReleased]);

  return [
    jobClearance,
    postalResidency,
    cancelledCert,
    marriage,
    daughterBirth,
    farmInputsCert,
    burialIndigency,
    cedula,
    oldBusiness,
    sonMedical,
    lateEducational,
    burial,
  ];
}

/// A detail as the server sends it: the stored request plus what follows
/// from it (the required documents still missing).
Map<String, dynamic> _detailOf(Map<String, dynamic> r) => {
  ...r,
  'missing_required': [
    for (final q in r['requirements'] as List)
      if ((q as Map)['file'] == null && q['attachable'] == true) {'key': q['key'], 'label': q['label']},
  ],
};

/// The list row (CitizenRequestController::index()).
Map<String, dynamic> _summaryOf(Map<String, dynamic> r) => {
  'ref': r['ref'],
  'type': r['type'],
  'service': r['service'],
  'service_key': r['service_key'],
  'status': r['status'],
  'submitted': r['submitted'],
  'office': r['office'],
  'purpose': r['purpose'],
};

DemoReply _listRequests() {
  final rows = [for (final r in _requests) _summaryOf(r)];
  return DemoReply(rows, meta: _onePage(rows.length));
}

DemoReply _requestDetail(String ref) {
  final r = _find(ref);
  return r == null ? _notFound() : DemoReply(_detailOf(r));
}

// ---------------------------------------------------------------------------
// Writes on requests
// ---------------------------------------------------------------------------

/// POST /citizen/requests: service_key + form_data (+ fee_inputs, client_uuid).
DemoReply _fileRequest(Map<String, dynamic> body) {
  final uuid = body['client_uuid']?.toString();
  if (uuid != null && _filedByUuid.containsKey(uuid)) {
    final again = _find(_filedByUuid[uuid]!);
    if (again != null) return DemoReply(_detailOf(again));
  }

  final key = body['service_key']?.toString() ?? '';
  final service = _service(key);
  if (service == null) {
    return const DemoReply.error(
      422,
      code: 'VALIDATION_ERROR',
      en: 'This service is not offered. Please choose another.',
      fil: 'Hindi inaalok ang serbisyong ito. Pumili ng iba.',
    );
  }
  final inputs = _feeInputs[service.item.key] ?? const <String>[];
  final given = body['fee_inputs'] is Map ? body['fee_inputs'] as Map : const {};
  if (inputs.any((name) => given[name] == null)) {
    return const DemoReply.error(
      422,
      code: 'VALIDATION_ERROR',
      en: 'Please enter the amount the fee is computed from.',
      fil: 'Ilagay ang halagang batayan ng bayad.',
    );
  }

  final form = body['form_data'] is Map ? Map<String, dynamic>.from(body['form_data'] as Map) : <String, dynamic>{};
  final purpose = form['purpose'] ?? '';
  final isTulong = service.type == 'tulong';
  final ref = isTulong ? 'CAM-AST-${_year()}-${(_nextAst++).toString().padLeft(6, '0')}' : 'CAM-DOC-${_year()}-${(_nextDoc++).toString().padLeft(6, '0')}';
  final now = DemoClock.minutesAgo(0);
  final fee = _flatFee(service.item.fee);

  final request = _base(
    ref: ref,
    type: service.type,
    key: key,
    status: 'Submitted',
    submitted: now,
    purpose: purpose is List || purpose is String ? purpose : '$purpose',
    form: form,
    requirements: [
      for (var i = 0; i < service.item.requirements.length; i++) _req(i + 1, service.item.requirements[i]),
    ],
    history: [],
  )
    ..['form_data'] = {..._applicant(), ...form}
    ..['can_withdraw'] = isTulong
    ..['payment'] = fee == null || fee <= 0 ? null : {'amount': fee, 'status': 'Pending Review', 'receipt_no': null};

  _requests.insert(0, request);
  if (uuid != null) _filedByUuid[uuid] = ref;
  return DemoReply(_detailOf(request));
}

/// The statuses at which a document can still be attached.
const _openForFiles = {
  'Submitted',
  'Under Verification',
  'Under Review',
  'Resubmitted',
  'Initial Screening',
  'Needs Requirements',
  'Assessment',
};

/// POST .../requirements/{key}/attach and .../replace. A multipart upload
/// arrives with no body, so the file is named after the requirement; an
/// attach by reference carries `papeles_id`.
DemoReply _attachFile(String ref, String key, Map<String, dynamic>? body, {required bool replace}) {
  final r = _find(ref);
  if (r == null) return _notFound();
  final rows = (r['requirements'] as List).cast<Map<String, dynamic>>();
  final row = rows.where((q) => q['key'] == key).firstOrNull;
  if (row == null) return _notFound();
  if (!_openForFiles.contains(r['status'])) {
    return const DemoReply.error(
      409,
      code: 'REQUEST_CLOSED',
      en: 'This request no longer takes documents.',
      fil: 'Hindi na tumatanggap ng dokumento ang hiling na ito.',
    );
  }

  final flags = (r['needs_correction'] as List).cast<Map<String, dynamic>>();
  final flag = flags.where((f) => f['key'] == key).firstOrNull;
  if (replace && (flag == null || row['replaceable'] != true)) {
    return const DemoReply.error(
      409,
      code: 'NOT_FLAGGED',
      en: 'The office has not asked for this document again.',
      fil: 'Hindi hiniling muli ng opisina ang dokumentong ito.',
    );
  }
  if (!replace && row['attachable'] != true) {
    return const DemoReply.error(
      409,
      code: 'REQUIREMENT_DECIDED',
      en: 'The office has already decided on this document.',
      fil: 'Napagpasyahan na ng opisina ang dokumentong ito.',
    );
  }

  final slug = (row['label'] as String).toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');
  final short = slug.length > 32 ? slug.substring(0, 32) : slug;
  final name = body?['papeles_id'] != null ? '$short-from-papeles.pdf' : '$short.jpg';

  final old = row['file'];
  if (old is Map<String, dynamic>) {
    _replacedFiles.add({'ref': ref, 'type': r['type'], 'service': r['service'], 'requirement': row['label'], 'current': false, 'file': old});
  }
  row['file'] = _file(name, 256000, DemoClock.minutesAgo(0));

  if (replace) {
    row
      ..['status'] = 'Resubmitted'
      ..['replaceable'] = false
      ..['reason'] = null
      ..['remarks'] = null;
    flag!['resolved'] = true;
  }
  final missing = rows.any((q) => q['file'] == null && q['attachable'] == true);
  r['can_resubmit'] = flags.isNotEmpty && flags.every((f) => f['resolved'] == true) && !missing;
  return DemoReply(_detailOf(r));
}

/// POST /citizen/requests/{ref}/resubmit: only once every flagged document
/// is replaced (RequestLifecycle::citizenResubmit()).
DemoReply _resubmit(String ref) {
  final r = _find(ref);
  if (r == null) return _notFound();
  if (r['can_resubmit'] != true) {
    return const DemoReply.error(
      409,
      code: 'NOT_READY',
      en: 'Replace every document the office flagged before resubmitting.',
      fil: 'Palitan muna ang lahat ng dokumentong minarkahan ng opisina bago muling isumite.',
    );
  }
  final from = r['status'] as String;
  final to = r['type'] == 'tulong' ? 'Initial Screening' : 'Resubmitted';
  (r['history'] as List).add(_step(from, to, DemoClock.minutesAgo(0), 'Citizen', trigger: 'citizen_resubmit'));
  r
    ..['status'] = to
    ..['needs_correction'] = <Map<String, dynamic>>[]
    ..['decision_remarks'] = null
    ..['can_resubmit'] = false;
  return DemoReply(_detailOf(r));
}

/// POST /citizen/requests/{ref}/withdraw: a Tulong case the office has not
/// recommended yet becomes Cancelled (TulongCaseLifecycle::withdraw()).
DemoReply _withdraw(String ref, Map<String, dynamic>? body) {
  final r = _find(ref);
  if (r == null) return _notFound();
  if (r['can_withdraw'] != true) {
    return const DemoReply.error(
      409,
      code: 'NOT_WITHDRAWABLE',
      en: 'This request can no longer be withdrawn.',
      fil: 'Hindi na maaaring bawiin ang hiling na ito.',
    );
  }
  final reason = body?['reason']?.toString().trim();
  (r['history'] as List).add(_step(r['status'] as String, 'Cancelled', DemoClock.minutesAgo(0), 'Citizen', trigger: 'citizen_withdraw'));
  r
    ..['status'] = 'Cancelled'
    ..['can_withdraw'] = false
    ..['decision_remarks'] = reason == null || reason.isEmpty ? null : reason
    ..['workflow'] = (r['workflow'] == null ? null : {...r['workflow'] as Map<String, dynamic>, 'current': null, 'stopped': true});
  for (final q in (r['requirements'] as List).cast<Map<String, dynamic>>()) {
    q['attachable'] = false;
  }
  return DemoReply(_detailOf(r));
}

// ---------------------------------------------------------------------------
// GET /citizen/uploads — every file attached to a request
// ---------------------------------------------------------------------------

List<Map<String, dynamic>> _uploads() {
  final rows = <Map<String, dynamic>>[
    for (final r in _requests)
      for (final q in (r['requirements'] as List).cast<Map<String, dynamic>>())
        if (q['file'] != null)
          {'ref': r['ref'], 'type': r['type'], 'service': r['service'], 'requirement': q['label'], 'current': true, 'file': q['file']},
    ..._replacedFiles,
  ];
  rows.sort((a, b) => ((b['file'] as Map)['uploaded_at'] as String).compareTo((a['file'] as Map)['uploaded_at'] as String));
  return rows;
}

// ---------------------------------------------------------------------------
// Appointments (AppointmentsController)
// ---------------------------------------------------------------------------

final List<Map<String, dynamic>> _schedules = [
  {
    'id': 1,
    'place': 'Office of the Municipal Civil Registrar',
    'label': 'Civil registry filing and claiming',
    'service': null,
    'service_key': null,
    'office': 'Office of the Municipal Civil Registrar',
    'weekdays': [1, 2, 3, 4, 5],
    'start_time': '08:00',
    'end_time': '17:00',
    'location': 'Ground floor, ${DemoIdentity.cityHall}',
    'notes': 'Bring a valid ID and your reference number.',
    'book_days_ahead': 30,
  },
  {
    'id': 2,
    'place': 'Municipal Social Welfare and Development Office',
    'label': 'Assistance interviews and releases',
    'service': null,
    'service_key': null,
    'office': 'Municipal Social Welfare and Development Office',
    'weekdays': [1, 2, 3, 4, 5],
    'start_time': '08:00',
    'end_time': '12:00',
    'location': 'Second floor, ${DemoIdentity.cityHall}',
    'notes': 'Interviews are in the morning only.',
    'book_days_ahead': 14,
  },
  {
    'id': 3,
    'place': 'Barangay ${DemoIdentity.barangay} Hall',
    'label': 'Barangay certificates and clearances',
    'service': null,
    'service_key': null,
    'office': 'Barangay Hall',
    'weekdays': [1, 3, 5],
    'start_time': '08:00',
    'end_time': '12:00',
    'location': 'Barangay ${DemoIdentity.barangay}, Camalig, Albay',
    'notes': null,
    'book_days_ahead': 14,
  },
  {
    'id': 4,
    'place': 'Office of the Municipal Mayor',
    'label': 'Educational assistance payout',
    'service': 'Educational Assistance',
    'service_key': 'tulong_educational',
    'office': 'Office of the Municipal Mayor',
    'weekdays': [2, 4],
    'start_time': '13:00',
    'end_time': '16:00',
    'location': 'Mayor\'s Office lobby, ${DemoIdentity.cityHall}',
    'notes': 'The student or a parent may claim; bring the student\'s school ID.',
    'book_days_ahead': 21,
  },
  {
    'id': 5,
    'place': "Treasurer's Office",
    'label': 'Tax payments, cedula and clearances',
    'service': null,
    'service_key': null,
    'office': "Treasurer's Office",
    'weekdays': [1, 2, 3, 4, 5],
    'start_time': '08:00',
    'end_time': '17:00',
    'location': 'Ground floor, ${DemoIdentity.cityHall}',
    'notes': null,
    'book_days_ahead': 30,
  },
];

Map<String, dynamic>? _scheduleById(int? id) => _schedules.where((s) => s['id'] == id).firstOrNull;

String _hhmm(int minutes) => '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

int _minutes(String hhmm) {
  final parts = hhmm.split(':');
  return (int.tryParse(parts.first) ?? 0) * 60 + (parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0);
}

String _ymdOf(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The day's 30-minute slots, lunch hour left out; today's past ones too.
List<Map<String, dynamic>> _slotsFor(Map<String, dynamic> schedule, DateTime day) {
  final start = _minutes(schedule['start_time'] as String);
  final end = _minutes(schedule['end_time'] as String);
  final now = DemoClock.now;
  final today = DateTime(now.year, now.month, now.day);
  final date = _ymdOf(day);
  return [
    for (var t = start; t + 30 <= end; t += 30)
      if (!(t >= 12 * 60 && t < 13 * 60) && !(day == today && t <= now.hour * 60 + now.minute))
        {
          'start': _hhmm(t),
          'end': _hhmm(t + 30),
          // Three places a slot, some already taken by other residents.
          'left': (3 -
                  (day.day + t ~/ 30) % 3 -
                  _appointments
                      .where((a) => a['schedule_id'] == schedule['id'] && a['date'] == date && a['start_time'] == _hhmm(t) && a['status'] != 'Cancelled')
                      .length)
              .clamp(0, 3),
        },
  ];
}

DateTime _day(String? ymd, DateTime fallback) {
  final d = ymd == null ? null : DateTime.tryParse(ymd);
  return d == null ? fallback : DateTime(d.year, d.month, d.day);
}

DemoReply _availability(int? id, Map<String, String> query) {
  final schedule = _scheduleById(id);
  if (schedule == null) return _notFound();
  final ahead = schedule['book_days_ahead'] as int;
  final first = _day(query['from'], DemoClock.day(0));
  var last = _day(query['to'], DemoClock.day(14));
  if (last.isAfter(DemoClock.day(ahead))) last = DemoClock.day(ahead);
  final open = (schedule['weekdays'] as List).cast<int>();
  final days = <Map<String, dynamic>>[];
  for (var d = first; !d.isAfter(last); d = DateTime(d.year, d.month, d.day + 1)) {
    days.add({
      'date': _ymdOf(d),
      'closed': open.contains(d.weekday) ? null : 'The office does not take appointments on this day.',
      'slots': open.contains(d.weekday) ? _slotsFor(schedule, d) : const <Map<String, dynamic>>[],
    });
  }
  return DemoReply({'schedule_id': id, 'days': days});
}

const _weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _monthNames = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _clock12(String hhmm) {
  final m = _minutes(hhmm);
  final h = m ~/ 60;
  return '${h % 12 == 0 ? 12 : h % 12}:${(m % 60).toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
}

/// "Thu, 4 Dec 2026, 9:00 AM - 9:30 AM", the server's own wording.
String _when(DateTime d, String start, String end) =>
    '${_weekdayNames[d.weekday - 1]}, ${d.day} ${_monthNames[d.month - 1]} ${d.year}, ${_clock12(start)} - ${_clock12(end)}';

/// The first day on or after [days] from today that [weekdays] includes.
DateTime _nextOpen(int days, List<int> weekdays) {
  var d = DemoClock.day(days);
  while (!weekdays.contains(d.weekday)) {
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return d;
}

/// One appointment row; past ones are history and cannot be cancelled.
Map<String, dynamic> _appointment({
  required String ref,
  required String status,
  required Map<String, dynamic> schedule,
  required DateTime date,
  required String start,
  required String purpose,
  String? service,
  String? requestRef,
  String? cancelReason,
  String? cancelledBy,
}) {
  final end = _hhmm(_minutes(start) + 30);
  final upcoming = (status == 'Booked' || status == 'Confirmed') && !date.isBefore(DemoClock.day(0));
  return {
    'ref': ref,
    'status': status,
    'date': _ymdOf(date),
    'start_time': start,
    'end_time': end,
    'when': _when(date, start, end),
    'schedule_id': schedule['id'],
    'place': schedule['place'],
    'office': schedule['office'],
    'schedule': schedule['label'],
    'location': schedule['location'],
    'service': service,
    'request_ref': requestRef,
    'purpose': purpose,
    'cancel_reason': cancelReason,
    'cancelled_by': cancelledBy,
    'can_cancel': upcoming,
  };
}

List<Map<String, dynamic>>? _appointmentsSeed;

List<Map<String, dynamic>> get _appointments => _appointmentsSeed ??= () {
  final y = _year();
  final mcro = _schedules[0];
  final barangay = _schedules[2];
  final mayor = _schedules[3];
  return [
    _appointment(
      ref: 'APT-$y-000214',
      status: 'Confirmed',
      schedule: mcro,
      date: _nextOpen(2, (mcro['weekdays'] as List).cast<int>()),
      start: '09:00',
      purpose: 'Claim the certified copy of my son\'s birth certificate',
      service: 'Certificate of Live Birth (Certified Copy)',
      requestRef: 'CAM-DOC-$y-000118',
    ),
    _appointment(
      ref: 'APT-$y-000209',
      status: 'Booked',
      schedule: mayor,
      date: _nextOpen(4, (mayor['weekdays'] as List).cast<int>()),
      start: '13:30',
      purpose: 'Claim the educational assistance for my son',
      service: 'Educational Assistance',
      requestRef: 'CAM-AST-$y-000038',
    ),
    _appointment(
      ref: 'APT-$y-000188',
      status: 'Cancelled',
      schedule: barangay,
      date: _prevOpen(-9, barangay),
      start: '10:00',
      purpose: 'Ask what to bring for the renewal of our stall\'s business clearance',
      cancelReason: 'Was at the farm that day.',
      cancelledBy: 'resident',
    ),
    _appointment(
      ref: 'APT-$y-000171',
      status: 'Completed',
      schedule: barangay,
      date: _prevOpen(-18, barangay),
      start: '08:30',
      purpose: 'Claim my Certificate of Indigency',
      service: 'Certificate of Indigency',
      requestRef: 'CAM-DOC-$y-000102',
    ),
    ..._pastAppointments(),
  ];
}();

/// The last day on or before [days] from today that [schedule] is open.
DateTime _prevOpen(int days, Map<String, dynamic> schedule) {
  final open = (schedule['weekdays'] as List).cast<int>();
  var d = DemoClock.day(days);
  while (!open.contains(d.weekday)) {
    d = DateTime(d.year, d.month, d.day - 1);
  }
  return d;
}

/// Visits from earlier in the year: claims, interviews and one missed.
List<Map<String, dynamic>> _pastAppointments() {
  final mcro = _schedules[0];
  final mswdo = _schedules[1];
  final barangay = _schedules[2];
  String apt(int days, int seq) => 'APT-${DemoClock.year(days)}-${seq.toString().padLeft(6, '0')}';
  return [
    _appointment(
      ref: apt(-46, 147),
      status: 'Completed',
      schedule: barangay,
      date: _prevOpen(-46, barangay),
      start: '09:30',
      purpose: 'Claim my Barangay Clearance',
      service: 'Barangay Clearance',
      requestRef: _refAt('DOC', -48, 88),
    ),
    _appointment(
      ref: apt(-43, 152),
      status: 'Completed',
      schedule: mswdo,
      date: _prevOpen(-43, mswdo),
      start: '08:30',
      purpose: 'Interview for my financial assistance',
      service: 'Financial Assistance (AICS)',
      requestRef: 'CAM-AST-${_year()}-000021',
    ),
    _appointment(
      ref: apt(-95, 109),
      status: 'Completed',
      schedule: mcro,
      date: _prevOpen(-95, mcro),
      start: '14:00',
      purpose: "Claim the certified copy of my daughter's birth certificate",
      service: 'Certificate of Live Birth (Certified Copy)',
      requestRef: _refAt('DOC', -101, 57),
    ),
    _appointment(
      ref: apt(-87, 118),
      status: 'No Show',
      schedule: mcro,
      date: _prevOpen(-87, mcro),
      start: '10:30',
      purpose: 'Claim the certified copy of our marriage certificate',
      service: 'Certified Copy of Marriage Certificate',
      requestRef: _refAt('DOC', -90, 63),
    ),
    _appointment(
      ref: apt(-203, 51),
      status: 'Completed',
      schedule: mswdo,
      date: _prevOpen(-203, mswdo),
      start: '09:00',
      purpose: 'Interview for the burial assistance for my father',
      service: 'Burial Assistance (AICS)',
      requestRef: _refAt('AST', -205, 11),
    ),
    _appointment(
      ref: apt(-270, 24),
      status: 'Completed',
      schedule: mswdo,
      date: _prevOpen(-270, mswdo),
      start: '10:00',
      purpose: "Assessment for my son's medical assistance",
      service: 'Medical Assistance (AICS)',
      requestRef: _refAt('AST', -272, 5),
    ),
  ];
}

int _nextAppointment = 215;

DemoReply _book(Map<String, dynamic> body) {
  final schedule = _scheduleById(int.tryParse('${body['schedule_id']}'));
  final date = DateTime.tryParse('${body['date']}');
  final start = body['start_time']?.toString() ?? '';
  final purpose = body['purpose']?.toString().trim() ?? '';
  final requestRef = body['request_ref']?.toString();
  if (schedule == null || date == null || purpose.isEmpty) {
    return const DemoReply.error(
      422,
      code: 'VALIDATION_ERROR',
      en: 'Please choose a time and say what the visit is for.',
      fil: 'Pumili ng oras at sabihin kung para saan ang pagbisita.',
    );
  }
  final day = DateTime(date.year, date.month, date.day);
  final ahead = schedule['book_days_ahead'] as int;
  final offered = !day.isBefore(DemoClock.day(0)) &&
      !day.isAfter(DemoClock.day(ahead)) &&
      (schedule['weekdays'] as List).contains(day.weekday) &&
      _slotsFor(schedule, day).any((s) => s['start'] == start);
  if (!offered) {
    return const DemoReply.error(
      422,
      code: 'SLOT_NOT_OFFERED',
      en: 'That time is no longer open for booking. Please choose another.',
      fil: 'Hindi na bukas ang oras na iyan. Pumili ng iba.',
    );
  }
  final slot = _slotsFor(schedule, day).firstWhere((s) => s['start'] == start);
  final ymd = _ymdOf(day);
  final mine = _appointments.where((a) => a['status'] == 'Booked' || a['status'] == 'Confirmed').toList();
  if (mine.any((a) => a['schedule_id'] == schedule['id'] && a['date'] == ymd && a['start_time'] == start)) {
    return const DemoReply.error(409, code: 'ALREADY_BOOKED', en: 'You already have this time booked.', fil: 'Naka-book ka na sa oras na ito.');
  }
  if ((slot['left'] as int) <= 0) {
    return const DemoReply.error(409, code: 'SLOT_FULL', en: 'That time was just taken. Please choose another time.', fil: 'Nakuha na ang oras na iyan. Pumili ng iba.');
  }
  if (mine.where((a) => a['can_cancel'] == true).length >= 3) {
    return const DemoReply.error(
      422,
      code: 'TOO_MANY_APPOINTMENTS',
      en: 'You can hold up to three upcoming appointments. Cancel one first.',
      fil: 'Hanggang tatlong paparating na appointment lamang. Kanselahin muna ang isa.',
    );
  }
  Map<String, dynamic>? request;
  if (requestRef != null && requestRef.isNotEmpty) {
    request = _find(requestRef);
    if (request == null) {
      return const DemoReply.error(422, code: 'NOT_YOUR_REQUEST', en: 'That request reference is not one of yours.', fil: 'Hindi sa iyo ang reference na iyan.');
    }
  }
  final booked = _appointment(
    ref: 'APT-${_year()}-${(_nextAppointment++).toString().padLeft(6, '0')}',
    status: 'Booked',
    schedule: schedule,
    date: day,
    start: start,
    purpose: purpose,
    service: request?['service'] as String? ?? schedule['service'] as String?,
    requestRef: request?['ref'] as String?,
  );
  _appointments.insert(0, booked);
  return DemoReply(booked);
}

DemoReply _cancelAppointment(String ref, Map<String, dynamic>? body) {
  final a = _appointments.where((x) => x['ref'] == ref).firstOrNull;
  if (a == null) return _notFound();
  if (a['can_cancel'] != true) {
    return const DemoReply.error(409, code: 'NOT_CANCELLABLE', en: 'This appointment can no longer be cancelled.', fil: 'Hindi na maaaring kanselahin ang appointment na ito.');
  }
  final reason = body?['reason']?.toString().trim();
  a
    ..['status'] = 'Cancelled'
    ..['cancel_reason'] = reason == null || reason.isEmpty ? null : reason
    ..['cancelled_by'] = 'resident'
    ..['can_cancel'] = false;
  return DemoReply(a);
}

// ---------------------------------------------------------------------------
// GET /citizen/certificates (WelfareSessionsController::certificates)
// ---------------------------------------------------------------------------

/// An e-certificate from an event the resident attended (the same events,
/// codes and dates as the Events tab: content_demo.dart).
Map<String, dynamic> _eventCertificate({
  required String key,
  required String title,
  required int eventDay,
  required String venue,
  required int seq,
  required String serial,
  required String office,
  required String signedBy,
}) {
  final issuedDay = eventDay + 2;
  final control = 'EVT-${DemoClock.year(issuedDay)}-${seq.toString().padLeft(6, '0')}';
  final verifyUrl = '${DemoIdentity.verifyBase}?code=$serial';
  return {
    'source': 'event',
    'event_key': key,
    'control_number': control,
    'title': 'Certificate of Participation',
    'issued_on': DemoClock.ymd(issuedDay),
    'event': {'key': key, 'title': title, 'date': DemoClock.ymd(eventDay), 'venue': venue},
    'session': null,
    'request_ref': null,
    'role': 'attendee',
    'verify_url': verifyUrl,
    'verification_code': serial.replaceAll('-', ''),
    'holder_names': [DemoIdentity.fullName],
    'document': {
      'control_number': control,
      'serial': serial,
      'verify_url': verifyUrl,
      'issued_on': DemoClock.ymd(issuedDay),
      'revoked': false,
      'field_values': {
        'cert_title': 'Certificate of Participation',
        'cert_subtitle': title,
        'applicant': DemoIdentity.fullName,
        'event_date': DemoClock.ymd(eventDay),
        'venue': venue,
        'office': office,
        'signatories': [
          {'name': signedBy, 'position': office},
        ],
      },
    },
  };
}

final List<Map<String, dynamic>> _certificates = () {
  final y = DemoClock.year(-25);
  final couple = [DemoIdentity.fullName, '${DemoIdentity.spouseFirstName} ${DemoIdentity.spouseLastName}'];
  final sessionDay = DemoClock.ymd(-26);
  const mswdo = 'Municipal Social Welfare and Development Office';
  final verifyUrl = '${DemoIdentity.verifyBase}?code=RPFP-9M2K-4QXA';
  return <Map<String, dynamic>>[
    {
      'source': 'session',
      'event_key': null,
      'control_number': 'CAM-RPFP-$y-000031',
      'title': 'Certificate of Attendance',
      'issued_on': DemoClock.ymd(-25),
      'session': {'ref': 'SES-$y-0014', 'date': sessionDay, 'venue': 'MSWDO Function Room, ${DemoIdentity.cityHall}'},
      'request_ref': null,
      'role': 'applicant',
      'verify_url': verifyUrl,
      'verification_code': 'RPFP9M2K4QXA',
      'holder_names': couple,
      'document': {
        'control_number': 'CAM-RPFP-$y-000031',
        'serial': 'RPFP-9M2K-4QXA',
        'verify_url': verifyUrl,
        'issued_on': DemoClock.ymd(-25),
        'revoked': false,
        'field_values': {
          'cert_title': 'Certificate of Attendance',
          'cert_subtitle': 'Responsible Parenthood and Family Development Session',
          'holder_names': couple,
          'applicant': couple.join(' and '),
          'session_date': sessionDay,
          'venue': 'MSWDO Function Room, ${DemoIdentity.cityHall}',
          'office_name': mswdo,
          'signed_by': 'team',
          'signatories': [
            {'name': 'Social Welfare Officer', 'position': mswdo},
          ],
        },
      },
    },
    _eventCertificate(
      key: 'evt-tree-planting',
      title: 'Tree Planting Activity',
      eventDay: -40,
      venue: 'Upland slopes, Barangay Quirangay',
      seq: 71,
      serial: 'TRE7-4MXK-9PDA',
      office: 'Municipal Environment and Natural Resources Office',
      signedBy: 'Municipal Environment and Natural Resources Officer',
    ),
    _eventCertificate(
      key: 'evt-creek-cleanup-tumpa',
      title: 'Creek Clean-up Drive: Tumpa Creek',
      eventDay: -58,
      venue: 'Tumpa Creek, Purok 1, Barangay Tumpa',
      seq: 58,
      serial: 'EVT5-8HDR-7WQP',
      office: 'Municipal Disaster Risk Reduction and Management Office',
      signedBy: 'Municipal DRRM Officer',
    ),
    _eventCertificate(
      key: 'evt-pinangat-training',
      title: 'Pinangat-Making Livelihood Training',
      eventDay: -95,
      venue: 'Barangay Tumpa Covered Court',
      seq: 34,
      serial: 'PMT3-6NWR-8KAC',
      office: 'Municipal Agriculture Office',
      signedBy: 'Municipal Agriculturist',
    ),
  ];
}();

// ---------------------------------------------------------------------------
// GET /verify/{code} (IssuanceService::verify)
// ---------------------------------------------------------------------------

String _norm(String s) => s.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

DemoReply _verify(String code) {
  final want = _norm(code);
  if (want.isEmpty) return _notFound();

  // Documents issued on the resident's requests.
  for (final r in _requests) {
    for (final d in (r['issued_documents'] as List).cast<Map<String, dynamic>>()) {
      final byCode = _norm(d['serial'] as String? ?? '') == want;
      if (!byCode && _norm(d['control_number'] as String) != want) continue;
      final purpose = r['purpose'];
      return DemoReply({
        'authentic': true,
        'control_number': d['control_number'],
        'title': r['service'],
        'service': r['service'],
        'office': r['office'],
        'barangay': DemoIdentity.barangay,
        'issued_on': d['issued_on'],
        'valid_until': d['valid_until'],
        'expired': d['expired'],
        'revoked': d['revoked'],
        'revoked_on': null,
        'revoked_reason': d['revoked_reason'],
        'is_reprint': d['is_reprint'],
        'checked_by': byCode ? 'code' : 'control_number',
        // Who and what for: only to someone holding the code.
        'holder': byCode ? DemoIdentity.fullName : null,
        'purpose': byCode ? (purpose is List ? purpose.join(', ') : purpose) : null,
      });
    }
  }

  // Certificates.
  for (final c in _certificates) {
    final doc = c['document'] as Map<String, dynamic>;
    final byCode = _norm(doc['serial'] as String) == want || _norm(c['verification_code'] as String) == want;
    if (!byCode && _norm(c['control_number'] as String) != want) continue;
    return DemoReply({
      'authentic': true,
      'control_number': c['control_number'],
      'title': c['title'],
      'office': (doc['field_values'] as Map)['office_name'] ?? (doc['field_values'] as Map)['office'],
      'barangay': null,
      'issued_on': c['issued_on'],
      'valid_until': null,
      'expired': false,
      'revoked': false,
      'is_reprint': false,
      'checked_by': byCode ? 'code' : 'control_number',
      'holder': byCode ? (c['holder_names'] as List).join(' and ') : null,
      'purpose': null,
    });
  }

  return const DemoReply.error(
    404,
    code: 'NOT_FOUND',
    en: 'No document matches this code.',
    fil: 'Walang dokumentong tugma sa code na ito.',
  );
}
