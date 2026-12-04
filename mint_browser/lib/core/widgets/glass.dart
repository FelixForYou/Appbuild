import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import '../theme/mint_theme.dart';

/// Liquid-glass surface.
///
/// Cheap by default: a translucent gradient fill + soft rim + shadow, no
/// blur. Pass [blur] only where the thing behind it is Flutter-painted
/// (home aurora, switcher) — BackdropFilter cannot see through an Android
/// platform view (the WebView) and is expensive, so it is never used over it.
class GlassPanel extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final bool blur;
  final Color? tint;
  final double strength;
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 24,
    this.padding,
    this.blur = false,
    this.tint,
    this.strength = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final t = tint ?? Colors.white;
    final fill = BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.5, 1.0],
        colors: [
          t.withOpacity(0.17 * strength),
          t.withOpacity(0.07 * strength),
          t.withOpacity(0.04 * strength),
        ],
      ),
      border: Border.all(color: Colors.white.withOpacity(0.13), width: 0.8),
    );
    final body = DecoratedBox(
      decoration: fill,
      child: padding == null ? child : Padding(padding: padding!, child: child),
    );
    if (blur) {
      return RepaintBoundary(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: body,
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: MintColors.surface.withOpacity(0.88),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.28), blurRadius: 16, offset: const Offset(0, 6)),
        ],
      ),
      child: body,
    );
  }
}

/// Tap target with a quick spring-ish scale — snappier than an ink splash and
/// far cheaper to paint.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.scale = 0.92});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  void _set(bool v) { if (_down != v) setState(() => _down = v); }
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(true),
      onTapUp: (_) => _set(false),
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

/// Fade + rise entrance. [index] staggers siblings without extra controllers.
class Reveal extends StatelessWidget {
  final Widget child;
  final int index;
  final double dy;
  const Reveal({super.key, required this.child, this.index = 0, this.dy = 18});
  @override
  Widget build(BuildContext context) {
    final i = index > 10 ? 10 : index;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + i * 55),
      curve: Curves.easeOutCubic,
      child: child,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * dy), child: c),
      ),
    );
  }
}

/// Page backdrop: deep gradient with two soft mint blobs that drift slowly.
/// One controller, one RepaintBoundary, gradients only — no blur shaders.
class AuroraBackground extends StatefulWidget {
  final bool isPrivate;
  final Widget child;
  const AuroraBackground({super.key, required this.child, this.isPrivate = false});
  @override
  State<AuroraBackground> createState() => _AuroraBackgroundState();
}

class _AuroraBackgroundState extends State<AuroraBackground> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 14))..repeat(reverse: true);
  @override
  void dispose() { _c.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final base = widget.isPrivate ? MintColors.privateBg : MintColors.background;
    final a = widget.isPrivate ? MintColors.privateAccent : MintColors.mint;
    return Stack(children: [
      Positioned.fill(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, __) {
              final v = Curves.easeInOut.transform(_c.value);
              return CustomPaint(painter: _AuroraPainter(base, a, v));
            },
          ),
        ),
      ),
      widget.child,
    ]);
  }
}

class _AuroraPainter extends CustomPainter {
  final Color base, accent;
  final double t;
  _AuroraPainter(this.base, this.accent, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    void blob(Offset c, double r, double op) {
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawCircle(
        c, r,
        Paint()..shader = RadialGradient(colors: [accent.withOpacity(op), accent.withOpacity(0)]).createShader(rect),
      );
    }
    blob(Offset(size.width * (0.15 + 0.25 * t), size.height * (0.12 + 0.05 * t)), size.width * 0.75, 0.20);
    blob(Offset(size.width * (0.95 - 0.30 * t), size.height * (0.55 + 0.10 * t)), size.width * 0.70, 0.12);
  }

  @override
  bool shouldRepaint(_AuroraPainter old) => old.t != t || old.base != base || old.accent != accent;
}
