/// The Resident Profiling data model — the mobile-side half of the Web
/// Admin's Constituents module (Individuals / Families / Households /
/// Pending Validation). This is entirely frontend simulation: no network
/// call is made anywhere in this file or in ResidentProfileService.
/// [Individual], [Family], and [Household] are shaped so a future backend
/// developer can map them 1:1 onto Constituents tables — see the class
/// docs below for the exact mapping each is meant to support.
///
/// Relationship rules (kept intentionally simple for this prototype):
/// - One Individual belongs to zero or one primary Family.
/// - One Family contains one or more Individuals (by ID reference, never
///   duplicated inline).
/// - One Family belongs to one Household.
/// - One Household can reference more than one Family.
library;

import '../services/json_read.dart';
import '../utils/age_calculator.dart';
import 'citizen_account.dart';
import '../l10n/tr.dart';

/// Where a Constituents record originated — lets a future Web Admin
/// distinguish citizen self-service submissions from barangay encoding.
class RecordSource {
  static const mobileApp = 'Mobile App';
  static const barangayEncoder = 'Barangay Encoder';
}

enum VerificationStatus { draft, incomplete, pendingVerification, needsCorrection, verified }

extension VerificationStatusX on VerificationStatus {
  String get label => switch (this) {
        VerificationStatus.draft => 'Draft',
        VerificationStatus.incomplete => 'Incomplete',
        VerificationStatus.pendingVerification => 'Pending Verification',
        VerificationStatus.needsCorrection => 'Needs Correction',
        VerificationStatus.verified => 'Verified',
      };

  /// The short citizen-facing explanation shown under the status label —
  /// see Section 13 of the spec for the exact copy per state.
  String get citizenMessage => switch (this) {
        VerificationStatus.draft => tr('Complete your resident and household information.'),
        VerificationStatus.incomplete => tr('Continue your Resident Profile.'),
        VerificationStatus.pendingVerification => tr('Camalig LGU is reviewing your submission.'),
        VerificationStatus.needsCorrection => tr('Some information needs to be updated.'),
        VerificationStatus.verified => tr('Your resident profile has been verified.'),
      };
}

/// Whether a profiling section (Personal/Family/Household) is untouched,
/// partly filled, or has everything its required-field checklist needs.
enum SectionStatus { notStarted, inProgress, complete }

extension SectionStatusX on SectionStatus {
  String get label => switch (this) {
        SectionStatus.notStarted => 'Not Started',
        SectionStatus.inProgress => 'In Progress',
        SectionStatus.complete => 'Complete',
      };
}

/// A single Constituents "Individual" record — the citizen's own personal
/// information (Step 1) or one family member added in Step 2. Maps to Web
/// Admin: Constituents > Individuals.
class Individual {
  final String individualId;
  String firstName;
  String middleName;
  String lastName;
  String suffix;
  String sex;
  DateTime? birthdate;
  String civilStatus;
  String mobile;
  String email;
  String barangay;
  String sitioPurok;
  String completeAddress;
  String occupation;

  /// The occupation on the DRRM list (owner, 2026-10-29): its code, the
  /// words for an "Others, specify" item, and whether the person changed the
  /// choice here, so an unchanged choice is not sent again as a new one.
  String livelihoodCode;
  String livelihoodOther;
  bool livelihoodChanged;
  String educationalAttainment;

  /// A married woman's birth surname — distinct from [lastName] (her
  /// current/married surname). Only ever populated for a family member
  /// whose Web Admin constituent record actually specifies one (see
  /// ResidentProfileService's Perlita Master Profile alignment); blank for
  /// every other Individual, since nothing in this app's own forms
  /// currently captures it as a normal editable field.
  String maidenName;

  /// Reusable Educational-Assistance-sourced student facts — see
  /// ServiceRequestWizardScreen's own prefill block, which reads these the
  /// same way Date of Birth is already prefilled (a starting value in an
  /// otherwise-editable field, not the stricter locked/_MasterSourcedField
  /// treatment, since Personal Information has no dedicated UI for these
  /// yet). Field names match their ServiceFormField.key counterparts in
  /// mock_catalog.dart's tulong_educational/tulong_solo_parent formSpecs
  /// exactly, so the prefill lookup is a direct 1:1 mapping.
  String placeOfBirth;
  String schoolName;
  String yearOrGradeLevel;
  String degreeProgramOrCourse;
  String lastSchoolAverageGrade;
  String communityInvolvement;
  String postGraduationPlans;

  bool isSeniorCitizen;
  bool isPWD;
  bool isSoloParent;
  bool isVoter;

  /// 4Ps (Pantawid Pamilyang Pilipino Program) beneficiary — same
  /// "classification" treatment as the four flags above, added specifically
  /// so the Web Admin's own vulnerable-sector fact for a constituent can be
  /// reflected here without inventing a new, separate tagging system (see
  /// ResidentProfileService's Perlita Master Profile alignment).
  bool isFourPsBeneficiary;
  String? photoPath;
  /// The profile photo's own bytes, base64-encoded — the source of truth
  /// for display everywhere (see utils/demo_resident_photo.dart's
  /// [profileImageFor]) since, unlike [photoPath], it round-trips through
  /// SharedPreferences and survives on Flutter Web (where a picked file's
  /// path is a blob: URL that's already invalid on the next load). Set only
  /// via ResidentProfileService.updateProfilePhoto, never by the general
  /// Personal Information form save.
  String? photoBytesBase64;
  List<String> documentPaths;

  /// Empty for the head of the family; e.g. "Son", "Spouse" for members.
  String relationshipToHead;

  /// Family/dependent members frequently have no smartphone/account of
  /// their own — this must never be required. See Section 4.
  bool hasCamaligAccount;
  String? linkedCitizenAccountId;

  /// The server's own reference for this person (`RES-...`), once the
  /// barangay's record has them. Sent back with every resubmit, so the
  /// server updates the person instead of adding them again.
  String? serverRef;

  String? familyId;
  String? householdId;
  final String source;

  Individual({
    required this.individualId,
    this.firstName = '',
    this.middleName = '',
    this.lastName = '',
    this.suffix = '',
    this.sex = '',
    this.birthdate,
    this.civilStatus = '',
    this.mobile = '',
    this.email = '',
    this.barangay = '',
    this.sitioPurok = '',
    this.completeAddress = '',
    this.occupation = '',
    this.livelihoodCode = '',
    this.livelihoodOther = '',
    this.livelihoodChanged = false,
    this.educationalAttainment = '',
    this.maidenName = '',
    this.placeOfBirth = '',
    this.schoolName = '',
    this.yearOrGradeLevel = '',
    this.degreeProgramOrCourse = '',
    this.lastSchoolAverageGrade = '',
    this.communityInvolvement = '',
    this.postGraduationPlans = '',
    this.isSeniorCitizen = false,
    this.isPWD = false,
    this.isSoloParent = false,
    this.isVoter = false,
    this.isFourPsBeneficiary = false,
    this.photoPath,
    this.photoBytesBase64,
    List<String>? documentPaths,
    this.relationshipToHead = '',
    this.hasCamaligAccount = false,
    this.linkedCitizenAccountId,
    this.serverRef,
    this.familyId,
    this.householdId,
    this.source = RecordSource.mobileApp,
  }) : documentPaths = documentPaths ?? [];

  /// Family members are captured as a single "Full Name" field (Section
  /// 4); the citizen's own record splits first/middle/last/suffix
  /// (Section 3). Falls back to whatever was actually typed either way.
  String get fullName {
    if (middleName.trim().isEmpty && lastName.trim().isEmpty) return firstName.trim();
    final parts = [firstName, middleName, lastName].where((p) => p.trim().isNotEmpty).join(' ');
    return suffix.trim().isEmpty ? parts : '$parts ${suffix.trim()}';
  }

  int get age => birthdate == null ? 0 : calculateAge(birthdate!);

  Map<String, dynamic> toJson() => {
        'individualId': individualId,
        'firstName': firstName,
        'middleName': middleName,
        'lastName': lastName,
        'suffix': suffix,
        'sex': sex,
        'birthdate': birthdate?.toIso8601String(),
        'civilStatus': civilStatus,
        'mobile': mobile,
        'email': email,
        'barangay': barangay,
        'sitioPurok': sitioPurok,
        'completeAddress': completeAddress,
        'occupation': occupation,
        'livelihoodCode': livelihoodCode,
        'livelihoodOther': livelihoodOther,
        'livelihoodChanged': livelihoodChanged,
        'educationalAttainment': educationalAttainment,
        'maidenName': maidenName,
        'placeOfBirth': placeOfBirth,
        'schoolName': schoolName,
        'yearOrGradeLevel': yearOrGradeLevel,
        'degreeProgramOrCourse': degreeProgramOrCourse,
        'lastSchoolAverageGrade': lastSchoolAverageGrade,
        'communityInvolvement': communityInvolvement,
        'postGraduationPlans': postGraduationPlans,
        'isSeniorCitizen': isSeniorCitizen,
        'isPWD': isPWD,
        'isSoloParent': isSoloParent,
        'isVoter': isVoter,
        'isFourPsBeneficiary': isFourPsBeneficiary,
        'photoPath': photoPath,
        'photoBytesBase64': photoBytesBase64,
        'documentPaths': documentPaths,
        'relationshipToHead': relationshipToHead,
        'hasCamaligAccount': hasCamaligAccount,
        'linkedCitizenAccountId': linkedCitizenAccountId,
        'serverRef': serverRef,
        'familyId': familyId,
        'householdId': householdId,
        'source': source,
      };

  factory Individual.fromJson(Map<String, dynamic> json) => Individual(
        individualId: json['individualId'],
        firstName: json['firstName'] ?? '',
        middleName: json['middleName'] ?? '',
        lastName: json['lastName'] ?? '',
        suffix: json['suffix'] ?? '',
        sex: json['sex'] ?? '',
        birthdate: json['birthdate'] != null ? DateTime.parse(json['birthdate']) : null,
        civilStatus: json['civilStatus'] ?? '',
        mobile: json['mobile'] ?? '',
        email: json['email'] ?? '',
        barangay: json['barangay'] ?? '',
        sitioPurok: json['sitioPurok'] ?? '',
        completeAddress: json['completeAddress'] ?? '',
        occupation: json['occupation'] ?? '',
        livelihoodCode: JsonRead.string(json['livelihoodCode']) ?? '',
        livelihoodOther: JsonRead.string(json['livelihoodOther']) ?? '',
        livelihoodChanged: JsonRead.boolean(json['livelihoodChanged']) ?? false,
        educationalAttainment: json['educationalAttainment'] ?? '',
        maidenName: json['maidenName'] ?? '',
        placeOfBirth: json['placeOfBirth'] ?? '',
        schoolName: json['schoolName'] ?? '',
        yearOrGradeLevel: json['yearOrGradeLevel'] ?? '',
        degreeProgramOrCourse: json['degreeProgramOrCourse'] ?? '',
        lastSchoolAverageGrade: json['lastSchoolAverageGrade'] ?? '',
        communityInvolvement: json['communityInvolvement'] ?? '',
        postGraduationPlans: json['postGraduationPlans'] ?? '',
        isSeniorCitizen: json['isSeniorCitizen'] ?? false,
        isPWD: json['isPWD'] ?? false,
        isSoloParent: json['isSoloParent'] ?? false,
        isVoter: json['isVoter'] ?? false,
        isFourPsBeneficiary: json['isFourPsBeneficiary'] ?? false,
        photoPath: json['photoPath'],
        photoBytesBase64: json['photoBytesBase64'],
        documentPaths: (json['documentPaths'] as List?)?.cast<String>() ?? [],
        relationshipToHead: json['relationshipToHead'] ?? '',
        hasCamaligAccount: json['hasCamaligAccount'] ?? false,
        linkedCitizenAccountId: json['linkedCitizenAccountId'],
        serverRef: json['serverRef'],
        familyId: json['familyId'],
        householdId: json['householdId'],
        source: json['source'] ?? RecordSource.mobileApp,
      );
}

/// Maps to Web Admin: Constituents > Families. Individuals are referenced
/// by ID only (`headIndividualId` / `memberIndividualIds`) — never
/// duplicated inline — per Section 20's "don't duplicate the same
/// resident" rule.
class Family {
  final String familyId;
  String familyName;
  String headIndividualId;
  List<String> memberIndividualIds;
  String? householdId;
  String barangay;
  final String source;

  Family({
    required this.familyId,
    required this.familyName,
    required this.headIndividualId,
    List<String>? memberIndividualIds,
    this.householdId,
    this.barangay = '',
    this.source = RecordSource.mobileApp,
  }) : memberIndividualIds = memberIndividualIds ?? [];

  Map<String, dynamic> toJson() => {
        'familyId': familyId,
        'familyName': familyName,
        'headIndividualId': headIndividualId,
        'memberIndividualIds': memberIndividualIds,
        'householdId': householdId,
        'barangay': barangay,
        'source': source,
      };

  factory Family.fromJson(Map<String, dynamic> json) => Family(
        familyId: json['familyId'],
        familyName: json['familyName'] ?? '',
        headIndividualId: json['headIndividualId'] ?? '',
        memberIndividualIds: (json['memberIndividualIds'] as List?)?.cast<String>() ?? [],
        householdId: json['householdId'],
        barangay: json['barangay'] ?? '',
        source: json['source'] ?? RecordSource.mobileApp,
      );
}

/// One member of an [SimpleFamilyRef] other-family entry — just a name and
/// how they relate to that family's own head, never a full [Individual]
/// record. Other families sharing a household are acknowledged, not fully
/// encoded (see [SimpleFamilyRef]'s own doc comment), so this stays as
/// lightweight as the family-level fields it sits alongside.
class OtherFamilyMember {
  final String name;
  final String relationship;

  const OtherFamilyMember({required this.name, this.relationship = ''});

  Map<String, dynamic> toJson() => {'name': name, 'relationship': relationship};

  factory OtherFamilyMember.fromJson(Map<String, dynamic> json) =>
      OtherFamilyMember(name: json['name'] ?? '', relationship: json['relationship'] ?? '');
}

/// A lightweight reference to another family sharing this household, per
/// Section 7 — deliberately NOT a full [Family] record, since the citizen
/// is only acknowledging that family exists in the household, not
/// encoding a full Individuals-table record for each of its members. Still
/// captures who leads that family and who's in it (per the household
/// restructure's "family head, family members, relationship between
/// members" requirement) — just as plain name/relationship strings on this
/// entry rather than standalone [Individual] records with their own IDs.
/// A future Web Admin integration would resolve this to real Family +
/// Individuals records once one exists. `headName`/`members` default to
/// empty so existing persisted entries (saved before this field existed)
/// still parse cleanly — see [SimpleFamilyRef.fromJson].
class SimpleFamilyRef {
  final String familyId;
  final String familyName;
  final String headName;
  final List<OtherFamilyMember> members;

  const SimpleFamilyRef({
    required this.familyId,
    required this.familyName,
    this.headName = '',
    this.members = const [],
  });

  Map<String, dynamic> toJson() => {
        'familyId': familyId,
        'familyName': familyName,
        'headName': headName,
        'members': members.map((m) => m.toJson()).toList(),
      };

  factory SimpleFamilyRef.fromJson(Map<String, dynamic> json) => SimpleFamilyRef(
        familyId: json['familyId'],
        familyName: json['familyName'],
        headName: json['headName'] ?? '',
        members: (json['members'] as List? ?? []).map((m) => OtherFamilyMember.fromJson(m)).toList(),
      );
}

/// Maps to Web Admin: Constituents > Households. `familyIds` supports one
/// household containing multiple families (Section 7); resident/family
/// counts are derived from actual Family/Individual data rather than
/// re-entered by the citizen, so they can never drift out of sync.
class Household {
  final String householdId;
  String barangay;
  String sitioPurok;
  String completeAddress;
  String housingOwnership;
  String housingType;
  int numberOfRooms;
  String waterSource;
  String toiletFacility;
  String electricitySource;
  bool hasInternetAccess;

  /// Household-level economic fact — currently sourced only from an
  /// Educational Assistance application's "Parents' Monthly Income" (see
  /// ServiceRequestWizardScreen's own prefill block and
  /// ResidentProfileService's Perlita alignment migration), stored
  /// pre-formatted (e.g. "₱9,718") the same way ServiceRequest.fee already
  /// stores its own currency strings pre-formatted rather than as a raw
  /// number. Empty for every profile with nothing on file yet.
  String monthlyIncome;
  List<String> familyIds;
  List<SimpleFamilyRef> otherFamilies;
  final String source;

  /// The household's code in the barangay's resident registry
  /// (e.g. HH-2026-0004), as the server holds it: shown to the resident, never
  /// typed here. Null until the server has one (2026-10-27). [householdId]
  /// is this phone's own key, not this code.
  String? registryCode;

  Household({
    required this.householdId,
    this.barangay = '',
    this.sitioPurok = '',
    this.completeAddress = '',
    this.housingOwnership = '',
    this.housingType = '',
    this.numberOfRooms = 0,
    this.waterSource = '',
    this.toiletFacility = '',
    this.electricitySource = '',
    this.hasInternetAccess = false,
    this.monthlyIncome = '',
    List<String>? familyIds,
    List<SimpleFamilyRef>? otherFamilies,
    this.source = RecordSource.mobileApp,
    this.registryCode,
  })  : familyIds = familyIds ?? [],
        otherFamilies = otherFamilies ?? [];

  Map<String, dynamic> toJson() => {
        'householdId': householdId,
        'barangay': barangay,
        'sitioPurok': sitioPurok,
        'completeAddress': completeAddress,
        'housingOwnership': housingOwnership,
        'housingType': housingType,
        'numberOfRooms': numberOfRooms,
        'waterSource': waterSource,
        'toiletFacility': toiletFacility,
        'electricitySource': electricitySource,
        'monthlyIncome': monthlyIncome,
        'hasInternetAccess': hasInternetAccess,
        'familyIds': familyIds,
        'otherFamilies': otherFamilies.map((f) => f.toJson()).toList(),
        'source': source,
        'registryCode': registryCode,
      };

  factory Household.fromJson(Map<String, dynamic> json) => Household(
        householdId: json['householdId'],
        barangay: json['barangay'] ?? '',
        sitioPurok: json['sitioPurok'] ?? '',
        completeAddress: json['completeAddress'] ?? '',
        housingOwnership: json['housingOwnership'] ?? '',
        housingType: json['housingType'] ?? '',
        numberOfRooms: json['numberOfRooms'] ?? 0,
        waterSource: json['waterSource'] ?? '',
        toiletFacility: json['toiletFacility'] ?? '',
        electricitySource: json['electricitySource'] ?? '',
        hasInternetAccess: json['hasInternetAccess'] ?? false,
        monthlyIncome: json['monthlyIncome'] ?? '',
        familyIds: (json['familyIds'] as List?)?.cast<String>() ?? [],
        otherFamilies: (json['otherFamilies'] as List? ?? []).map((f) => SimpleFamilyRef.fromJson(f)).toList(),
        source: json['source'] ?? RecordSource.mobileApp,
        registryCode: json['registryCode'] is String ? json['registryCode'] as String : null,
      );
}

/// A simulated "we found a similar family already on record" suggestion —
/// Section 8. No real matching happens; this is a static mock lookup keyed
/// by barangay (see MockCatalog.existingFamilyMatches).
class ExistingFamilyMatch {
  final String familyName;
  final String barangay;
  const ExistingFamilyMatch({required this.familyName, required this.barangay});
}

/// The per-citizen aggregate the UI actually reads/writes — everything
/// ResidentProfileService persists for one signed-in resident. Derives
/// [family] and [household] (the Web-Admin-shaped records) from the
/// working fields below rather than keeping two copies that could drift.
class ResidentProfile {
  final String citizenAccountId;
  Individual personal;
  List<Individual> familyMembers;
  String familyName;
  String headIndividualId;
  final String familyId;
  final String householdId;
  Household household;
  bool personalSaved;
  bool familySaved;
  bool householdSaved;
  VerificationStatus status;
  String? correctionMessage;
  DateTime? submittedAt;
  bool joinRequestSent;

  /// Household/family-level emergency contact — editable via Family
  /// Information's own Edit action (see FamilyInformationScreen and
  /// ResidentProfileService.saveEmergencyContact), populated by default
  /// only where a constituent's own Web Admin record actually specifies one
  /// (see ResidentProfileService's Perlita Master Profile alignment). Blank
  /// for every profile with nothing on file.
  String emergencyContactName;
  String emergencyContactRelationship;
  String emergencyContactNumber;

  /// True once the citizen has explicitly saved their own Emergency Contact
  /// edit — from that point on, the Perlita Master Profile alignment's own
  /// seeded default (Rogelio Escano / Brother / 0919 000 9012) must never
  /// overwrite it again on a later app launch. Left false for a profile
  /// that has never gone through that save flow, so the seeded default
  /// keeps applying/migrating normally until the citizen actually changes
  /// it.
  bool emergencyContactEdited;

  /// When the citizen last saved a new profile photo through the camera-icon
  /// flow (see ResidentProfileService.updateProfilePhoto) — null until they
  /// use that flow for the first time. Deliberately never set by seeding
  /// (see [ResidentProfile.seedFrom]), so a seeded demo account's existing
  /// portrait never counts as a previous change and each demo account can
  /// still demonstrate the flow once.
  DateTime? lastProfilePhotoChangeAt;

  ResidentProfile({
    required this.citizenAccountId,
    required this.personal,
    List<Individual>? familyMembers,
    required this.familyName,
    required this.headIndividualId,
    required this.familyId,
    required this.householdId,
    required this.household,
    this.personalSaved = false,
    this.familySaved = false,
    this.householdSaved = false,
    this.status = VerificationStatus.draft,
    this.correctionMessage,
    this.submittedAt,
    this.joinRequestSent = false,
    this.emergencyContactName = '',
    this.emergencyContactRelationship = '',
    this.emergencyContactNumber = '',
    this.emergencyContactEdited = false,
    this.lastProfilePhotoChangeAt,
  }) : familyMembers = familyMembers ?? [];

  /// Seeds a brand-new profile from the citizen's existing account so the
  /// Personal Information step starts pre-filled rather than blank.
  /// [familyIdOverride]/[householdIdOverride] let a specific known
  /// constituent record (see ResidentProfileService's Perlita Master Profile
  /// alignment, whose Web Admin record specifies exact ids) seed with those
  /// exact ids immediately rather than the generic hash-derived scheme every
  /// other account still uses.
  factory ResidentProfile.seedFrom(
    CitizenAccount account, {
    String? familyIdOverride,
    String? householdIdOverride,
  }) {
    final year = DateTime.now().year;
    final shortId = account.id.hashCode.abs() % 900 + 100;
    final familyId = familyIdOverride ?? 'FAM-$year-$shortId';
    final householdId = householdIdOverride ?? 'HH-$year-$shortId';
    return ResidentProfile(
      citizenAccountId: account.id,
      personal: Individual(
        individualId: account.id,
        firstName: account.firstName,
        lastName: account.lastName,
        sex: account.sex == '—' ? '' : account.sex,
        birthdate: parseAccountBirthdate(account.birthdate),
        civilStatus: account.civilStatus == '—' ? '' : account.civilStatus,
        mobile: account.mobile,
        email: account.email,
        barangay: account.barangay,
        sitioPurok: account.purok == '—' ? '' : account.purok,
        completeAddress: account.address,
        occupation: account.occupation == '—' ? '' : account.occupation,
        livelihoodCode: account.livelihood?.code ?? '',
        livelihoodOther: account.livelihood?.other ?? '',
        householdId: householdId,
      ),
      // The surname, as the website starts it: the server names the family
      // "<surname> Family" itself, so "<last name> Family" here made the
      // barangay's record read "Dela Cruz Family Family" (QA 2026-11-18).
      familyName: account.lastName,
      headIndividualId: account.id,
      familyId: familyId,
      householdId: householdId,
      household: Household(
        householdId: householdId,
        barangay: account.barangay,
        sitioPurok: account.purok == '—' ? '' : account.purok,
        completeAddress: account.address,
      ),
    );
  }

  /// The account's birthdate as a date, or null when it is unset or does
  /// not parse. The server sends "YYYY-MM-DD" (manual test 2026-11-06: only
  /// the demo form below was read, so a signed-in resident's Date of birth
  /// stayed blank and Personal information never left In progress); demo
  /// accounts store "June 8, 1990". Only the calendar date is taken from an
  /// ISO value, so an offset in a timestamp cannot move the day.
  static DateTime? parseAccountBirthdate(String display) {
    final iso = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(display.trim());
    if (iso != null) {
      final y = int.parse(iso.group(1)!);
      final m = int.parse(iso.group(2)!);
      final d = int.parse(iso.group(3)!);
      final date = DateTime(y, m, d);
      // Reject an impossible day ("2001-02-30") rather than let DateTime
      // roll it into March.
      if (date.year != y || date.month != m || date.day != d) return null;
      return date;
    }
    return _tryParseDisplayDate(display);
  }

  static DateTime? _tryParseDisplayDate(String display) {
    // Demo accounts store birthdate as "June 8, 1990" — best-effort
    // parse so the seeded profile can pre-fill the date picker; falls
    // back to null (unset) for anything that doesn't parse cleanly.
    try {
      const months = [
        'January', 'February', 'March', 'April', 'May', 'June',
        'July', 'August', 'September', 'October', 'November', 'December',
      ];
      final parts = display.replaceAll(',', '').split(' ');
      if (parts.length != 3) return null;
      final month = months.indexOf(parts[0]) + 1;
      if (month == 0) return null;
      return DateTime(int.parse(parts[2]), month, int.parse(parts[1]));
    } catch (_) {
      return null;
    }
  }

  // ---- Completion ---------------------------------------------------

  static const _personalWeight = 0.4;
  static const _familyWeight = 0.3;
  static const _householdWeight = 0.3;

  /// What the website requires before the profile can be sent
  /// (resident-profile-form.js): sex, birthdate, civil status and Sitio /
  /// Purok. Everything else, Family and Household included, is optional.
  List<bool> get _personalRequiredFlags => [
        personal.sex.trim().isNotEmpty,
        personal.birthdate != null,
        personal.civilStatus.trim().isNotEmpty,
        personal.sitioPurok.trim().isNotEmpty,
      ];

  /// How much of the household is filled in, for the percentage only: none
  /// of it is required.
  List<bool> get _householdRequiredFlags => [
        household.sitioPurok.trim().isNotEmpty,
        household.completeAddress.trim().isNotEmpty,
        household.housingOwnership.trim().isNotEmpty,
        household.housingType.trim().isNotEmpty,
        household.waterSource.trim().isNotEmpty,
        household.toiletFacility.trim().isNotEmpty,
        household.electricitySource.trim().isNotEmpty,
      ];

  double get personalCompletion => _personalRequiredFlags.where((f) => f).length / _personalRequiredFlags.length;
  double get familyCompletion => familyName.trim().isNotEmpty ? 1.0 : 0.0;
  double get householdCompletion => _householdRequiredFlags.where((f) => f).length / _householdRequiredFlags.length;

  int get overallCompletionPercent => (((personalCompletion * _personalWeight) +
              (familyCompletion * _familyWeight) +
              (householdCompletion * _householdWeight)) *
          100)
      .clamp(0, 100)
      .round();

  SectionStatus get personalStatus {
    if (personalSaved && personalCompletion >= 1.0) return SectionStatus.complete;
    if (personalCompletion > 0) return SectionStatus.inProgress;
    return SectionStatus.notStarted;
  }

  SectionStatus get familyStatus {
    if (familySaved) return SectionStatus.complete;
    if (familyName.trim().isNotEmpty || familyMembers.isNotEmpty) return SectionStatus.inProgress;
    return SectionStatus.notStarted;
  }

  SectionStatus get householdStatus {
    if (householdSaved) return SectionStatus.complete;
    if (householdCompletion > 0) return SectionStatus.inProgress;
    return SectionStatus.notStarted;
  }

  /// The website's rule: the required personal fields filled in. Family and
  /// Household go along as they are.
  bool get readyToSubmit => editable && personalCompletion >= 1.0;

  /// Filled in or corrected only while Unverified (not yet sent, or sent
  /// back), as on the website: while the barangay checks it, or once it is
  /// verified, it is shown, not edited (parity, 2026-10-23: a resubmit from
  /// the app put a verified profile back to For Validation).
  bool get editable => status != VerificationStatus.verified && status != VerificationStatus.pendingVerification;

  /// All individuals in the family, including the head — used everywhere
  /// "who's in this family" needs to be shown without duplicating the
  /// head's record into [familyMembers] itself.
  List<Individual> get allFamilyIndividuals => [personal, ...familyMembers];

  Individual get headIndividual => allFamilyIndividuals.firstWhere(
        (i) => i.individualId == headIndividualId,
        orElse: () => personal,
      );

  int get householdResidentCount => 1 + familyMembers.length;
  int get householdFamilyCount => 1 + household.otherFamilies.length;

  // ---- Profile photo cooldown ----------------------------------------

  /// 6 months after [lastProfilePhotoChangeAt], or null if the photo has
  /// never been changed through the camera-icon flow. Calendar-month
  /// arithmetic (not a fixed day count) so "6 months" means the same thing
  /// a citizen would expect, not an approximation — `DateTime`'s own
  /// constructor normalizes an out-of-range day (e.g. Aug 31 + 6mo) into
  /// the correct following date rather than throwing.
  DateTime? get nextProfilePhotoChangeAllowedAt {
    final last = lastProfilePhotoChangeAt;
    if (last == null) return null;
    return DateTime(last.year, last.month + 6, last.day, last.hour, last.minute, last.second, last.millisecond, last.microsecond);
  }

  bool get isProfilePhotoOnCooldown {
    final next = nextProfilePhotoChangeAllowedAt;
    return next != null && DateTime.now().isBefore(next);
  }

  /// Derives the Web-Admin-shaped [Family] record from current state —
  /// this is what a future backend integration would actually submit.
  Family toFamily() => Family(
        familyId: familyId,
        familyName: familyName,
        headIndividualId: headIndividualId,
        memberIndividualIds: allFamilyIndividuals.map((i) => i.individualId).toList(),
        householdId: householdId,
        barangay: personal.barangay,
      );

  Map<String, dynamic> toJson() => {
        'citizenAccountId': citizenAccountId,
        'personal': personal.toJson(),
        'familyMembers': familyMembers.map((m) => m.toJson()).toList(),
        'familyName': familyName,
        'headIndividualId': headIndividualId,
        'familyId': familyId,
        'householdId': householdId,
        'household': household.toJson(),
        'personalSaved': personalSaved,
        'familySaved': familySaved,
        'householdSaved': householdSaved,
        'status': status.name,
        'correctionMessage': correctionMessage,
        'submittedAt': submittedAt?.toIso8601String(),
        'joinRequestSent': joinRequestSent,
        'emergencyContactName': emergencyContactName,
        'emergencyContactRelationship': emergencyContactRelationship,
        'emergencyContactNumber': emergencyContactNumber,
        'emergencyContactEdited': emergencyContactEdited,
        'lastProfilePhotoChangeAt': lastProfilePhotoChangeAt?.toIso8601String(),
      };

  factory ResidentProfile.fromJson(Map<String, dynamic> json) => ResidentProfile(
        citizenAccountId: json['citizenAccountId'],
        personal: Individual.fromJson(json['personal']),
        familyMembers: (json['familyMembers'] as List? ?? []).map((m) => Individual.fromJson(m)).toList(),
        familyName: json['familyName'] ?? '',
        headIndividualId: json['headIndividualId'] ?? json['citizenAccountId'],
        familyId: json['familyId'],
        householdId: json['householdId'],
        household: Household.fromJson(json['household']),
        personalSaved: json['personalSaved'] ?? false,
        familySaved: json['familySaved'] ?? false,
        householdSaved: json['householdSaved'] ?? false,
        status: VerificationStatus.values.firstWhere((s) => s.name == json['status'], orElse: () => VerificationStatus.draft),
        correctionMessage: json['correctionMessage'],
        submittedAt: json['submittedAt'] != null ? DateTime.parse(json['submittedAt']) : null,
        joinRequestSent: json['joinRequestSent'] ?? false,
        emergencyContactName: json['emergencyContactName'] ?? '',
        emergencyContactRelationship: json['emergencyContactRelationship'] ?? '',
        emergencyContactNumber: json['emergencyContactNumber'] ?? '',
        emergencyContactEdited: json['emergencyContactEdited'] ?? false,
        lastProfilePhotoChangeAt:
            json['lastProfilePhotoChangeAt'] != null ? DateTime.parse(json['lastProfilePhotoChangeAt']) : null,
      );
}

/// Shared dropdown option lists for the Resident Profile forms — kept in
/// one place so Personal/Family/Household screens (and any future admin
/// mapping) all use the same category values.
class ResidentProfileOptions {
  ResidentProfileOptions._();

  static const sex = ['Male', 'Female'];
  // The registry's list too (bug hunt 25 Nov, #29): an officer's Annulled
  // or Live-in read blank here, as on the website.
  static const civilStatus = ['Single', 'Married', 'Live-in', 'Widowed', 'Separated', 'Annulled', 'Divorced'];
  static const educationalAttainment = [
    'No Formal Education', 'Elementary', 'High School', 'Senior High School', 'Vocational', 'College', 'Post Graduate',
  ];
  // 'Father'/'Mother' (rather than reusing the generic 'Parent' already
  // below) so the Perlita Master Profile alignment's seeded family members
  // can carry the same specific relationship labels the Web Admin source
  // data uses — see ResidentProfileService's Perlita alignment migration.
  // Both must be real options here, not just free text a screen happens to
  // display: FamilyMemberFormSheet's edit dropdown asserts its current
  // value is one of these, so a relationship missing from this list would
  // crash that sheet the moment someone opens Edit on one of those members.
  static const relationshipToHead = [
    'Spouse', 'Son', 'Daughter', 'Father', 'Mother', 'Parent', 'Sibling', 'Grandchild', 'Other Relative', 'Non-Relative',
  ];
  /// The website's household income brackets (resident-profile-form.js).
  static const monthlyIncome = [
    'No Income',
    'Below ₱5,000',
    '₱5,000–₱9,999',
    '₱10,000–₱14,999',
    '₱15,000–₱24,999',
    '₱25,000–₱49,999',
    '₱50,000 and above',
  ];
  static const housingOwnership = ['Owned', 'Renting', 'Rent-Free with Consent', 'Informal Settler'];
  static const housingType = ['Concrete', 'Semi-Concrete', 'Wood', 'Mixed / Light Materials'];
  static const waterSource = ['Piped / Communal System', 'Deep Well', 'Shallow Well', 'Bottled / Refilled', 'Other'];
  static const toiletFacility = ['Water-Sealed (Own Use)', 'Water-Sealed (Shared)', 'Open Pit', 'None'];
  static const electricitySource = ['Grid-Connected (Meralco/Coop)', 'Solar', 'Shared / Informal Connection', 'None'];
}
