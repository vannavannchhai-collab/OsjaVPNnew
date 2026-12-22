import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

class Responsive {
  Responsive._();

  static double contentMaxWidth(BuildContext context) => 1080;

  static double hPadding(BuildContext context) {
    final w = MediaQuery.sizeOf(context).width;
    if (w < 360) return 12;
    if (w < 600) return 16;
    return 24;
  }

  static int gridColumns(BuildContext context, {double minItemWidth = 280}) {
    final w = MediaQuery.sizeOf(context).width - hPadding(context) * 2;
    if (w < minItemWidth * 2) return 1;
    if (w < minItemWidth * 3) return 2;
    return 3;
  }

  static double gridItemExtent(BuildContext context, {double base = 156}) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return base * scale.clamp(1.0, 1.4);
  }

  static Widget wrapContent(BuildContext context, Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: hPadding(context)),
          child: child,
        ),
      ),
    );
  }
}

class GlowCard extends StatelessWidget {
  final Widget child;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;
  final bool highlight;

  const GlowCard({
    super.key,
    required this.child,
    this.borderColor,
    this.padding = const EdgeInsets.all(16),
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final baseColor = isDark ? AppColors.surfaceDark : Colors.white;
    final accent = borderColor ?? theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: borderColor ?? (isDark ? const Color(0xFF183550) : const Color(0xFFD8E5F0)),
          width: highlight ? 1.5 : 1,
        ),
        boxShadow: highlight
            ? [
                BoxShadow(
                  color: accent.withValues(alpha: isDark ? 0.16 : 0.10),
                  blurRadius: 22,
                  spreadRadius: 1,
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.04),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
        gradient: highlight
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  accent.withValues(alpha: isDark ? 0.12 : 0.08),
                  baseColor,
                ],
              )
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class FlagBadge extends StatelessWidget {
  final String flag;
  final double size;

  const FlagBadge({super.key, required this.flag, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(14),
      ),
      alignment: Alignment.center,
      child: Text(
        flag,
        style: TextStyle(fontSize: size * 0.52),
        textScaler: TextScaler.noScaling,
      ),
    );
  }
}

class PingBadge extends StatelessWidget {
  final int? pingMs;
  final bool isApprox;

  const PingBadge({super.key, this.pingMs, this.isApprox = false});

  @override
  Widget build(BuildContext context) {
    final value = pingMs;
    Color color;
    if (value == null || value <= 0 || value >= 9999) {
      color = AppColors.coral;
    } else if (value < 80) {
      color = AppColors.mint;
    } else if (value < 160) {
      color = AppColors.cyan;
    } else if (value < 250) {
      color = AppColors.amber;
    } else {
      color = AppColors.coral;
    }
    final label = (value == null || value <= 0) ? '— ms' : '${isApprox ? '~' : ''}$value ms';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700, height: 1.2),
              textScaler: const TextScaler.linear(1.0),
            ),
          ),
        ],
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;

  const SectionTitle({super.key, required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

String formatBytes(int bytes) {
  if (bytes <= 0) return '0 MB';
  const kb = 1024;
  const mb = kb * 1024;
  const gb = mb * 1024;
  if (bytes < kb) return '${bytes}B';
  if (bytes < mb) return '${(bytes / kb).toStringAsFixed(1)}KB';
  if (bytes < gb) return '${(bytes / mb).toStringAsFixed(2)}MB';
  return '${(bytes / gb).toStringAsFixed(2)}GB';
}

String formatRate(double bps) {
  if (bps <= 0) return '0 KB/s';
  const kb = 1024.0;
  const mb = kb * 1024;
  if (bps < mb) return '${(bps / kb).toStringAsFixed(1)} KB/s';
  return '${(bps / mb).toStringAsFixed(2)} MB/s';
}

String formatDuration(int totalSeconds) {
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(h)}:${two(m)}:${two(s)}';
}
