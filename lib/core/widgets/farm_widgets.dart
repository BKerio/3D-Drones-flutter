import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_theme.dart';

/// Shrinks a little while pressed.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.96});

  final Widget child;
  final VoidCallback? onTap;
  final double scale;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: enabled
          ? () {
              HapticFeedback.selectionClick();
              widget.onTap!();
            }
          : null,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

List<BoxShadow> softShadow(BuildContext context, {double blur = 18, double y = 6, double k = 1}) => [
      BoxShadow(
        color: context.farm.shadow.withValues(alpha: context.farm.shadow.a * k),
        blurRadius: blur,
        offset: Offset(0, y),
      ),
    ];

/// White circular icon button (close / back).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({super.key, required this.icon, this.onTap, this.size = 40, this.iconSize});

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: size.r,
        height: size.r,
        decoration: BoxDecoration(
          color: c.surface,
          shape: BoxShape.circle,
          boxShadow: softShadow(context, blur: 14, y: 3, k: 0.8),
        ),
        child: Icon(icon, size: (iconSize ?? 19).r, color: c.inkSoft),
      ),
    );
  }
}

/// Step indicator: the active step is a short pill, the others dots.
class StepDots extends StatelessWidget {
  const StepDots({super.key, required this.index, this.count = 4});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            margin: EdgeInsets.symmetric(horizontal: 2.r),
            width: (i == index ? 15 : 5).r,
            height: 5.r,
            decoration: BoxDecoration(
              color: i == index ? c.primary : c.faint.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(3.r),
            ),
          ),
      ],
    );
  }
}

/// Full-width rounded action button.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.leading,
    this.trailing,
    this.enabled = true,
    this.height = 50,
  });

  final String label;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool enabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Pressable(
      onTap: enabled ? onTap : null,
      scale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
        height: height.h,
        decoration: BoxDecoration(
          color: enabled ? c.primary : Color.lerp(c.primary, c.bg, 0.52),
          borderRadius: BorderRadius.circular(height.h / 2),
          boxShadow: enabled
              ? [
                  BoxShadow(
                    color: c.primary.withValues(alpha: 0.22),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  )
                ]
              : null,
        ),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Row(
            key: ValueKey(label),
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leading != null) ...[
                IconTheme(
                  data: IconThemeData(color: Colors.white.withValues(alpha: 0.95), size: 17.r),
                  child: leading!,
                ),
                SizedBox(width: 8.w),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.style(15,
                      weight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: enabled ? 1 : 0.92)),
                ),
              ),
              if (trailing != null) ...[
                SizedBox(width: 8.w),
                IconTheme(
                  data: IconThemeData(color: Colors.white, size: 18.r),
                  child: trailing!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Little quadcopter glyph (four rotors around a body), drawn with strokes.
class DroneGlyph extends StatelessWidget {
  const DroneGlyph({super.key, this.size = 18, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final col = color ?? IconTheme.of(context).color ?? context.farm.inkSoft;
    return CustomPaint(size: Size.square(size), painter: _DroneGlyphPainter(col));
  }
}

class _DroneGlyphPainter extends CustomPainter {
  _DroneGlyphPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.085
      ..strokeCap = StrokeCap.round;
    final r = s * 0.16;
    final corners = [
      Offset(s * 0.22, s * 0.22),
      Offset(s * 0.78, s * 0.22),
      Offset(s * 0.22, s * 0.78),
      Offset(s * 0.78, s * 0.78),
    ];
    final c = Offset(s / 2, s / 2);
    for (final o in corners) {
      canvas.drawCircle(o, r, p);
      final d = (c - o);
      final u = d / d.distance;
      canvas.drawLine(o + u * r, c - u * s * 0.13, p);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: s * 0.26, height: s * 0.26),
          Radius.circular(s * 0.07)),
      p,
    );
  }

  @override
  bool shouldRepaint(_DroneGlyphPainter old) => old.color != color;
}

/// Cellular-style signal bars.
class SignalBars extends StatelessWidget {
  const SignalBars({super.key, required this.level, this.color, this.height = 11, this.bars = 4});

  final double level; // 0..1
  final Color? color;
  final double height;
  final int bars;

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.farm.ink;
    return SizedBox(
      height: height.r,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < bars; i++)
            Container(
              width: 2.6.r,
              height: height.r * (0.35 + 0.65 * (i + 1) / bars),
              margin: EdgeInsets.only(left: i == 0 ? 0 : 1.6.r),
              decoration: BoxDecoration(
                color: (i + 1) / bars <= level + 0.01 ? c : c.withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(1.r),
              ),
            ),
        ],
      ),
    );
  }
}

/// Small spinner used in check rows.
class ArcSpinner extends StatefulWidget {
  const ArcSpinner({super.key, this.size = 16, this.color});

  final double size;
  final Color? color;

  @override
  State<ArcSpinner> createState() => _ArcSpinnerState();
}

class _ArcSpinnerState extends State<ArcSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final col = widget.color ?? context.farm.muted;
    return RotationTransition(
      turns: _c,
      child: CustomPaint(
        size: Size.square(widget.size.r),
        painter: _ArcPainter(col),
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * 0.12
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Offset.zero & size, -math.pi / 2, math.pi * 1.45, false, p);
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}

/// Filled check badge.
class CheckBadge extends StatelessWidget {
  const CheckBadge({super.key, this.size = 20});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.farm;
    return Container(
      width: size.r,
      height: size.r,
      decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
      child: Icon(Icons.check_rounded, size: size.r * 0.68, color: Colors.white),
    );
  }
}

/// Page-colored fade behind bottom-pinned buttons so scrolled content
/// doesn't collide with them.
class BottomFade extends StatelessWidget {
  const BottomFade({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    final bg = context.farm.bg;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: height,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bg.withValues(alpha: 0), bg.withValues(alpha: 0.92), bg],
              stops: const [0, 0.45, 1],
            ),
          ),
        ),
      ),
    );
  }
}

/// Fade + slight upward slide page route.
Route<T> fadeRoute<T>(Widget page, {int ms = 420, double dy = 0.03, double scale = 1}) {
  return PageRouteBuilder<T>(
    transitionDuration: Duration(milliseconds: ms),
    reverseTransitionDuration: Duration(milliseconds: (ms * 0.8).round()),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, a, _, child) {
      final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween(begin: Offset(0, dy), end: Offset.zero).animate(curved),
          child: scale == 1
              ? child
              : ScaleTransition(scale: Tween(begin: scale, end: 1.0).animate(curved), child: child),
        ),
      );
    },
  );
}
