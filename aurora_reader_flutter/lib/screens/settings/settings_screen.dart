import '../../widgets/privacy_link.dart';
import '../../widgets/delete_account_dialog.dart';
import '../../providers/sync_provider.dart';
import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/data/book_repository.dart';
import '../../core/data/library_store.dart';
import '../../core/theme/aurora_theme.dart';
import '../../services/ai/vocabulary_service.dart';
import '../../services/export/platform/export_native.dart'
    if (dart.library.html) '../../services/export/platform/export_web.dart'
    as backup_file;
import '../../core/theme/aurora_widgets.dart';
import '../../services/ai/llm_provider.dart';
import '../../services/auth/auth_service.dart';
import '../../services/import/goodreads_import_service.dart';
import '../../services/import/storygraph_import_service.dart';
import '../../services/import/platform/import_native.dart'
    if (dart.library.html) '../../services/import/platform/import_web.dart'
    as import_platform;
import '../../services/logging/error_logger.dart';
import '../../providers/service_providers.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/brand_mark.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {

  void _say(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _backUp() async {
    final day = DateTime.now().toIso8601String().substring(0, 10);
    try {
      await backup_file.writeFile(
          'ravnory_backup_$day', LibraryStore.createBackup(), 'json');
      _say('Backup created. Keep the file somewhere safe.');
    } catch (e, stack) {
      ErrorLogger.instance.capture(e, stackTrace: stack, source: 'Backup');
      _say('The backup could not be created.');
    }
  }

  Future<void> _restore() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    final bytes = picked?.files.firstOrNull?.bytes;
    if (bytes == null) return;
    try {
      final added = await LibraryStore.restoreBackup(utf8.decode(bytes));
      ref
        ..invalidate(bookRepositoryProvider)
        ..invalidate(readingSessionsProvider)
        ..invalidate(vocabularyRepositoryProvider)
        ..invalidate(darkModeProvider)
        ..invalidate(dailyGoalProvider);
      _say('Restored. $added ${added == 1 ? 'book' : 'books'} added.');
    } catch (e, stack) {
      ErrorLogger.instance.capture(e, stackTrace: stack, source: 'Restore');
      _say('That file is not a Ravnory backup.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuroraBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ListView(
                padding: const EdgeInsets.all(20),
                children: [
              Text(
                'Settings',
                style: TextStyle(fontFamily: RavnoryTokens.fontDisplay, 
                  color: AuroraColors.textPrimary,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),

              // Account section
              _buildSectionHeader('ACCOUNT'),
              const SizedBox(height: 8),
              _buildAccountCard(),
              const SizedBox(height: 24),

              // Reading section
              _buildSectionHeader('READING'),
              const SizedBox(height: 8),
              AuroraCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 12),
                      child: Row(
                        children: [
                          Icon(Icons.flag_rounded,
                              color: AuroraColors.auroraTeal, size: 22),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Daily Reading Goal',
                              style: TextStyle(color: AuroraColors.textPrimary),
                            ),
                          ),
                          Text(
                            '${ref.watch(dailyGoalProvider)} min',
                            style: TextStyle(
                              color: AuroraColors.auroraTeal,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Slider(
                      value: ref.watch(dailyGoalProvider).toDouble(),
                      min: 5,
                      max: 120,
                      divisions: 23,
                      onChanged: (v) =>
                          ref.read(dailyGoalProvider.notifier).set(v.round()),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Appearance section
              _buildSectionHeader('APPEARANCE'),
              const SizedBox(height: 8),
              AuroraCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _buildToggleRow(
                      icon: Icons.dark_mode_rounded,
                      label: 'Dark Mode',
                      value: ref.watch(darkModeProvider),
                      onChanged: (v) => ref.read(darkModeProvider.notifier).set(v),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Data section
              _buildSectionHeader('DATA'),
              const SizedBox(height: 8),
              AuroraCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _buildNavRow(
                      icon: Icons.cloud_outlined,
                      label: 'Connected services',
                      subtitle: 'Google Drive and Dropbox',
                      onTap: () => context.push('/cloud'),
                    ),
                    _divider(),
                    _buildNavRow(
                      icon: Icons.save_alt_rounded,
                      label: 'Back up everything',
                      subtitle: 'Books, highlights and progress, in one file',
                      onTap: _backUp,
                    ),
                    _divider(),
                    _buildNavRow(
                      icon: Icons.restore_rounded,
                      label: 'Restore from backup',
                      subtitle: 'Adds what is missing. Nothing is replaced',
                      onTap: _restore,
                    ),
                    _divider(),
                    _buildNavRow(
                      icon: Icons.file_upload_rounded,
                      label: 'Import from Goodreads/StoryGraph',
                      subtitle: 'Import your reading history',
                      onTap: () => _showImportBottomSheet(),
                    ),
                    _divider(),
                    _buildNavRow(
                      icon: Icons.file_download_rounded,
                      label: 'Export Library Data',
                      subtitle: 'Markdown, JSON, CSV, Obsidian, Notion',
                      onTap: () => context.push('/export'),
                    ),
                    _divider(),
                    _buildNavRow(
                      icon: Icons.bug_report_outlined,
                      label: 'Error Log',
                      subtitle: '${ErrorLogger.instance.entryCount} entries',
                      onTap: () => context.push('/error-log'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // AI section
              _buildSectionHeader('AI COMPANION'),
              const SizedBox(height: 8),
              _buildAiCompanionCard(),
              const SizedBox(height: 24),

              // About section
              _buildSectionHeader('ABOUT'),
              const SizedBox(height: 8),
              AuroraCard(
                child: Column(
                  children: [
                    const BrandMark(),
                    const SizedBox(height: 12),
                    const BrandName(),
                    Text(
                      'Version 4.0.0',
                      style: TextStyle(
                        color: AuroraColors.textTertiary,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const PrivacyLink(),
                    const SizedBox(height: 4),
                    Text(
                      'Thought travels. Memory returns.',
                      style: TextStyle(
                        color: AuroraColors.textTertiary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 100),
            ],
          ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: TextStyle(
        color: AuroraColors.textTertiary,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildToggleRow({
    required IconData icon,
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: AuroraColors.auroraTeal, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label,
                style: TextStyle(color: AuroraColors.textPrimary)),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsRow({
    required IconData icon,
    required String label,
    required Widget trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(icon, color: AuroraColors.auroraTeal, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label,
                style: TextStyle(color: AuroraColors.textPrimary)),
          ),
          trailing,
        ],
      ),
    );
  }

  Widget _buildNavRow({
    required IconData icon,
    required String label,
    String? subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Icon(icon, color: AuroraColors.auroraTeal, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style:
                          TextStyle(color: AuroraColors.textPrimary)),
                  if (subtitle != null)
                    Text(subtitle,
                        style: TextStyle(
                            color: AuroraColors.textTertiary, fontSize: 12)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: AuroraColors.textTertiary, size: 20),
          ],
        ),
      ),
    );
  }

  Widget _divider() {
    return Divider(
      height: 1,
      indent: 50,
      color: AuroraColors.border.withOpacity(0.6),
    );
  }

  Widget _buildAccountCard() {
    final user = ref.watch(currentUserProvider);

    if (user == null) {
      return AuroraCard(
        padding: EdgeInsets.zero,
        child: _buildNavRow(
          icon: Icons.login_rounded,
          label: 'Sign In',
          subtitle: 'Sign in to sync your library across devices',
          onTap: () => context.go('/login'),
        ),
      );
    }

    return AuroraCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: AuroraColors.accentGradient,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    (user.displayName ?? user.email)
                        .substring(0, 1)
                        .toUpperCase(),
                    style: TextStyle(
                      color: AuroraColors.onAccent,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (user.displayName != null &&
                          user.displayName!.isNotEmpty)
                        Text(
                          user.displayName!,
                          style: TextStyle(
                            color: AuroraColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      Text(
                        user.email,
                        style: TextStyle(
                          color: AuroraColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          _divider(),
          _buildSyncRow(),
          _divider(),
          _buildNavRow(
            icon: Icons.edit_rounded,
            label: 'Edit Display Name',
            onTap: () => _showEditNameDialog(user),
          ),
          _divider(),
          InkWell(
            onTap: _confirmSignOut,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Icon(Icons.logout_rounded,
                      color: AuroraColors.auroraWarm, size: 22),
                  const SizedBox(width: 12),
                  Text(
                    'Sign Out',
                    style: TextStyle(color: AuroraColors.auroraWarm),
                  ),
                ],
              ),
            ),
          ),
          _divider(),
          _buildNavRow(
            icon: Icons.delete_forever_rounded,
            label: 'Delete account and data',
            onTap: () => showDialog(
              context: context,
              barrierDismissible: false,
              builder: (_) => const DeleteAccountDialog(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSyncRow() {
    final sync = ref.watch(syncProvider);
    final last = sync.lastSync;
    final (icon, subtitle) = switch (sync.phase) {
      SyncPhase.off => (
          Icons.cloud_off_rounded,
          'This account is only on this device'
        ),
      SyncPhase.syncing => (Icons.cloud_sync_rounded, 'Syncing…'),
      SyncPhase.upToDate => (
          Icons.cloud_done_rounded,
          'Up to date'
              '${last == null ? '' : ' at ${TimeOfDay.fromDateTime(last).format(context)}'}'
        ),
      SyncPhase.waiting => (
          Icons.cloud_queue_rounded,
          'Not synced yet. Tap to try again.'
        ),
    };
    return _buildNavRow(
      icon: icon,
      label: 'Sync',
      subtitle: subtitle,
      onTap: () => ref.read(syncProvider.notifier).syncNow(),
    );
  }

  void _showEditNameDialog(AuthUser user) {
    final controller =
        TextEditingController(text: user.displayName ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        title: Text('Display Name',
            style: TextStyle(color: AuroraColors.textPrimary)),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: AuroraColors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Enter your name',
            hintStyle: TextStyle(color: AuroraColors.textTertiary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              ref
                  .read(authServiceProvider)
                  .updateDisplayName(controller.text);
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _confirmSignOut() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        title: Text('Sign Out',
            style: TextStyle(color: AuroraColors.textPrimary)),
        content: Text(
          'Your local data will be preserved. You can sign back in anytime.',
          style: TextStyle(color: AuroraColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              await ref.read(authServiceProvider).signOut();
              if (mounted) context.go('/login');
            },
            child: Text('Sign Out',
                style: TextStyle(color: AuroraColors.auroraWarm)),
          ),
        ],
      ),
    );
  }

  Widget _buildAiCompanionCard() {
    final config = ref.watch(llmConfigProvider);
    final notifier = ref.read(llmConfigProvider.notifier);

    return AuroraCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          _buildSettingsRow(
            icon: Icons.smart_toy_rounded,
            label: 'Provider',
            trailing: DropdownButton<LlmProviderType>(
              value: config.provider,
              dropdownColor: AuroraColors.surfaceElevated,
              style: TextStyle(
                color: AuroraColors.textPrimary,
                fontSize: 14,
              ),
              underline: const SizedBox(),
              items: LlmProviderType.values
                  .map((p) => DropdownMenuItem(
                        value: p,
                        child: Text(p.displayName),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setProvider(v);
              },
            ),
          ),
          _divider(),
          _buildSettingsRow(
            icon: Icons.psychology_rounded,
            label: 'Model',
            trailing: DropdownButton<String>(
              value: config.provider.availableModels.contains(config.activeModel)
                  ? config.activeModel
                  : config.provider.defaultModel,
              dropdownColor: AuroraColors.surfaceElevated,
              style: TextStyle(
                color: AuroraColors.textPrimary,
                fontSize: 14,
              ),
              underline: const SizedBox(),
              items: config.provider.availableModels
                  .map((m) => DropdownMenuItem(
                        value: m,
                        child: Text(m, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) notifier.setModel(v);
              },
            ),
          ),
          _divider(),
          _buildNavRow(
            icon: Icons.key_rounded,
            label: 'API Key',
            subtitle: config.isConfigured
                ? '${config.provider.displayName} key saved'
                : 'Not configured',
            onTap: () => _showApiKeyDialog(config, notifier),
          ),
          _divider(),
          _buildNavRow(
            icon: Icons.menu_book_rounded,
            label: 'Setup Guide',
            subtitle: 'How to get your API key and connect',
            onTap: () => context.push('/ai-setup'),
          ),
        ],
      ),
    );
  }

  void _showApiKeyDialog(LlmConfig config, LlmConfigNotifier notifier) {
    final controller = TextEditingController(text: config.apiKey ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        title: Text('${config.provider.displayName} API Key',
            style: TextStyle(color: AuroraColors.textPrimary)),
        content: TextField(
          controller: controller,
          obscureText: true,
          style: TextStyle(color: AuroraColors.textPrimary),
          decoration: InputDecoration(
            hintText: config.provider.apiKeyHint,
            hintStyle: TextStyle(color: AuroraColors.textTertiary),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              notifier.setApiKey(controller.text.trim());
              Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  // ── Import ──────────────────────────────────────────────────────────────

  void _showImportBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AuroraColors.surfaceElevated,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AuroraColors.textTertiary.withOpacity(0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Import Reading History',
                style: TextStyle(
                  color: AuroraColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Select the source of your CSV export file.',
                style: TextStyle(
                  color: AuroraColors.textSecondary,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              _buildImportOption(
                ctx: ctx,
                icon: Icons.menu_book_rounded,
                title: 'Goodreads',
                subtitle: 'Import from Goodreads CSV export',
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startImport(ImportSource.goodreads);
                },
              ),
              const SizedBox(height: 12),
              _buildImportOption(
                ctx: ctx,
                icon: Icons.auto_stories_rounded,
                title: 'StoryGraph',
                subtitle: 'Import from StoryGraph CSV export',
                onTap: () {
                  Navigator.of(ctx).pop();
                  _startImport(ImportSource.storygraph);
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImportOption({
    required BuildContext ctx,
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AuroraColors.surface.withOpacity(0.6),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AuroraColors.border,
            width: 0.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AuroraColors.auroraTeal.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AuroraColors.auroraTeal, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: AuroraColors.textPrimary,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: AuroraColors.textTertiary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                color: AuroraColors.textTertiary, size: 20),
          ],
        ),
      ),
    );
  }

  Future<void> _startImport(ImportSource source) async {
    // Pick CSV file
    final csvContent = await import_platform.pickCsvFile();
    if (csvContent == null || !mounted) return;

    // Show progress dialog
    _showImportProgressDialog(source);

    final repository = ref.read(bookRepositoryProvider.notifier);

    ImportResult result;
    try {
      if (source == ImportSource.goodreads) {
        final service = GoodreadsImportService(repository);
        result = await service.importFromCsv(csvContent);
      } else {
        final service = StorygraphImportService(repository);
        result = await service.importFromCsv(csvContent);
      }
    } catch (e, stack) {
      ErrorLogger.instance.capture(e, stackTrace: stack, source: 'SettingsScreen._startImport');
      if (mounted) {
        Navigator.of(context).pop(); // dismiss progress dialog
        _showImportError(e.toString());
      }
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop(); // dismiss progress dialog
    _showImportResults(result, source);
  }

  void _showImportProgressDialog(ImportSource source) {
    final label = source == ImportSource.goodreads ? 'Goodreads' : 'StoryGraph';
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            CircularProgressIndicator(
              color: AuroraColors.auroraTeal,
            ),
            const SizedBox(height: 20),
            Text(
              'Importing from $label...',
              style: TextStyle(
                color: AuroraColors.textPrimary,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'This may take a moment for large libraries.',
              style: TextStyle(
                color: AuroraColors.textTertiary,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showImportResults(ImportResult result, ImportSource source) {
    final label = source == ImportSource.goodreads ? 'Goodreads' : 'StoryGraph';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        title: Row(
          children: [
            Icon(
              result.errors == 0
                  ? Icons.check_circle_rounded
                  : Icons.info_rounded,
              color: result.errors == 0
                  ? AuroraColors.auroraGreen
                  : AuroraColors.auroraTeal,
              size: 24,
            ),
            const SizedBox(width: 10),
            Text(
              'Import Complete',
              style: TextStyle(
                color: AuroraColors.textPrimary,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Imported from $label:',
              style: TextStyle(
                color: AuroraColors.textSecondary,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 16),
            _buildStatRow(
                Icons.add_circle_outline_rounded,
                AuroraColors.auroraGreen,
                '${result.imported} books imported'),
            if (result.skipped > 0) ...[
              const SizedBox(height: 8),
              _buildStatRow(
                  Icons.skip_next_rounded,
                  AuroraColors.auroraTeal,
                  '${result.skipped} skipped (duplicates or empty)'),
            ],
            if (result.errors > 0) ...[
              const SizedBox(height: 8),
              _buildStatRow(
                  Icons.warning_amber_rounded,
                  AuroraColors.auroraWarm,
                  '${result.errors} errors'),
            ],
            if (result.errorMessages.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(maxHeight: 120),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AuroraColors.surface.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    result.errorMessages.take(10).join('\n'),
                    style: TextStyle(
                      color: AuroraColors.textTertiary,
                      fontSize: 12,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(IconData icon, Color color, String text) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              color: AuroraColors.textPrimary,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }

  void _showImportError(String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AuroraColors.surfaceElevated,
        title: Row(
          children: [
            Icon(Icons.error_outline_rounded,
                color: AuroraColors.auroraWarm, size: 24),
            const SizedBox(width: 10),
            Text(
              'Import Failed',
              style: TextStyle(
                color: AuroraColors.textPrimary,
                fontSize: 18,
              ),
            ),
          ],
        ),
        content: Text(
          message,
          style: TextStyle(
            color: AuroraColors.textSecondary,
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

enum ImportSource { goodreads, storygraph }

