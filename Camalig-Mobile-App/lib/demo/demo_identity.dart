/// The demo resident and the city facts every demo handler shares.
///
/// SYNTHETIC. "Juan Dela Cruz" is the Philippines' stock placeholder name
/// (the local "John Doe"); every id, address and number here is invented.
/// Never replace it with a real resident's record.
class DemoIdentity {
  DemoIdentity._();

  /// What the Sign In screen's demo button signs in with.
  static const loginIdentifier = 'demo@camalig.demo';
  static const loginPassword = 'camalig-demo';
  static const token = 'camalig-demo-token';

  static const accountNo = 'CAM-RES-2026-900001';
  static const firstName = 'Juan';
  static const middleName = 'Santos';
  static const lastName = 'Dela Cruz';
  static const fullName = 'Juan Santos Dela Cruz';
  static const email = 'juan.delacruz@example.com';
  static const mobile = '0917 000 0001';
  /// Born in 1990, on today's date (owner, 2026-12-02): whenever the app is
  /// shown it is his birthday, so the birthday pop-up and greeting appear.
  /// (On a 29 February, 1988, the nearest leap year.)
  static String get birthdate {
    final now = DateTime.now();
    final year = now.month == 2 && now.day == 29 ? 1988 : 1990;
    String two(int v) => v.toString().padLeft(2, '0');
    return '$year-${two(now.month)}-${two(now.day)}';
  }

  /// His approved profile photo (profile, Digital ID, avatars). AI-generated:
  /// a synthetic face, not a real person (assets/images/demo/README.md).
  static const photoUrl = 'asset:assets/images/demo/resident.jpg';

  /// The birthday greeting's first name line.
  static const birthdayTitle = 'Happy birthday, $firstName!';
  static const sex = 'Male';
  static const civilStatus = 'Married';
  /// He farms rice and abaca (registered in the RSBSA); the family also keeps a
  /// pinangat stall at the Camalig public market.
  static const occupation = 'Farmer';
  /// As the barangay list names it (official name), so pickers and the
  /// "my barangay only" filters match. Prose says "Barangay Tumpa".
  static const barangay = 'Tumpa';
  static const purok = 'Purok 3';
  static const address = 'Purok 3, Barangay Tumpa, Camalig, Albay';

  /// The resident's household (family and shelter screens, and the requests
  /// filed for them): wife Maria, son Jose (Grade 9), daughter Angela.
  static const spouseFirstName = 'Maria';
  static const spouseLastName = 'Dela Cruz';
  static const spouseBirthdate = '1990-11-21';
  static const childFirstName = 'Jose';
  static const childBirthdate = '2011-07-23';
  static const secondChildFirstName = 'Angela';
  static const secondChildBirthdate = '2018-08-14';

  /// The month the account was opened and verified, in days from today: the
  /// resident has used the app for about eleven months.
  static const joinedDaysAgo = 335;

  /// Where an issued document's QR code points, and the host its paper
  /// prints. A government-only .gov.ph name, so a scan can never lead to a
  /// stranger's site; in the app the check is answered by GET /verify.
  static const verifyBase = 'https://camaligalbay.gov.ph/verify';

  static const city = 'Municipality of Camalig';
  static const province = 'Albay';
  static const cityHall = 'Camalig Municipal Hall, Poblacion, Camalig, Albay';

  /// Camalig's 50 barangays (PSA PSGC, via PhilAtlas, 2026-12-02): Barangays 1 to 7
  /// are the Poblacion, written with (Pob.) as the app writes every Poblacion barangay.
  static const barangays = [
    'Anoling', 'Baligang', 'Bantonan', 'Barangay 1 (Pob.)', 'Barangay 2 (Pob.)', 'Barangay 3 (Pob.)',
    'Barangay 4 (Pob.)', 'Barangay 5 (Pob.)', 'Barangay 6 (Pob.)', 'Barangay 7 (Pob.)', 'Bariw',
    'Binanderahan', 'Binitayan', 'Bongabong', 'Cabagñan', 'Cabraran Pequeño', 'Caguiba', 'Calabidongan',
    'Comun', 'Cotmon', 'Del Rosario', 'Gapo', 'Gotob', 'Ilawod', 'Iluluan', 'Libod', 'Ligban',
    'Mabunga', 'Magogon', 'Manawan', 'Maninila', 'Mina', 'Miti', 'Palanog', 'Panoypoy', 'Pariaan',
    'Quinartilan', 'Quirangay', 'Quitinday', 'Salugan', 'Solong', 'Sua', 'Sumlang', 'Tagaytay',
    'Tagoytoy', 'Taladong', 'Taloto', 'Taplacon', 'Tinago', 'Tumpa',
  ];
}
