import '../demo_backend.dart';
import '../demo_clock.dart';
import '../demo_files.dart';
import '../demo_identity.dart';
import '../demo_types.dart';

/// Demo data: the resident's own records and account (lib/demo/README.md).
///
/// Resident Profile, Digital ID and wallet, Papeles, office records, identity
/// verification, notifications, support tickets, data requests, incident
/// reports, the Sakuna household list and shelter/relief records, pop-ups,
/// devices and contact changes. Every payload is shaped for the app's own
/// parser (named beside each builder). SYNTHETIC: the demo resident and their
/// household only, dates relative to today, no images, no real numbers.
/// Writes last until the app closes.
DemoReply? handleRecordsDemo(DemoRequest r) {
  if (r.path == '/id-types' && r.isGet) return const DemoReply(_idTypeNames);
  final s = r.segments;
  if (s.length < 2 || s.first != 'citizen') return null;
  return switch (s[1]) {
    'resident-profile' => _residentProfileRoute(r),
    'digital-id' => r.isGet && s.length == 2 ? DemoReply(_card()) : null,
    'wallet' => _walletRoute(r),
    'papeles' => _papelesRoute(r),
    'records' => r.isGet && s.length == 2 ? DemoReply(_records(), meta: const {'pending': false}) : null,
    'verification' => _verificationRoute(r),
    'notifications' => _notificationsRoute(r),
    'support' => _supportRoute(r),
    'data-requests' => _dataRequestsRoute(r),
    'help' => r.path == '/citizen/help/feedback' && r.method == 'POST' ? const DemoReply(<String, Object>{}) : null,
    'incidents' => _incidentsRoute(r),
    'sakuna' => _sakunaRoute(r),
    'popups' => _popupsRoute(r),
    'devices' => s.length == 2 && (r.method == 'POST' || r.method == 'DELETE') ? const DemoReply(<String, Object>{}) : null,
    'profile' => _profileRoute(r),
    'notification-preferences' => _preferencesRoute(r),
    // A request's rating: accepted; the demo keeps no surveys.
    'surveys' => r.method == 'POST' ? const DemoReply(<String, Object>{}) : null,
    _ => null,
  };
}

// ---- Notification preferences: GET/PUT /citizen/notification-preferences --
// NotificationPreference.fromJson. No SMS gateway yet (sms_available false),
// as at the Municipality now; email follows each choice. Saved until the app closes.

final List<Map<String, dynamic>> _preferences = [
  for (final (category, en, fil, email) in const [
    ('dokyu', 'Dokyu requests', 'Mga kahilingan sa Dokyu', true),
    ('tulong', 'Tulong requests', 'Mga kahilingan sa Tulong', true),
    ('account', 'Account and profile', 'Account at profile', true),
    ('community', 'Balita and announcements', 'Balita at mga anunsyo', false),
    ('events', 'Events', 'Mga kaganapan', false),
    ('sakuna', 'Emergency alerts', 'Mga alerto sa sakuna', true),
  ])
    {'category': category, 'label': {'en': en, 'fil': fil}, 'in_app': true, 'sms': false, 'email': email},
];

DemoReply? _preferencesRoute(DemoRequest r) {
  if (r.segments.length != 2) return null;
  if (r.method == 'PUT') {
    final rows = r.body?['preferences'];
    if (rows is List) {
      for (final row in rows.whereType<Map>()) {
        final i = _preferences.indexWhere((p) => p['category'] == row['category']);
        if (i < 0) continue;
        _preferences[i] = {..._preferences[i], 'sms': row['sms'] == true, 'email': row['email'] == true};
      }
    }
  } else if (!r.isGet) {
    return null;
  }
  return DemoReply({'sms_available': false, 'preferences': _preferences});
}

// ---- Shared --------------------------------------------------------------

String get _yr => '${DemoClock.now.year}';

/// The year of a record made [days] from today.
int _yrAt(int days) => DemoClock.year(days);

String _seq(int n, [int width = 5]) => n.toString().padLeft(width, '0');

/// The demo resident's household, as every record here names them.
const _spouseName = '${DemoIdentity.spouseFirstName} ${DemoIdentity.spouseLastName}';
const _childName = '${DemoIdentity.childFirstName} ${DemoIdentity.lastName}';
const _daughterName = '${DemoIdentity.secondChildFirstName} ${DemoIdentity.lastName}';
const _childDob = DemoIdentity.childBirthdate;
const _daughterDob = DemoIdentity.secondChildBirthdate;
const _spouseDob = DemoIdentity.spouseBirthdate;

/// When the account was opened and verified (about eleven months ago).
const _joined = -DemoIdentity.joinedDaysAgo;

DemoReply _notFound(String what) => DemoReply.error(
  404,
  code: 'NOT_FOUND',
  en: 'This $what could not be found.',
  fil: 'Hindi mahanap ang $what na ito.',
);

// ---- Resident Profile: GET/PUT /citizen/resident-profile ------------------
// ResidentProfileService.sync/_adoptServerRecord/_applyServerStatus; options
// from ResidentProfileOptions.

final Map<String, dynamic> _profileView = {
  'individual': <String, dynamic>{
    'ref': 'RES-2026-900001',
    'verification': 'Verified',
    'sex': DemoIdentity.sex,
    'dob': DemoIdentity.birthdate,
    'civil_status': DemoIdentity.civilStatus,
    'sitio': DemoIdentity.purok,
    'contact': DemoIdentity.mobile,
    'occupation': DemoIdentity.occupation,
    'education': 'High School',
    'income_range': '₱10,000–₱14,999',
    'livelihood': null,
    'tags': ['Registered Voter'],
  },
  'household': <String, dynamic>{
    'ref': 'HH-2026-900001',
    'sitio': DemoIdentity.purok,
    'address': DemoIdentity.address,
    'dwelling_type': 'Semi-Concrete',
    'housing_tenure': 'Owned',
    'electricity': 'Grid-Connected (Meralco/Coop)',
    'water': 'Piped / Communal System',
    'toilet': 'Water-Sealed (Own Use)',
  },
  'family': <String, dynamic>{
    'surname': DemoIdentity.lastName,
    'members': [
      {
        'ref': 'RES-2026-900002',
        'name': _spouseName,
        'sex': 'Female',
        'dob': _spouseDob,
        'civil_status': 'Married',
        'relation': 'Spouse',
        'occupation': 'Sari-sari store owner',
        'livelihood': null,
        'education': 'College',
        'contact': null,
      },
      {
        'ref': 'RES-2026-900003',
        'name': _childName,
        'sex': 'Male',
        'dob': _childDob,
        'civil_status': 'Single',
        'relation': 'Son',
        'occupation': 'Student',
        'livelihood': null,
        'education': 'High School',
        'contact': null,
      },
      {
        'ref': 'RES-2026-900004',
        'name': _daughterName,
        'sex': 'Female',
        'dob': _daughterDob,
        'civil_status': 'Single',
        'relation': 'Daughter',
        'occupation': 'Student',
        'livelihood': null,
        'education': 'Elementary',
        'contact': null,
      },
    ],
  },
  'submitted_at': DemoClock.iso(_joined + 13, hour: 10),
  'review': null,
  'registry_match': null,
};

DemoReply? _residentProfileRoute(DemoRequest r) {
  if (r.segments.length != 2) return null;
  if (r.isGet) return DemoReply(_profileView);
  if (r.method != 'PUT') return null;
  // ResidentProfileService._payloadFor: personal / household / family. The
  // server keeps what it is sent and puts the record back with the barangay.
  final body = r.body ?? const <String, dynamic>{};
  final individual = _profileView['individual'] as Map<String, dynamic>;
  final personal = body['personal'];
  if (personal is Map<String, dynamic>) {
    for (final k in ['sex', 'dob', 'civil_status', 'sitio', 'contact', 'occupation', 'education', 'income_range', 'tags']) {
      if (personal.containsKey(k)) individual[k] = personal[k];
    }
  }
  final household = body['household'];
  if (household is Map<String, dynamic>) {
    (_profileView['household'] as Map<String, dynamic>).addAll(household);
  }
  final family = body['family'];
  if (family is Map<String, dynamic>) {
    final members = <Map<String, dynamic>>[];
    var next = 4;
    for (final m in (family['members'] as List?) ?? const []) {
      if (m is! Map<String, dynamic>) continue;
      members.add({...m, 'ref': m['ref'] ?? 'RES-2026-9000${next++}'});
    }
    _profileView['family'] = {'surname': family['surname'] ?? DemoIdentity.lastName, 'members': members};
  }
  individual['verification'] = 'For Validation';
  _profileView['submitted_at'] = DemoClock.minutesAgo(0);
  _profileView['review'] = null;
  return DemoReply(_profileView);
}

// ---- Digital ID: GET /citizen/digital-id -----------------------------------
// DigitalIdCard.fromApi (requires account_no and qr).

Map<String, dynamic> _card() => {
  'account_no': DemoIdentity.accountNo,
  'name': DemoIdentity.fullName,
  'barangay': DemoIdentity.barangay,
  'purok': DemoIdentity.purok,
  'address': DemoIdentity.address,
  'birthdate': DemoIdentity.birthdate,
  'sex': DemoIdentity.sex,
  'civil_status': DemoIdentity.civilStatus,
  'status': 'Approved',
  'valid': true,
  'issued_at': DemoClock.ymd(_joined + 6),
  // The signed payload staff check at /verify-id/{payload}; the app only
  // draws it (test/support/wallet_fixture.dart's shape).
  'qr': 'PILID|${DemoIdentity.accountNo}|q7Xk2NwR9tLm4VbE8sJc',
  'photo_url': DemoIdentity.photoUrl,
};

// ---- Wallet: GET /citizen/wallet, PATCH /citizen/wallet/ids/{id},
// POST /citizen/wallet/ids/check/{session}/sync -----------------------------
// CitizenWallet.fromApi / WalletDocument.fromApi / WalletScanResult.

const _walletIdTypes = [
  {'key': 'philippine_national_id', 'name': 'Philippine National ID (PhilSys)', 'issuer': 'Philippine Statistics Authority'},
  {'key': 'philhealth', 'name': 'PhilHealth ID', 'issuer': 'Philippine Health Insurance Corporation'},
  {'key': 'sss', 'name': 'SSS ID', 'issuer': 'Social Security System'},
  {'key': 'drivers_license', 'name': "Driver's License", 'issuer': 'Land Transportation Office'},
  {'key': 'postal', 'name': 'Postal ID', 'issuer': 'Philippine Postal Corporation'},
  {'key': 'other', 'name': 'Other', 'issuer': null},
];

final Map<int, Map<String, dynamic>> _walletDocs = {
  41: {
    'id': 41,
    'id_kind': 'philippine_national_id',
    'name': 'Philippine National ID (PhilSys)',
    'issuer': 'Philippine Statistics Authority',
    'expires_on': null,
    'uploaded_at': DemoClock.iso(_joined, hour: 8, minute: 15),
    'front_url': null,
    'back_url': null,
    'has_back': true,
    'document_status': 'checked_by_didit',
    'identity_check': 'checked',
    'checked_at': DemoClock.iso(_joined, hour: 8, minute: 17),
    'check_source': 'didit',
    'number_last4': '4318',
    'agency_verification': 'not_available',
    'verified_at': DemoClock.iso(_joined, hour: 8, minute: 17),
    'lgu_remarks': null,
    'id_number': null,
    'holder_name': DemoIdentity.fullName.toUpperCase(),
    'birthdate': DemoIdentity.birthdate,
    'sex': DemoIdentity.sex,
    'address': DemoIdentity.address,
    'details': <String, dynamic>{},
    'portrait_box': null,
  },
  42: {
    'id': 42,
    'id_kind': 'philhealth',
    'name': 'PhilHealth ID',
    'issuer': 'Philippine Health Insurance Corporation',
    'expires_on': null,
    'uploaded_at': DemoClock.iso(-300, hour: 14, minute: 5),
    'front_url': null,
    'back_url': null,
    'has_back': false,
    'document_status': 'verified_by_lgu',
    'identity_check': 'not_checked',
    'checked_at': null,
    'check_source': null,
    'number_last4': '7726',
    'agency_verification': 'not_available',
    'verified_at': DemoClock.iso(-298, hour: 10),
    'lgu_remarks': null,
    'id_number': null,
    'holder_name': DemoIdentity.fullName.toUpperCase(),
    'birthdate': DemoIdentity.birthdate,
    'sex': DemoIdentity.sex,
    'address': DemoIdentity.address,
    'details': <String, dynamic>{},
    'portrait_box': null,
  },
  // The Postal ID applied for with the barangay's residency certificate.
  43: {
    'id': 43,
    'id_kind': 'postal',
    'name': 'Postal ID',
    'issuer': 'Philippine Postal Corporation',
    'expires_on': DemoClock.ymd(-38 + 3 * 365),
    'uploaded_at': DemoClock.iso(-31, hour: 18, minute: 40),
    'front_url': null,
    'back_url': null,
    'has_back': true,
    'document_status': 'verified_by_lgu',
    'identity_check': 'not_checked',
    'checked_at': null,
    'check_source': null,
    'number_last4': '5093',
    'agency_verification': 'not_available',
    'verified_at': DemoClock.iso(-29, hour: 11, minute: 20),
    'lgu_remarks': null,
    'id_number': null,
    'holder_name': DemoIdentity.fullName.toUpperCase(),
    'birthdate': DemoIdentity.birthdate,
    'sex': DemoIdentity.sex,
    'address': DemoIdentity.address,
    'details': <String, dynamic>{},
    'portrait_box': null,
  },
};

int _nextWalletId = 300;

Map<String, dynamic> _wallet() => {
  'identity': {
    'status': 'Verified',
    'source': 'didit',
    'decided_at': DemoClock.iso(_joined, hour: 8, minute: 20),
    'checked_document': {
      'type': 'Identity Card',
      'issuing_country': 'Philippines',
      'number_last4': '4318',
      'checked_at': DemoClock.iso(_joined, hour: 8, minute: 17),
    },
  },
  'residency': {'status': 'Approved', 'approval_revoked': false},
  'resident_id': {'state': 'active', 'suspended_because': null, 'card': _card()},
  'documents': _walletDocs.values.toList(),
  'id_types': _walletIdTypes,
  // No kind is scanned on Didit in the demo: adding an ID is the photo path.
  'didit_check': {'kinds': <String>[]},
  'sector_ids': <Object>[],
};

/// A new ID from the Add ID form's fields (WalletService.addId); the
/// server's own name and issuer for a listed kind.
Map<String, dynamic> _addWalletId(Map<String, dynamic> b) {
  String? text(String k) {
    final v = b[k]?.toString().trim();
    return v == null || v.isEmpty ? null : v;
  }

  final kind = text('id_kind') ?? 'other';
  final listed = _walletIdTypes.where((t) => t['key'] == kind).firstOrNull;
  final files = b['_files'] is Map ? b['_files'] as Map : const {};
  final details = <String, dynamic>{
    for (final e in b.entries)
      if (e.key.startsWith('details[') && e.key.endsWith(']')) e.key.substring(8, e.key.length - 1): e.value,
  };
  final replaces = int.tryParse('${b['replaces']}');
  if (replaces != null) _walletDocs.remove(replaces);
  final id = _nextWalletId++;
  final doc = <String, dynamic>{
    'id': id,
    'id_kind': kind,
    'name': kind == 'other' || listed == null ? text('name') ?? 'Other ID' : listed['name'],
    'issuer': kind == 'other' || listed == null ? text('issuer') : listed['issuer'],
    'expires_on': text('expires_on'),
    'uploaded_at': DemoClock.minutesAgo(0),
    'front_url': null,
    'back_url': null,
    'has_back': files.containsKey('back'),
    'document_status': 'uploaded',
    'identity_check': 'not_checked',
    'checked_at': null,
    'check_source': null,
    'number_last4': null,
    'agency_verification': 'not_available',
    'verified_at': null,
    'lgu_remarks': null,
    'id_number': text('id_number'),
    'holder_name': text('holder_name'),
    'birthdate': text('birthdate'),
    'sex': text('sex'),
    'address': text('address'),
    'details': details,
    'portrait_box': text('portrait_box'),
  };
  _walletDocs[id] = doc;
  return doc;
}

DemoReply? _walletRoute(DemoRequest r) {
  final s = r.segments;
  if (s.length == 2 && r.isGet) return DemoReply(_wallet());
  // PATCH /citizen/wallet/ids/{id}: the details the resident corrected, or
  // the portrait box (WalletService.updateDetails / setPortrait).
  if (s.length == 4 && s[2] == 'ids' && r.method == 'PATCH') {
    final doc = _walletDocs[int.tryParse(s[3])];
    if (doc == null) return _notFound('ID');
    final body = r.body ?? const <String, dynamic>{};
    for (final k in ['id_number', 'holder_name', 'birthdate', 'sex', 'address', 'expires_on', 'portrait_box']) {
      if (body.containsKey(k)) doc[k] = body[k];
    }
    if (body['details'] is Map<String, dynamic>) doc['details'] = body['details'];
    return DemoReply(doc);
  }
  // POST /citizen/wallet/ids (a photo upload, multipart): the ID joins the
  // wallet, waiting for the Municipality to check it, until the app closes. The
  // photos themselves are not kept.
  if (s.length == 3 && s[2] == 'ids' && r.method == 'POST') return DemoReply(_addWalletId(r.body ?? const {}));
  // POST /citizen/wallet/ids/check/{session}/sync: the scan's outcome.
  if (s.length == 6 && s[2] == 'ids' && s[3] == 'check' && s[5] == 'sync' && r.method == 'POST') {
    return DemoReply({'outcome': 'checked', 'reasons': <String>[], 'document': _walletDocs[41]});
  }
  return null;
}

// ---- Papeles: GET /citizen/papeles, GET .../{id}/download,
// POST .../{id}/archive (also how a wallet ID is removed) -------------------
// MasterFileService._fromPapeles; `category` is the origin tab (Dokyu/Tulong).

Map<String, dynamic> _paper(int id, String name, String category, int bytes, String uploadedAt, {String status = 'Verified', String fileType = 'pdf'}) => {
  'id': id,
  'name': name,
  'type': name,
  'category': category,
  'file_type': fileType,
  'bytes': bytes,
  'uploaded_at': uploadedAt,
  'status': status,
};

/// Newest first: the papers the resident kept from a year of requests.
final List<Map<String, dynamic>> _papeles = [
  _paper(53, 'Medical Certificate', 'Tulong', 241664, DemoClock.iso(-3, hour: 9, minute: 20), status: 'Pending Review'),
  _paper(54, 'Hospital Bill', 'Tulong', 98304, DemoClock.iso(-3, hour: 9, minute: 22), status: 'Pending Review', fileType: 'jpg'),
  _paper(66, 'Certificate of Indigency', 'Dokyu', 151552, DemoClock.iso(-18, hour: 11, minute: 2)),
  _paper(65, 'Certificate of Enrollment', 'Tulong', 128300, DemoClock.iso(-15, hour: 13, minute: 18)),
  _paper(51, 'Barangay Clearance', 'Dokyu', 184320, DemoClock.iso(-46, hour: 15, minute: 40)),
  _paper(52, 'Certificate of Residency', 'Dokyu', 162816, DemoClock.iso(-57, hour: 11, minute: 5)),
  _paper(63, 'Certified Copy of Marriage Certificate', 'Dokyu', 204800, DemoClock.iso(-84, hour: 16, minute: 12)),
  _paper(62, 'Certificate of Live Birth: Angela', 'Dokyu', 196608, DemoClock.iso(-95, hour: 14, minute: 30)),
  _paper(61, 'RSBSA Registration (DA)', 'Supporting Documents', 143360, DemoClock.iso(-153, hour: 19, minute: 5), fileType: 'jpg'),
  _paper(60, 'Death Certificate', 'Tulong', 204500, DemoClock.iso(-205, hour: 9, minute: 18)),
  _paper(57, 'Cedula (Community Tax Certificate)', 'Dokyu', 88064, DemoClock.iso(-300, hour: 11, minute: 30), fileType: 'jpg'),
  _paper(55, 'PSA Birth Certificate', 'Supporting Documents', 315392, DemoClock.iso(-318, hour: 13)),
];

int _nextPapelesId = 80;

DemoReply? _papelesRoute(DemoRequest r) {
  final s = r.segments;
  if (s.length == 2) {
    if (r.isGet) return DemoReply(_papeles);
    if (r.method == 'POST') {
      // MasterFileService.addToWallet (multipart: the name and the file's
      // own name are read; the file itself is not kept).
      final b = r.body ?? const <String, dynamic>{};
      final files = b['_files'] is Map ? b['_files'] as Map : const {};
      final fileName = '${files['file'] ?? ''}';
      final dot = fileName.lastIndexOf('.');
      final name = '${b['name'] ?? ''}'.trim();
      final row = {
        'id': _nextPapelesId++,
        'name': name.isEmpty ? 'Supporting document' : name,
        'type': name.isEmpty ? 'Supporting document' : name,
        'category': 'Supporting Documents',
        'file_type': dot < 0 ? 'pdf' : fileName.substring(dot + 1).toLowerCase(),
        'bytes': 120000,
        'uploaded_at': DemoClock.minutesAgo(0),
        'status': 'Pending Review',
      };
      _papeles.insert(0, row);
      return DemoReply(row);
    }
    return null;
  }
  if (s.length != 4) return null;
  final id = int.tryParse(s[2]);
  if (s[3] == 'download' && r.isGet) {
    final paper = _papeles.where((p) => p['id'] == id).firstOrNull;
    if (paper == null) return _notFound('document');
    // A bundled sample of its kind (demo_files.dart), so it opens.
    final picture = paper['file_type'] != 'pdf';
    return DemoReply({'url': demoFileUrl('${paper['name']}', picture: picture)});
  }
  if (s[3] == 'archive' && r.method == 'POST') {
    final before = _papeles.length + _walletDocs.length;
    _papeles.removeWhere((p) => p['id'] == id);
    _walletDocs.remove(id);
    if (_papeles.length + _walletDocs.length == before) return _notFound('document');
    return const DemoReply({'archived': true});
  }
  return null;
}

// ---- Office records: GET /citizen/records ---------------------------------
// ResidentRecord.fromApi (type dokyu/tulong only).

/// What offices recorded for the resident at their own counters, or brought
/// over from their files from before the app.
List<Map<String, dynamic>> _records() => [
  {
    'ref': 'CAM-AST-${_yrAt(-23)}-000029',
    'type': 'tulong',
    'service': 'Food / Relief Assistance',
    'service_key': null,
    'office': 'Municipal Disaster Risk Reduction and Management Office',
    'status': 'Completed',
    'date': DemoClock.ymd(-23),
    'amount': null,
    'purpose': 'Flood evacuation: family food pack and hygiene kit',
    'reference': 'REL-${_yrAt(-23)}-00118',
    'from_office': true,
    'imported': false,
  },
  {
    'ref': 'CAM-AST-${_yrAt(-130)}-000014',
    'type': 'tulong',
    'service': 'Food / Relief Assistance',
    'service_key': null,
    'office': 'Municipal Disaster Risk Reduction and Management Office',
    'status': 'Completed',
    'date': DemoClock.ymd(-130),
    'amount': null,
    'purpose': 'Typhoon evacuation: family food packs and a sleeping kit',
    'reference': 'REL-${_yrAt(-130)}-00064',
    'from_office': true,
    'imported': false,
  },
  {
    'ref': 'CAM-DOC-${_yrAt(-265)}-000019',
    'type': 'dokyu',
    'service': 'Certificate of Residency',
    'service_key': null,
    'office': 'Barangay Tumpa',
    'status': 'Released',
    'date': DemoClock.ymd(-265),
    'amount': '50.00',
    'purpose': 'Bank account opening',
    'reference': 'OR-${_yrAt(-265)}-0011873',
    'from_office': true,
    'imported': false,
  },
  {
    'ref': 'CAM-AST-${_yrAt(-390)}-000094',
    'type': 'tulong',
    'service': 'Food / Relief Assistance',
    'service_key': null,
    'office': 'Municipal Disaster Risk Reduction and Management Office',
    'status': 'Completed',
    'date': DemoClock.ymd(-390),
    'amount': null,
    'purpose': 'Typhoon relief',
    'reference': 'REL-${_yrAt(-390)}-00412',
    'from_office': true,
    'imported': true,
  },
  {
    'ref': 'CAM-AST-${_yrAt(-455)}-000117',
    'type': 'tulong',
    'service': 'Medical Assistance (AICS)',
    'service_key': null,
    'office': 'Municipal Social Welfare and Development Office',
    'status': 'Completed',
    'date': DemoClock.ymd(-455),
    'amount': '3000.00',
    'purpose': 'Hospital bill',
    'reference': 'AICS-${_yrAt(-455)}-0117',
    'from_office': true,
    'imported': true,
  },
];

// ---- Identity verification and ID types ------------------------------------
// GET /id-types: CitizenSessionService.idTypes (a list of names).
// GET /citizen/verification/id, POST .../session, .../session/{id}/sync:
// IdVerificationView.fromApi.

const _idTypeNames = [
  'Philippine National ID (PhilSys)',
  "Driver's License",
  'Passport',
  'UMID',
  'SSS ID',
  'PhilHealth ID',
  "Voter's ID",
  'Postal ID',
  'PRC ID',
  'Senior Citizen ID',
  'PWD ID',
];

Map<String, dynamic> _verificationView() => {
  'id_types': _idTypeNames,
  'can_submit': false,
  'submission': {
    'id_type': 'Philippine National ID (PhilSys)',
    'status': 'Accepted',
    'remarks': null,
    'submitted_at': DemoClock.iso(_joined, hour: 8, minute: 15),
    'reviewed_at': DemoClock.iso(_joined, hour: 8, minute: 20),
  },
  'identity': {
    'status': 'Verified',
    'reasons': <String>[],
    'awaiting_check': false,
    'updated_at': DemoClock.iso(_joined, hour: 8, minute: 20),
  },
  'capture': 'hosted',
};

DemoReply? _verificationRoute(DemoRequest r) {
  final s = r.segments;
  if (r.path == '/citizen/verification/id') {
    if (r.isGet) return DemoReply(_verificationView());
    if (r.method == 'POST') {
      return const DemoReply.error(
        409,
        code: 'ALREADY_VERIFIED',
        en: 'Your identity is already verified.',
        fil: 'Beripikado na ang iyong pagkakakilanlan.',
      );
    }
    return null;
  }
  if (r.path == '/citizen/verification/session' && r.method == 'POST') {
    // Never opens the real Didit check: the demo resident is verified.
    return const DemoReply.error(
      409,
      code: 'ALREADY_VERIFIED',
      en: 'Your identity is already verified.',
      fil: 'Beripikado na ang iyong pagkakakilanlan.',
    );
  }
  if (s.length == 5 && s[2] == 'session' && s[4] == 'sync' && r.method == 'POST') {
    return DemoReply(_verificationView());
  }
  return null;
}

// ---- Notifications: GET /citizen/notifications, POST .../{id}/read,
// POST .../read-all ---------------------------------------------------------
// ServerNotification.fromApi; kind from `pill` (notification_feed _kindFor),
// destination from `link` (serverNotificationDestination).

const _day = 60 * 24;

/// Read already: everything but this week's few.
final Set<int> _readNotifications = {
  1001, 1002, 1003, 1004, 1005, 1012, 1013, //
  1014, 1015, 1017, 1018, 1019, 1020, 1021, 1022, 1023, 1024, 1025, 1026, 1027, 1028, 1029,
};

List<Map<String, dynamic>> _notifications() {
  Map<String, dynamic> n(
    int id, {
    required String category,
    required String en,
    required String fil,
    required String bodyEn,
    required String bodyFil,
    int minutesAgo = 0,
    String? at,
    String? pill,
    String? ref,
    String? link,
  }) => {
    'id': id,
    'category': category,
    'title': {'en': en, 'fil': fil},
    'body': {'en': bodyEn, 'fil': bodyFil},
    'pill': pill,
    'ref': ref,
    'link': link,
    'unread': !_readNotifications.contains(id),
    'pinned': false,
    'popup': false,
    'time': at ?? DemoClock.minutesAgo(minutesAgo),
  };
  final incident = 'INC-$_yr-00031';
  final flood = 'INC-${_yrAt(-24)}-00012';
  // Every request status notification opens its request with that step's
  // clay pop-up the first time (services/status_popup.dart): 1010 being
  // checked, 1011 approved, 1009 ready to claim, 1012 released and 1003
  // completed, 1007 a document flagged, 1013 rejected. Each request is in the
  // matching state (services_demo.dart). The rest are the months before.
  return [
    n(
      1011,
      category: 'dokyu',
      pill: 'Approved',
      ref: 'CAM-DOC-$_yr-000121',
      link: '/citizen/document-requests/CAM-DOC-$_yr-000121',
      en: 'Approved: Barangay Business Clearance',
      fil: 'Na-approve: Barangay Business Clearance',
      bodyEn: 'The Barangay Hall approved your request. We will tell you when it is ready to claim.',
      bodyFil: 'Na-approve ng Barangay Hall ang iyong request. Sasabihan ka namin kapag handa na itong kunin.',
      minutesAgo: _day - 60,
    ),
    n(
      1010,
      category: 'dokyu',
      pill: 'Under Verification',
      ref: 'CAM-DOC-$_yr-000127',
      link: '/citizen/document-requests/CAM-DOC-$_yr-000127',
      en: 'Your Certificate of Residency request is being checked',
      fil: 'Chine-check na ang iyong request para sa Certificate of Residency',
      bodyEn: 'The Barangay Hall is checking your documents. No need to call or visit.',
      bodyFil: 'Chine-check na ng Barangay Hall ang iyong mga dokumento. Hindi mo na kailangang tumawag o pumunta.',
      minutesAgo: 2 * _day + 30,
    ),
    n(
      1009,
      category: 'dokyu',
      pill: 'Mark to Release',
      ref: 'CAM-DOC-$_yr-000118',
      link: '/citizen/document-requests/CAM-DOC-$_yr-000118',
      en: 'Ready to claim: certified copy of a birth certificate',
      fil: 'Handa nang kunin: certified copy ng birth certificate',
      bodyEn: 'Your copy is ready. Bring a valid ID to the Civil Registrar at Camalig Municipal Hall.',
      bodyFil: 'Handa na ang iyong kopya. Magdala ng valid ID sa Civil Registrar sa Camalig Municipal Hall.',
      minutesAgo: 35,
    ),
    n(
      1008,
      category: 'sakuna',
      pill: 'Processing',
      ref: incident,
      link: '/citizen/emergency?incident=$incident',
      en: 'Responders are on the way',
      fil: 'Papunta na ang tulong',
      bodyEn: 'The Municipal DRRM Office sent a team for the fallen tree you reported in Purok 3.',
      bodyFil: 'Nagpadala ang Municipal DRRM Office ng team para sa natumbang punong iniulat mo sa Purok 3.',
      minutesAgo: 170,
    ),
    n(
      1007,
      category: 'dokyu',
      pill: 'Needs Requirements',
      ref: 'CAM-DOC-$_yr-000124',
      link: '/citizen/document-requests/CAM-DOC-$_yr-000124',
      en: 'Replace a document on your Barangay Certification request',
      fil: 'Palitan ang isang dokumento sa iyong kahilingan sa Barangay Certification',
      bodyEn: 'The photo of your ID cannot be read. Please upload a clearer one.',
      bodyFil: 'Hindi mabasa ang larawan ng iyong ID. Mag-upload ng mas malinaw.',
      minutesAgo: _day + 120,
    ),
    n(
      1006,
      category: 'support',
      ref: 'TKT-$_yr-0241',
      link: '/citizen/help/support',
      en: 'The office replied to your ticket',
      fil: 'Sumagot ang opisina sa iyong ticket',
      bodyEn: 'TKT-$_yr-0241: "Which phone are you using? We will look into it."',
      bodyFil: 'TKT-$_yr-0241: "Anong telepono ang gamit mo? Titingnan namin ito."',
      minutesAgo: 2 * _day + 300,
    ),
    n(
      1030,
      category: 'community',
      pill: 'Balita',
      link: '/citizen/announcements?post=107',
      en: 'New in Balita: Livelihood and Job Fair at Municipal Hall',
      fil: 'Bago sa Balita: Livelihood and Job Fair sa Municipal Hall',
      bodyEn: 'Employers will hold on-the-spot interviews. Bring copies of your résumé and a valid ID.',
      bodyFil: 'May on-the-spot na interview ang mga employer. Magdala ng kopya ng résumé at valid ID.',
      at: DemoClock.iso(-4, hour: 14, minute: 2),
    ),
    n(
      1004,
      category: 'sakuna',
      link: '/citizen/emergency',
      en: 'Ashfall advisory: ash from Mayon may fall over Camalig today',
      fil: 'Abiso sa ashfall: maaaring bumagsak ang abo ng Mayon sa Camalig ngayong araw',
      bodyEn: 'Wear a mask or a damp cloth outdoors, keep children indoors and cover your water containers.',
      bodyFil: 'Magsuot ng mask o basang tela sa labas, panatilihin sa loob ng bahay ang mga bata at takpan ang mga lalagyan ng tubig.',
      minutesAgo: 5 * _day + 200,
    ),
    n(
      1005,
      category: 'community',
      pill: 'Event',
      link: '/citizen/events?event=evt-medical-dental-mission',
      en: "You're registered: Libreng Medical at Dental Mission",
      fil: 'Nakarehistro ka na: Libreng Medical at Dental Mission',
      bodyEn: 'Show your registration code at the Rural Health Unit. We will remind you the day before.',
      bodyFil: 'Ipakita ang iyong registration code sa Rural Health Unit. Paaalalahanan ka namin isang araw bago nito.',
      at: DemoClock.iso(-1, hour: 19, minute: 13),
    ),
    n(
      1014,
      category: 'community',
      pill: 'Balita',
      link: '/citizen/announcements?post=100',
      en: 'New in Balita: Dengue cases are up in low-lying barangays',
      fil: 'Bago sa Balita: Tumaas ang kaso ng dengue sa mga barangay sa mabababang lugar',
      bodyEn: 'The Municipal Health Office asks every household to clean out water containers this week.',
      bodyFil: 'Hinihiling ng Municipal Health Office na linisin ng bawat sambahayan ang mga lalagyan ng tubig ngayong linggo.',
      at: DemoClock.iso(-12, hour: 10, minute: 15),
    ),
    n(
      1012,
      category: 'dokyu',
      pill: 'Released',
      ref: 'CAM-DOC-$_yr-000102',
      link: '/citizen/document-requests/CAM-DOC-$_yr-000102',
      en: 'Released: Certificate of Indigency',
      fil: 'Naibigay na: Certificate of Indigency',
      bodyEn: 'You received your Certificate of Indigency. Thank you.',
      bodyFil: 'Natanggap mo na ang iyong Certificate of Indigency. Salamat.',
      minutesAgo: 18 * _day,
    ),
    n(
      1029,
      category: 'support',
      ref: 'TKT-${_yrAt(-20)}-0214',
      link: '/citizen/help/support',
      en: 'The office replied to your ticket',
      fil: 'Sumagot ang opisina sa iyong ticket',
      bodyEn: 'TKT-${_yrAt(-20)}-0214: "Yes, the barangay hall releases documents until 5:00 PM on weekdays."',
      bodyFil: 'TKT-${_yrAt(-20)}-0214: "Oo, nagbibigay ang barangay hall ng dokumento hanggang 5:00 PM tuwing weekday."',
      at: DemoClock.iso(-19, hour: 9, minute: 31),
    ),
    n(
      1016,
      category: 'sakuna',
      link: '/citizen/emergency#my-records',
      en: 'Did your family receive the hygiene kit?',
      fil: 'Natanggap ba ng iyong pamilya ang hygiene kit?',
      bodyEn: 'A hygiene kit was released to your household at Barangay Tumpa Covered Court. Tell us if it reached you.',
      bodyFil: 'May hygiene kit na inilabas para sa inyong sambahayan sa Barangay Tumpa Covered Court. Sabihin sa amin kung natanggap ninyo.',
      at: DemoClock.iso(-21, hour: 14, minute: 5),
    ),
    n(
      1028,
      category: 'account',
      link: '/citizen/settings?tab=privacy',
      en: 'Your data request was answered',
      fil: 'Nasagot na ang iyong data request',
      bodyEn: 'DRQ-${_yrAt(-25)}-0008: open My data requests to read the reply.',
      bodyFil: 'DRQ-${_yrAt(-25)}-0008: buksan ang My data requests para mabasa ang sagot.',
      at: DemoClock.iso(-21, hour: 14, minute: 1),
    ),
    n(
      1015,
      category: 'sakuna',
      link: '/citizen/emergency#my-records',
      en: 'Relief released to your family',
      fil: 'Naibigay na ang relief sa inyong pamilya',
      bodyEn: 'One family food pack was released to your household at Barangay Tumpa Covered Court.',
      bodyFil: 'Isang family food pack ang naibigay sa inyong sambahayan sa Barangay Tumpa Covered Court.',
      at: DemoClock.iso(-23, hour: 10, minute: 5),
    ),
    n(
      1018,
      category: 'sakuna',
      pill: 'Completed',
      ref: flood,
      link: '/citizen/emergency?incident=$flood',
      en: 'Your flood report was resolved',
      fil: 'Naresolba na ang iniulat mong baha',
      bodyEn: 'The water on the road by Tumpa Creek has gone down and the road is open again. Thank you for reporting.',
      bodyFil: 'Humupa na ang tubig sa daan sa tabi ng Tumpa Creek at bukas na muli ang daan. Salamat sa pag-uulat.',
      at: DemoClock.iso(-24, hour: 11, minute: 31),
    ),
    n(
      1017,
      category: 'sakuna',
      link: '/citizen/emergency',
      en: 'Pre-emptive evacuation for the puroks of Barangay Tumpa along the river channel',
      fil: 'Pre-emptive evacuation sa mga purok ng Barangay Tumpa sa tabi ng daluyan ng ilog',
      bodyEn:
          'Heavy rain tonight may bring lahar down the river channel. Families in Puroks 1 to 3, go to Barangay Tumpa '
          'Covered Court before 8:00 PM.',
      bodyFil:
          'Maaaring bumaba ang lahar sa daluyan ng ilog dahil sa malakas na ulan ngayong gabi. Mga pamilya sa Purok 1 '
          'hanggang 3, pumunta sa Barangay Tumpa Covered Court bago mag-8:00 PM.',
      at: DemoClock.iso(-25, hour: 17, minute: 30),
    ),
    n(
      1013,
      category: 'dokyu',
      pill: 'Rejected',
      ref: 'CAM-DOC-$_yr-000095',
      link: '/citizen/document-requests/CAM-DOC-$_yr-000095',
      en: 'Not approved: Real Property Tax Clearance',
      fil: 'Hindi na-approve: Real Property Tax Clearance',
      bodyEn: "The tax declaration is in another owner's name. Open the request to see the reason.",
      bodyFil: 'Nasa pangalan ng ibang may-ari ang tax declaration. Buksan ang request para makita ang dahilan.',
      at: DemoClock.iso(-32, hour: 15, minute: 46),
    ),
    n(
      1003,
      category: 'tulong',
      pill: 'Completed',
      ref: 'CAM-AST-$_yr-000021',
      link: '/citizen/assistance-requests/CAM-AST-$_yr-000021',
      en: 'Your Financial Assistance was released',
      fil: 'Naibigay na ang iyong Financial Assistance',
      bodyEn: 'CAM-AST-$_yr-000021 is complete. Thank you.',
      bodyFil: 'Kumpleto na ang CAM-AST-$_yr-000021. Salamat.',
      at: DemoClock.iso(-37, hour: 14, minute: 16),
    ),
    n(
      1019,
      category: 'community',
      pill: 'Event',
      link: '/citizen/events?event=evt-tree-planting',
      en: 'Your e-certificate is ready: Tree Planting Activity',
      fil: 'Handa na ang iyong e-certificate: Tree Planting Activity',
      bodyEn: 'Thank you for joining. Open the event to view or save your Certificate of Participation.',
      bodyFil: 'Salamat sa pakikilahok. Buksan ang event para makita o i-save ang iyong Certificate of Participation.',
      at: DemoClock.iso(-38, hour: 9, minute: 0),
    ),
    n(
      1024,
      category: 'events',
      link: '/citizen/appointments',
      en: 'Reminder: your appointment is tomorrow',
      fil: 'Paalala: bukas na ang iyong appointment',
      bodyEn: 'Municipal Social Welfare and Development Office, 8:30 AM. Bring a valid ID and your reference number.',
      bodyFil: 'Municipal Social Welfare and Development Office, 8:30 AM. Magdala ng valid ID at ng iyong reference number.',
      at: DemoClock.iso(-44, hour: 16, minute: 0),
    ),
    n(
      1020,
      category: 'dokyu',
      pill: 'Released',
      ref: 'CAM-DOC-${_yrAt(-48)}-000088',
      link: '/citizen/document-requests/CAM-DOC-${_yrAt(-48)}-000088',
      en: 'Released: Barangay Clearance',
      fil: 'Naibigay na: Barangay Clearance',
      bodyEn: 'You received your Barangay Clearance. Thank you.',
      bodyFil: 'Natanggap mo na ang iyong Barangay Clearance. Salamat.',
      at: DemoClock.iso(-46, hour: 9, minute: 46),
    ),
    n(
      1025,
      category: 'community',
      pill: 'Balita',
      link: '/citizen/announcements?post=95',
      en: 'New in Balita: 1.2 tonnes of waste cleared from Tumpa Creek',
      fil: 'Bago sa Balita: 1.2 toneladang basura, nalinis sa Tumpa Creek',
      bodyEn: 'Thank you to the 46 volunteers who joined the creek clean-up.',
      bodyFil: 'Salamat sa 46 na volunteer na sumali sa paglilinis ng sapa.',
      at: DemoClock.iso(-57, hour: 16, minute: 0),
    ),
    n(
      1021,
      category: 'dokyu',
      pill: 'Mark to Release',
      ref: 'CAM-DOC-${_yrAt(-101)}-000057',
      link: '/citizen/document-requests/CAM-DOC-${_yrAt(-101)}-000057',
      en: 'Ready to claim: certified copy of a birth certificate',
      fil: 'Handa nang kunin: certified copy ng birth certificate',
      bodyEn: 'Your copy is ready. Bring a valid ID to the Civil Registrar at Camalig Municipal Hall.',
      bodyFil: 'Handa na ang iyong kopya. Magdala ng valid ID sa Civil Registrar sa Camalig Municipal Hall.',
      at: DemoClock.iso(-97, hour: 15, minute: 40),
    ),
    n(
      1026,
      category: 'sakuna',
      link: '/citizen/emergency',
      en: 'Typhoon: Signal No. 2 over Albay',
      fil: 'Bagyo: Signal No. 2 sa Albay',
      bodyEn:
          'Pre-emptive evacuation of puroks along the river channels and in lahar-prone areas starts at 10:00 AM. Go to '
          'your assigned evacuation center.',
      bodyFil:
          'Magsisimula ng 10:00 AM ang pre-emptive evacuation sa mga purok sa tabi ng mga ilog at sa mga lugar na '
          'maaaring daanan ng lahar. Pumunta sa itinalagang evacuation center.',
      at: DemoClock.iso(-131, hour: 6, minute: 0),
    ),
    n(
      1022,
      category: 'tulong',
      pill: 'Completed',
      ref: 'CAM-AST-${_yrAt(-205)}-000011',
      link: '/citizen/assistance-requests/CAM-AST-${_yrAt(-205)}-000011',
      en: 'Your Burial Assistance was released',
      fil: 'Naibigay na ang iyong Burial Assistance',
      bodyEn: 'CAM-AST-${_yrAt(-205)}-000011 is complete. Our condolences to your family.',
      bodyFil: 'Kumpleto na ang CAM-AST-${_yrAt(-205)}-000011. Taos-pusong pakikiramay sa inyong pamilya.',
      at: DemoClock.iso(-199, hour: 14, minute: 6),
    ),
    n(
      1027,
      category: 'community',
      pill: 'Balita',
      link: '/citizen/announcements?post=84',
      en: 'New in Balita: the new Municipal scholars are listed',
      fil: 'Bago sa Balita: nakalista na ang mga bagong Municipal scholar',
      bodyEn: 'See the list and the schedule of the orientation for scholars and parents.',
      bodyFil: 'Tingnan ang listahan at ang iskedyul ng orientation para sa mga scholar at magulang.',
      at: DemoClock.iso(-200, hour: 15, minute: 0),
    ),
    n(
      1023,
      category: 'tulong',
      pill: 'Rejected',
      ref: 'CAM-AST-${_yrAt(-236)}-000009',
      link: '/citizen/assistance-requests/CAM-AST-${_yrAt(-236)}-000009',
      en: 'Not approved: Educational Assistance',
      fil: 'Hindi na-approve: Educational Assistance',
      bodyEn: 'Your application arrived after this round had closed. Open the request to see the reason.',
      bodyFil: 'Dumating ang iyong aplikasyon matapos magsara ang round na ito. Buksan ang request para makita ang dahilan.',
      at: DemoClock.iso(-228, hour: 10, minute: 11),
    ),
    n(
      1002,
      category: 'account',
      pill: 'Verified',
      link: '/citizen/profile#resident-profile',
      en: 'Your Resident Profile is verified',
      fil: 'Beripikado na ang iyong Resident Profile',
      bodyEn: 'Barangay Tumpa confirmed your household and family details.',
      bodyFil: 'Kinumpirma ng Barangay Tumpa ang detalye ng iyong sambahayan at pamilya.',
      at: DemoClock.iso(_joined + 15, hour: 11, minute: 20),
    ),
    n(
      1001,
      category: 'account',
      pill: 'Verified',
      ref: DemoIdentity.accountNo,
      link: '/citizen/profile',
      en: 'Your account is verified',
      fil: 'Beripikado na ang iyong account',
      bodyEn: 'You can now request documents and assistance from the Municipality of Camalig.',
      bodyFil: 'Maaari ka nang humiling ng dokumento at tulong mula sa Bayan ng Camalig.',
      at: DemoClock.iso(_joined, hour: 8, minute: 21),
    ),
  ];
}

DemoReply? _notificationsRoute(DemoRequest r) {
  final s = r.segments;
  if (s.length == 2 && r.isGet) return DemoReply(_notifications());
  if (r.method != 'POST') return null;
  if (r.path == '/citizen/notifications/read-all') {
    for (final n in _notifications()) {
      _readNotifications.add(n['id'] as int);
    }
    return const DemoReply({'unread': 0});
  }
  if (s.length == 4 && s[3] == 'read') {
    final id = int.tryParse(s[2]);
    if (id == null) return _notFound('notification');
    _readNotifications.add(id);
    return const DemoReply({'unread': false});
  }
  return null;
}

// ---- Support tickets: GET/POST /citizen/support/tickets,
// GET .../{ref}, POST .../{ref}/reply ---------------------------------------
// SupportTicket.fromJson; status Submitted / Under Review / Completed /
// Cancelled (ticketStatusNote).

final List<Map<String, dynamic>> _tickets = [
  {
    'ref': 'TKT-$_yr-0241',
    'category': 'App Problem',
    'subject': 'The app logs me out after updating',
    'body': 'After the last update the app asked me to sign in again twice in one day.',
    'status': 'Under Review',
    'response': 'Which phone are you using? We will look into it.',
    'responded_at': DemoClock.iso(-2, hour: 11, minute: 10),
    'created_at': DemoClock.iso(-3, hour: 19, minute: 45),
    'attachment': null,
    'office': 'Municipal ICT Office',
    'request_ref': null,
    'messages_count': 1,
    'messages': [
      {'from': 'staff', 'name': 'Municipal ICT Office', 'body': 'Which phone are you using? We will look into it.', 'at': DemoClock.iso(-2, hour: 11, minute: 10)},
    ],
  },
  {
    'ref': 'TKT-${_yrAt(-20)}-0214',
    'category': 'Dokyu',
    'subject': 'When can I claim my Certificate of Indigency?',
    'body': 'I am at the farm from early in the morning. Can I claim it in the afternoon?',
    'status': 'Completed',
    'response': 'Yes, the barangay hall releases documents until 5:00 PM on weekdays.',
    'responded_at': DemoClock.iso(-19, hour: 9, minute: 30),
    'created_at': DemoClock.iso(-20, hour: 5, minute: 48),
    'attachment': null,
    'office': 'Barangay Tumpa',
    'request_ref': 'CAM-DOC-$_yr-000102',
    'messages_count': 3,
    'messages': [
      {
        'from': 'staff',
        'name': 'Barangay Tumpa',
        'body': 'Yes, the barangay hall releases documents until 5:00 PM on weekdays.',
        'at': DemoClock.iso(-19, hour: 9, minute: 30),
      },
      {'from': 'resident', 'body': 'Thank you po. I booked a time in Appointments.', 'at': DemoClock.iso(-19, hour: 12, minute: 2)},
      {'from': 'staff', 'name': 'Barangay Tumpa', 'body': 'Noted. See you then.', 'at': DemoClock.iso(-19, hour: 13, minute: 15)},
    ],
  },
  {
    'ref': 'TKT-${_yrAt(-45)}-0187',
    'category': 'Dokyu',
    'subject': 'My middle name is misspelled on my Barangay Clearance',
    'body': 'The clearance I claimed today says "Santo" instead of "Santos". I need it for a job application this week.',
    'status': 'Completed',
    'response': 'Sorry about that. We corrected your name and reprinted the clearance; you can claim it at the barangay hall today.',
    'responded_at': DemoClock.iso(-45, hour: 10, minute: 20),
    'created_at': DemoClock.iso(-46, hour: 16, minute: 35),
    'attachment': null,
    'office': 'Barangay Tumpa',
    'request_ref': 'CAM-DOC-${_yrAt(-48)}-000088',
    'messages_count': 2,
    'messages': [
      {
        'from': 'staff',
        'name': 'Barangay Tumpa',
        'body': 'Sorry about that. We corrected your name and reprinted the clearance; you can claim it at the barangay hall today.',
        'at': DemoClock.iso(-45, hour: 10, minute: 20),
      },
      {'from': 'resident', 'body': 'Got it already. Salamat po!', 'at': DemoClock.iso(-45, hour: 15, minute: 2)},
    ],
  },
  {
    'ref': 'TKT-${_yrAt(-112)}-0133',
    'category': 'Technical Issue',
    'subject': 'Notifications stopped coming',
    'body': 'I did not get a notification when my request moved to the next step.',
    'status': 'Cancelled',
    'response':
        'We asked which phone you use but did not hear back, so we closed this ticket. If it happens again, start a new '
        'one and we will look into it.',
    'responded_at': DemoClock.iso(-97, hour: 9, minute: 0),
    'created_at': DemoClock.iso(-112, hour: 20, minute: 14),
    'attachment': null,
    'office': 'Municipal ICT Office',
    'request_ref': null,
    'messages_count': 2,
    'messages': [
      {
        'from': 'staff',
        'name': 'Municipal ICT Office',
        'body': 'Thank you for telling us. Which phone are you using, and are notifications allowed for the app in Settings?',
        'at': DemoClock.iso(-111, hour: 10, minute: 5),
      },
      {
        'from': 'staff',
        'name': 'Municipal ICT Office',
        'body':
            'We asked which phone you use but did not hear back, so we closed this ticket. If it happens again, start a '
            'new one and we will look into it.',
        'at': DemoClock.iso(-97, hour: 9, minute: 0),
      },
    ],
  },
  {
    'ref': 'TKT-${_yrAt(_joined - 1)}-0052',
    'category': 'Account & Login',
    'subject': 'My ID photo keeps getting rejected',
    'body': 'I tried to upload my PhilSys ID three times and it says the photo is not clear.',
    'status': 'Completed',
    'response':
        'Take the photo on a flat, plain surface in good light, with the whole card inside the frame and no glare on '
        'the text. If it still fails, the Public Assistance Desk at Municipal Hall can help you in person.',
    'responded_at': DemoClock.iso(_joined - 1, hour: 14, minute: 30),
    'created_at': DemoClock.iso(_joined - 2, hour: 21, minute: 3),
    'attachment': null,
    'office': 'Municipal ICT Office',
    'request_ref': null,
    'messages_count': 2,
    'messages': [
      {
        'from': 'staff',
        'name': 'Municipal ICT Office',
        'body':
            'Take the photo on a flat, plain surface in good light, with the whole card inside the frame and no glare on '
            'the text. If it still fails, the Public Assistance Desk at Municipal Hall can help you in person.',
        'at': DemoClock.iso(_joined - 1, hour: 14, minute: 30),
      },
      {'from': 'resident', 'body': 'It worked this time. Thank you!', 'at': DemoClock.iso(_joined - 1, hour: 18, minute: 44)},
    ],
  },
];

int _nextTicket = 250;

Map<String, dynamic> _newTicket({
  required String category,
  required String subject,
  required String body,
  String? requestRef,
}) {
  final row = {
    'ref': 'TKT-$_yr-${_seq(_nextTicket++, 4)}',
    'category': category,
    'subject': subject,
    'body': body,
    'status': 'Submitted',
    'response': null,
    'responded_at': null,
    'created_at': DemoClock.minutesAgo(0),
    'attachment': null,
    'office': null,
    'request_ref': requestRef,
    'messages_count': 0,
    'messages': <Map<String, dynamic>>[],
  };
  _tickets.insert(0, row);
  return row;
}

DemoReply? _supportRoute(DemoRequest r) {
  final s = r.segments;
  if (s.length < 3 || s[2] != 'tickets') return null;
  if (s.length == 3) {
    if (r.isGet) return DemoReply(_tickets);
    if (r.method != 'POST') return null;
    // JSON, or multipart with an attachment (no readable fields here).
    final b = r.body ?? const <String, dynamic>{};
    return DemoReply(
      _newTicket(
        category: (b['category'] as String?) ?? 'Other',
        subject: (b['subject'] as String?) ?? 'Support request',
        body: (b['body'] as String?) ?? '',
        requestRef: b['request_ref'] as String?,
      ),
    );
  }
  final ticket = _tickets.where((t) => t['ref'] == s[3]).firstOrNull;
  if (s.length == 4 && r.isGet) return ticket == null ? _notFound('ticket') : DemoReply(ticket);
  if (s.length == 5 && s[4] == 'reply' && r.method == 'POST') {
    if (ticket == null) return _notFound('ticket');
    if (ticket['status'] == 'Cancelled') {
      return const DemoReply.error(
        409,
        code: 'TICKET_CLOSED',
        en: 'This ticket is closed. Start a new one if you still need help.',
        fil: 'Sarado na ang ticket na ito. Magsimula ng bago kung kailangan mo pa ng tulong.',
      );
    }
    final message = ((r.body?['message'] as String?) ?? '').trim();
    if (message.isNotEmpty) {
      (ticket['messages'] as List).add({'from': 'resident', 'body': message, 'at': DemoClock.minutesAgo(0)});
      ticket['messages_count'] = (ticket['messages'] as List).length;
      if (ticket['status'] == 'Completed') ticket['status'] = 'Submitted';
    }
    return DemoReply(ticket);
  }
  return null;
}

// ---- Data requests: GET/POST /citizen/data-requests -----------------------
// DataRequest.fromJson; kinds from AccountPrivacyService.

final List<Map<String, dynamic>> _dataRequests = [
  {
    'ref': 'DRQ-${_yrAt(-25)}-0008',
    'kind': 'access',
    'detail': 'I would like to see what information the Municipality holds about my household.',
    'status': 'Completed',
    'resolution': 'A summary of your records was sent to your email. Your Resident Profile shows the same.',
    'submitted_at': DemoClock.iso(-25, hour: 20, minute: 10),
    'resolved_at': DemoClock.iso(-21, hour: 14),
    'reason': null,
    'requested': null,
  },
  {
    'ref': 'DRQ-${_yrAt(-296)}-0002',
    'kind': 'correction',
    'detail': "My son's birthdate in our household record is wrong. He was born on July 23, 2011, not July 3.",
    'status': 'Completed',
    'resolution': 'Corrected. Your Resident Profile now shows the right birthdate for Jose.',
    'submitted_at': DemoClock.iso(-296, hour: 19, minute: 32),
    'resolved_at': DemoClock.iso(-292, hour: 10, minute: 5),
    'reason': null,
    'requested': null,
  },
];

int _nextDataRequest = 12;

DemoReply? _dataRequestsRoute(DemoRequest r) {
  if (r.segments.length != 2) return null;
  if (r.isGet) return DemoReply(_dataRequests);
  if (r.method != 'POST') return null;
  // JSON (a data request), or multipart (a name change with its proof).
  final b = r.body ?? const <String, dynamic>{};
  final kind = (b['kind'] as String?) ?? 'access';
  final row = {
    'ref': 'DRQ-$_yr-${_seq(_nextDataRequest++, 4)}',
    'kind': kind,
    'detail': (b['detail'] as String?) ?? '',
    'status': 'Submitted',
    'resolution': null,
    'submitted_at': DemoClock.minutesAgo(0),
    'resolved_at': null,
    'reason': b['reason'],
    'requested': kind == 'name_change'
        ? {'first_name': b['first_name'], 'middle_name': b['middle_name'], 'last_name': b['last_name']}
        : null,
  };
  _dataRequests.insert(0, row);
  return DemoReply(row);
}

// ---- Incident reports: GET /citizen/incidents, GET .../{ref},
// POST /citizen/incidents ---------------------------------------------------
// RequestsService._incidentFrom / _incidentDetailFrom (refs start INC-);
// statuses from IncidentLifecycle (incident_status.dart).

final List<Map<String, dynamic>> _incidents = [
  {
    'ref': 'INC-$_yr-00031',
    'title': 'Fallen coconut tree blocking the road',
    'type': 'Fallen Tree',
    'severity': 'Medium',
    'barangay': DemoIdentity.barangay,
    'sitio': DemoIdentity.purok,
    'description': 'A coconut tree fell across the road near the chapel. Tricycles cannot pass.',
    'status': 'Processing',
    'source': 'Mobile App',
    'reported': DemoClock.minutesAgo(215),
    'lat': 13.1818,
    'lng': 123.6535,
    'photos': <Object>[],
    'timeline': [
      {'status': 'Under Verification', 'verb': 'validate', 'at': DemoClock.minutesAgo(195)},
      {'status': 'Processing', 'verb': 'dispatch', 'at': DemoClock.minutesAgo(170)},
    ],
  },
  {
    'ref': 'INC-${_yrAt(-24)}-00012',
    'title': 'Knee-deep flooding on the barangay road by the creek',
    'type': 'Flood',
    'severity': 'High',
    'barangay': DemoIdentity.barangay,
    'sitio': 'Purok 1',
    'description': 'Heavy rain and the creek has overflowed. Water is entering houses along the creek.',
    'status': 'Completed',
    'source': 'Mobile App',
    'reported': DemoClock.iso(-24, hour: 5, minute: 40),
    'lat': 13.1803,
    'lng': 123.6516,
    'photos': <Object>[],
    'timeline': [
      {'status': 'Under Verification', 'verb': 'validate', 'at': DemoClock.iso(-24, hour: 5, minute: 55)},
      {'status': 'Assigned', 'verb': 'assign', 'at': DemoClock.iso(-24, hour: 6, minute: 5)},
      {'status': 'Processing', 'verb': 'dispatch', 'at': DemoClock.iso(-24, hour: 6, minute: 20)},
      {'status': 'Completed', 'verb': 'resolve', 'at': DemoClock.iso(-24, hour: 11, minute: 30)},
    ],
  },
  {
    'ref': 'INC-${_yrAt(-131)}-00007',
    'title': 'Power line down across Purok 3 road',
    'type': 'Downed Power Line',
    'severity': 'High',
    'barangay': DemoIdentity.barangay,
    'sitio': DemoIdentity.purok,
    'description': 'Strong winds brought down a power line near the chapel. The wire is on the road; people are keeping away.',
    'status': 'Completed',
    'source': 'Mobile App',
    'reported': DemoClock.iso(-131, hour: 15, minute: 12),
    'lat': 13.1814,
    'lng': 123.6540,
    'photos': <Object>[],
    'timeline': [
      {'status': 'Under Verification', 'verb': 'validate', 'at': DemoClock.iso(-131, hour: 15, minute: 20)},
      {'status': 'Assigned', 'verb': 'assign', 'at': DemoClock.iso(-131, hour: 15, minute: 26)},
      {'status': 'Processing', 'verb': 'dispatch', 'at': DemoClock.iso(-131, hour: 15, minute: 40)},
      {'status': 'Completed', 'verb': 'resolve', 'at': DemoClock.iso(-130, hour: 10, minute: 15)},
    ],
  },
  {
    'ref': 'INC-${_yrAt(-262)}-00002',
    'title': 'No water in Purok 3 since yesterday',
    'type': 'Water Interruption',
    'severity': 'Low',
    'barangay': DemoIdentity.barangay,
    'sitio': DemoIdentity.purok,
    'description': 'No water from the tap since yesterday morning. Our neighbors have none either.',
    'status': 'Archived',
    'source': 'Mobile App',
    'reported': DemoClock.iso(-262, hour: 7, minute: 5),
    'lat': 13.1821,
    'lng': 123.6532,
    'photos': <Object>[],
    'timeline': [
      {'status': 'Under Verification', 'verb': 'validate', 'at': DemoClock.iso(-262, hour: 8, minute: 30)},
      {'status': 'Archived', 'verb': 'close', 'at': DemoClock.iso(-262, hour: 16, minute: 0)},
    ],
  },
];

int _nextIncident = 40;

/// A coordinate as the app sends it: a number, or the string of one.
double? _coord(Object? v) => v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

DemoReply? _incidentsRoute(DemoRequest r) {
  final s = r.segments;
  if (s.length == 2) {
    if (r.isGet) return DemoReply(_incidents);
    if (r.method != 'POST') return null;
    // JSON, or multipart with photos (the photos themselves are not kept).
    final b = r.body ?? const <String, dynamic>{};
    final uuid = b['client_uuid'];
    final again = uuid == null ? null : _incidents.where((i) => i['client_uuid'] == uuid).firstOrNull;
    if (again != null) return DemoReply(again);
    final row = <String, dynamic>{
      'ref': 'INC-$_yr-${_seq(_nextIncident++)}',
      'title': b['title'] ?? 'Incident report',
      'type': b['type'] ?? 'Other',
      'severity': b['severity'] ?? 'Medium',
      'barangay': b['barangay'] ?? DemoIdentity.barangay,
      'sitio': b['sitio'],
      'description': b['description'],
      'status': 'Submitted',
      'source': 'Mobile App',
      'reported': DemoClock.minutesAgo(0),
      'lat': _coord(b['lat']),
      'lng': _coord(b['lng']),
      'photos': <Object>[],
      'timeline': <Object>[],
      'client_uuid': uuid,
    };
    _incidents.insert(0, row);
    return DemoReply(row);
  }
  if (s.length == 3 && r.isGet) {
    final row = _incidents.where((i) => i['ref'] == s[2]).firstOrNull;
    return row == null ? _notFound('report') : DemoReply(row);
  }
  return null;
}

// ---- Sakuna: GET/PUT/DELETE /citizen/sakuna/household, GET .../records,
// POST .../records/report, POST .../relief/{ref}/acknowledge ----------------
// ShelterRecordsService (HouseholdList / ShelterRecords / ReliefItem).

Map<String, dynamic>? _household = {
  'barangay': DemoIdentity.barangay,
  'sitio': null,
  'purok': DemoIdentity.purok,
  'members': [
    {'name': DemoIdentity.fullName, 'relation': 'Head', 'sex': DemoIdentity.sex, 'dob': DemoIdentity.birthdate, 'vulnerability': null},
    {'name': _spouseName, 'relation': 'Spouse', 'sex': 'Female', 'dob': _spouseDob, 'vulnerability': null},
    {'name': _childName, 'relation': 'Son', 'sex': 'Male', 'dob': _childDob, 'vulnerability': 'Child (under 18)'},
    {'name': _daughterName, 'relation': 'Daughter', 'sex': 'Female', 'dob': _daughterDob, 'vulnerability': 'Child (under 18)'},
  ],
  'updated_at': DemoClock.iso(-50, hour: 16),
};

/// Where the family stayed in the floods last month, and in the typhoon
/// before that.
const _center = 'Barangay Tumpa Covered Court';
const _school = 'Tumpa Elementary School';

Map<String, dynamic> _reliefItem(
  String ref,
  String operation,
  String item,
  int quantity,
  String unit,
  int days,
  int hour,
  String where, {
  bool acknowledged = true,
}) => {
  'ref': ref,
  'operation': operation,
  'item': item,
  'quantity': quantity,
  'unit': unit,
  'released_at': DemoClock.iso(days, hour: hour),
  'where': where,
  'acknowledgement': acknowledged ? 'received' : null,
  'acknowledged_at': acknowledged ? DemoClock.iso(days, hour: hour + 2) : null,
  'can_acknowledge': !acknowledged,
};

final List<Map<String, dynamic>> _relief = [
  _reliefItem('REL-${_yrAt(-23)}-00118', 'Flood response, round 1', 'Family Food Pack', 1, 'pack', -23, 10, _center),
  _reliefItem('REL-${_yrAt(-21)}-00131', 'Flood response, round 2', 'Hygiene Kit', 1, 'kit', -21, 14, _center, acknowledged: false),
  _reliefItem('REL-${_yrAt(-130)}-00064', 'Typhoon response, round 1', 'Family Food Pack', 2, 'pack', -130, 9, _school),
  _reliefItem('REL-${_yrAt(-129)}-00071', 'Typhoon response, round 1', 'Sleeping Kit', 1, 'kit', -129, 15, _school),
  _reliefItem('REL-${_yrAt(-127)}-00090', 'Typhoon response, round 2', 'Family Food Pack', 1, 'pack', -127, 10, _center),
];

List<Map<String, dynamic>> get _family => [
  {'name': DemoIdentity.fullName, 'relation': 'Head'},
  {'name': _spouseName, 'relation': 'Spouse'},
  {'name': _childName, 'relation': 'Son'},
  {'name': _daughterName, 'relation': 'Daughter'},
];

Map<String, dynamic> _shelterRecords() => {
  'enabled': true,
  'linked': true,
  'stays': [
    {
      'ref': 'EVF-${_yrAt(-25)}-00042',
      'status': 'Completed',
      'center': _center,
      'checked_in': DemoClock.iso(-25, hour: 19, minute: 40),
      'checked_out': DemoClock.iso(-21, hour: 16),
      'member_count': 4,
      'members': _family,
    },
    {
      'ref': 'EVF-${_yrAt(-131)}-00017',
      'status': 'Completed',
      'center': _school,
      'checked_in': DemoClock.iso(-131, hour: 11, minute: 15),
      'checked_out': DemoClock.iso(-129, hour: 17, minute: 30),
      'member_count': 4,
      'members': _family,
    },
  ],
  'relief': _relief,
};

DemoReply? _sakunaRoute(DemoRequest r) {
  final s = r.segments;
  if (s.length < 3) return null;
  if (s.length == 3 && s[2] == 'household') {
    switch (r.method) {
      case 'GET':
        return DemoReply({'enabled': true, 'household': _household});
      case 'PUT':
        final b = r.body ?? const <String, dynamic>{};
        _household = {
          'barangay': b['barangay'] ?? DemoIdentity.barangay,
          'sitio': b['sitio'],
          'purok': b['purok'],
          'members': b['members'] ?? <Object>[],
          'updated_at': DemoClock.minutesAgo(0),
        };
        return DemoReply({'enabled': true, 'household': _household});
      case 'DELETE':
        _household = null;
        return const DemoReply({'enabled': true, 'household': null});
    }
    return null;
  }
  if (s.length == 3 && s[2] == 'records' && r.isGet) return DemoReply(_shelterRecords());
  if (r.path == '/citizen/sakuna/records/report' && r.method == 'POST') {
    final b = r.body ?? const <String, dynamic>{};
    final ticket = _newTicket(
      category: 'Other',
      subject: 'Shelter or relief record: ${b['ref'] ?? ''}'.trim(),
      body: (b['message'] as String?) ?? '',
    );
    return DemoReply({'ticket': ticket['ref'], 'status': 'Submitted'});
  }
  if (s.length == 5 && s[2] == 'relief' && s[4] == 'acknowledge' && r.method == 'POST') {
    final item = _relief.where((i) => i['ref'] == s[3]).firstOrNull;
    if (item == null) return _notFound('relief record');
    item['acknowledgement'] = r.body?['received'] == false ? 'not_received' : 'received';
    item['acknowledged_at'] = DemoClock.minutesAgo(0);
    item['can_acknowledge'] = false;
    return DemoReply(item);
  }
  return null;
}

// ---- Pop-ups: GET /citizen/popups/active, POST .../{id}/seen|dismiss -------
// OccasionGreeting.fromApi: the Municipality's current announcement, shown once (no
// image), opening its Balita post.

const _welcomeId = 9001;
bool _welcomeSeen = false;

/// The resident's birthday greeting (it is always his birthday: see
/// DemoIdentity.birthdate), first; the Municipality's announcement after it.
const _birthdayId = 9002;
bool _birthdaySeen = false;

DemoReply? _popupsRoute(DemoRequest r) {
  final s = r.segments;
  if (r.path == '/citizen/popups/active' && r.isGet) {
    if (!_birthdaySeen) {
      return const DemoReply({
        'id': _birthdayId,
        'title': DemoIdentity.birthdayTitle,
        'message':
            'Maligayang kaarawan mula sa Bayan ng Camalig! May your year ahead be full of good health, a good '
            'harvest and time with your family. Thank you for being part of our community.',
        'type': 'birthday',
        'type_label': {'en': 'Birthday', 'fil': 'Kaarawan'},
        'image_url': null,
        'birthday': true,
        'dismissible': true,
        'post_id': null,
        'button': null,
      });
    }
    if (_welcomeSeen) return const DemoReply(null);
    return const DemoReply({
      'id': _welcomeId,
      'title': 'Libreng Medical at Dental Mission',
      'message':
          'Magandang araw, ka-Camalig! Free check-ups, dental care and basic medicines at the Rural Health Unit this '
          'week. Senior citizens, persons with disability and pregnant women are served first. Register in Events so '
          'the Municipal Health Office can prepare enough medicines.',
      'type': 'custom',
      'type_label': {'en': 'From Municipal Hall', 'fil': 'Mula sa Municipal Hall'},
      'image_url': null,
      'birthday': false,
      'dismissible': true,
      'post_id': 103,
      'button': null,
    });
  }
  if (s.length == 4 && (s[3] == 'seen' || s[3] == 'dismiss') && r.method == 'POST') {
    final id = int.tryParse(s[2]);
    if (id == _welcomeId) _welcomeSeen = true;
    if (id == _birthdayId) _birthdaySeen = true;
    return const DemoReply(<String, Object>{});
  }
  return null;
}

// ---- Account: POST /citizen/profile/contact, .../contact/verify,
// POST /citizen/profile/photo -----------------------------------------------
// CitizenSessionService.requestContactChange / verifyContactChange /
// uploadProfilePhoto (ProfilePhotoView.fromApi).

Map<String, String>? _pendingContact;

String _mask(String channel, String value) {
  if (channel == 'email') {
    final at = value.indexOf('@');
    return at <= 1 ? value : '${value[0]}***${value.substring(at)}';
  }
  final digits = value.replaceAll(RegExp(r'\D'), '');
  return digits.length < 4 ? value : '•••• ••• ${digits.substring(digits.length - 4)}';
}

DemoReply? _profileRoute(DemoRequest r) {
  if (r.method != 'POST') return null;
  if (r.path == '/citizen/profile/contact') {
    final channel = (r.body?['channel'] as String?) ?? 'email';
    final value = ((r.body?['value'] as String?) ?? '').trim();
    _pendingContact = {'channel': channel, 'value': value};
    return DemoReply({'destination': _mask(channel, value), 'channel': channel});
  }
  if (r.path == '/citizen/profile/contact/verify') {
    final code = ((r.body?['code'] as String?) ?? '').trim();
    final pending = _pendingContact;
    if (pending == null || code.isEmpty) {
      return const DemoReply.error(
        422,
        code: 'INVALID_CODE',
        en: 'That code is not right. Check it and try again.',
        fil: 'Mali ang code. Suriin at subukang muli.',
      );
    }
    _pendingContact = null;
    final key = pending['channel'] == 'mobile' ? 'mobile' : 'email';
    DemoBackend.applyProfileEdits({key: pending['value']});
    return DemoReply(DemoBackend.profile());
  }
  if (r.path == '/citizen/profile/photo') {
    // The approved photo stays until an officer reviews the new one, and the
    // next profile read says the same (it used to lose both).
    final photo = {
      'url': DemoIdentity.photoUrl,
      'latest': {'status': 'Pending Review', 'remarks': null},
      'can_change': false,
      'next_change_at': DemoClock.iso(182),
      'change_months': 6,
    };
    DemoBackend.applyProfileEdits({'photo': photo});
    return DemoReply(photo);
  }
  return null;
}
