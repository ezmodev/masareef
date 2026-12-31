import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'domain.dart';
import 'drive.dart';
import 'old_app.dart';
import 'sync.dart';

enum SyncState { off, busy, done, offline, signIn, failed, damaged }

/// Text kept on the device.
abstract class Disk {
  Future<String?> get(String key);
  Future<void> set(String key, String? value);
}

class PrefsDisk implements Disk {
  final _prefs = SharedPreferencesAsync();
  @override
  Future<String?> get(String key) => _prefs.getString(key);
  @override
  Future<void> set(String key, String? value) => value == null ? _prefs.remove(key) : _prefs.setString(key, value);
}

class Toast {
  Toast(this.text, this.undo);
  final String text;
  final VoidCallback? undo;
}

class Store extends ChangeNotifier {
  Store({Disk? disk, Remote? remote, DateTime Function()? clock, this.oldApp = readOldApp}) : _disk = disk ?? PrefsDisk(), remote = remote ?? Drive(), _clock = clock ?? DateTime.now;

  static const _copyKey = 'copy', _damagedKey = 'damaged', _syncKey = 'sync';
  static const _automatic = 1; // older than any change a person makes, so it never replaces one

  final Disk _disk;
  final Remote remote;
  final DateTime Function() _clock;
  final String? Function() oldApp;

  var _copy = const Copy(AppData(), {});
  AppData get data => _copy.data;
  String get today => toDay(_clock());

  bool damaged = false; // the saved data could not be read
  bool unsaved = false; // the device refused to save
  SyncState sync = SyncState.off;
  DateTime? syncedAt;
  int driveStatus = 0; // what Drive answered when it refused

  final _toasts = StreamController<Toast>.broadcast();
  Stream<Toast> get toasts => _toasts.stream;

  bool get syncing => sync != SyncState.off;

  Future<void> load() async {
    final text = await _disk.get(_copyKey);
    if (text != null) {
      try {
        _copy = Copy.fromJson(jsonDecode(text));
      } on FormatException {
        damaged = true;
        await _disk.set(_damagedKey, text); // keep the original before anything overwrites it
      }
    } else if (oldApp() case final old?) {
      // First start beside the first web app: begin with a copy of what is there.
      try {
        final data = AppData.fromJson(jsonDecode(old));
        _set(Copy(data, stamp({}, changes(const AppData(), data).keys, _clock().millisecondsSinceEpoch)));
      } on FormatException catch (e) {
        debugPrint('$e');
      }
    }
    // After damage, the copy in Drive is still good: merging it in brings everything back.
    if (await _disk.get(_syncKey) case final at?) {
      sync = SyncState.offline;
      syncedAt = DateTime.tryParse(at);
    }
    newDay();
    if (syncing) unawaited(syncNow());
  }

  /// Writes the recurring entries that have come due.
  void newDay() {
    final before = data;
    final after = applyRecurring(before, today, gone: deletedTxs(before, _copy.stamps));
    if (identical(after, before)) return notifyListeners();
    _set(Copy(after, {
      ..._copy.stamps,
      for (final key in changes(before, after).keys) key: _copy.stamps[key] ?? _automatic,
    }));
    _syncSoon();
  }

  /// Every change by the user goes through here. With [text], it can be undone.
  void update(AppData Function(AppData) change, [String? text]) {
    final before = data;
    final after = change(before);
    final old = changes(before, after);
    _set(Copy(after, stamp(_copy.stamps, old.keys, _clock().millisecondsSinceEpoch)));
    _syncSoon();
    if (text != null) _toasts.add(Toast(text, old.isEmpty ? null : () => _restore(old)));
    newDay();
  }

  /// Puts back only what one change touched, so anything synced since then stays.
  void _restore(Parts old) => update((d) {
    final parts = split(d);
    old.forEach((key, value) => value == null ? parts.remove(key) : parts[key] = value);
    return join(parts);
  });

  void say(String text) => _toasts.add(Toast(text, null));

  void _set(Copy copy) {
    _copy = copy;
    notifyListeners();
    _saving = _saving.then((_) => _save(copy));
  }

  Future<void> _saving = Future.value();
  Future<void> _save(Copy copy) async {
    if (!identical(copy, _copy)) return; // a newer one is waiting
    var failed = false;
    try {
      await _disk.set(_copyKey, jsonEncode(copy));
    } catch (_) {
      failed = true;
    }
    if (failed != unsaved) {
      unsaved = failed;
      notifyListeners();
    }
  }

  /// Finishes writing. For tests, and before the app goes to the background.
  Future<void> flush() => _saving;

  // ---------- Drive ----------
  Timer? _timer;
  void _syncSoon() {
    if (!syncing) return;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), syncNow);
  }

  /// Call from a button press: Google's screen opens.
  Future<void> connect() async {
    final before = sync;
    sync = SyncState.busy;
    notifyListeners();
    try {
      if (remote case final Drive drive) await drive.connect();
    } catch (e) {
      sync = before;
      notifyListeners();
      final canceled = e is GoogleSignInException && e.code == GoogleSignInExceptionCode.canceled;
      debugPrint('$e');
      say(canceled ? 'الربط متكملش' : 'مقدرناش نفتح تسجيل الدخول بجوجل');
      return;
    }
    await _disk.set(_syncKey, '');
    await syncNow();
  }

  Future<void> disconnect() async {
    _timer?.cancel();
    sync = SyncState.off;
    syncedAt = null;
    notifyListeners();
    await _disk.set(_syncKey, null);
    try {
      if (remote case final Drive drive) await drive.disconnect();
    } catch (e) {
      debugPrint('$e');
    }
  }

  Future<void>? _running;
  bool _again = false;
  Future<void> syncNow() {
    if (_running != null) {
      _again = true;
      return _running!;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      sync = SyncState.busy;
      notifyListeners();
      var result = SyncState.done;
      try {
        await _exchange();
        syncedAt = _clock();
        await _disk.set(_syncKey, syncedAt!.toIso8601String());
      } on NeedsSignIn {
        result = SyncState.signIn;
      } on FormatException {
        result = SyncState.damaged;
      } on DriveError catch (e) {
        debugPrint('$e');
        driveStatus = e.status;
        result = SyncState.failed;
      } on GoogleSignInException catch (e) {
        debugPrint('$e');
        result = SyncState.signIn;
      } catch (e) {
        debugPrint('$e'); // no connection, or it was too slow
        result = SyncState.offline;
      }
      if (sync == SyncState.off) return; // disconnected meanwhile
      sync = result;
      if (result != SyncState.done) _again = false;
      notifyListeners();
    } while (_again);
  }

  Future<void> _exchange() async {
    final files = await remote.read();
    final remotes = [for (final f in files) Copy.fromJson(jsonDecode(f.text))];
    if (sync == SyncState.off) return;
    // From here to _set nothing waits, so a change made while reading is not lost.
    final merged = remotes.fold(_copy, (a, b) => a.merge(b));
    if (!merged.same(_copy)) {
      _set(merged);
      damaged = false;
      newDay();
    }
    final sent = _copy;
    if (remotes.isEmpty || !sent.same(remotes.first)) await remote.write(files.firstOrNull?.id, jsonEncode(sent));
    for (final extra in files.skip(1)) {
      await remote.delete(extra.id);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _toasts.close();
    super.dispose();
  }
}
