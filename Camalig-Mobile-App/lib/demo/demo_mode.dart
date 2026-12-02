import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_client.dart';
import '../services/barangay_service.dart';
import 'demo_backend.dart';
import 'demo_identity.dart';

/// The demo account (owner, 2026-12-01): the Sign In screen's "Try the demo
/// account" signs in as a verified Camalig resident against [DemoBackend], an
/// API server inside the app, so the whole signed-in app can be seen without
/// a real account or a Camalig backend. See lib/demo/README.md.
///
/// While it is on, [api] points at the demo backend: every screen, public
/// ones included, shows demo data. Signing out turns it off and puts the
/// real backend back.
class DemoMode {
  DemoMode._();

  static const _prefsKey = 'camalig_demo_mode';

  /// True while the app talks to the demo backend. Listenable so a banner
  /// can say so.
  static final ValueNotifier<bool> active = ValueNotifier(false);

  static ApiClient? _realApi;

  /// At launch, before the session is restored: a demo left signed in when
  /// the app closed comes back as the demo, not as a request to the real
  /// server with the demo's token.
  static Future<void> restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool(_prefsKey) ?? false) _install();
    } catch (_) {
      // No storage: start normally.
    }
  }

  /// Turns the demo on and signs in through the real sign-in path
  /// ([signIn] is CitizenSessionService.loginWithCredentials). On failure the
  /// demo is turned off again and the error is rethrown for the screen.
  static Future<void> start(Future<void> Function(String identifier, String password) signIn) async {
    _install();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, true);
      await signIn(DemoIdentity.loginIdentifier, DemoIdentity.loginPassword);
    } catch (_) {
      await stop();
      rethrow;
    }
  }

  /// Back to the real backend. Called after sign-out has cleared the token.
  static Future<void> stop() async {
    if (!active.value) return;
    api = _realApi ?? defaultApiClient();
    _realApi = null;
    active.value = false;
    _reloadShared();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefsKey);
    } catch (_) {
      // The flag only matters at the next launch, where a missing token
      // signs in nobody anyway.
    }
  }

  static void _install() {
    if (active.value) return;
    _realApi = api;
    api = ApiClient(httpClient: DemoBackend.client(), baseUrl: DemoBackend.baseUrl);
    active.value = true;
    _reloadShared();
  }

  /// The few lists the app keeps for every screen, read again from whichever
  /// backend is now in use.
  static void _reloadShared() {
    unawaited(BarangayService.load(refresh: true).then((_) {}, onError: (_) {}));
  }
}
