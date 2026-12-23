import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/data/library_store.dart';
import '../core/data/local_library.dart';
import '../services/account/delete_account.dart';
import '../services/auth/firebase_auth_service.dart';
import '../services/logging/error_logger.dart';
import '../services/sync/cloud_store.dart';
import '../services/sync/library_sync.dart';
import 'auth_provider.dart';

/// Bumped when the stored library changes underneath the app, so that
/// everything holding a copy reads it again.
final libraryVersionProvider =
    NotifierProvider<LibraryVersion, int>(LibraryVersion.new);

class LibraryVersion extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// The cloud for an account, or null when accounts only live on this device.
final cloudStoreProvider = Provider.family<CloudStore?, String>((ref, uid) {
  return ref.watch(authServiceProvider) is FirebaseAuthService
      ? FirebaseCloudStore(uid)
      : null;
});

enum SyncPhase { off, syncing, upToDate, waiting }

class SyncStatus {
  const SyncStatus({this.uid, this.phase = SyncPhase.off, this.lastSync});

  /// The account whose library is open.
  final String? uid;
  final SyncPhase phase;
  final DateTime? lastSync;
}

final syncProvider =
    NotifierProvider<SyncController, SyncStatus>(SyncController.new);

class SyncController extends Notifier<SyncStatus> {
  CloudStore? _cloud;
  StreamSubscription? _remoteSub;
  StreamSubscription? _localSub;
  Timer? _debounce;
  Timer? _retry;
  Map<String, CloudRecord>? _remote;
  bool _running = false;
  bool _again = false;
  int _session = 0;

  @override
  SyncStatus build() {
    final uid = ref.watch(currentUserProvider.select((user) => user?.uid));
    final cloud = uid == null ? null : ref.watch(cloudStoreProvider(uid));
    ref.onDispose(_stop);
    if (cloud == null) {
      // Signed out, or an on-device account: nothing to send.
      return SyncStatus(uid: uid);
    }
    _start(uid!, cloud);
    return const SyncStatus(phase: SyncPhase.syncing);
  }

  Future<void> _start(String uid, CloudStore cloud) async {
    final session = ++_session;
    try {
      await LocalLibrary.open(uid);
    } catch (e) {
      ErrorLogger.instance.capture(e, source: 'Sync.open');
      storageProblem.value = 'Your library could not be opened on this device.';
      return;
    }
    if (session != _session) return;
    _cloud = cloud;
    ref.read(libraryVersionProvider.notifier).bump();
    state = SyncStatus(uid: uid, phase: SyncPhase.syncing);

    _listenRemote();
    _localSub = LocalLibrary.box.watch().listen((event) {
      if (isSynced(event.key as String)) _schedule();
    });
    _retry = Timer.periodic(const Duration(minutes: 1), (_) {
      if (state.phase != SyncPhase.waiting) return;
      _remoteSub == null ? _listenRemote() : _schedule();
    });
  }

  void _listenRemote() {
    _remoteSub = _cloud?.watch().listen(
      (records) {
        _remote = records;
        _schedule();
      },
      onError: (Object e) {
        ErrorLogger.instance.capture(e, source: 'Sync');
        _remoteSub?.cancel();
        _remoteSub = null;
        _setPhase(SyncPhase.waiting);
      },
    );
  }

  void _stop() {
    _session++;
    _remoteSub?.cancel();
    _localSub?.cancel();
    _debounce?.cancel();
    _retry?.cancel();
    _remoteSub = _localSub = null;
    _cloud = null;
    _remote = null;
    _running = _again = false;
  }

  void _setPhase(SyncPhase phase, {DateTime? lastSync}) => state = SyncStatus(
      uid: state.uid, phase: phase, lastSync: lastSync ?? state.lastSync);

  /// Waits for a pause, as reading saves the position often.
  void _schedule() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(seconds: 2), syncNow);
  }

  Future<void> syncNow() async {
    final cloud = _cloud;
    final remote = _remote;
    if (cloud == null) return;
    if (remote == null) {
      // Nothing heard from the cloud yet.
      if (_remoteSub == null) _listenRemote();
      return;
    }
    if (_running) {
      _again = true;
      return;
    }
    _running = true;
    final session = _session;
    _setPhase(SyncPhase.syncing);
    try {
      final result = await LibrarySync(LocalLibrary.box, cloud).run(remote);
      if (session != _session) return;
      if (result.changed) {
        ref.read(libraryVersionProvider.notifier).bump();
      }
      result.failed == 0
          ? _setPhase(SyncPhase.upToDate, lastSync: DateTime.now())
          : _setPhase(SyncPhase.waiting);
    } catch (e) {
      ErrorLogger.instance.capture(e, source: 'Sync');
      if (session == _session) _setPhase(SyncPhase.waiting);
    } finally {
      if (session == _session) {
        _running = false;
        if (_again) {
          _again = false;
          _schedule();
        }
      }
    }
  }

  /// Deletes the signed-in account, its cloud data and this device's copy.
  Future<void> deleteAccount(String? password) {
    // Read now: signing out rebuilds this provider part of the way through.
    final version = ref.read(libraryVersionProvider.notifier);
    final cloud = _cloud;
    return deleteAccountAndData(
      auth: ref.read(authServiceProvider),
      cloud: cloud,
      password: password,
      stopSync: () async => _stop(),
      resumeSync: () async {
        // Compare everything afresh, to put back whatever was removed.
        await LocalLibrary.box.delete(syncStateKey);
        ref.invalidateSelf();
      },
      eraseLocal: () async {
        await LocalLibrary.erase();
        version.bump();
      },
    );
  }
}
