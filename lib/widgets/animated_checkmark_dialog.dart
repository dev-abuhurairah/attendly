import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:attendly/core/theme/app_theme.dart';
import 'package:attendly/core/utils/motion.dart';

/// Lottie-style animated checkmark drawn with [CustomPainter] for save confirmation.
class AnimatedCheckmarkDialog extends StatefulWidget {
  const AnimatedCheckmarkDialog({
    super.key,
    required this.message,
  });

  final String message;

  static Future<void> show(
    BuildContext context, {
    String message = 'Attendance Saved',
  }) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Saved',
      barrierColor: Colors.black45,
      transitionDuration: AppMotion.duration(context, AppMotion.fast),
      pageBuilder: (ctx, _, _) => AnimatedCheckmarkDialog(message: message),
    );
  }

  @override
  State<AnimatedCheckmarkDialog> createState() =>
      _AnimatedCheckmarkDialogState();
}

class _AnimatedCheckmarkDialogState extends State<AnimatedCheckmarkDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    )..forward();

    Future.delayed(const Duration(milliseconds: 950), () {
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = AppMotion.reduceMotion(context);
    final theme = Theme.of(context);

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 72,
                height: 72,
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, _) => CustomPaint(
                    painter: _CheckmarkPainter(
                      progress: reduce ? 1.0 : _controller.value,
                      color: AppColors.present,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                widget.message,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  const _CheckmarkPainter({
    required this.progress,
    required this.color,
  });

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.44;

    final bgPaint = Paint()
      ..color = color.withValues(alpha: 0.14)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius, bgPaint);

    // Draw outer arc (0.0 -> 0.55)
    final arcProgress = (progress / 0.55).clamp(0.0, 1.0);
    final arcPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 2 * arcProgress,
      false,
      arcPaint,
    );

    // Draw checkmark stroke (0.45 -> 1.0)
    final checkProgress = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
    if (checkProgress > 0) {
      final p1 = Offset(size.width * 0.30, size.height * 0.52);
      final p2 = Offset(size.width * 0.44, size.height * 0.66);
      final p3 = Offset(size.width * 0.72, size.height * 0.36);

      final path = Path()..moveTo(p1.dx, p1.dy);
      if (checkProgress <= 0.45) {
        final t = checkProgress / 0.45;
        path.lineTo(
          p1.dx + (p2.dx - p1.dx) * t,
          p1.dy + (p2.dy - p1.dy) * t,
        );
      } else {
        path.lineTo(p2.dx, p2.dy);
        final t = (checkProgress - 0.45) / 0.55;
        path.lineTo(
          p2.dx + (p3.dx - p2.dx) * t,
          p2.dy + (p3.dy - p2.dy) * t,
        );
      }

      canvas.drawPath(path, arcPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
