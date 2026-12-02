import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueNotifier, kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../demo/demo_backend.dart';
import 'message_language.dart';

/// The one HTTP client (production-readiness programme, 2026-09-25).
///
/// Mirrors the Web Admin's `resources/js/api/client.js` on purpose: the same
/// base-URL-at-build-time convention, the same one-error-envelope shape, the
/// same bearer-token-in-a-header auth, and the same reason for existing —
/// before this there was no HTTP client dependency in this app at all (see
/// CLAUDE.md, "no HTTP client dependency at all"). Auth, requests,
/// notifications and profile were simulated and persisted only to
/// `shared_preferences`.
///
/// Base URL: `API_BASE_URL`, passed with `--dart-define=API_BASE_URL=...` at
/// build time. Point it at `http://10.0.2.2:8000/api/v1` for an Android
/// emulator hitting `php artisan serve` on the host machine, or
/// `http://127.0.0.1:8000/api/v1` for an iOS simulator.
///
/// Empty by default: Camalig Mobile is a demo for now (owner, 2026-12-01),
/// with no backend of its own, so a plain `flutter run` / `flutter build`
/// answers every call from the in-app demo backend (lib/demo/) and sends
/// nothing anywhere. See [demoBuild].
const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// True when no backend is configured: the whole app, guests included, runs
/// on the in-app demo backend.
const bool demoBuild = apiBaseUrl == '';

/// The residents' website, for links a resident passes on (a Balita post's
/// `?post=ID`). `WEB_BASE_URL` at build time. Empty by default: Camalig has no
/// residents' website yet, so a shared post carries its text without a link.
const String webBaseUrl = String.fromEnvironment('WEB_BASE_URL');

/// One error, one shape, everywhere a request can fail. Mirrors the web
/// client's `ApiError` (resources/js/api/errors.js) field for field, so the
/// same backend contract (`{"error":{"code","message":{"fil","en"},"fields"}}`)
/// is interpreted identically on both clients.
class ApiException implements Exception {
  final int? status;
  final String? code;
  final String? messageFil;
  final String? messageEn;
  final Map<String, List<String>> fields;
  final bool retryable;

  const ApiException({
    this.status,
    this.code,
    this.messageFil,
    this.messageEn,
    this.fields = const {},
    this.retryable = false,
  });

  bool get isValidation => status == 422;
  bool get isAuth => status == 401;
  bool get isForbidden => status == 403;

  /// In the language chosen in Settings ([MessageLanguage], English by
  /// default, like the app's screens: live test 2026-10-07, UX-15), else
  /// the other one.
  String message({bool? filipino}) {
    final fil = filipino ?? MessageLanguage.filipino.value;
    final primary = fil ? messageFil : messageEn;
    return primary ?? messageEn ?? messageFil ?? 'Something went wrong. Please try again.';
  }

  /// The first field's own message. A sign-in failure says what is wrong
  /// only here ("Invalid identifier or password", "not verified yet",
  /// "locked"); the envelope is the generic "some fields need correcting".
  /// The server writes some of these as "Filipino / English".
  String? fieldMessage({bool? filipino}) {
    final fil = filipino ?? MessageLanguage.filipino.value;
    for (final messages in fields.values) {
      if (messages.isEmpty) continue;
      final parts = messages.first.split(' / ');
      if (parts.length == 2) return fil ? parts[0] : parts[1];
      return messages.first;
    }
    return null;
  }

  /// The field's own reason when there is one, otherwise [message].
  String explain({bool? filipino}) => fieldMessage(filipino: filipino) ?? message(filipino: filipino);

  @override
  String toString() => 'ApiException($status, $code, ${message()})';
}

/// One JSON envelope in, `data` (+ `meta` when paginated) out. Every
/// endpoint in the contract wraps its payload as `{"data": ..., "meta"?}` or
/// `{"error": {...}}` — see the backend's `App\Http\ApiResponse`.
class ApiResult {
  final dynamic data;
  final Map<String, dynamic>? meta;

  const ApiResult({required this.data, this.meta});

  List<dynamic> get list => data is List ? data as List<dynamic> : const [];
  Map<String, dynamic> get map => data is Map<String, dynamic> ? data as Map<String, dynamic> : const {};
}

class ApiClient {
  ApiClient({http.Client? httpClient, this.baseUrl = apiBaseUrl}) : _http = httpClient ?? http.Client();

  /// Called when a signed-in request comes back 401: the server has revoked
  /// or expired the bearer token, so every later call will fail the same way.
  /// Without this the app kept the cached account, looked signed in, and
  /// showed an error on every screen until the citizen found Sign Out.
  ///
  /// Static, not per-instance, because [api] is swapped for a fake in tests
  /// and the listeners (CitizenSessionService, RequestsService, BalitaService)
  /// register once at construction.
  static final List<void Function()> _sessionExpiredListeners = [];

  static void addSessionExpiredListener(void Function() listener) => _sessionExpiredListeners.add(listener);

  static void removeSessionExpiredListener(void Function() listener) => _sessionExpiredListeners.remove(listener);

  /// True while the phone cannot reach the server at all (no connection, or
  /// no route): the app shows an offline notice, as the website does
  /// (parity, 2026-10-15). Any answer from the server - even an error -
  /// clears it. A slow answer (a timeout) does not set it.
  static final ValueNotifier<bool> unreachable = ValueNotifier(false);

  /// Encodes one path segment (a reference number, a requirement key) so a
  /// value containing `/`, `?`, `#` or a space addresses the resource it
  /// names instead of a different route.
  static String segment(Object value) => Uri.encodeComponent(value.toString());

  final http.Client _http;
  final String baseUrl;

  static const _tokenKey = 'camalig_api_token';

  /// Where the sign-in token is kept between launches (scope round
  /// 2026-10-15, "secure sign-in"): the Android Keystore or the iOS Keychain,
  /// encrypted and out of reach of a backup or another app. Null where there
  /// is no such store (Flutter Web) - tests replace it, or set it to null to
  /// use the plain store.
  static SecureTokenStore? secureStore = kIsWeb ? null : const KeystoreTokenStore();

  String? _cachedToken;

  Future<String?> getToken() async {
    if (_cachedToken != null) return _cachedToken;
    final secure = secureStore;
    if (secure != null) {
      try {
        _cachedToken = await secure.read(_tokenKey);
        if (_cachedToken != null) return _cachedToken;
        // A token an older version kept in plain storage moves into the
        // secure store once, so an update does not sign the resident out.
        final legacy = await _plainRead();
        if (legacy != null) {
          await secure.write(_tokenKey, legacy);
          await _plainWrite(null);
          _cachedToken = legacy;
        }
        return _cachedToken;
      } catch (_) {
        // The secure store failed (a Keystore that lost its key after a
        // restore, say): fall back to the plain store rather than fail.
      }
    }
    _cachedToken = await _plainRead();
    return _cachedToken;
  }

  Future<void> setToken(String? token) async {
    _cachedToken = token;
    final secure = secureStore;
    if (secure != null) {
      try {
        if (token == null) {
          await secure.delete(_tokenKey);
        } else {
          await secure.write(_tokenKey, token);
        }
        // Never leave a copy in plain storage.
        await _plainWrite(null);
        return;
      } catch (_) {
        // As in getToken: the plain store is the fallback.
      }
    }
    await _plainWrite(token);
  }

  Future<String?> _plainRead() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_tokenKey);
    } catch (_) {
      // Storage unavailable — the request just goes unauthenticated and the
      // server rejects it, same reasoning as the web client's own catch.
      return null;
    }
  }

  Future<void> _plainWrite(String? token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (token == null) {
        await prefs.remove(_tokenKey);
      } else {
        await prefs.setString(_tokenKey, token);
      }
    } catch (_) {
      // As above: a failed write here does not stop the token working for
      // the rest of this process's lifetime, only across restarts.
    }
  }

  Future<ApiResult> get(String path, {Map<String, dynamic>? query}) => _send('GET', path, query: query);

  Future<ApiResult> post(String path, {Map<String, dynamic>? body}) => _send('POST', path, body: body);

  Future<ApiResult> put(String path, {Map<String, dynamic>? body}) => _send('PUT', path, body: body);

  Future<ApiResult> patch(String path, {Map<String, dynamic>? body}) => _send('PATCH', path, body: body);

  Future<ApiResult> delete(String path, {Map<String, dynamic>? body}) => _send('DELETE', path, body: body);

  /// Follows a paginated collection to its end. A single `per_page` request
  /// silently truncated anything past the first page -- a citizen's 101st
  /// request simply never appeared. Reads Laravel's paginator `meta`
  /// (`App\Http\ApiResponse::page()`: `page`/`last_page`, with Laravel's own
  /// `current_page` also accepted); an endpoint that is not paginated returns
  /// no `meta` and is fetched exactly once. [maxPages] bounds a misbehaving
  /// server.
  Future<List<dynamic>> getAllPages(String path, {Map<String, dynamic>? query, int maxPages = 20}) async {
    final rows = <dynamic>[];
    var page = 1;
    while (true) {
      final res = await get(path, query: {...?query, if (page > 1) 'page': page});
      rows.addAll(res.list);
      final meta = res.meta;
      if (meta == null) break;
      final current = _intOf(meta['page']) ?? _intOf(meta['current_page']) ?? page;
      final last = _intOf(meta['last_page']);
      if (last == null || current >= last || res.list.isEmpty || page >= maxPages) break;
      page = current + 1;
    }
    return rows;
  }

  static int? _intOf(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

  /// The server's own origin: [baseUrl]'s scheme, host and port without the
  /// /api/v1 path, where public files sit beside the API.
  Uri get origin {
    final base = Uri.parse(baseUrl);
    return Uri(scheme: base.scheme, host: base.host, port: base.hasPort ? base.port : null);
  }

  /// GET a small public JSON file beside the API ([origin] + [path]): the
  /// live-update counters (services/live_updates.dart). Sent bare: no sign-in
  /// header (the file is public, and on the web build a header would cost a
  /// CORS preflight every second), and none of a normal call's side effects
  /// (the offline notice, signing out on a 401). The decoded body on a 2xx;
  /// null on anything else (a 404, an error page, no connection, a timeout,
  /// a body that is not JSON). Never throws.
  Future<Object?> getPublicJson(String path, {Duration timeout = const Duration(seconds: 5)}) async {
    try {
      final response = await _http
          .get(origin.replace(path: path), headers: const {'Accept': 'application/json'})
          .timeout(timeout);
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      return jsonDecode(response.body);
    } catch (_) {
      return null;
    }
  }

  /// Multipart upload — real ID/requirement/attachment uploads (the app's
  /// `image_picker`/`file_picker` results), matching the backend's
  /// `App\Domain\Storage\UploadService`. `filePath` is a local path from
  /// either picker plugin.
  ///
  /// [files] adds more file fields by local path (an ID's front and a selfie
  /// in one request); [bytesFiles] sends in-memory bytes, which is what the
  /// photo preview holds (on Flutter Web a picked file's path is a blob: URL).
  Future<ApiResult> postMultipart(
    String path, {
    String? filePath,
    String? fileField,
    Map<String, String>? fields,
    Map<String, String> files = const {},
    Map<String, ({List<int> bytes, String filename})> bytesFiles = const {},
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(await _headers(json: false));
    if (fields != null) request.fields.addAll(fields);
    try {
      if (filePath != null && fileField != null) {
        request.files.add(await http.MultipartFile.fromPath(fileField, filePath));
      }
      for (final f in files.entries) {
        request.files.add(await http.MultipartFile.fromPath(f.key, f.value));
      }
      for (final f in bytesFiles.entries) {
        request.files.add(http.MultipartFile.fromBytes(f.key, f.value.bytes, filename: f.value.filename));
      }
    } on FileSystemException {
      // The picked file was moved or cleaned up before upload. Reported like
      // any other failed request, so callers that only catch ApiException
      // (including fire-and-forget uploads) never see a raw I/O error.
      throw const ApiException(
        messageEn: 'The file could not be read. Please choose it again.',
        messageFil: 'Hindi mabasa ang file. Pakipili itong muli.',
      );
    }

    try {
      // Longer than a JSON call: a phone photo on a rural mobile connection
      // routinely takes more than 30s to upload.
      final streamed = await _http.send(request).timeout(const Duration(seconds: 90));
      final response = await http.Response.fromStream(streamed);
      return _handle(response, path: path);
    } on TimeoutException {
      throw const ApiException(retryable: true, messageEn: 'The upload timed out.', messageFil: 'Nag-timeout ang pag-upload.');
    } on SocketException {
      unreachable.value = true;
      throw const ApiException(retryable: true, messageEn: 'No internet connection.', messageFil: 'Walang koneksyon sa internet.');
    } on TlsException {
      unreachable.value = true;
      throw _insecure;
    } on http.ClientException {
      unreachable.value = true;
      throw const ApiException(retryable: true, messageEn: 'Could not reach the server.', messageFil: 'Hindi maabot ang server.');
    }
  }

  /// A secure connection that could not be made (a HandshakeException): a
  /// Wi-Fi that wants its sign-in page first, or a phone clock far off.
  /// package:http wraps neither it nor any TlsException, so it used to escape
  /// as a raw error that screens catching ApiException showed nothing for
  /// (QA 2026-11-18).
  static const _insecure = ApiException(
    retryable: true,
    messageEn: "Could not connect to the server securely. If this Wi-Fi has a sign-in page, sign in first, and check the phone's date and time.",
    messageFil: 'Hindi makakonekta nang ligtas sa server. Kung may sign-in page ang Wi-Fi, mag-sign in muna, at tingnan ang petsa at oras ng telepono.',
  );

  Future<Map<String, String>> _headers({bool json = true}) async {
    final headers = <String, String>{'Accept': 'application/json'};
    if (json) headers['Content-Type'] = 'application/json';
    final token = await getToken();
    if (token != null) headers['Authorization'] = 'Bearer $token';
    return headers;
  }

  Future<ApiResult> _send(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic>? body,
  }) async {
    var uri = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) {
      final params = query.map((k, v) => MapEntry(k, v?.toString() ?? ''))..removeWhere((k, v) => v.isEmpty);
      uri = uri.replace(queryParameters: {...uri.queryParameters, ...params});
    }

    final headers = await _headers();

    try {
      final http.Response response;
      final encoded = body != null ? jsonEncode(body) : null;
      switch (method) {
        case 'GET':
          response = await _http.get(uri, headers: headers).timeout(const Duration(seconds: 15));
        case 'POST':
          response = await _http.post(uri, headers: headers, body: encoded).timeout(const Duration(seconds: 15));
        case 'PUT':
          response = await _http.put(uri, headers: headers, body: encoded).timeout(const Duration(seconds: 15));
        case 'PATCH':
          response = await _http.patch(uri, headers: headers, body: encoded).timeout(const Duration(seconds: 15));
        case 'DELETE':
          response = await _http.delete(uri, headers: headers, body: encoded).timeout(const Duration(seconds: 15));
        default:
          throw ArgumentError('Unsupported method: $method');
      }
      return _handle(response, path: path);
    } on TimeoutException {
      throw const ApiException(retryable: true, messageEn: 'The request timed out.', messageFil: 'Nag-timeout ang kahilingan.');
    } on SocketException {
      unreachable.value = true;
      throw const ApiException(retryable: true, messageEn: 'No internet connection.', messageFil: 'Walang koneksyon sa internet.');
    } on TlsException {
      unreachable.value = true;
      throw _insecure;
    } on http.ClientException {
      unreachable.value = true;
      throw const ApiException(retryable: true, messageEn: 'Could not reach the server.', messageFil: 'Hindi maabot ang server.');
    }
  }

  ApiResult _handle(http.Response response, {required String path}) {
    unreachable.value = false;
    Map<String, dynamic>? decoded;
    if (response.body.isNotEmpty) {
      try {
        final parsed = jsonDecode(response.body);
        if (parsed is Map<String, dynamic>) decoded = parsed;
      } catch (_) {
        // A non-JSON body (an HTML 5xx page from in front of the app, a
        // proxy timeout page) falls through to the generic error below
        // rather than throwing a second, less useful exception.
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final meta = decoded?['meta'];
      return ApiResult(data: decoded?['data'], meta: meta is Map<String, dynamic> ? meta : null);
    }

    // The envelope is `{"error": {...}}`, but anything that answers before
    // the app's own exception handler does -- Laravel's default 401/404/405/
    // 419/429 renderers, a validation failure outside the envelope -- replies
    // `{"message": "...", "errors": {...}}`. Reading both keeps the server's
    // own message on screen instead of the generic fallback.
    final errorRaw = decoded?['error'];
    final error = errorRaw is Map<String, dynamic> ? errorRaw : null;
    final message = error?['message'] ?? (errorRaw is String ? errorRaw : decoded?['message']);
    final fieldsRaw = error?['fields'] ?? decoded?['errors'];

    if (response.statusCode == 401 && !path.startsWith('/auth/')) {
      // Not for /auth/*: a 401 there is a wrong password or code, not an
      // expired session.
      for (final listener in List.of(_sessionExpiredListeners)) {
        listener();
      }
    }

    throw ApiException(
      status: response.statusCode,
      code: error?['code']?.toString(),
      messageFil: message is Map ? message['fil']?.toString() : (message is String ? message : null),
      messageEn: message is Map ? message['en']?.toString() : (message is String ? message : null),
      fields: fieldsRaw is Map
          ? fieldsRaw.map((k, v) => MapEntry(k.toString(), v is List ? v.map((e) => e.toString()).toList() : [v.toString()]))
          : const {},
      retryable: response.statusCode >= 500 || response.statusCode == 429,
    );
  }
}

/// One shared instance, exactly like the web client's default export — every
/// service in this app calls this rather than constructing its own.
///
/// Mutable (not `final`) so widget tests can swap in an [ApiClient] built on
/// `package:http/testing.dart`'s `MockClient` instead of hitting the real
/// network, then restore the real instance in `tearDown` — see
/// `test/support/fake_api.dart`. Production code reassigns it only for the
/// demo account (lib/demo/demo_mode.dart).
ApiClient api = defaultApiClient();

/// The client a build starts with: the configured backend, or, in a
/// [demoBuild], the in-app demo backend.
ApiClient defaultApiClient() =>
    demoBuild ? ApiClient(httpClient: DemoBackend.client(), baseUrl: DemoBackend.baseUrl) : ApiClient();

/// A key-value store for secrets (see [ApiClient.secureStore]).
abstract class SecureTokenStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// The phone's own secure storage: the Android Keystore, the iOS Keychain
/// (readable from the phone's first unlock after a restart, so the app can
/// still sign in when the system starts it in the background).
class KeystoreTokenStore implements SecureTokenStore {
  const KeystoreTokenStore();

  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) => _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
