import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/settings/logic/app_lock_service.dart';

/// Gates the app on launch when App Lock is enabled in Settings.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  bool _unlocked = false;
  bool _promptedOnce = false;
  final _pinController = TextEditingController();
  String? _pinError;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _triggerBiometric() async {
    final ok = await ref.read(appLockServiceProvider).authenticate();
    if (ok && mounted) {
      setState(() => _unlocked = true);
    }
  }

  void _verifyPin(String expectedPin) {
    if (_pinController.text.trim() == expectedPin) {
      setState(() {
        _unlocked = true;
        _pinError = null;
      });
    } else {
      setState(() {
        _pinError = 'Incorrect PIN';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsStreamProvider);

    return settingsAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => widget.child,
      data: (settings) {
        final unlockedView = !settings.appLockEnabled || _unlocked;
        if (unlockedView) {
          return AnimatedSwitcher(
            duration: AppMotion.duration(context, AppMotion.standard),
            child: widget.child,
          );
        }

        if (!_promptedOnce) {
          _promptedOnce = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _triggerBiometric();
          });
        }

        final theme = Theme.of(context);
        final hasPin =
            settings.pinCode != null && settings.pinCode!.isNotEmpty;

        return AnimatedSwitcher(
          duration: AppMotion.duration(context, AppMotion.standard),
          child: Scaffold(
            key: const ValueKey('app_lock_screen'),
            body: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 340),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 72,
                          height: 72,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Icon(
                            Icons.lock_outline_rounded,
                            size: 36,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Attendly Locked',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Verify your identity to access attendance records.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 28),
                        if (hasPin) ...[
                          TextField(
                            controller: _pinController,
                            keyboardType: TextInputType.number,
                            obscureText: true,
                            maxLength: 6,
                            textAlign: TextAlign.center,
                            decoration: InputDecoration(
                              labelText: 'App PIN',
                              counterText: '',
                              errorText: _pinError,
                            ),
                            onSubmitted: (_) => _verifyPin(settings.pinCode!),
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: () => _verifyPin(settings.pinCode!),
                            child: const Text('Unlock with PIN'),
                          ),
                          const SizedBox(height: 12),
                        ],
                        OutlinedButton.icon(
                          onPressed: _triggerBiometric,
                          icon: const Icon(Icons.fingerprint_rounded),
                          label: const Text('Use Fingerprint / Device Lock'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
