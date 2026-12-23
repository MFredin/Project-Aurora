import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/aurora_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/sync_provider.dart';
import '../services/auth/auth_service.dart';
import '../services/logging/error_logger.dart';

class DeleteAccountDialog extends ConsumerStatefulWidget {
  const DeleteAccountDialog({super.key});

  @override
  ConsumerState<DeleteAccountDialog> createState() =>
      _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends ConsumerState<DeleteAccountDialog> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    final dialog = ModalRoute.of(context);
    try {
      await ref.read(syncProvider.notifier).deleteAccount(_password.text);
      messenger.showSnackBar(const SnackBar(
        content: Text('Your account and data have been deleted.'),
      ));
      // Signing out moves to the sign-in page, which may already have taken
      // the dialog away. Popping would then close that page instead.
      if (dialog != null && dialog.isActive) {
        dialog.navigator?.removeRoute(dialog);
      }
    } catch (e, stack) {
      ErrorLogger.instance
          .capture(e, stackTrace: stack, source: 'DeleteAccount');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is AuthException
            ? e.message
            : 'Not everything could be deleted. Check your connection and try '
                'again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final usesPassword = ref.watch(authServiceProvider).usesPassword;
    final body = TextStyle(color: AuroraColors.textSecondary);

    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        title: Text('Delete account and data?',
            style: TextStyle(color: AuroraColors.textPrimary)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This permanently deletes your account, your books and reading '
                'history in the cloud, and the copy in this browser. It cannot '
                'be undone.\n\n'
                'Copies on your other devices stay on those devices. To keep '
                'one here, use Back up everything first.',
                style: body,
              ),
              const SizedBox(height: 16),
              if (usesPassword)
                TextField(
                  controller: _password,
                  obscureText: true,
                  enabled: !_busy,
                  style: TextStyle(color: AuroraColors.textPrimary),
                  decoration: const InputDecoration(labelText: 'Your password'),
                  onChanged: (_) => setState(() {}),
                )
              else
                Text('You will be asked to sign in with Google again.',
                    style: body),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!,
                    style: TextStyle(color: AuroraColors.auroraWarm)),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: _busy || (usesPassword && _password.text.isEmpty)
                ? null
                : _delete,
            style: TextButton.styleFrom(
              foregroundColor: AuroraColors.auroraWarm,
            ),
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Delete everything'),
          ),
        ],
      ),
    );
  }
}
