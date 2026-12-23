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
}
