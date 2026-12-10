import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:attendly/core/theme/app_theme.dart';
import 'package:attendly/core/utils/motion.dart';
import 'package:attendly/data/providers/database_provider.dart';
import 'package:attendly/features/home/ui/home_screen.dart';
import 'package:attendly/features/settings/ui/app_lock_gate.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Strictly offline: never attempt runtime HTTP font downloads.
  GoogleFonts.config.allowRuntimeFetching = false;

  runApp(
    const ProviderScope(
      child: AttendlyApp(),
    ),
  );
}

class AttendlyApp extends ConsumerWidget {
  const AttendlyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Attendly',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      themeAnimationDuration: AppMotion.standard,
      themeAnimationCurve: AppMotion.ease,
      builder: (context, child) {
        // ignore: deprecated_member_use
        return MaterialUiCompatibilityBridge(
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: const AppLockGate(
        child: HomeScreen(),
      ),
    );
  }
}
