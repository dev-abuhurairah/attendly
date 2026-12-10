import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/settings/logic/app_lock_service.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busyBackup = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final settingsAsync = ref.watch(settingsStreamProvider);
    final settings = settingsAsync.value;
    final currentThemeIndex = settings?.themeModeIndex ?? 0;
    final threshold = settings?.threshold ?? 75.0;
    final appLockEnabled = settings?.appLockEnabled ?? false;
    final hasCustomPin =
        settings?.pinCode != null && settings!.pinCode!.isNotEmpty;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          _SectionLabel('Appearance'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Theme',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(
                          value: 0,
                          label: Text('System'),
                          icon: Icon(Icons.brightness_auto_rounded, size: 18),
                        ),
                        ButtonSegment(
                          value: 1,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_outlined, size: 18),
                        ),
                        ButtonSegment(
                          value: 2,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_outlined, size: 18),
                        ),
                      ],
                      selected: {currentThemeIndex},
                      onSelectionChanged: (sel) {
                        ref
                            .read(databaseProvider)
                            .updateSettings(themeModeIndex: sel.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Attendance Policy'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Minimum Attendance Threshold',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${threshold.round()}%',
                          style: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Students below this percentage are highlighted in red.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Slider(
                    value: threshold.clamp(50.0, 95.0),
                    min: 50,
                    max: 95,
                    divisions: 45,
                    label: '${threshold.round()}%',
                    onChanged: (value) {
                      ref
                          .read(databaseProvider)
                          .updateSettings(threshold: value.roundToDouble());
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Security'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('App Lock'),
                  subtitle: const Text(
                    'Require fingerprint, device PIN, or app PIN on launch',
                  ),
                  value: appLockEnabled,
                  onChanged: (enable) => _toggleAppLock(enable, hasCustomPin),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: Text(hasCustomPin ? 'Change App PIN' : 'Set App PIN'),
                  subtitle: Text(
                    hasCustomPin
                        ? '4-6 digit fallback PIN configured'
                        : 'Optional fallback PIN when biometrics unavailable',
                  ),
                  trailing: hasCustomPin
                      ? TextButton(
                          onPressed: () {
                            ref
                                .read(databaseProvider)
                                .updateSettings(clearPin: true);
                          },
                          child: const Text('Remove'),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _showSetPinDialog,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionLabel('Backup & Restore'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.backup_outlined),
                  title: const Text('Export Database Backup'),
                  subtitle: const Text(
                    'Save or share a full offline .sqlite backup',
                  ),
                  trailing: _busyBackup
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.ios_share_rounded),
                  onTap: _busyBackup ? null : _exportDatabase,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.restore_outlined),
                  title: const Text('Restore from Backup'),
                  subtitle: const Text(
                    'Import a previously exported .sqlite backup file',
                  ),
                  trailing: const Icon(Icons.file_open_outlined),
                  onTap: _busyBackup ? null : _restoreDatabase,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Center(
            child: Text(
              'Attendly v1.0.0 â€¢ 100% Offline â€¢ No Ads',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _toggleAppLock(bool enable, bool hasCustomPin) async {
    final lockService = ref.read(appLockServiceProvider);
    final db = ref.read(databaseProvider);

    if (enable) {
      final supported = await lockService.isDeviceSupported();
      if (supported) {
        final ok = await lockService.authenticate(
          reason: 'Confirm identity to enable App Lock',
        );
        if (!ok) return;
      } else if (!hasCustomPin) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Device biometrics unavailable. Please set an App PIN first.',
            ),
          ),
        );
        await _showSetPinDialog();
        return;
      }
      await db.updateSettings(appLockEnabled: true);
    } else {
      final supported = await lockService.isDeviceSupported();
      if (supported) {
        final ok = await lockService.authenticate(
          reason: 'Confirm identity to disable App Lock',
        );
        if (!ok) return;
      }
      await db.updateSettings(appLockEnabled: false);
    }
  }

  Future<void> _showSetPinDialog() async {
    final controller = TextEditingController();
    final formKey = GlobalKey<FormState>();

    await showAppBottomSheet<void>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Set App PIN',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: controller,
                autofocus: true,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Enter 4-6 digit PIN',
                  counterText: '',
                ),
                validator: (v) {
                  final val = v?.trim() ?? '';
                  if (val.length < 4 || int.tryParse(val) == null) {
                    return 'Enter a 4 to 6 digit numeric PIN';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () async {
                  if (!formKey.currentState!.validate()) return;
                  await ref.read(databaseProvider).updateSettings(
                        pinCode: controller.text.trim(),
                        appLockEnabled: true,
                      );
                  if (ctx.mounted) Navigator.of(ctx).pop();
                },
                child: const Text('Save PIN'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportDatabase() async {
    setState(() => _busyBackup = true);
    try {
      await ref.read(backupServiceProvider).exportBackup(share: true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }

  Future<void> _restoreDatabase() async {
    setState(() => _busyBackup = true);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
        withData: true,
      );
      if (result == null || result.files.isEmpty) {
        if (mounted) setState(() => _busyBackup = false);
        return;
      }

      final file = result.files.first;
      final bytes = file.bytes ??
          (file.path != null ? await File(file.path!).readAsBytes() : null);
      if (bytes == null) {
        throw StateError('Could not read the selected file.');
      }

      if (!mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore Backup?'),
          content: const Text(
            'This will replace all current semesters, sections, students, and attendance records with the backup file.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );

      if (confirmed != true) {
        if (mounted) setState(() => _busyBackup = false);
        return;
      }

      await ref.read(backupServiceProvider).restoreBackupFromBytes(bytes);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Database restored successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busyBackup = false);
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        text,
        style: theme.textTheme.labelLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
