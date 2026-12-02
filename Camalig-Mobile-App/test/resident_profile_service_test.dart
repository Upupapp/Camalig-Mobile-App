// Unit coverage for the Resident Profile completion math and status flow —
// the highest-risk part of this feature (weighted percentage calculation,
// section-status derivation, submit/verify/needs-correction transitions).
// Pure Dart, no widget pump needed.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:camalig_mobile/models/citizen_account.dart';
import 'package:camalig_mobile/models/resident_profile.dart';
import 'package:camalig_mobile/services/api_client.dart';
import 'package:camalig_mobile/services/resident_profile_service.dart';

import 'support/fake_api.dart';

CitizenAccount _demoAccount() => CitizenAccount(
      id: 'CAM-RES-TEST-0001',
      firstName: 'Test',
      lastName: 'Resident',
      email: 'test@example.com',
      mobile: '09171234567',
      barangay: 'Anoling',
      purok: 'Purok 1',
      address: 'Purok 1, Barangay Anoling, Camalig, Albay',
      birthdate: '—',
      sex: '—',
      civilStatus: '—',
      occupation: '—',
      profileCompleteness: 40,
      status: 'Approved',
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('a freshly seeded profile is pre-filled from the account but not yet saved/complete', () {
    final profile = ResidentProfile.seedFrom(_demoAccount());
    // Seeding pre-fills what the account already knows. Of the website's
    // four required personal fields only Sitio / Purok is known (1/4), the
    // family name is defaulted, and 2/7 household fields (Sitio, address):
    // 0.25 x 40 + 1 x 30 + 2/7 x 30 = 49.
    expect(profile.overallCompletionPercent, 49);
    expect(profile.personalStatus, SectionStatus.inProgress); // filled, but never explicitly Saved
    expect(profile.familyStatus, SectionStatus.inProgress); // familyName is pre-filled ("Resident Family")
    expect(profile.householdStatus, SectionStatus.inProgress); // barangay/address pre-filled from account
    expect(profile.readyToSubmit, isFalse); // sex, birthdate and civil status are still missing
  });

  test('overallCompletionPercent uses the documented 40/30/30 weighting, not just the household term', () {
    // Regression guard for an operator-precedence bug caught during
    // review: `a + b + c * 100` only scales `c`, not the whole sum.
    final profile = ResidentProfile.seedFrom(_demoAccount());
    // Fill every personal-required field (10/10 -> 100% personal).
    profile.personal
      ..firstName = 'Test'
      ..lastName = 'Resident'
      ..sex = 'Male'
      ..birthdate = DateTime(1990, 1, 1)
      ..civilStatus = 'Single'
      ..mobile = '09171234567'
      ..barangay = 'Anoling'
      ..sitioPurok = 'Purok 1'
      ..completeAddress = 'Purok 1, Anoling'
      ..occupation = 'Fisherman';
    // Family: familyName already non-empty from seeding -> 100% family.
    // Household: leave completely blank -> 0% household.
    profile.household
      ..barangay = ''
      ..sitioPurok = ''
      ..completeAddress = ''
      ..housingOwnership = ''
      ..housingType = ''
      ..waterSource = ''
      ..toiletFacility = ''
      ..electricitySource = '';

    // Expected: 100%*0.4 + 100%*0.3 + 0%*0.3 = 70%, NOT 30% (the bug's
    // output when only the household term was multiplied by 100).
    expect(profile.personalCompletion, 1.0);
    expect(profile.familyCompletion, 1.0);
    expect(profile.householdCompletion, 0.0);
    expect(profile.overallCompletionPercent, 70);
  });

  test('service persists across restore and keeps profiles isolated per citizen account', () async {
    final accountA = _demoAccount();
    final accountB = CitizenAccount(
      id: 'CAM-RES-TEST-0002',
      firstName: 'Second',
      lastName: 'Resident',
      email: 'second@example.com',
      mobile: '09171234568',
      barangay: 'Ligban',
      purok: 'Purok 2',
      address: 'Purok 2, Barangay Ligban, Camalig, Albay',
      birthdate: '—',
      sex: '—',
      civilStatus: '—',
      occupation: '—',
      profileCompleteness: 40,
      status: 'Approved',
    );

    final service1 = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50)); // let async _restore() finish
    await service1.savePersonal(accountA.id, service1.profileFor(accountA).personal..firstName = 'Edited', markComplete: false);
    // accountB never touched -> should remain at its freshly-seeded state.
    final bProfile = service1.profileFor(accountB);
    expect(bProfile.personal.firstName, 'Second');

    // A brand-new service instance (simulating app restart) should restore
    // account A's edit from SharedPreferences.
    final service2 = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(service2.profileFor(accountA).personal.firstName, 'Edited');
  });

  test('submit sends the profile to the backend; its verification status is adopted', () async {
    final account = _demoAccount();
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    service.profileFor(account); // every real screen reads this before any button can call submit()

    FakeApiRequest? sent;
    var verification = 'For Validation';
    FakeApi.installFull((r) {
      if (r.method == 'PUT') sent = r;
      return {
        'individual': {'ref': 'RES-2026-0001', 'verification': verification},
        'submitted_at': '2026-09-28T01:00:00Z',
      };
    });
    addTearDown(FakeApi.restore);

    await service.submit(account.id);
    expect(sent!.path, '/citizen/resident-profile');
    expect(sent!.body!['personal'], isA<Map<String, dynamic>>());
    expect(service.profileFor(account).status, VerificationStatus.pendingVerification);

    // Barangay staff verify it; the next visit picks that up.
    verification = 'Verified';
    await service.syncStatus(account.id);
    expect(service.profileFor(account).status, VerificationStatus.verified);
  });

  test('a profile the barangay sends back is Needs Correction with its note, until submitted again', () async {
    final account = _demoAccount();
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    service.profileFor(account);

    var view = <String, dynamic>{
      'individual': {'ref': 'RES-2026-0901', 'verification': 'Unverified'},
      'submitted_at': '2026-10-06T01:00:00Z',
      'review': {'outcome': 'returned', 'note': 'Your birthdate does not match your ID.', 'at': '2026-10-06T02:00:00Z'},
    };
    FakeApi.installFull((r) => view);
    addTearDown(FakeApi.restore);

    await service.syncStatus(account.id);
    expect(service.profileFor(account).status, VerificationStatus.needsCorrection);
    expect(service.profileFor(account).correctionMessage, 'Your birthdate does not match your ID.');

    // Fixed and submitted again: back with the barangay, the note gone.
    view = {
      'individual': {'ref': 'RES-2026-0901', 'verification': 'For Validation'},
      'submitted_at': '2026-10-06T03:00:00Z',
      'review': null,
    };
    await service.submit(account.id);
    expect(service.profileFor(account).status, VerificationStatus.pendingVerification);
    expect(service.profileFor(account).correctionMessage, isNull);
  });

  test('signed in again on a phone with no copy, Home shows what the barangay decided (BUG-9)', () async {
    final account = _demoAccount();
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    FakeApi.installFull((r) => {
          'individual': {
            'ref': 'RES-2026-0901',
            'verification': 'Verified',
            'sex': 'Female',
            'dob': '1990-05-04',
            'civil_status': 'Married',
            'sitio': 'Purok 2',
            'education': 'College',
            'tags': ['Registered Voter'],
          },
          'household': {'sitio': 'Purok 2', 'address': 'Purok 2, Anoling', 'water': 'Deep Well', 'toilet': 'Somewhere else'},
          'family': {
            'surname': 'Resident',
            'members': [
              {'ref': 'RES-2026-0902', 'name': 'Child Resident', 'relation': 'Daughter', 'dob': '2015-01-02'},
            ],
          },
          'submitted_at': '2026-10-06T01:00:00Z',
          'review': {'outcome': 'verified', 'note': null, 'at': '2026-10-06T02:00:00Z'},
        });
    addTearDown(FakeApi.restore);

    await service.sync(account);
    final p = service.profileFor(account);
    expect(p.status, VerificationStatus.verified);
    expect(p.personal.sex, 'Female');
    expect(p.personal.birthdate, DateTime(1990, 5, 4));
    expect(p.personal.civilStatus, 'Married');
    expect(p.personal.isVoter, isTrue);
    expect(p.household.waterSource, 'Deep Well');
    expect(p.household.toiletFacility, isEmpty, reason: 'a value that is not one of the choices is not taken');
    expect(p.familyMembers.single.relationshipToHead, 'Daughter');
    expect(p.personalSaved && p.householdSaved && p.familySaved, isTrue);
  });

  test('an email on file is not taken as the mobile number', () async {
    // A resident with no mobile number: the server's record has the email as
    // its contact. The retest of 2026-10-07 found it copied into Mobile
    // number, which then stopped every request form ("11 digits").
    final account = CitizenAccount(
      id: 'CAM-RES-TEST-0002',
      firstName: 'Email',
      lastName: 'Only',
      email: 'email.only@example.com',
      mobile: '',
      barangay: 'Anoling',
      purok: 'Purok 1',
      address: 'Purok 1, Barangay Anoling, Camalig, Albay',
      birthdate: '—',
      sex: '—',
      civilStatus: '—',
      occupation: '—',
      profileCompleteness: 40,
      status: 'Approved',
    );
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    FakeApi.installFull((r) => {
          'individual': {'ref': 'RES-2026-0904', 'verification': 'Verified', 'contact': 'email.only@example.com'},
          'family': {
            'members': [
              {'name': 'Member With Phone', 'contact': '0917 123 4567'},
            ],
          },
          'submitted_at': '2026-10-06T01:00:00Z',
        });
    addTearDown(FakeApi.restore);

    await service.sync(account);
    final p = service.profileFor(account);
    expect(p.personal.mobile, isEmpty);
    expect(p.familyMembers.single.mobile, '09171234567');
  });

  test('a profile never submitted stays as it is on the phone after a sync', () async {
    final account = _demoAccount();
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    FakeApi.installFull((r) => {
          'individual': {'ref': 'RES-2026-0903', 'verification': 'Unverified', 'sex': 'Male'},
          'submitted_at': '2026-10-06T01:00:00Z',
          'review': null,
        });
    addTearDown(FakeApi.restore);

    await service.sync(account);
    final p = service.profileFor(account);
    expect(p.status, isNot(VerificationStatus.verified));
    expect(p.personalSaved, isFalse);
  });

  test('a failed submit leaves the profile unsubmitted', () async {
    final account = _demoAccount();
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final before = service.profileFor(account).status;

    FakeApi.installFull((_) => throw const FakeApiError(status: 503, code: 'UNAVAILABLE'));
    addTearDown(FakeApi.restore);

    await expectLater(service.submit(account.id), throwsA(isA<ApiException>()));
    expect(service.profileFor(account).status, before);
  });

  test('adding/removing family members updates householdResidentCount without duplicating the head', () async {
    final account = _demoAccount();
    final service = ResidentProfileService();
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(service.profileFor(account).householdResidentCount, 1); // just the head

    final child = Individual(individualId: 'IND-1', firstName: 'Juan', relationshipToHead: 'Son', hasCamaligAccount: false);
    await service.addFamilyMember(account.id, child);
    expect(service.profileFor(account).householdResidentCount, 2);
    expect(service.profileFor(account).allFamilyIndividuals.map((i) => i.individualId), contains('IND-1'));
    // The head must appear exactly once, not duplicated across
    // personal + familyMembers (Section 20's "don't duplicate" rule).
    expect(service.profileFor(account).allFamilyIndividuals.where((i) => i.individualId == account.id).length, 1);

    await service.removeFamilyMember(account.id, 'IND-1');
    expect(service.profileFor(account).householdResidentCount, 1);
  });

  group('Date of birth from the server (manual test 2026-11-06)', () {
    CitizenAccount withBirthdate(String b) =>
        CitizenAccount.fromJson({..._demoAccount().toJson(), 'birthdate': b});

    test("the account birthdate is read in the server's YYYY-MM-DD form", () {
      expect(ResidentProfile.parseAccountBirthdate('1990-06-08'), DateTime(1990, 6, 8));
      expect(ResidentProfile.parseAccountBirthdate('2001-02-04T00:00:00.000000Z'), DateTime(2001, 2, 4));
      expect(ResidentProfile.parseAccountBirthdate('2001-02-04T00:00:00+08:00'), DateTime(2001, 2, 4));
      // The demo accounts' display form still parses.
      expect(ResidentProfile.parseAccountBirthdate('June 8, 1990'), DateTime(1990, 6, 8));
      expect(ResidentProfile.parseAccountBirthdate('2001-02-30'), isNull);
      expect(ResidentProfile.parseAccountBirthdate('—'), isNull);
      expect(ResidentProfile.parseAccountBirthdate(''), isNull);
    });

    test('a profile seeded from a server account has its Date of birth', () {
      final profile = ResidentProfile.seedFrom(withBirthdate('1990-06-08'));
      expect(profile.personal.birthdate, DateTime(1990, 6, 8));
    });

    test('a profile saved on the phone without a birthdate is refilled once from the account', () async {
      final account = withBirthdate('1990-06-08');
      final saved = ResidentProfile.seedFrom(_demoAccount()); // birthdate '—' -> null
      expect(saved.personal.birthdate, isNull);
      SharedPreferences.setMockInitialValues({
        'camalig_resident_profiles': jsonEncode({account.id: saved.toJson()}),
      });
      final service = ResidentProfileService();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(service.profileFor(account).personal.birthdate, DateTime(1990, 6, 8));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final prefs = await SharedPreferences.getInstance();
      final stored = jsonDecode(prefs.getString('camalig_resident_profiles')!) as Map<String, dynamic>;
      expect(ResidentProfile.fromJson(stored[account.id] as Map<String, dynamic>).personal.birthdate, DateTime(1990, 6, 8));
    });

    test("a birthdate the resident entered is never replaced by the account's", () async {
      final account = withBirthdate('1990-06-08');
      final service = ResidentProfileService();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      service.profileFor(account).personal.birthdate = DateTime(1991, 1, 1);
      expect(service.profileFor(account).personal.birthdate, DateTime(1991, 1, 1));
    });
  });
}
