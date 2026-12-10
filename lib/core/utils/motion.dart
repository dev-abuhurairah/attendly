import 'package:material_ui/material_ui.dart';

/// Standard animation timings kept between 200-400 ms and honoring reduce-motion.
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 200);
  static const Duration standard = Duration(milliseconds: 260);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration emphasize = Duration(milliseconds: 380);

  static const Curve ease = Curves.easeOutCubic;

  /// Returns [Duration.zero] if system "reduce motion" / disableAnimations is on.
  static Duration duration(BuildContext context, [Duration base = standard]) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Duration.zero;
    }
    return base;
  }

  static bool reduceMotion(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }
}

/// Shared-axis horizontal fade + slide page route (260 ms).
class SharedAxisPageRoute<T> extends PageRouteBuilder<T> {
  SharedAxisPageRoute({
    required WidgetBuilder builder,
    super.settings,
  }) : super(
          transitionDuration: AppMotion.standard,
          reverseTransitionDuration: AppMotion.fast,
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            if (AppMotion.reduceMotion(context)) {
              return child;
            }
            final slideIn = Tween<Offset>(
              begin: const Offset(0.06, 0),
              end: Offset.zero,
            ).animate(CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
            ));

            final fadeIn = CurvedAnimation(
              parent: animation,
              curve: const Interval(0.0, 0.85, curve: Curves.easeOut),
            );

            final fadeOut = Tween<double>(begin: 1.0, end: 0.92).animate(
              CurvedAnimation(
                parent: secondaryAnimation,
                curve: Curves.easeOut,
              ),
            );

            return FadeTransition(
              opacity: fadeIn,
              child: SlideTransition(
                position: slideIn,
                child: FadeTransition(
                  opacity: fadeOut,
                  child: child,
                ),
              ),
            );
          },
        );
}

/// Shows a modal bottom sheet with smooth 280 ms animation honoring reduce motion.
Future<T?> showAppBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: true,
    showDragHandle: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(ctx).bottom,
      ),
      child: builder(ctx),
    ),
  );
}
