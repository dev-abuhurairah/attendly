import 'package:material_ui/material_ui.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:attendly/core/utils/motion.dart';

/// Clean animated empty state with a custom minimal vector illustration.
class AnimatedEmptyState extends StatelessWidget {
  const AnimatedEmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final reduce = AppMotion.reduceMotion(context);

    final illustration = SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size(112, 112),
            painter: _EmptyHaloPainter(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              ringColor: theme.colorScheme.primary.withValues(alpha: 0.25),
            ),
          ),
          Icon(
            icon,
            size: 44,
            color: theme.colorScheme.primary,
          ),
        ],
      ),
    );

    final content = Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (reduce)
              illustration
            else
              illustration
                  .animate()
                  .fadeIn(duration: AppMotion.medium)
                  .scale(
                    begin: const Offset(0.88, 0.88),
                    end: const Offset(1, 1),
                    duration: AppMotion.medium,
                    curve: Curves.easeOutBack,
                  ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAction,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );

    if (reduce) return content;
    return content
        .animate()
        .fadeIn(duration: AppMotion.standard)
        .slideY(begin: 0.04, end: 0, duration: AppMotion.standard);
  }
}

class _EmptyHaloPainter extends CustomPainter {
  const _EmptyHaloPainter({
    required this.color,
    required this.ringColor,
  });

  final Color color;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final fillPaint = Paint()..color = color;
    canvas.drawCircle(center, size.width * 0.42, fillPaint);

    final ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(center, size.width * 0.48, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _EmptyHaloPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.ringColor != ringColor;
}
