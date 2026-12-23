import '../auth/auth_service.dart';
import '../logging/error_logger.dart';
import '../sync/cloud_store.dart';

/// Removes an account and everything stored for it.
///
/// The password is checked before anything is touched, so a wrong one costs
/// nothing. If a later step fails, the account is left usable to try again.
Future<void> deleteAccountAndData({
  required AuthService auth,
  required CloudStore? cloud,
  required String? password,
  required Future<void> Function() stopSync,
  required Future<void> Function() resumeSync,
  required Future<void> Function() eraseLocal,
}) async {
  await auth.reauthenticate(password: password);
  await stopSync();
  try {
    await cloud?.wipe();
    await auth.deleteAccount();
  } catch (e) {
    try {
      await cloud?.allowUploads();
    } catch (inner) {
      ErrorLogger.instance.capture(inner, source: 'DeleteAccount');
    }
    await resumeSync();
    rethrow;
  }
  await eraseLocal();
}
