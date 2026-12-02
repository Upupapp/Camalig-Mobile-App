/// The demo backend's request and reply (lib/demo/README.md).
///
/// A handler gets a [DemoRequest] and returns a [DemoReply], or null when the
/// route is not its own. [DemoBackend] wraps the reply in the real API's
/// envelope: `{"data": ..., "meta"?}`, or `{"error": {...}}` for an error.
class DemoRequest {
  const DemoRequest({required this.method, required this.path, this.query = const {}, this.body});

  /// GET, POST, PUT, PATCH or DELETE.
  final String method;

  /// The path after `/api/v1`, exactly as a screen asked for it, e.g.
  /// `/citizen/requests/CAM-DOC-2026-0001`, with each segment decoded.
  final String path;

  final Map<String, String> query;

  /// The decoded JSON body; null for a GET, and for a multipart upload.
  final Map<String, dynamic>? body;

  bool get isGet => method == 'GET';

  /// The path's segments: `/citizen/requests/X` -> `[citizen, requests, X]`.
  List<String> get segments => path.split('/').where((s) => s.isNotEmpty).toList();

  /// True when [path] matches [pattern], where `*` matches one segment:
  /// `matches('/citizen/requests/*')`.
  bool matches(String pattern) {
    final want = pattern.split('/').where((s) => s.isNotEmpty).toList();
    final have = segments;
    if (want.length != have.length) return false;
    for (var i = 0; i < want.length; i++) {
      if (want[i] != '*' && want[i] != have[i]) return false;
    }
    return true;
  }
}

class DemoReply {
  /// A 200 carrying [data] (and [meta], for a paginated list).
  const DemoReply(this.data, {this.meta}) : status = 200, errorCode = null, errorEn = null, errorFil = null;

  /// An error envelope the app shows like any server error.
  const DemoReply.error(this.status, {required String code, required String en, required String fil})
    : data = null,
      meta = null,
      errorCode = code,
      errorEn = en,
      errorFil = fil;

  final Object? data;
  final Map<String, dynamic>? meta;
  final int status;
  final String? errorCode;
  final String? errorEn;
  final String? errorFil;
}

/// A handler for one area of the API (lib/demo/data/*.dart).
typedef DemoHandler = DemoReply? Function(DemoRequest request);
