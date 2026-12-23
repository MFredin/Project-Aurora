import 'package:hive/hive.dart';

/// Which database holds the reader's library.
///
/// The main box also holds device settings (sign-in, onboarding, logs). The
/// first synced account to sign in keeps its library there; any other account
/// on the same browser gets a box of its own.
class LocalLibrary {
  static const deviceBox = 'aurora_reader';
  static const _ownerKey = 'library_owner';

  static String _name = deviceBox;

  static Box get box => Hive.box(_name);

  /// Opens the library for [uid], or the device's own when null.
  static Future<void> open(String? uid) async {
    final device = Hive.box(deviceBox);
    var name = deviceBox;
    if (uid != null) {
      final owner = device.get(_ownerKey);
      if (owner == null) {
        await device.put(_ownerKey, uid);
      } else if (owner != uid) {
        name = '${deviceBox}_$uid';
      }
    }
    if (!Hive.isBoxOpen(name)) await Hive.openBox(name);
    _name = name;
  }

  /// Removes the open library from this device, keeping device settings.
  static Future<void> erase() async {
    final device = Hive.box(deviceBox);
    if (_name != deviceBox) {
      final own = Hive.box(_name);
      _name = deviceBox;
      await own.deleteFromDisk();
      return;
    }
    await device.deleteAll([
      for (final key in device.keys.cast<String>())
        if (!_deviceKey(key)) key,
    ]);
    // The next account to sign in starts here.
    await device.delete(_ownerKey);
  }

  static bool _deviceKey(String key) =>
      key.startsWith('auth_') ||
      key == _ownerKey ||
      key == 'error_log' ||
      key == 'onboarding_seen';
}
