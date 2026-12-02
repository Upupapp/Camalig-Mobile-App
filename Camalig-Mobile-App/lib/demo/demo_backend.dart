import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'data/content_demo.dart';
import 'data/records_demo.dart';
import 'data/services_demo.dart';
import 'demo_identity.dart';
import 'demo_types.dart';

/// An API server inside the app, for the demo account (lib/demo/README.md).
///
/// Answers the same routes as the real backend with Camalig demo data, so every
/// screen runs its real code: the same parsers, the same states, the same
/// errors. Nothing leaves the phone.
///
/// A route no handler knows answers an empty list (GET) or an empty object
/// (a write), so a screen the demo does not cover shows its empty state, never
/// an error - and never a 401, which would sign the demo out.
class DemoBackend {
  DemoBackend._();

  /// Where the demo's [ApiClient] points. `.invalid` can never resolve, so
  /// nothing sent here can reach a real server by mistake.
  static const baseUrl = 'https://demo.camalig.invalid/api/v1';

  static const _handlers = <DemoHandler>[_auth, handleServicesDemo, handleRecordsDemo, handleContentDemo];

  static http.Client client() => MockClient((request) async {
    final uri = request.url;
    // The live-update counters beside the API (services/live_updates.dart):
    // no news, ever.
    if (!uri.path.startsWith('/api/v1')) return http.Response('', 404);

    final path = uri.pathSegments.skip(2).map(Uri.decodeComponent).join('/');
    Map<String, dynamic>? body;
    final contentType = request.headers['content-type'] ?? '';
    // Read as bytes: a photo upload is not text, and decoding it as UTF-8
    // would throw.
    if (request.bodyBytes.isNotEmpty && contentType.contains('json')) {
      try {
        final decoded = jsonDecode(utf8.decode(request.bodyBytes, allowMalformed: true));
        if (decoded is Map<String, dynamic>) body = decoded;
      } catch (_) {
        // Not JSON: treated as no body.
      }
    } else if (contentType.startsWith('multipart/form-data')) {
      body = multipartFields(request.bodyBytes, contentType);
    }
    final demo = DemoRequest(method: request.method, path: '/$path', query: uri.queryParameters, body: body);

    DemoReply? reply;
    for (final handler in _handlers) {
      reply = handler(demo);
      if (reply != null) break;
    }
    reply ??= DemoReply(demo.isGet ? const <Object>[] : const <String, Object>{});

    // A beat of latency, so loading states show as they would on a phone.
    await Future<void>.delayed(const Duration(milliseconds: 180));

    final envelope = reply.errorCode != null
        ? {
            'error': {
              'code': reply.errorCode,
              'message': {'en': reply.errorEn, 'fil': reply.errorFil},
            },
          }
        : {'data': reply.data, 'meta': ?reply.meta};
    return http.Response(
      jsonEncode(envelope),
      reply.status,
      headers: const {'content-type': 'application/json; charset=utf-8'},
    );
  });

  /// The text fields of a multipart upload, plus `_files`: each file field's
  /// name -> the file's own name. Enough for the demo to keep what a
  /// resident uploads (a Papeles name, an ID's details, a report's words)
  /// without reading the file itself.
  static Map<String, dynamic>? multipartFields(List<int> bytes, String contentType) {
    final boundary = RegExp(r'boundary="?([^";]+)"?').firstMatch(contentType)?.group(1);
    if (boundary == null) return null;
    // latin1 maps every byte to one character, so binary parts never throw
    // and text parts can be turned back into their UTF-8 bytes.
    final text = latin1.decode(bytes);
    final fields = <String, dynamic>{};
    final files = <String, String>{};
    for (final part in text.split('--$boundary')) {
      final split = part.indexOf('\r\n\r\n');
      if (split < 0) continue;
      final head = part.substring(0, split);
      final name = RegExp(r'\bname="([^"]*)"').firstMatch(head)?.group(1);
      if (name == null) continue;
      final filename = RegExp(r'\bfilename="([^"]*)"').firstMatch(head)?.group(1);
      if (filename != null) {
        files[name] = filename;
        continue;
      }
      var value = part.substring(split + 4);
      if (value.endsWith('\r\n')) value = value.substring(0, value.length - 2);
      fields[name] = utf8.decode(latin1.encode(value), allowMalformed: true);
    }
    return {...fields, if (files.isNotEmpty) '_files': files};
  }

  /// Sign-in, sign-out and the resident's own profile.
  static DemoReply? _auth(DemoRequest r) {
    if (r.path == '/auth/citizen/login' && r.method == 'POST') {
      final id = (r.body?['identifier'] ?? '').toString().trim().toLowerCase();
      final password = (r.body?['password'] ?? '').toString();
      // The password changed in Settings works, and so does the demo's own,
      // which the Sign In screen's demo button always uses.
      if (id != DemoIdentity.loginIdentifier || (password != _password && password != DemoIdentity.loginPassword)) {
        return const DemoReply.error(
          422,
          code: 'INVALID_CREDENTIALS',
          en: 'The email, mobile number or password is not correct.',
          fil: 'Mali ang email, mobile number o password.',
        );
      }
      return const DemoReply({'token': DemoIdentity.token, 'account_no': DemoIdentity.accountNo});
    }
    if (r.path == '/auth/logout') return const DemoReply(<String, Object>{});
    // New accounts and password resets are done at Municipal Hall here: the app
    // says so rather than pretending to send a code.
    if (r.method == 'POST' &&
        const {
          '/auth/citizen/email/send-code',
          '/auth/citizen/email/verify-code',
          '/auth/citizen/register',
          '/auth/citizen/verify',
        }.contains(r.path)) {
      return const DemoReply.error(
        422,
        code: 'DEMO_ONLY',
        en: 'Online sign-up is paused for now. Please register at the Public Assistance Desk, Camalig Municipal Hall '
            '(Mon–Fri, 8:00 AM – 5:00 PM).',
        fil: 'Pansamantalang nakahinto ang online na pagpaparehistro. Magparehistro sa Public Assistance Desk, '
            'Camalig Municipal Hall (Lunes–Biyernes, 8:00 AM – 5:00 PM).',
      );
    }
    if (r.path == '/auth/citizen/password/forgot' || r.path == '/auth/citizen/password/reset') {
      return const DemoReply.error(
        422,
        code: 'DEMO_ONLY',
        en: 'Password reset is not available right now. Please visit the Public Assistance Desk, Camalig Municipal Hall '
            '(Mon–Fri, 8:00 AM – 5:00 PM).',
        fil: 'Hindi pa magagamit ang pag-reset ng password. Pumunta sa Public Assistance Desk, Camalig Municipal Hall '
            '(Lunes–Biyernes, 8:00 AM – 5:00 PM).',
      );
    }
    if (r.path == '/citizen/password') {
      if ((r.body?['current_password'] ?? '').toString() != _password) {
        return const DemoReply.error(
          422,
          code: 'VALIDATION_ERROR',
          en: 'Your current password is not correct.',
          fil: 'Mali ang kasalukuyan mong password.',
        );
      }
      // Kept until the app closes, so signing in with it works.
      final next = (r.body?['password'] ?? '').toString();
      if (next.isNotEmpty) _password = next;
      return const DemoReply(<String, Object>{});
    }
    if (r.path == '/citizen/profile') {
      // A PUT echoes the edits back, as the server does; they last until the
      // app closes (the demo keeps nothing).
      if (r.method == 'PUT' && r.body != null) _profileEdits.addAll(r.body!);
      return DemoReply(profile());
    }
    return null;
  }

  static final Map<String, dynamic> _profileEdits = {};

  /// The resident's password: the demo's own until changed in Settings.
  static String _password = DemoIdentity.loginPassword;

  /// Changes to the profile made through another route (a verified contact
  /// change); [profile] returns them from then on, until the app closes.
  static void applyProfileEdits(Map<String, dynamic> edits) => _profileEdits.addAll(edits);

  /// GET /citizen/profile for the demo resident: approved, identity verified,
  /// full access (Dokyu and Tulong open).
  static Map<String, dynamic> profile() => {
    'account_no': DemoIdentity.accountNo,
    'name': DemoIdentity.fullName,
    'first_name': DemoIdentity.firstName,
    'middle_name': DemoIdentity.middleName,
    'last_name': DemoIdentity.lastName,
    'suffix': '',
    'email': DemoIdentity.email,
    'mobile': DemoIdentity.mobile,
    'barangay': DemoIdentity.barangay,
    'purok': DemoIdentity.purok,
    'address': DemoIdentity.address,
    'birthdate': DemoIdentity.birthdate,
    'sex': DemoIdentity.sex,
    'civil_status': DemoIdentity.civilStatus,
    'occupation': DemoIdentity.occupation,
    'profile_completeness': 100,
    'status': 'Approved',
    'identity_status': 'Verified',
    'access_level': 'Verified',
    'identity_locked': true,
    'photo': {
      'url': DemoIdentity.photoUrl,
      'latest': {'status': 'Approved'},
      'can_change': true,
      'change_months': 6,
    },
    ..._profileEdits,
  };
}
