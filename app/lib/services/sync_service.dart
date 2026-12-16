import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account_store.dart';
import 'agent_store.dart';
import 'backend.dart';
import 'push_stub.dart' if (dart.library.js_interop) 'push_web.dart' as push;

/// Privacy and app settings that travel with the account.
class PrivacySettings {
  PrivacySettings({
    this.proactive = true,
    this.tips = true,
    this.improveModels = false,
    this.memoryOn = true,
  });

  /// Agents may send one short message a day on their own.
  bool proactive;

  /// Now and then, a tip about a feature not tried yet.
  bool tips;

  /// Chats may be used to improve Bangla AI. Off unless the user turns it on.
  bool improveModels;

  /// Agents remember things about the user.
  bool memoryOn;

  Map<String, dynamic> toJson() => {
    'proactive': proactive,
    'tips': tips,
    'improveModels': improveModels,
    'memoryOn': memoryOn,
    'utcOffsetMin': DateTime.now().timeZoneOffset.inMinutes,
  };

  void read(Map<String, dynamic> j) {
    proactive = j['proactive'] as bool? ?? proactive;
    tips = j['tips'] as bool? ?? tips;
    improveModels = j['improveModels'] as bool? ?? improveModels;
    memoryOn = j['memoryOn'] as bool? ?? memoryOn;
  }
}

/// Keeps a signed-in user's memory, notes and files, reminders and
/// routines, skills and background tasks the same on every device, and
/// turns on notifications. Signed out, everything stays on the device as
/// before.
class SyncService extends ChangeNotifier {
  SyncService({required this.agents, required this.account});

  final AgentStore agents;
  final AccountStore? account;
  final privacy = PrivacySettings();

  static const _kPrivacy = 'privacy_v1';
  static const _kPushAsked = 'push_asked_v1';

  Timer? _debounce;
  Timer? _every;
  bool _busy = false;
  bool _again = false;
  bool _privacyDirty = false;
  DateTime? lastSync;
  String? lastError;
  bool pushOn = false;

  /// Notifications that arrived while the app was open (web).
  final List<Map<String, dynamic>> arrivals = [];

  bool get signedIn => account?.signedIn ?? false;
  bool get pushSupported => push.pushSupported();
  String get pushPermission => push.pushPermission();

  Future<void> start() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_kPrivacy);
      if (raw != null) privacy.read(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {}
    agents.addListener(_onLocal);
    account?.addListener(_onAccount);
    push.pushListen((m) {
      arrivals.add(m);
      unawaited(syncNow());
      notifyListeners();
    });
    _every = Timer.periodic(const Duration(seconds: 60), (_) => syncNow());
    await _onAccountAsync();
    if (push.pushPermission() == 'granted') unawaited(enablePush(ask: false));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _every?.cancel();
    agents.removeListener(_onLocal);
    account?.removeListener(_onAccount);
    super.dispose();
  }

  String? _lastUser;
  void _onAccount() => unawaited(_onAccountAsync());
  Future<void> _onAccountAsync() async {
    final id = signedIn ? account!.user!.id : null;
    if (id == _lastUser) return;
    final was = _lastUser;
    _lastUser = id;
    if (id == null) {
      if (was != null) agents.forgetSync();
      notifyListeners();
      return;
    }
    await syncNow();
    // Re-attach this browser's notifications to the account.
    if (pushOn) unawaited(enablePush(ask: false));
  }

  void _onLocal() {
    if (!signedIn) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), syncNow);
  }

  /// Sends this device's changes and takes the account's. Safe to call often.
  Future<void> syncNow() async {
    final a = account;
    if (a == null || !a.signedIn) return;
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final changes = agents.syncChanges(a.user!.id);
      final j = await a.api('POST', '/v1/sync', {
        'items': changes,
        if (_privacyDirty || lastSync == null) 'settings': privacy.toJson(),
      });
      _privacyDirty = false;
      agents.applyRemote(j['items'] as List? ?? const []);
      final st = j['settings'];
      if (st is Map) {
        privacy.read(st.cast<String, dynamic>());
        await _savePrivacy();
      }
      agents.serverRuns = true;
      lastSync = DateTime.now();
      lastError = null;
    } catch (e) {
      lastError = '$e';
      debugPrint('Sync failed: $e');
    } finally {
      _busy = false;
      notifyListeners();
    }
    if (_again) {
      _again = false;
      unawaited(syncNow());
    }
  }

  Future<void> _savePrivacy() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_kPrivacy, jsonEncode(privacy.toJson()));
    } catch (_) {}
  }

  Future<void> setPrivacy(void Function(PrivacySettings p) change) async {
    change(privacy);
    _privacyDirty = true;
    notifyListeners();
    await _savePrivacy();
    await syncNow();
  }

  /// Turns on notifications for reminders, finished tasks and agent
  /// messages. On the web this asks the browser; returns true when on.
  Future<bool> enablePush({bool ask = true}) async {
    if (!push.pushSupported()) return false;
    try {
      if (ask) {
        final p = await SharedPreferences.getInstance();
        await p.setBool(_kPushAsked, true);
      }
      final keyRes = await account!.api('GET', '/v1/push/key');
      final key = '${keyRes['publicKey'] ?? ''}';
      if (key.isEmpty) return false;
      final sub = ask
          ? await push.pushSubscribe(key)
          : await push.pushCurrent();
      if (sub == null) return false;
      await _postPush('/v1/push/subscribe', {'subscription': sub});
      pushOn = true;
      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('Notifications not turned on: $e');
      return false;
    }
  }

  Future<void> disablePush() async {
    final ep = await push.pushUnsubscribe();
    if (ep.isNotEmpty) {
      try {
        await _postPush('/v1/push/unsubscribe', {'endpoint': ep});
      } catch (_) {}
    }
    pushOn = false;
    notifyListeners();
  }

  Future<bool> get pushAsked async {
    final p = await SharedPreferences.getInstance();
    return p.getBool(_kPushAsked) ?? false;
  }

  /// Push calls work signed out too (the device id is sent): signed-out
  /// devices get their own task results.
  Future<void> _postPush(String path, Map<String, dynamic> body) async {
    if (account != null && account!.signedIn) {
      await account!.api('POST', path, body);
      return;
    }
    await Backend.postJson(path, body, device: agents.deviceId);
  }
}
