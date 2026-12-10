import 'package:material_ui/material_ui.dart';
import 'package:attendly/core/utils/motion.dart';

/// Smoothly animates integer transitions (240 ms) for live counters.
class AnimatedIntCounter extends StatelessWidget {
  const AnimatedIntCounter({
    super.key,
    required this.value,
    this.style,
    this.suffix = '',
  });

  final int value;
  final TextStyle? style;
  final String suffix;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, const Duration(milliseconds: 240));
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: duration,
      curve: AppMotion.ease,
      builder: (_, val, _) => Text('$val$suffix', style: style),
    );
  }
}

/// Smoothly animates percentage numbers (260 ms).
class AnimatedPercentText extends StatelessWidget {
  const AnimatedPercentText({
    super.key,
    required this.percentage,
    this.style,
  });

  final double percentage;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.duration(context, AppMotion.standard);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: percentage),
      duration: duration,
      curve: AppMotion.ease,
      builder: (_, val, _) => Text(
        '${val.toStringAsFixed(1)}%',
        style: style,
      ),
    );
  }
}
