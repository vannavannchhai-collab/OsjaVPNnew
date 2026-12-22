import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';
import '../state/vpn_controller.dart';

class ConnectDial extends StatefulWidget {
  final VpnUiState state;
  final double size;
  final VoidCallback onTap;
  final String semanticLabel;

  const ConnectDial({
    super.key,
    required this.state,
    required this.size,
    required this.onTap,
    required this.semanticLabel,
  });

  @override
  State<ConnectDial> createState() => _ConnectDialState();
}

class _ConnectDialState extends State<ConnectDial> with SingleTickerProviderStateMixin {
  late final AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();
  }

  @override
  void didUpdateWidget(covariant ConnectDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state == VpnUiState.connecting) {
      _anim.duration = const Duration(milliseconds: 1400);
    } else {
      _anim.duration = const Duration(seconds: 5);
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeColor = switch (widget.state) {
      VpnUiState.connected => AppColors.mint,
      VpnUiState.connecting => AppColors.cyan,
      VpnUiState.disconnecting => AppColors.amber,
      VpnUiState.disconnected => Theme.of(context).colorScheme.primary,
    };

    return RepaintBoundary(
      child: Semantics(
        button: true,
        label: widget.semanticLabel,
        child: SizedBox(
          width: widget.size,
          height: widget.size,
          child: AnimatedBuilder(
            animation: _anim,
            builder: (context, _) {
              final pulse = 0.5 + 0.5 * math.sin(_anim.value * 2 * math.pi);
              return GestureDetector(
                key: const ValueKey('connect-dial-gesture'),
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: CustomPaint(
                  painter: _DialPainter(
                    progress: _anim.value,
                    state: widget.state,
                    accent: activeColor,
                    pulse: pulse,
                  ),
                  child: Center(
                    child: _CenterContent(state: widget.state, size: widget.size, color: activeColor),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CenterContent extends StatelessWidget {
  final VpnUiState state;
  final double size;
  final Color color;

  const _CenterContent({required this.state, required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    final icon = switch (state) {
      VpnUiState.connected => Icons.shield_rounded,
      VpnUiState.connecting => Icons.sync_rounded,
      VpnUiState.disconnecting => Icons.shield_moon_outlined,
      VpnUiState.disconnected => Icons.power_settings_new_rounded,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          padding: EdgeInsets.all(size * 0.055),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.12),
          ),
          child: Icon(icon, size: size * 0.22, color: color),
        ),
      ],
    );
  }
}

class _DialPainter extends CustomPainter {
  final double progress;
  final VpnUiState state;
  final Color accent;
  final double pulse;

  _DialPainter({
    required this.progress,
    required this.state,
    required this.accent,
    required this.pulse,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width * 0.44;

    // Ambient outer glow
    final glowStrength = state == VpnUiState.connected ? 0.34 + pulse * 0.12 : state == VpnUiState.connecting ? 0.28 : 0.12 + pulse * 0.06;
    final glowPaint = Paint()
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26)
      ..color = accent.withValues(alpha: glowStrength);
    canvas.drawCircle(center, radius * 0.95, glowPaint);

    // Inner disc gradient
    final discRect = Rect.fromCircle(center: center, radius: radius * 0.82);
    final discPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(const Color(0xFF10283F), accent, 0.12)!,
          const Color(0xFF081626),
        ],
      ).createShader(discRect);
    canvas.drawCircle(center, radius * 0.82, discPaint);

    // Track ring
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.026
      ..color = accent.withValues(alpha: 0.14);
    canvas.drawCircle(center, radius, trackPaint);

    // Arc ring
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.032
      ..shader = SweepGradient(
        colors: [AppColors.mint, AppColors.cyan, AppColors.mint],
        transform: GradientRotation(progress * 2 * math.pi),
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    final startAngle = -math.pi / 2;
    final sweepAngle = switch (state) {
      VpnUiState.connecting => math.pi * 1.15,
      VpnUiState.connected => math.pi * 2 - 0.02,
      VpnUiState.disconnecting => math.pi * 0.8,
      VpnUiState.disconnected => math.pi * 1.45 + pulse * 0.25,
    };
    if (state == VpnUiState.connected) {
      ringPaint.shader = null;
      ringPaint.color = accent;
    }
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), startAngle + (state == VpnUiState.connecting ? progress * 2 * math.pi : -0.3), sweepAngle, false, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _DialPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.state != state || oldDelegate.accent != accent;
  }
}
