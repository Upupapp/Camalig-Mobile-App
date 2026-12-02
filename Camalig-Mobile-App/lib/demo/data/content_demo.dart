import '../../content/privacy_policy_v1.dart';
import '../demo_clock.dart';
import '../demo_identity.dart';
import '../demo_types.dart';

/// Demo data: the Municipality's public content (lib/demo/README.md).
///
/// Events (and the resident's registrations and reminders), Balita (with
/// likes and comments kept in memory), banners, site content, the
/// directory, hotlines, barangays, Sakuna alerts and evacuation centres.
/// SYNTHETIC: every date is relative to today ([DemoClock]); no real
/// official is named (the barangay officials are invented names). Emergency
/// hotlines carry real numbers only (911, 143 and the LGU's published Camalig
/// lines); directory offices the LGU's hotline list does not cover show
/// non-dialable (052) 000-01xx and 000-02xx stand-ins. Each payload is in the shape the app's own parser
/// reads (named beside each handler).
DemoReply? handleContentDemo(DemoRequest r) =>
    _events(r) ?? _balita(r) ?? _siteContent(r) ?? _directory(r) ?? _sakuna(r) ?? _banners(r);

// ============================================================== shared

DemoReply _notFound() => const DemoReply.error(
  404,
  code: 'NOT_FOUND',
  en: 'This could not be found. It may have been removed.',
  fil: 'Hindi ito mahanap. Maaaring inalis na ito.',
);

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Dec 5" for [days] from today, for text written into a post.
String _md(int days) {
  final d = DemoClock.day(days);
  return '${_months[d.month - 1]} ${d.day}';
}

/// "08:00".
String _hm(int hour, [int minute = 0]) => '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

/// "8:00 AM".
String _clock(int hour, [int minute = 0]) {
  final h = hour % 12 == 0 ? 12 : hour % 12;
  return '$h:${minute.toString().padLeft(2, '0')} ${hour < 12 ? 'AM' : 'PM'}';
}

int? _int(String? v) => v == null ? null : int.tryParse(v);

// ============================================================== events
//
// GET /events (?upcoming=1, ?from, ?to)     EventItem.fromApi
// GET /events/{key}                         EventItem.fromApi / EventRegistrationService.summary
// GET /citizen/event-registrations          EventRegistration.fromApi
// POST|DELETE /citizen/events/{key}/registration
// GET /citizen/event-reminders              a list of event keys (EventDetailBody)
// POST|DELETE /citizen/events/{key}/reminder

class _Event {
  const _Event({
    required this.key,
    required this.title,
    required this.days,
    required this.start,
    required this.end,
    required this.venue,
    required this.category,
    required this.description,
    this.image,
    this.barangay,
    this.balitaPostId,
    this.capacity,
    this.registered = -1,
  });

  final String key;
  final String title;

  /// Days from today (negative: past).
  final int days;

  /// [hour, minute].
  final List<int> start;
  final List<int> end;
  final String venue;
  final String category;
  final String description;
  final String? image;
  final String? barangay;
  final int? balitaPostId;

  /// Places; null for no limit.
  final int? capacity;

  /// Others registered (the demo resident not counted); -1 when the event
  /// takes no registrations.
  final int registered;

  bool get takesRegistrations => registered >= 0;

  String get startsAt => DemoClock.iso(days, hour: start[0], minute: start[1]);
  String get endsAt => DemoClock.iso(days, hour: end[0], minute: end[1]);
  DateTime get endTime => DemoClock.day(days).add(Duration(hours: end[0], minutes: end[1]));
}

const _medicalMission = 'evt-medical-dental-mission';
const _treePlanting = 'evt-tree-planting';
const _jobFair = 'evt-livelihood-job-fair';
const _mayorsCup = 'evt-mayors-cup-finals';
const _creekCleanup = 'evt-creek-cleanup-tumpa';
const _pinangatTraining = 'evt-pinangat-training';
const _bloodletting = 'evt-bloodletting-drive';
const _brigada = 'evt-brigada-eskwela-tumpa';

/// The year's events, oldest first: the past ones (no posters) the resident
/// took part in or read about, then what is coming up.
final _eventList = <_Event>[
  const _Event(
    key: _brigada,
    title: 'Brigada Eskwela at Tumpa Elementary School',
    days: -180,
    start: [7, 0],
    end: [12, 0],
    venue: 'Tumpa Elementary School',
    image: 'assets/images/demo/brigada.jpg',
    category: 'Community',
    barangay: DemoIdentity.barangay,
    description:
        'Parents, teachers and volunteers clean and repair classrooms before the school year opens. Bring a broom, '
        'a rag or a paintbrush; snacks are provided by the barangay.',
    registered: 63,
  ),
  const _Event(
    key: 'evt-catchup-vaccination',
    title: 'Catch-up Vaccination for Children Under 5',
    days: -166,
    start: [8, 0],
    end: [15, 0],
    venue: 'Rural Health Unit, Poblacion',
    image: 'assets/images/demo/vaccination.jpg',
    category: 'Health',
    balitaPostId: 87,
    description:
        'Free measles-rubella and polio vaccines for children under five who missed a dose. Bring the child\'s '
        'immunization card. Barangay health workers will also visit the farther puroks.',
  ),
  const _Event(
    key: 'evt-midyear-job-fair',
    title: 'Mid-year Job Fair',
    days: -160,
    start: [8, 0],
    end: [17, 0],
    venue: 'Camalig Municipal Hall Grounds',
    image: 'assets/images/demo/jobfair-midyear.jpg',
    category: 'Livelihood',
    description:
        'Local and overseas employers, with on-the-spot interviews. The PESO helps applicants with résumés and '
        'NBI clearance referrals at the venue.',
  ),
  const _Event(
    key: _bloodletting,
    title: 'Dugtong-Buhay Bloodletting Drive',
    days: -120,
    start: [8, 0],
    end: [14, 0],
    venue: 'Camalig Municipal Hall Lobby',
    image: 'assets/images/demo/bloodletting.jpg',
    category: 'Health',
    description:
        'With the Philippine Red Cross. Donors must be 18 to 65 years old, weigh at least 50 kg and have slept well '
        'the night before. Eat a light meal before donating.',
    capacity: 120,
    registered: 97,
  ),
  const _Event(
    key: _pinangatTraining,
    title: 'Pinangat-Making Livelihood Training',
    days: -95,
    start: [8, 0],
    end: [16, 0],
    venue: 'Barangay Tumpa Covered Court',
    image: 'assets/images/demo/pinangat-training.jpg',
    category: 'Livelihood',
    barangay: DemoIdentity.barangay,
    description:
        "A one-day hands-on training by the Municipal Agriculture Office for women's groups and farming families on "
        'making pinangat (taro leaves cooked in coconut milk) and packing it for sale, with a short talk on pricing '
        'and food safety. Participants receive a certificate.',
    capacity: 40,
    registered: 38,
  ),
  const _Event(
    key: _creekCleanup,
    title: 'Creek Clean-up Drive: Tumpa Creek',
    days: -58,
    start: [6, 0],
    end: [9, 0],
    venue: 'Tumpa Creek, Purok 1, Barangay Tumpa',
    image: 'assets/images/demo/creek-cleanup.jpg',
    category: 'Community',
    barangay: DemoIdentity.barangay,
    balitaPostId: 95,
    description:
        'Volunteers cleared plastic from Tumpa Creek and its canals before the rainy season, with the Municipal DRRM '
        'Office. Participants receive an e-certificate of participation.',
    capacity: 50,
    registered: 45,
  ),
  const _Event(
    key: 'evt-fiesta-parade',
    title: 'Fiesta Civic and Cultural Parade',
    days: -51,
    start: [7, 0],
    end: [11, 0],
    venue: 'Camalig Town Plaza to the Camalig Sports Complex',
    image: 'assets/images/demo/fiesta-parade.jpg',
    category: 'Community',
    balitaPostId: 96,
    description:
        'Schools, barangays and Municipal offices march from the plaza to the sports complex, followed by the street '
        'dance showdown. Roads along the route close from 6:30 AM to 11:30 AM.',
  ),
  const _Event(
    key: _treePlanting,
    title: 'Tree Planting Activity',
    days: -40,
    start: [6, 0],
    end: [10, 0],
    venue: 'Upland slopes, Barangay Quirangay',
    image: 'assets/images/demo/tree-planting.jpg',
    category: 'Community',
    balitaPostId: 98,
    description:
        'Residents, students and Municipal volunteers planted native trees and pili seedlings on the upland slopes of '
        'Quirangay to protect the watershed and slow down lahar and run-off. Participants receive an e-certificate of '
        'participation.',
    capacity: 60,
    registered: 51,
  ),
  const _Event(
    key: 'evt-barangay-assembly-tumpa',
    title: 'Barangay Assembly Day',
    days: -20,
    start: [9, 0],
    end: [12, 0],
    venue: 'Barangay Hall, Tumpa',
    image: 'assets/images/demo/barangay-assembly.jpg',
    category: 'Governance',
    barangay: DemoIdentity.barangay,
    description:
        "The semestral barangay assembly: the Punong Barangay's report on projects and the barangay budget, "
        'followed by an open forum for residents.',
  ),
  const _Event(
    key: _medicalMission,
    title: 'Libreng Medical at Dental Mission',
    days: 4,
    start: [8, 0],
    end: [15, 0],
    venue: 'Rural Health Unit, Poblacion',
    category: 'Health',
    image: 'assets/images/demo/medical.jpg',
    balitaPostId: 103,
    description:
        'Free check-ups, blood pressure and blood sugar screening, tooth extraction and basic medicines for '
        'residents of every barangay. Registering helps the Municipal Health Office prepare enough medicines.',
    capacity: 150,
    registered: 86,
  ),
  const _Event(
    key: 'evt-lake-cleanup',
    title: 'Sumlang Lake Clean-up Drive',
    days: 6,
    start: [6, 0],
    end: [9, 0],
    venue: 'Sumlang Lake, Barangay Sumlang',
    category: 'Community',
    image: 'assets/images/demo/lake-cleanup.jpg',
    description:
        'Join the Municipal DRRM Office and volunteers in clearing plastic and debris from the banks of Sumlang Lake '
        'and the paths around it. Gloves and sacks are provided; wear closed shoes and bring your own water bottle.',
    capacity: 80,
    registered: 34,
  ),
  const _Event(
    key: 'evt-paskuhan-tree-lighting',
    title: 'Paskuhan sa Camalig: Christmas Tree Lighting',
    days: 11,
    start: [18, 0],
    end: [21, 0],
    venue: 'Camalig Town Plaza',
    category: 'Community',
    image: 'assets/images/demo/paskuhan.jpg',
    description:
        "The lighting of the Municipality's Christmas tree, with performances by schools and barangays and food stalls "
        'by local vendors. Open to everyone; no registration needed.',
  ),
  const _Event(
    key: _mayorsCup,
    title: "Mayor's Cup Basketball Finals",
    days: 18,
    start: [16, 0],
    end: [20, 0],
    venue: 'Camalig Sports Complex',
    category: 'Sports',
    image: 'assets/images/demo/basketball.jpg',
    balitaPostId: 108,
    description:
        "The championship game of this year's inter-barangay basketball league, with the awarding of the "
        "season's winners after the final buzzer. Free admission.",
  ),
  const _Event(
    key: _jobFair,
    title: 'Livelihood and Job Fair',
    days: 25,
    start: [8, 0],
    end: [17, 0],
    venue: 'Camalig Municipal Hall Grounds',
    category: 'Livelihood',
    image: 'assets/images/demo/jobfair.jpg',
    balitaPostId: 107,
    description:
        'Employers, government agencies and the PESO meet job seekers in one place, with on-the-spot interviews '
        'and livelihood program sign-ups. Bring copies of your résumé and a valid ID.',
    registered: 212,
  ),
];

_Event? _event(String key) {
  for (final e in _eventList) {
    if (e.key == key) return e;
  }
  return null;
}

/// The demo resident's registrations, by event key (cancelled ones kept, as
/// the server keeps them).
final Map<String, Map<String, dynamic>> _registrations = {
  _medicalMission: {
    'event_key': _medicalMission,
    'code': 'PLR7K2QD',
    'registered_at': DemoClock.iso(-1, hour: 19, minute: 12),
    'cancelled_at': null,
    'attended': null,
    'certificate': null,
  },
  _treePlanting: _attended(_treePlanting, 'TRE4M9XA', -45, _certificate(_treePlanting, 71, 'TRE7-4MXK-9PDA', 'Municipal Environment and Natural Resources Office')),
  _creekCleanup: _attended(_creekCleanup, 'CDS8Q3LW', -63, _certificate(_creekCleanup, 58, 'EVT5-8HDR-7WQP', 'Municipal Disaster Risk Reduction and Management Office')),
  _pinangatTraining: _attended(_pinangatTraining, 'PMT2N7KC', -104, _certificate(_pinangatTraining, 34, 'PMT3-6NWR-8KAC', 'Municipal Agriculture Office')),
  _bloodletting: _attended(_bloodletting, 'BLD9R4TE', -126, null),
  _brigada: _attended(_brigada, 'BRG5H2MZ', -184, null),
};

/// The events the resident asked to be reminded of.
final Set<String> _reminders = {_medicalMission};

Map<String, dynamic> _attended(String key, String code, int registeredDays, Map<String, dynamic>? certificate) => {
  'event_key': key,
  'code': code,
  'registered_at': DemoClock.iso(registeredDays, hour: 20, minute: 5 + code.codeUnitAt(0) % 40),
  'cancelled_at': null,
  'attended': true,
  'certificate': certificate,
};

/// The e-certificate an event's attendee gets two days after it: the same
/// numbers as My certificates (services_demo.dart).
Map<String, dynamic> _certificate(String key, int seq, String serial, String office) {
  final event = _event(key)!;
  final issued = event.days + 2;
  final control = 'EVT-${DemoClock.year(issued)}-${seq.toString().padLeft(6, '0')}';
  return {
    'control_number': control,
    'verify_url': '${DemoIdentity.verifyBase}?code=$serial',
    'title': 'Certificate of Participation',
    'issued_on': DemoClock.ymd(issued),
    'holder_names': [DemoIdentity.fullName],
    'event': {'title': event.title, 'date': DemoClock.ymd(event.days), 'venue': event.venue},
    'document': {
      'control_number': control,
      'serial': serial,
      'issued_on': DemoClock.ymd(issued),
      'field_values': {
        'cert_title': 'Certificate of Participation',
        'cert_subtitle': event.title,
        'applicant': DemoIdentity.fullName,
        'event_date': DemoClock.ymd(event.days),
        'venue': event.venue,
        'office': office,
      },
    },
  };
}

bool _activeRegistration(String key) {
  final row = _registrations[key];
  return row != null && row['cancelled_at'] == null;
}

Map<String, dynamic>? _registrationBlock(_Event e) {
  if (!e.takesRegistrations) return null;
  final count = e.registered + (_activeRegistration(e.key) ? 1 : 0);
  final full = e.capacity != null && count >= e.capacity!;
  final past = !DemoClock.now.isBefore(e.endTime);
  return {
    'enabled': true,
    'open': !full && !past,
    'capacity': e.capacity,
    // Closes when the event starts (the server's default).
    'closes_at': null,
    'count': count,
    'full': full,
  };
}

Map<String, dynamic> _eventRow(_Event e) => {
  'key': e.key,
  'title': e.title,
  'name': e.title,
  'date': DemoClock.ymd(e.days),
  'time': _clock(e.start[0], e.start[1]),
  'start_time': _hm(e.start[0], e.start[1]),
  'end_time': _hm(e.end[0], e.end[1]),
  'starts_at': e.startsAt,
  'ends_at': e.endsAt,
  'timezone': 'Asia/Manila',
  'venue': e.venue,
  'barangay': e.barangay,
  'category': e.category,
  'recurrence': null,
  'description': e.description,
  'image_asset': e.image,
  'image_url': null,
  'balita_post_id': e.balitaPostId,
  'registration': _registrationBlock(e),
};

DemoReply? _events(DemoRequest r) {
  if (r.path == '/events' && r.isGet) {
    final now = DemoClock.now;
    final upcoming = r.query['upcoming'] == '1' || r.query['upcoming'] == 'true';
    final from = r.query['from'];
    final to = r.query['to'];
    final rows = [
      for (final e in _eventList)
        if ((!upcoming || now.isBefore(e.endTime)) &&
            (from == null || DemoClock.ymd(e.days).compareTo(from) >= 0) &&
            (to == null || DemoClock.ymd(e.days).compareTo(to) <= 0))
          _eventRow(e),
    ];
    return DemoReply(rows, meta: {'page': 1, 'last_page': 1, 'per_page': rows.length, 'total': rows.length});
  }
  if (r.matches('/events/*') && r.isGet) {
    final e = _event(r.segments[1]);
    return e == null ? _notFound() : DemoReply(_eventRow(e));
  }
  if (r.path == '/citizen/event-registrations' && r.isGet) {
    final rows = [for (final row in _registrations.values) Map<String, dynamic>.of(row)];
    return DemoReply(rows, meta: {'page': 1, 'last_page': 1, 'per_page': rows.length, 'total': rows.length});
  }
  if (r.path == '/citizen/event-reminders' && r.isGet) {
    return DemoReply([..._reminders]);
  }
  if (r.matches('/citizen/events/*/registration')) return _registration(r, r.segments[2]);
  if (r.matches('/citizen/events/*/reminder')) {
    final key = r.segments[2];
    if (_event(key) == null) return _notFound();
    if (r.method == 'POST') {
      _reminders.add(key);
      return DemoReply({'event_key': key, 'reminder': true});
    }
    if (r.method == 'DELETE') {
      _reminders.remove(key);
      return DemoReply({'event_key': key, 'reminder': false});
    }
  }
  return null;
}

DemoReply? _registration(DemoRequest r, String key) {
  final e = _event(key);
  if (e == null) return _notFound();
  if (r.method == 'POST') {
    final block = _registrationBlock(e);
    if (_activeRegistration(key)) return DemoReply(Map<String, dynamic>.of(_registrations[key]!));
    if (block == null || block['open'] != true) {
      if (block != null && block['full'] == true) {
        return const DemoReply.error(
          409,
          code: 'EVENT_FULL',
          en: 'Every place for this event is taken.',
          fil: 'Puno na ang lahat ng puwesto para sa kaganapang ito.',
        );
      }
      return const DemoReply.error(
        422,
        code: 'REGISTRATION_CLOSED',
        en: 'Registration for this event is closed.',
        fil: 'Sarado na ang pagpaparehistro para sa kaganapang ito.',
      );
    }
    // A cancelled registration is reused, code and all.
    final row = _registrations[key] ??
        {
          'event_key': key,
          'code': _codeFor(key),
          'attended': null,
          'certificate': null,
        };
    row['registered_at'] = DemoClock.minutesAgo(0);
    row['cancelled_at'] = null;
    _registrations[key] = row;
    // Registering turns the day-before reminder on, as on the server.
    _reminders.add(key);
    return DemoReply(Map<String, dynamic>.of(row));
  }
  if (r.method == 'DELETE') {
    final row = _registrations[key];
    if (row != null) row['cancelled_at'] = DemoClock.minutesAgo(0);
    return DemoReply({'event_key': key, 'cancelled': true});
  }
  return null;
}

/// Eight characters from the server's alphabet (A-Z and 2-9), the same for
/// an event every time.
String _codeFor(String key) {
  const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  var h = 7;
  final out = StringBuffer();
  for (var i = 0; i < 8; i++) {
    for (final c in key.codeUnits) {
      h = (h * 31 + c + i) & 0x7fffffff;
    }
    out.write(alphabet[h % alphabet.length]);
  }
  return out.toString();
}

// ============================================================== balita
//
// GET /announcements (?page, ?per_page)                Announcement.fromAnnouncementApi
// GET /announcements/{id}                              Announcement.fromAnnouncementApi
// POST /citizen/announcements/{id}/like                {liked, likes} (BalitaService.toggleLike)
// GET|POST /citizen/announcements/{id}/comments        PostComment.fromApi
// DELETE /citizen/announcements/{id}/comments/{cid}

/// A sample photo bundled with the app (assets/images/demo/), served as an
/// `asset:` URL (lib/utils/app_image.dart). AI-generated or owner-supplied
/// stock with no identifiable person: see assets/images/demo/README.md.
class _Photo {
  const _Photo(this.file, this.width, this.height);

  final String file;
  final int width;
  final int height;

  String get url => 'asset:assets/images/demo/$file';
}

const _photoRain = _Photo('rain.jpg', 1200, 800);
const _photoMedical = _Photo('medical.jpg', 1200, 800);
const _photoJobFair = _Photo('jobfair.jpg', 1200, 800);
const _photoRelief = _Photo('relief.jpg', 1200, 800);
const _photoChristmas = _Photo('paskuhan.jpg', 1480, 634);
const _photoBasketball = _Photo('basketball.jpg', 1200, 800);
const _photoDokyu = _Photo('dokyu.jpg', 1200, 800);
const _photoVaccination = _Photo('vaccination.jpg', 1200, 800);
const _photoCreekCleanup = _Photo('creek-cleanup.jpg', 1200, 800);
const _photoFiesta = _Photo('fiesta-parade.jpg', 1200, 800);
const _photoTreePlanting = _Photo('tree-planting.jpg', 1200, 800);
const _photoJobFairMidyear = _Photo('jobfair-midyear.jpg', 1200, 800);

class _Post {
  _Post({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.publishedAt,
    required this.likes,
    this.author = 'Municipal Government of Camalig',
    this.barangay,
    this.eventKey,
    this.photo,
    this.likedByMe = false,
    this.shares = 0,
    List<Map<String, dynamic>> comments = const [],
  }) : comments = [...comments];

  /// The post's photo, one of [_photos], or null for a text-only post.
  final _Photo? photo;
  final int id;
  final String title;
  final String body;
  final String category;
  final String publishedAt;
  final String author;
  final String? barangay;
  final String? eventKey;
  final int shares;
  int likes;
  bool likedByMe;
  final List<Map<String, dynamic>> comments;
}

int _nextCommentId = 5001;

Map<String, dynamic> _comment(String author, String body, String at, {bool mine = false}) => {
  'id': _nextCommentId++,
  'author': author,
  'body': body,
  'mine': mine,
  'created_at': at,
};

/// Built on first use, so "2 hours ago" is counted from when the demo
/// started.
final List<_Post> _posts = [
  _Post(
    id: 102,
    photo: _photoRain,
    title: 'Rainfall advisory: light to moderate rains expected',
    author: 'Municipal DRRM Office',
    category: 'Advisory',
    publishedAt: DemoClock.minutesAgo(110),
    likes: 41,
    likedByMe: true,
    shares: 18,
    body:
        'Light to moderate rains are expected over Camalig in the next 24 to 36 hours. No evacuation is needed. '
        'Keep drainage canals clear, secure loose items outside your home, and follow updates in the Emergency '
        'tab. Farmers are advised to harvest ripe palay early and keep harvested crops covered.',
    comments: [
      _comment('Nestor V.', 'Salamat sa abiso. Ingat po ang lahat.', DemoClock.minutesAgo(80)),
    ],
  ),
  _Post(
    id: 103,
    photo: _photoMedical,
    title: 'Libreng Medical at Dental Mission',
    category: 'Health',
    eventKey: _medicalMission,
    publishedAt: DemoClock.iso(-1, hour: 15, minute: 30),
    likes: 128,
    shares: 46,
    body:
        'The Municipal Health Office, with volunteer doctors and dentists, holds a free medical and dental mission at '
        'the Rural Health Unit on ${_md(4)}. Register in the Events tab so we can prepare enough medicines. '
        'Senior citizens, persons with disability and pregnant women are served first.',
    comments: [
      _comment('Ana R.', 'Kasama po ba ang bunot ng ngipin para sa mga bata?', DemoClock.iso(-1, hour: 16, minute: 4)),
      _comment(
        DemoIdentity.fullName,
        'Nakapag-register na po ako sa Events tab. Salamat sa Municipal Health Office!',
        DemoClock.iso(-1, hour: 19, minute: 15),
        mine: true,
      ),
      _comment('Liza P.', 'Pwede po bang isama ang lola ko kahit hindi naka-register?', DemoClock.iso(0, hour: 7, minute: 42)),
    ],
  ),
  _Post(
    id: 104,
    title: 'Road repair on the Tumpa barangay road',
    author: 'Municipal Engineering Office',
    category: 'Public Service',
    barangay: DemoIdentity.barangay,
    publishedAt: DemoClock.iso(-2, hour: 8, minute: 30),
    likes: 23,
    shares: 5,
    body:
        'Concreting of a section of the barangay road near the Tumpa Elementary School runs from ${_md(1)} to '
        '${_md(14)}. One lane stays open; expect short delays between 7:00 AM and 5:00 PM. Please slow down and '
        'follow the flaggers.',
    comments: [
      _comment('Carlo M.', 'Salamat po! Matagal na naming hinihintay ito.', DemoClock.iso(-2, hour: 9, minute: 10)),
      _comment('Nena V.', 'Sana po may ilaw din sa gabi sa bahaging iyon.', DemoClock.iso(-2, hour: 12, minute: 48)),
    ],
  ),
  _Post(
    id: 101,
    photo: _photoChristmas,
    title: 'Municipal Hall office hours over the holidays',
    category: 'Public Service',
    publishedAt: DemoClock.iso(-3, hour: 10),
    likes: 64,
    shares: 12,
    body:
        'Municipal Hall offices close on regular holidays and on special non-working days, including Christmas Eve, '
        "Christmas Day, Rizal Day, New Year's Eve and New Year's Day. On those days you can still file Dokyu and "
        'Tulong requests in this app; they are processed on the next working day. The DRRM Office and the Rural '
        'Health Unit keep their emergency services open around the clock.',
    comments: [
      _comment('Joy D.', 'Malaking tulong po ang app para sa amin na nasa malayong barangay.', DemoClock.iso(-3, hour: 11, minute: 2)),
    ],
  ),
  _Post(
    id: 107,
    photo: _photoJobFair,
    title: 'Livelihood and Job Fair at Municipal Hall',
    author: 'Public Employment Service Office',
    category: 'Livelihood',
    eventKey: _jobFair,
    publishedAt: DemoClock.iso(-4, hour: 14),
    likes: 94,
    shares: 37,
    body:
        'Looking for work? Employers and government agencies will hold on-the-spot interviews at the Municipal Hall '
        'grounds on ${_md(25)}. Bring copies of your résumé and a valid ID. Livelihood program sign-ups are open '
        'at the same venue.',
    comments: [
      _comment('Mark A.', 'May mga trabaho po ba para sa fresh graduates?', DemoClock.iso(-4, hour: 15, minute: 20)),
      _comment('Grace L.', 'Salamat sa pagkakataon!', DemoClock.iso(-3, hour: 8, minute: 5)),
    ],
  ),
  _Post(
    id: 105,
    title: 'Municipal scholarship applications are open',
    category: 'Community',
    publishedAt: DemoClock.iso(-5, hour: 9),
    likes: 187,
    shares: 59,
    body:
        "The Municipal Scholarship Program is accepting applications from incoming and current college students who "
        "live in Camalig. Get the form at the Mayor's Office or your barangay hall and submit it by ${_md(20)}. "
        'Bring your certificate of enrollment or acceptance, your latest grades and a barangay certificate of '
        'residency.',
    comments: [
      _comment('Pia S.', 'Pwede po ba ang mga nasa senior high pa lang?', DemoClock.iso(-5, hour: 10, minute: 30)),
      _comment('Ben C.', 'Salamat po sa City!', DemoClock.iso(-4, hour: 18, minute: 12)),
    ],
  ),
  _Post(
    id: 106,
    title: 'Reminder: business permit renewal and real property tax',
    author: "Municipal Treasurer's Office",
    category: 'Governance',
    publishedAt: DemoClock.iso(-7, hour: 9, minute: 15),
    likes: 35,
    shares: 9,
    body:
        "Business permit renewals and real property tax payments for the coming year are accepted at the "
        "Treasurer's Office and the BPLO, 8:00 AM to 5:00 PM on working days. Pay early to avoid the January "
        "queue, and bring last year's permit or official receipt.",
    comments: [
      _comment('Rose B.', 'Pwede na po bang magbayad online?', DemoClock.iso(-6, hour: 13, minute: 40)),
      _comment(
        "Municipal Treasurer's Office",
        'Not yet, Rose. Payment is at the Treasurer\'s Office for now; you can request your Cedula in Dokyu and pay when you claim it.',
        DemoClock.iso(-6, hour: 15, minute: 2),
      ),
    ],
  ),
  _Post(
    id: 108,
    title: "Mayor's Cup finals: Tumpa and Quirangay face off",
    author: 'Municipal Sports Development Office',
    category: 'Community',
    eventKey: _mayorsCup,
    photo: _photoBasketball,
    publishedAt: DemoClock.iso(-2, hour: 21, minute: 40),
    likes: 214,
    shares: 38,
    body:
        "Barangay Tumpa beat Mina 78–71 in tonight's semifinal and will meet Quirangay in the Mayor's Cup finals "
        'at the Camalig Sports Complex on ${_md(18)}. Admission is free. Congratulations to every team and every '
        'barangay that cheered them on this season.',
    comments: [
      _comment('Jun R.', 'Laban Tumpa! Kita-kits sa finals.', DemoClock.iso(-2, hour: 21, minute: 58)),
      _comment('Carla D.', 'Ang galing ng mga bata ng Quirangay. Good luck sa dalawang team!', DemoClock.iso(-1, hour: 7, minute: 12)),
    ],
  ),
  ..._pastPosts(),
];

/// Balita from earlier in the year, newest first.
List<_Post> _pastPosts() => [
  _Post(
    id: 100,
    title: 'Dengue cases are up in low-lying barangays',
    author: 'Municipal Health Office',
    category: 'Health',
    publishedAt: DemoClock.iso(-12, hour: 10, minute: 10),
    likes: 176,
    shares: 64,
    body:
        'The Municipal Health Office recorded more dengue cases in the low-lying barangays over the past three weeks. Do the '
        '4S: Search and destroy mosquito breeding places, use Self-protection, Seek early consultation, and Support '
        'fogging only when there is an outbreak. Empty and scrub water containers, old tires and flower vases at least '
        'once a week. If you have a fever for two days or more, go to the Rural Health Unit right away.',
    comments: [
      _comment('Merly C.', 'Salamat po sa paalala. Kailan po ang fogging sa Purok 2?', DemoClock.iso(-12, hour: 11, minute: 4)),
      _comment('Arnold T.', 'Naglinis na kami ng kanal kanina. Sana lahat ng kapitbahay din.', DemoClock.iso(-12, hour: 17, minute: 36)),
      _comment('Jessa M.', 'Libre po ba ang dengue test sa RHU?', DemoClock.iso(-11, hour: 8, minute: 15)),
      _comment('Municipal Health Office', 'Yes, Jessa. The NS1 test is free at the Rural Health Unit on weekdays.', DemoClock.iso(-11, hour: 9, minute: 30)),
    ],
  ),
  _Post(
    id: 99,
    photo: _photoRelief,
    title: 'Relief packs reach 312 families after the floods',
    author: 'Municipal DRRM Office',
    category: 'Public Service',
    publishedAt: DemoClock.iso(-22, hour: 16, minute: 30),
    likes: 243,
    likedByMe: true,
    shares: 71,
    body:
        'The Municipal DRRM Office and the Municipal Social Welfare and Development Office released family food packs and '
        'hygiene kits to 312 families from the evacuation centers in Tumpa, Barangay 2 and Comun. Families who went home '
        'early can still claim their packs at their barangay hall until Friday. Thank you to the volunteers, the '
        'barangay officials and the Bureau of Fire Protection for their help.',
    comments: [
      _comment('Lorna G.', 'Maraming salamat po sa mabilis na tulong!', DemoClock.iso(-22, hour: 17, minute: 2)),
      _comment(
        DemoIdentity.fullName,
        'Natanggap na po namin ang food pack. Salamat sa mga volunteer sa covered court.',
        DemoClock.iso(-22, hour: 18, minute: 45),
        mine: true,
      ),
      _comment('Dennis F.', 'Saan po pwedeng mag-volunteer sa susunod?', DemoClock.iso(-21, hour: 7, minute: 50)),
    ],
  ),
  _Post(
    id: 98,
    photo: _photoTreePlanting,
    title: '2,400 seedlings planted on the Quirangay slopes',
    author: 'Municipal Environment and Natural Resources Office',
    category: 'Community',
    eventKey: _treePlanting,
    publishedAt: DemoClock.iso(-39, hour: 14),
    likes: 142,
    likedByMe: true,
    shares: 22,
    body:
        'Thank you to the 52 residents, students and Municipal volunteers who planted 2,400 native tree and pili '
        'seedlings on the upland slopes of Quirangay. The trees hold the soil, protect the watershed and slow down '
        'lahar and run-off. E-certificates of participation are now in the Events tab.',
    comments: [
      _comment('Ramil O.', 'Sana po may ganito ulit next quarter, sasama ang buong barkada.', DemoClock.iso(-39, hour: 15, minute: 40)),
      _comment('Cherry B.', 'Proud of our students!', DemoClock.iso(-38, hour: 9, minute: 12)),
    ],
  ),
  _Post(
    id: 96,
    photo: _photoFiesta,
    title: 'Fiesta week: parade, street dance and road closures',
    category: 'Community',
    eventKey: 'evt-fiesta-parade',
    publishedAt: DemoClock.iso(-56, hour: 9),
    likes: 318,
    shares: 104,
    body:
        'The civic and cultural parade starts at the Town Plaza at 7:00 AM and ends at the Camalig Sports Complex, '
        'followed by the street dance showdown. The roads along the route close from 6:30 AM to 11:30 AM; tricycles '
        'may use the national road. Food stalls by local vendors are open all week at the plaza.',
    comments: [
      _comment('Weng A.', 'Excited na kami! Kasali po ang Grade 4 ng Tumpa Elementary.', DemoClock.iso(-56, hour: 10, minute: 3)),
      _comment('Edgar R.', 'Saan po pwedeng mag-park ang mga galing sa malayong barangay?', DemoClock.iso(-56, hour: 12, minute: 41)),
      _comment('Tess N.', 'Ang ganda ng mga costume last year, sana mas maganda pa ngayon.', DemoClock.iso(-55, hour: 19, minute: 20)),
      _comment('Boyet L.', 'Ingat po ang lahat sa parade.', DemoClock.iso(-54, hour: 6, minute: 55)),
    ],
  ),
  _Post(
    id: 95,
    photo: _photoCreekCleanup,
    title: '1.2 tonnes of waste cleared from Tumpa Creek',
    author: 'Municipal DRRM Office',
    category: 'Community',
    barangay: DemoIdentity.barangay,
    eventKey: _creekCleanup,
    publishedAt: DemoClock.iso(-57, hour: 15, minute: 50),
    likes: 118,
    likedByMe: true,
    shares: 15,
    body:
        'Forty-six volunteers collected 1.2 tonnes of plastic, sacks and fallen branches from Tumpa Creek this '
        'morning. Most of it was single-use plastic, and a clogged creek is what floods our road in heavy rain. Please '
        'bring your own bag to the market and keep trash out of the canals. E-certificates of participation are in the '
        'Events tab.',
    comments: [
      _comment(
        DemoIdentity.fullName,
        'Salamat sa lahat ng sumama! Sana regular na ito sa Purok 1.',
        DemoClock.iso(-57, hour: 17, minute: 8),
        mine: true,
      ),
      _comment('Mylene D.', 'Grabe ang daming plastic. Disiplina lang talaga.', DemoClock.iso(-57, hour: 18, minute: 30)),
    ],
  ),
  _Post(
    id: 92,
    title: 'Typhoon relief operations: 1,860 families served',
    author: 'Municipal DRRM Office',
    category: 'Public Service',
    publishedAt: DemoClock.iso(-128, hour: 18),
    likes: 265,
    shares: 88,
    body:
        'All evacuees have gone home safely. Over three days the Municipality released family food packs, sleeping kits and '
        'drinking water to 1,860 families in 14 evacuation centers. Damage to houses and crops is being listed by the '
        'barangays; report yours to your barangay hall so it is included in the assessment.',
    comments: [
      _comment('Rodel P.', 'Salamat sa mga rescuer at sa lahat ng tumulong.', DemoClock.iso(-128, hour: 18, minute: 40)),
      _comment('Analyn E.', 'Paano po mag-report ng nasirang pananim?', DemoClock.iso(-127, hour: 7, minute: 22)),
      _comment(
        'Municipal DRRM Office',
        'Analyn, list it with your barangay hall; the Municipal Agriculture Office will verify it with the barangay.',
        DemoClock.iso(-127, hour: 9, minute: 5),
      ),
    ],
  ),
  _Post(
    id: 91,
    title: 'Typhoon advisory: Signal No. 2, pre-emptive evacuation of lahar-prone puroks',
    author: 'Municipal DRRM Office',
    category: 'Advisory',
    publishedAt: DemoClock.iso(-131, hour: 5, minute: 45),
    likes: 189,
    likedByMe: true,
    shares: 230,
    body:
        'Tropical Cyclone Wind Signal No. 2 is raised over Albay. Pre-emptive evacuation of families in puroks along '
        'the river channels and in lahar-prone areas starts at 10:00 AM; go to your assigned evacuation center and '
        'bring your go-bag, medicines and IDs. Keep away from the river channels and do not cross flooded roads. '
        'Classes at all levels are suspended today.',
    comments: [
      _comment('Jun-jun S.', 'Ingat po tayong lahat. Nasa evacuation center na kami.', DemoClock.iso(-131, hour: 9, minute: 2)),
      _comment('Nena V.', 'Salamat sa maagang abiso.', DemoClock.iso(-131, hour: 9, minute: 40)),
    ],
  ),
  _Post(
    id: 89,
    photo: _photoJobFairMidyear,
    title: 'Mid-year Job Fair: 64 applicants hired on the spot',
    author: 'Public Employment Service Office',
    category: 'Livelihood',
    eventKey: 'evt-midyear-job-fair',
    publishedAt: DemoClock.iso(-158, hour: 11),
    likes: 97,
    shares: 31,
    body:
        'Of the 410 job seekers who came to the Mid-year Job Fair, 64 were hired on the spot and 152 were listed for '
        'final interviews. Thank you to the 23 employers who joined. The PESO keeps the job listings: visit the office '
        'at Municipal Hall if you missed the fair.',
    comments: [
      _comment('Mark A.', 'Isa po ako sa na-hire! Salamat PESO Camalig.', DemoClock.iso(-158, hour: 12, minute: 15)),
      _comment('Grace L.', 'Sana may job fair ulit bago mag-Pasko.', DemoClock.iso(-157, hour: 20, minute: 3)),
    ],
  ),
  _Post(
    id: 87,
    photo: _photoVaccination,
    title: 'Catch-up vaccination for children under five',
    author: 'Municipal Health Office',
    category: 'Health',
    eventKey: 'evt-catchup-vaccination',
    publishedAt: DemoClock.iso(-172, hour: 8, minute: 30),
    likes: 84,
    shares: 40,
    body:
        'Did your child miss a measles-rubella or polio dose? The Rural Health Unit gives free catch-up vaccines to '
        'children under five. Bring the child\'s immunization card; barangay health workers will also go house to '
        'house in the farther puroks.',
    comments: [
      _comment('Jessa M.', 'Pwede po ba kahit nawala ang baby book?', DemoClock.iso(-172, hour: 9, minute: 44)),
      _comment('Municipal Health Office', 'Yes, Jessa. The RHU keeps a record; just bring the child.', DemoClock.iso(-172, hour: 10, minute: 30)),
    ],
  ),
  _Post(
    id: 84,
    title: 'The new Municipal scholars are listed',
    author: 'Office of the Municipal Mayor',
    category: 'Community',
    publishedAt: DemoClock.iso(-200, hour: 14, minute: 45),
    likes: 312,
    likedByMe: true,
    shares: 96,
    body:
        'Congratulations to the 180 new Municipal scholars for this school year! The list is posted at Municipal Hall and at '
        'every barangay hall. Scholars and a parent or guardian must attend the orientation at the Municipal Hall Session '
        'Hall; bring a valid ID and your certificate of enrollment.',
    comments: [
      _comment('Pia S.', 'Salamat po! Isa po ang anak ko sa listahan.', DemoClock.iso(-200, hour: 15, minute: 10)),
      _comment(
        DemoIdentity.fullName,
        'Kailan po ang susunod na application? Hindi po umabot ang application ng anak ko.',
        DemoClock.iso(-200, hour: 19, minute: 2),
        mine: true,
      ),
      _comment(
        'Office of the Municipal Mayor',
        'The next round opens next semester. We will post the dates here in Balita.',
        DemoClock.iso(-199, hour: 9, minute: 15),
      ),
    ],
  ),
  _Post(
    id: 80,
    title: 'Renew your business permit and pay your cedula by January 20',
    author: "Municipal Treasurer's Office",
    category: 'Governance',
    publishedAt: DemoClock.iso(-330, hour: 9),
    likes: 58,
    shares: 27,
    body:
        'Business permit renewals, community tax (cedula) and the first quarter of real property tax can be paid at '
        "the Treasurer's Office and the BPLO, 8:00 AM to 5:00 PM on working days, until January 20 without "
        'surcharge. The offices stay open on the last two Saturdays before the deadline.',
    comments: [
      _comment('Ben C.', 'Salamat sa Saturday schedule, malaking tulong sa mga nagtatrabaho.', DemoClock.iso(-330, hour: 12, minute: 30)),
    ],
  ),
];

_Post? _post(int? id) {
  for (final p in _posts) {
    if (p.id == id) return p;
  }
  return null;
}

Map<String, dynamic> _postRow(_Post p) {
  final e = p.eventKey == null ? null : _event(p.eventKey!);
  return {
    'id': p.id,
    'title': p.title,
    'body': p.body,
    'author': p.author,
    'barangay': p.barangay,
    'category': p.category,
    'image_url': p.photo?.url,
    'media': [
      if (p.photo case final photo?)
        {'id': p.id * 10, 'kind': 'image', 'url': photo.url, 'width': photo.width, 'height': photo.height},
    ],
    'event': e == null
        ? null
        : {
            'key': e.key,
            'date': DemoClock.ymd(e.days),
            'time': '${_clock(e.start[0], e.start[1])} – ${_clock(e.end[0], e.end[1])}',
            'venue': e.venue,
          },
    'published_at': p.publishedAt,
    'created_at': p.publishedAt,
    'likes': p.likes,
    'liked_by_me': p.likedByMe,
    'comments_count': p.comments.length,
    'shares': p.shares,
  };
}

DemoReply? _balita(DemoRequest r) {
  if (r.path == '/announcements' && r.isGet) {
    final sorted = [..._posts]..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final perPage = (_int(r.query['per_page']) ?? 20).clamp(1, 100);
    final page = (_int(r.query['page']) ?? 1).clamp(1, 1000);
    final last = sorted.isEmpty ? 1 : (sorted.length + perPage - 1) ~/ perPage;
    final rows = sorted.skip((page - 1) * perPage).take(perPage).map(_postRow).toList();
    return DemoReply(rows, meta: {'page': page, 'last_page': last, 'per_page': perPage, 'total': sorted.length});
  }
  if (r.matches('/announcements/*') && r.isGet) {
    final p = _post(_int(r.segments[1]));
    return p == null ? _notFound() : DemoReply(_postRow(p));
  }
  final s = r.segments;
  if (s.length < 4 || s[0] != 'citizen' || s[1] != 'announcements') return null;
  final p = _post(_int(s[2]));
  if (p == null) return _notFound();

  if (s.length == 4 && s[3] == 'like' && r.method == 'POST') {
    p.likedByMe = !p.likedByMe;
    p.likes += p.likedByMe ? 1 : -1;
    if (p.likes < 0) p.likes = 0;
    return DemoReply({'liked': p.likedByMe, 'likes': p.likes});
  }
  if (s.length == 4 && s[3] == 'comments') {
    if (r.isGet) {
      final rows = [for (final c in p.comments) Map<String, dynamic>.of(c)];
      return DemoReply(rows, meta: {'page': 1, 'last_page': 1, 'per_page': 50, 'total': rows.length});
    }
    if (r.method == 'POST') {
      final body = (r.body?['body'] ?? '').toString().trim();
      if (body.isEmpty) {
        return const DemoReply.error(
          422,
          code: 'VALIDATION_ERROR',
          en: 'Write a comment first.',
          fil: 'Sumulat muna ng komento.',
        );
      }
      final c = _comment(DemoIdentity.fullName, body, DemoClock.minutesAgo(0), mine: true);
      p.comments.add(c);
      return DemoReply(Map<String, dynamic>.of(c));
    }
  }
  if (s.length == 5 && s[3] == 'comments' && r.method == 'DELETE') {
    final id = _int(s[4]);
    final i = p.comments.indexWhere((c) => c['id'] == id);
    if (i < 0) return _notFound();
    if (p.comments[i]['mine'] != true) {
      return const DemoReply.error(
        403,
        code: 'FORBIDDEN',
        en: 'You can delete only your own comments.',
        fil: 'Ang sarili mo lamang na komento ang maaari mong burahin.',
      );
    }
    p.comments.removeAt(i);
    return const DemoReply({'deleted': true});
  }
  return null;
}

// ============================================================== banners
//
// GET /banners    LiveBanner.fromApi (theme names from LiveBanner.colors,
//                 routes from LiveBanner.action)

DemoReply? _banners(DemoRequest r) {
  if (r.path != '/banners' || !r.isGet) return null;
  return DemoReply([
    {
      'id': 1,
      'title': 'Libreng Medical at Dental Mission',
      'subtitle': 'Free check-ups and dental care at the Rural Health Unit. Register in Events.',
      'cta_label': 'See events',
      'cta_route': 'citizen.events',
      'theme': 'from-emerald-600 to-teal-800',
      'image_url': _photoMedical.url,
    },
    {
      'id': 2,
      'title': 'Request documents from home',
      'subtitle': 'Certificates and civil registry copies through Dokyu, tracked in the app.',
      'cta_label': 'Open Dokyu',
      'cta_route': 'citizen.document-requests',
      'theme': 'from-brand-600 to-navy-800',
      'image_url': _photoDokyu.url,
    },
    {
      'id': 3,
      'title': 'Paskuhan sa Camalig',
      'subtitle': 'Christmas tree lighting at the Town Plaza, with performances and food stalls.',
      'cta_label': 'See events',
      'cta_route': 'citizen.events',
      'theme': 'from-gold-500 to-orange-700',
      'image_url': _photoChristmas.url,
    },
  ]);
}

// ============================================================== site content
//
// GET /site-content/privacy    PublishedDocument.fromJson: the Municipality's
//                              published version 1, bundled in the app
// GET /site-content/terms      PublishedDocument.fromJson: general terms of use
// GET /site-content/faqs       HelpFaq.fromJson rows under `sections`
// GET /site-content/tutorials  HelpTutorial.fromJson rows under `sections`
// GET /site-content/support    SupportChannel.fromJson rows under `channels`

DemoReply? _siteContent(DemoRequest r) {
  if (!r.matches('/site-content/*') || !r.isGet) return null;
  return switch (r.segments[1]) {
    // The real published policy: the same text the app already ships, so a
    // copy saved from the demo is still the Municipality's own.
    'privacy' => DemoReply(bundledPrivacyPolicy),
    'terms' => DemoReply(_terms()),
    'faqs' => const DemoReply({'sections': _faqs}),
    // Written guides (no video links: the demo has nowhere to send one).
    'tutorials' => const DemoReply({'sections': _tutorials}),
    'support' => const DemoReply({
      'intro':
          'For help with the app, your account or a request, send a report from this page and the right office will '
          'answer here, or visit the Public Assistance Desk at Municipal Hall.',
      'channels': [
        {
          'key': 'visit',
          'label': 'Public Assistance Desk',
          'label_fil': 'Public Assistance Desk',
          'value': 'Ground floor, Camalig Municipal Hall, Poblacion',
        },
      ],
      'office_hours': 'Monday to Friday, 8:00 AM to 5:00 PM',
      'office_hours_fil': 'Lunes hanggang Biyernes, 8:00 AM hanggang 5:00 PM',
    }),
    _ => _notFound(),
  };
}

Map<String, dynamic> _terms() => {
  'version': 2,
  'title': 'Terms and Conditions of Use',
  'effective_date': DemoClock.ymd(-120),
  'last_updated': DemoClock.iso(-120, hour: 9),
  'intro':
      'These terms govern your use of Camalig Mobile, the official app of the Municipal Government of Camalig, '
      'Albay. By creating an account or using the app, you agree to them. Please read them together with the '
      'Privacy Policy.',
  'sections': [
    {
      'heading': '1. About the app',
      'body': 'Camalig Mobile lets residents request documents (Dokyu) and assistance (Tulong), book office '
          'appointments, keep their papers in one place, follow Municipal news and events, and report emergencies. '
          'Services are provided by the Municipal Government of Camalig and its barangays. Some services still need a visit '
          'to the office, for example to pay a fee, sign a document or claim it.',
    },
    {
      'heading': '2. Your account',
      'body': 'You need an account to make requests. Give your true, complete and current information and keep it '
          'up to date. One person may hold only one account. Keep your password private and sign out on shared '
          'phones; you are responsible for what is done with your account. Tell the Municipality at once if you think someone '
          'else has used it.',
    },
    {
      'heading': '3. Requests and documents',
      'body': 'Only file requests for yourself, or for a family member you are allowed to act for. The documents you '
          'upload must be genuine and readable. Filing a request does not guarantee approval: each office decides '
          'under its own rules and may ask for more documents or an interview. Fees, where they apply, follow the '
          "City's revenue code and are paid at the office unless the app says otherwise. A document is official only "
          'when the office releases it; its code can be checked by anyone.',
    },
    {
      'heading': '4. Acceptable use',
      'body': 'Do not use the app to give false information, to pretend to be someone else, to send false emergency '
          'reports, to post abusive, hateful or misleading comments, or to interfere with the app or other users. '
          'The Municipality may hide comments, refuse requests and suspend accounts that break these rules, and may refer '
          'unlawful acts to the proper authorities.',
    },
    {
      'heading': '5. Your personal data',
      'body': 'The Municipality processes your personal information under the Data Privacy Act of 2012 (Republic Act No. '
          '10173) only to provide the services you ask for, to verify your identity and residency, to keep public '
          'records as the law requires, and to reach you in emergencies. You may ask to see, correct or delete your '
          'data from the app\'s privacy settings. The Privacy Policy explains this in full.',
    },
    {
      'heading': '6. Emergency reports',
      'body': 'Reports and alerts in the app help the Municipality respond, but they do not replace calling 911 when a life '
          'is in danger. Responders may contact you about a report you send.',
    },
    {
      'heading': '7. Availability',
      'body': 'The Municipality works to keep the app available and correct, but it may be offline for maintenance or because '
          'of connection problems. If the app is not available, the offices at Municipal Hall and the barangay halls '
          'continue to serve residents in person.',
    },
    {
      'heading': '8. Changes to these terms',
      'body': 'The Municipality may update these terms. The date of the latest version is shown above; when a change is '
          'significant, the Municipality will announce it in the app. Questions about these terms may be brought to the '
          'Public Assistance Desk at Camalig Municipal Hall.',
    },
  ],
};

const _faqs = [
  {
    'q': 'How long does a request take?',
    'a': 'Each service shows its usual processing time before you file. Barangay certificates usually take one to '
        'three working days; civil registry copies three to five. You are notified at every step.',
    'q_fil': 'Gaano katagal ang isang kahilingan?',
    'a_fil': 'Ipinapakita ng bawat serbisyo ang karaniwang tagal bago ka mag-file. Karaniwang isa hanggang tatlong '
        'araw ng trabaho ang mga sertipiko ng barangay; tatlo hanggang lima ang kopya mula sa civil registry. '
        'Sasabihan ka sa bawat hakbang.',
    'category': 'Dokyu',
  },
  {
    'q': 'The office asked me to replace a document. What do I do?',
    'a': 'Open the request: the flagged document shows the reason. Upload a clearer or correct file, then tap '
        'Resubmit. You do not need to file a new request.',
    'q_fil': 'Pinapalitan ng opisina ang isang dokumento. Ano ang gagawin ko?',
    'a_fil': 'Buksan ang kahilingan: nakasaad ang dahilan sa minarkahang dokumento. Mag-upload ng mas malinaw o '
        'tamang file, saka pindutin ang Resubmit. Hindi na kailangang mag-file ng bago.',
    'category': 'Dokyu',
  },
  {
    'q': 'How do I apply for medical, burial or educational assistance?',
    'a': 'Open Tulong, choose the assistance and attach the requirements listed. A social worker may call you or ask '
        'you to come for an interview. You can follow the case in the app until the assistance is released.',
    'q_fil': 'Paano mag-apply ng medical, burial o educational assistance?',
    'a_fil': 'Buksan ang Tulong, piliin ang tulong at ilakip ang mga nakalistang kailangan. Maaaring tawagan ka o '
        'papuntahin para sa interview ng social worker. Masusubaybayan mo ang kaso sa app hanggang maibigay ang tulong.',
    'category': 'Tulong',
  },
  {
    'q': 'Can I use my Digital ID at Municipal Hall?',
    'a': 'Yes. Offices can scan the QR code on your Digital ID to confirm you are a verified resident of Camalig. Bring '
        'a government-issued ID too when you claim a document.',
    'q_fil': 'Magagamit ko ba ang Digital ID sa Municipal Hall?',
    'a_fil': 'Oo. Maaaring i-scan ng mga opisina ang QR code ng iyong Digital ID para makumpirmang beripikadong '
        'residente ka ng Camalig. Magdala rin ng government-issued ID kapag kukuha ng dokumento.',
    'category': 'Account',
  },
  {
    'q': 'How do I request a document online?',
    'a': 'Open Dokyu, choose the document, fill in the form and attach the requirements. You can track the request '
        'in the app and are told when it is ready.',
    'q_fil': 'Paano humiling ng dokumento online?',
    'a_fil': 'Buksan ang Dokyu, piliin ang dokumento, punan ang form at ilakip ang mga kailangan. Masusubaybayan mo '
        'ang kahilingan sa app at sasabihan ka kapag handa na ito.',
    'category': 'Dokyu',
  },
  {
    'q': 'How do I register for an event?',
    'a': 'Open the event in the Events tab and tap Register. Show your registration code at the venue.',
    'q_fil': 'Paano magparehistro sa isang kaganapan?',
    'a_fil': 'Buksan ang kaganapan sa Events tab at pindutin ang Magparehistro. Ipakita ang iyong code sa lugar ng '
        'kaganapan.',
    'category': 'Events',
  },
  {
    'q': 'Where do I see emergency alerts and evacuation centers?',
    'a': 'In the Emergency tab: alerts for your barangay, hotlines and the evacuation centers on a map.',
    'q_fil': 'Saan makikita ang mga emergency alert at evacuation center?',
    'a_fil': 'Sa Emergency tab: ang mga alert para sa iyong barangay, mga hotline at ang mga evacuation center sa mapa.',
    'category': 'Sakuna',
  },
];

// ============================================================== directory
//
// GET /directory    DirectoryScreen._loadOffices (office, official_name,
//                   position, contact, email) and WhereToClaimCard, which
//                   matches `office` against a request's office name, so
//                   the names are the catalogue's own (office_logo.dart).
// GET /barangays    BarangayInfo.fromApi

/// Municipal Hall offices. The mobile numbers are REAL: the LGU's published
/// "LGU-Camalig Hotlines" (supplied by the owner, 2026-12-02). Offices that list
/// has no number for keep a (052) 000-01xx stand-in, which no phone can dial
/// (000 is not an exchange), so nothing here rings a stranger; replace them when
/// the LGU confirms them. No official is named: the rows name roles.
List<Map<String, dynamic>> _offices() {
  const rows = [
    ('Office of the Municipal Mayor', 'Municipal Mayor', '0927-661-3981'),
    ('Office of the Municipal Vice Mayor', 'Municipal Vice Mayor', '0995-366-1959'),
    ('Office of the Municipal Civil Registrar', 'Civil Registrar', '0967-389-5023'),
    ('Municipal Social Welfare and Development Office', 'Social Welfare and Development Officer', '0917-112-4971'),
    ('Municipal Health Office', 'Municipal Health Officer', '0915-621-5063'),
    ('Municipal Disaster Risk Reduction and Management Office', 'DRRM Officer', '(052) 000-0105'),
    ("Municipal Treasurer's Office", 'Municipal Treasurer', '(052) 000-0106'),
    ('Business Permits and Licensing Office', 'Office Head', '(052) 000-0107'),
    ('Municipal Public Employment Service Office', 'PESO Manager', '(052) 000-0108'),
    ('Municipal Agriculture Office', 'Municipal Agriculturist', '0905-954-9312'),
    ("Municipal Assessor's Office", 'Municipal Assessor', '0947-990-4158'),
    ('Office for Senior Citizens Affairs', 'Office Head', '0907-446-4914'),
    ('Persons with Disability Affairs Office', 'Office Head', '0992-741-4928'),
    ('Municipal Planning & Development Office', 'Planning and Development Coordinator', '0927-431-4378'),
    ('Municipal Environment and Natural Resources Office', 'Municipal Environment and Natural Resources Officer', '0949-106-0310'),
    ('Municipal Tourism and Cultural Heritage Office', 'Tourism Officer', '0927-621-3315'),
    ('Camalig Public Information Office', 'Public Information Officer', '0905-423-3872'),
    ('Human Resource Management Office', 'Human Resource Management Officer', '0917-133-3038'),
    ('General Services Office', 'General Services Officer', '0927-661-3981'),
    ('Municipal Library', 'Municipal Librarian', '0936-938-5286'),
  ];
  return [
    for (final (office, position, contact) in rows)
      {
        'office': office,
        'official_name': null,
        'position': position,
        'contact': contact,
        'email': null,
        'address': 'Camalig Municipal Hall, Poblacion',
        'hours': 'Mon–Fri, 8:00 AM – 5:00 PM',
      },
    for (final (office, contact, email, barangay) in _lineAgencies)
      {
        'office': office,
        'official_name': null,
        'position': 'National agency, local office',
        'contact': contact,
        'email': email,
        'address': '$barangay, Camalig, Albay',
        'hours': null,
      },
  ];
}

/// The national agencies' local offices in Camalig. BFP, PNP and BJMP Camalig
/// are REAL numbers from the LGU's published hotlines (owner, 2026-12-02). The
/// rest are STAND-INS: (052) 000-02xx, which no phone can dial (000 is not an
/// exchange), and no email. The Poblacion addresses are placeholders too.
/// Confirm each with the office before a release. Contact persons are left out.
const _lineAgencies = <(String, String, String?, String)>[
  ('Bureau of Fire Protection – Camalig', '0917-118-4146', null, 'Barangay 6 (Pob.)'),
  ('Philippine National Police – Camalig', '0998-598-5940', null, 'Barangay 5 (Pob.)'),
  ('Bureau of Jail Management and Penology – Camalig', '0906-082-0763', null, 'Barangay 5 (Pob.)'),
  ('DILG Camalig', '(052) 000-0201', null, 'Barangay 1 (Pob.)'),
  ("Public Attorney's Office", '(052) 000-0202', null, 'Barangay 2 (Pob.)'),
  ('Camalig Post Office (PHLPost)', '(052) 000-0203', null, 'Barangay 3 (Pob.)'),
  ('Municipal Agrarian Reform Office', '(052) 000-0204', null, 'Barangay 1 (Pob.)'),
  ('COMELEC Office', '(052) 000-0205', null, 'Barangay 1 (Pob.)'),
  ('Camalig Water District', '(052) 000-0206', null, 'Barangay 4 (Pob.)'),
  ('Municipal Trial Court', '(052) 000-0209', null, 'Barangay 7 (Pob.)'),
];

/// Barangay Tumpa's profile. The officials are INVENTED names (common given
/// names and surnames, not Camalig's actual officials); the hall's phone is
/// left out rather than made up.
const _captain = 'Hon. Ernesto P. Villanueva';
const _secretary = 'Lorena V. Gutierrez';

Map<String, dynamic> _tumpa() => {
  'name': DemoIdentity.barangay,
  'punong_barangay': _captain,
  'barangay_secretary': _secretary,
  'contact': null,
  'seal_url': null,
  'officials': {'punong_barangay': _captain, 'barangay_secretary': _secretary},
  'history': {
    'summary':
        'An upland farming barangay of Camalig on the lower slopes southwest of Mayon, whose families live mostly on '
        'rice, coconut, abaca and pili.',
    'today':
        'Barangay Tumpa is home to farming families who grow rice, coconut, abaca and pili, and to pinangat makers and '
        'small stores along the main road. Its barangay hall, covered court, elementary school and chapel sit close '
        'together near the main road; the covered court and the school are its evacuation centers in typhoons and '
        "when Mayon's alert level is raised.",
    'facts': [
      {'value': '7', 'label': 'Puroks'},
      {'value': '1', 'label': 'Elementary school'},
      {'value': '2', 'label': 'Evacuation centers'},
    ],
    'livelihood': {
      'items': ['Rice farming', 'Coconut, abaca and pili farming', 'Pinangat making', 'Sari-sari stores and eateries'],
      'note': 'Most families farm the slopes below Mayon, so ashfall and lahar advisories matter to almost every household.',
    },
    'landmarks': [
      {'name': 'Tumpa Barangay Hall', 'location': 'Along the main road'},
      {'name': 'Barangay Tumpa Covered Court', 'location': 'Beside the barangay hall'},
      {'name': 'Tumpa Elementary School', 'location': 'Purok 2'},
      {'name': 'Barangay chapel', 'location': 'Purok 3'},
    ],
  },
  'officials_roster': [
    {'name': _captain, 'position': 'Punong Barangay'},
    {'name': 'Hon. Teresita L. Robles', 'position': 'Barangay Kagawad', 'committee': 'Health and Sanitation'},
    {'name': 'Hon. Danilo C. Mendoza', 'position': 'Barangay Kagawad', 'committee': 'Peace and Order'},
    {'name': 'Hon. Rodel A. Santiago', 'position': 'Barangay Kagawad', 'committee': 'Agriculture'},
    {'name': 'Hon. Evelyn G. Fajardo', 'position': 'Barangay Kagawad', 'committee': 'Women and Family'},
    {'name': 'Hon. Alfredo B. Castillo', 'position': 'Barangay Kagawad', 'committee': 'Education'},
    {'name': 'Hon. Felipe R. Navarro', 'position': 'Barangay Kagawad', 'committee': 'Infrastructure'},
    {'name': 'Hon. Leonora D. Pascual', 'position': 'Barangay Kagawad', 'committee': 'Appropriations'},
    {'name': 'Hon. Kristine Joy M. Reyes', 'position': 'SK Chairperson', 'committee': 'Youth and Sports'},
    {'name': _secretary, 'position': 'Barangay Secretary'},
    {'name': 'Arnel S. Dominguez', 'position': 'Barangay Treasurer'},
  ],
};

DemoReply? _directory(DemoRequest r) {
  if (r.path == '/directory' && r.isGet) return DemoReply(_offices());
  if (r.path == '/barangays' && r.isGet) {
    return DemoReply([
      for (final name in DemoIdentity.barangays) name == DemoIdentity.barangay ? _tumpa() : {'name': name},
    ]);
  }
  return null;
}

// ============================================================== sakuna
//
// GET /hotlines         _loadHotlines (office, contact, position)
// GET /sakuna/centers   _loadEvacuationCenters (name, barangay, capacity,
//                       services, address, status, lat, lng)
// GET /alerts           PublicAlert.fromJson ({fil, en} title and body)

/// Real numbers only: a made-up number on an emergency line could cost a
/// life. The Camalig lines are from the LGU's published hotlines (owner,
/// 2026-12-02); MDRRMO is not on that list, so it is left out until confirmed.
const _hotlines = [
  {'office': 'National Emergency Hotline', 'contact': '911', 'position': 'Police, fire and ambulance, nationwide'},
  {'office': 'Bureau of Fire Protection – Camalig', 'contact': '0917-118-4146', 'position': 'Fire and rescue'},
  {'office': 'Philippine National Police – Camalig', 'contact': '0998-598-5940', 'position': 'Police'},
  {'office': 'Municipal Health Office', 'contact': '0915-621-5063', 'position': 'Health emergencies and the Rural Health Unit'},
  {'office': 'Philippine Red Cross', 'contact': '143', 'position': 'Ambulance, blood and disaster response'},
];

/// Spread around and south of the town centre (about 13.18 N, 123.66 E),
/// away from Mayon's danger zones.
const _centers = [
  {
    'name': 'Camalig Central School Gymnasium',
    'barangay': 'Cotmon',
    'address': 'Near the town plaza',
    'capacity': 400,
    'services': ['Water', 'Restrooms', 'First aid', 'Kitchen'],
    'status': 'Archived',
    'lat': 13.1817,
    'lng': 123.6583,
  },
  {
    'name': 'Tumpa Elementary School',
    'barangay': DemoIdentity.barangay,
    'address': 'Main road, Purok 2',
    'capacity': 180,
    'services': ['Water', 'Restrooms'],
    'status': 'Archived',
    'lat': 13.1663,
    'lng': 123.6735,
  },
  {
    'name': 'Comun Covered Court',
    'barangay': 'Comun',
    'address': 'Beside the barangay hall',
    'capacity': 150,
    'services': ['Water', 'Restrooms'],
    'status': 'Archived',
    'lat': 13.1588,
    'lng': 123.6402,
  },
  {
    'name': 'Camalig National High School',
    'barangay': 'Salugan',
    'address': 'Provincial road',
    'capacity': 350,
    'services': ['Water', 'Restrooms', 'First aid', 'Generator'],
    'status': 'Archived',
    'lat': 13.1744,
    'lng': 123.7108,
  },
  {
    'name': 'Barangay 2 Multi-Purpose Hall',
    'barangay': 'Barangay 2 (Pob.)',
    'address': 'Barangay center',
    'capacity': 120,
    'services': ['Water', 'Restrooms'],
    'status': 'Archived',
    'lat': 13.1502,
    'lng': 123.6688,
  },
];

int get _alertYear => DemoClock.year(0);

DemoReply? _sakuna(DemoRequest r) {
  if (!r.isGet) return null;
  if (r.path == '/hotlines') return const DemoReply(_hotlines);
  if (r.path == '/sakuna/centers') {
    return DemoReply(_centers, meta: {'page': 1, 'last_page': 1, 'per_page': 100, 'total': _centers.length});
  }
  if (r.path == '/alerts') {
    // Municipality-wide, so it is in force for any barangay asked about.
    return DemoReply([
      {
        'ref': 'ALERT-$_alertYear-0047',
        'type': 'Rainfall',
        'level': 'Advisory',
        'title': {
          'en': 'Rainfall advisory: light to moderate rains',
          'fil': 'Abiso sa ulan: mahina hanggang katamtamang pag-ulan',
        },
        'body': {
          'en': 'Light to moderate rains are expected in the next 24 to 36 hours. No evacuation is needed; keep '
              'drainage clear and follow updates here.',
          'fil': 'Inaasahan ang mahina hanggang katamtamang pag-ulan sa susunod na 24 hanggang 36 na oras. Hindi '
              'kailangang lumikas; panatilihing malinis ang mga kanal at sundan ang mga abiso rito.',
        },
        'barangays': const <String>[],
        'published_at': DemoClock.minutesAgo(120),
        'expires_at': DemoClock.iso(1, hour: 18),
      },
    ]);
  }
  return null;
}

/// The written guides on Help > Tutorials.
const _tutorials = [
  {
    'title': 'Request a document in Dokyu',
    'category': 'Dokyu',
    'duration': '3 min read',
    'description':
        'Tap New Request, choose Dokyu, then the office and the document. Check the details filled in from your '
        'profile, attach each requirement (a clear photo or PDF), and tap Submit. You get a reference number at once, '
        'and every step after it shows in Track Requests and in your notifications.',
  },
  {
    'title': 'Apply for assistance in Tulong',
    'category': 'Tulong',
    'duration': '3 min read',
    'description':
        'Tap New Request, choose Tulong, then the program (medical, burial, educational or financial assistance). '
        'Answer the questions, attach the requirements the program lists, and submit. A social worker reviews it; '
        'if anything is missing, the request comes back to you with what to fix.',
  },
  {
    'title': 'Track a request and claim your document',
    'category': 'Requests',
    'duration': '2 min read',
    'description':
        'Open Track Requests to see where each request is. When it says Ready to claim, bring a valid ID to the office '
        'shown on the request. A released document can be checked by anyone with the QR code on it.',
  },
  {
    'title': 'Use your Digital ID and Papeles',
    'category': 'Account',
    'duration': '2 min read',
    'description':
        'Your Digital ID is under Profile once your account is verified: show its QR code at Municipal Hall offices. Papeles '
        'keeps the documents you have filed and received, so you can reuse them in your next request.',
  },
  {
    'title': 'Report an incident and find an evacuation center',
    'category': 'Emergency',
    'duration': '2 min read',
    'description':
        'In the Emergency tab, tap Report an Incident, choose what happened, add a photo and your location, and send. '
        'Evacuation Centers lists the centers near you with their contact numbers and how full they are.',
  },
];
