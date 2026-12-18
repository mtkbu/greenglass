import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme.dart';

/// Indique aux widgets s'il faut réduire les effets lumineux (flou, lueurs).
class EffectsScope extends InheritedWidget {
  final bool reduce;
  const EffectsScope({super.key, required this.reduce, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EffectsScope>()?.reduce ?? false;

  @override
  bool updateShouldNotify(EffectsScope oldWidget) => oldWidget.reduce != reduce;
}

/// Rectangle très arrondi (style kawaii). `c` est le rayon des coins.
Path cutPath(Size s, double c) =>
    Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(c)));

class CutCornerClipper extends CustomClipper<Path> {
  final double cut;
  const CutCornerClipper(this.cut);

  @override
  Path getClip(Size size) => cutPath(size, cut);

  @override
  bool shouldReclip(covariant CutCornerClipper oldClipper) => oldClipper.cut != cut;
}

class _GlassBorderPainter extends CustomPainter {
  final Color accent;
  final double cut;
  final bool reduce;
  _GlassBorderPainter(this.accent, this.cut, this.reduce);

  @override
  void paint(Canvas canvas, Size size) {
    final path = cutPath(size, cut);
    if (!reduce) {
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = GG.a(accent, 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
      canvas.drawPath(path, glow);
    }
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = GG.a(Colors.white, 0.85);
    canvas.drawPath(path, line);
    final tint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = GG.a(accent, 0.35);
    canvas.drawPath(path.shift(Offset.zero), tint);
  }

  @override
  bool shouldRepaint(covariant _GlassBorderPainter old) =>
      old.accent != accent || old.cut != cut || old.reduce != reduce;
}

/// Carte en verre givré : fond blanc translucide teinté, flou, bordure blanche, coins arrondis.
class GlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color accent;
  final double cut;
  final VoidCallback? onTap;

  const GlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.accent = GG.neon,
    this.cut = 26,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = EffectsScope.of(context);
    Widget body = Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [GG.a(Colors.white, 0.62), GG.a(accent, 0.14)],
        ),
      ),
      child: child,
    );
    if (!reduce) {
      body = BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14), child: body);
    }
    body = ClipPath(clipper: CutCornerClipper(cut), child: body);
    Widget card = CustomPaint(foregroundPainter: _GlassBorderPainter(accent, cut, reduce), child: body);
    if (!reduce) {
      card = DecoratedBox(
        decoration: BoxDecoration(boxShadow: [BoxShadow(color: GG.a(accent, 0.20), blurRadius: 22, offset: const Offset(0, 8))]),
        child: card,
      );
    }
    if (onTap != null) {
      card = GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: card);
    }
    return card;
  }
}

/// Bouton en verre (icône + libellé).
class GlassButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color accent;
  final bool compact;

  const GlassButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.accent = GG.neon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final color = enabled ? accent : GG.muted;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: GlassCard(
        accent: color,
        cut: 22,
        padding: EdgeInsets.symmetric(horizontal: compact ? 12 : 18, vertical: compact ? 8 : 13),
        onTap: onPressed,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: compact ? 16 : 20, color: color), const SizedBox(width: 8)],
            Flexible(
              child: Text(label,
                  textAlign: TextAlign.center,
                  style: GG.body(compact ? 12.5 : 14, color: GG.text, weight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fond kawaii multicolore : halos, étoiles et petits dessins.
class GreenBackground extends StatelessWidget {
  final Widget child;
  const GreenBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(decoration: BoxDecoration(color: Color(0xFFF6EBFF))),
        Positioned(top: -140, left: -130, child: _glow(const Color(0xFFFF7BB5), 420)),
        Positioned(top: -60, right: -170, child: _glow(const Color(0xFF8E7BFF), 420)),
        Positioned(top: 250, left: -200, child: _glow(const Color(0xFF3FC8FF), 420)),
        Positioned(top: 300, right: -200, child: _glow(const Color(0xFF4DE3AE), 400)),
        Positioned(bottom: -150, left: -110, child: _glow(const Color(0xFFFFD24D), 400)),
        Positioned(bottom: -130, right: -130, child: _glow(const Color(0xFFFF9A62), 400)),
        CustomPaint(painter: _SparklePainter(), size: Size.infinite),
        const Positioned(top: 34, right: 22, child: Mascot(MascotKind.cloud, size: 44)),
        const Positioned(top: 210, left: -8, child: Mascot(MascotKind.drop, size: 34)),
        const Positioned(top: 430, right: -8, child: Mascot(MascotKind.heart, size: 34)),
        const Positioned(bottom: 100, left: 4, child: Mascot(MascotKind.cloud, size: 40)),
        child,
      ],
    );
  }

  static Widget _glow(Color c, double d) => IgnorePointer(
        child: Container(
          width: d,
          height: d,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(colors: [GG.a(c, 0.75), GG.a(c, 0.0)]),
          ),
        ),
      );
}

enum MascotKind { heart, drop, cloud }

/// Petits dessins mignons originaux (cœur, goutte, nuage).
class Mascot extends StatelessWidget {
  final MascotKind kind;
  final double size;
  const Mascot(this.kind, {super.key, this.size = 28});

  @override
  Widget build(BuildContext context) {
    if (kind == MascotKind.heart) return KawaiiHeart(size: size, color: GG.lime);
    return CustomPaint(size: Size(size, size), painter: _MascotPainter(kind));
  }
}

class _MascotPainter extends CustomPainter {
  final MascotKind kind;
  _MascotPainter(this.kind);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final fill = Paint();
    if (kind == MascotKind.drop) {
      fill.color = const Color(0xFF4DE3D0);
      canvas.drawPath(
          Path()
            ..moveTo(w * 0.5, h * 0.05)
            ..cubicTo(w * 0.62, h * 0.30, w * 0.82, h * 0.42, w * 0.82, h * 0.64)
            ..cubicTo(w * 0.82, h * 1.06, w * 0.18, h * 1.06, w * 0.18, h * 0.64)
            ..cubicTo(w * 0.18, h * 0.42, w * 0.38, h * 0.30, w * 0.5, h * 0.05)
            ..close(),
          fill);
    } else {
      fill.color = Colors.white;
      canvas.drawCircle(Offset(w * 0.28, h * 0.62), w * 0.20, fill);
      canvas.drawCircle(Offset(w * 0.52, h * 0.48), w * 0.26, fill);
      canvas.drawCircle(Offset(w * 0.75, h * 0.62), w * 0.19, fill);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTRB(w * 0.10, h * 0.58, w * 0.92, h * 0.82), Radius.circular(w * 0.12)), fill);
    }
    final dark = Paint()..color = GG.onAccent;
    canvas.drawCircle(Offset(w * 0.38, h * 0.62), w * 0.045, dark);
    canvas.drawCircle(Offset(w * 0.62, h * 0.62), w * 0.045, dark);
    final blush = Paint()..color = GG.a(const Color(0xFFFF6B9D), 0.55);
    canvas.drawCircle(Offset(w * 0.28, h * 0.70), w * 0.05, blush);
    canvas.drawCircle(Offset(w * 0.72, h * 0.70), w * 0.05, blush);
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.45, h * 0.68)
          ..quadraticBezierTo(w * 0.50, h * 0.74, w * 0.55, h * 0.68),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.035
          ..color = GG.onAccent);
  }

  @override
  bool shouldRepaint(covariant _MascotPainter old) => old.kind != kind;
}

/// Anneau lumineux de progression.
class RingGauge extends StatelessWidget {
  final double value; // 0..1
  final Color color;
  final double size;
  final double stroke;
  final Widget child;

  const RingGauge({
    super.key,
    required this.value,
    required this.color,
    required this.child,
    this.size = 190,
    this.stroke = 12,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = EffectsScope.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(value.clamp(0.0, 1.0), color, stroke, reduce),
        child: Center(child: child),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color color;
  final double stroke;
  final bool reduce;
  _RingPainter(this.value, this.color, this.stroke, this.reduce);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: (size.width - stroke) / 2);
    const start = math.pi * 0.75;
    const sweepAll = math.pi * 1.5;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = GG.a(color, 0.20);
    canvas.drawArc(rect, start, sweepAll, false, track);
    if (value <= 0) return;
    if (!reduce) {
      final glow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke + 4
        ..strokeCap = StrokeCap.round
        ..color = GG.a(color, 0.40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawArc(rect, start, sweepAll * value, false, glow);
    }
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(rect, start, sweepAll * value, false, arc);
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.value != value || old.color != color || old.stroke != stroke || old.reduce != reduce;
}

/// Cœur qui pulse au rythme de la fréquence cardiaque.
class PulseIcon extends StatefulWidget {
  final int? bpm;
  final Color color;
  final double size;
  final int mood; // 0 content, 1 inquiet, 2 en pleurs
  const PulseIcon({super.key, required this.bpm, required this.color, this.size = 30, this.mood = 0});

  @override
  State<PulseIcon> createState() => _PulseIconState();
}

class _PulseIconState extends State<PulseIcon> with SingleTickerProviderStateMixin {
  late final AnimationController _c;

  Duration _period() {
    final b = (widget.bpm ?? 0);
    final ms = b >= 30 ? (30000 / b).round() : 800; // un aller-retour par battement
    return Duration(milliseconds: ms.clamp(150, 1000).toInt());
  }

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: _period());
    if (widget.bpm != null) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant PulseIcon old) {
    super.didUpdateWidget(old);
    _c.duration = _period();
    if (widget.bpm != null) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final s = 0.88 + 0.30 * Curves.easeOut.transform(_c.value);
        return Transform.scale(
          scale: s,
          child: KawaiiHeart(size: widget.size, color: widget.color, mood: widget.mood),
        );
      },
    );
  }
}

/// Mascotte originale : un cœur kawaii (yeux brillants, joues roses, bouche selon l'humeur).
class KawaiiHeart extends StatelessWidget {
  final double size;
  final Color color;
  final int mood; // 0 content, 1 inquiet, 2 en pleurs
  const KawaiiHeart({super.key, this.size = 40, this.color = GG.lime, this.mood = 0});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _HeartPainter(color, mood));
}

class _HeartPainter extends CustomPainter {
  final Color color;
  final int mood;
  _HeartPainter(this.color, this.mood);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final p = Path()
      ..moveTo(w * 0.5, h * 0.92)
      ..cubicTo(w * 0.02, h * 0.58, w * 0.04, h * 0.10, w * 0.30, h * 0.10)
      ..cubicTo(w * 0.42, h * 0.10, w * 0.50, h * 0.20, w * 0.50, h * 0.28)
      ..cubicTo(w * 0.50, h * 0.20, w * 0.58, h * 0.10, w * 0.70, h * 0.10)
      ..cubicTo(w * 0.96, h * 0.10, w * 0.98, h * 0.58, w * 0.5, h * 0.92)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
    canvas.drawPath(p, Paint()..style = PaintingStyle.stroke..strokeWidth = w * 0.04..color = GG.a(Colors.white, 0.7));
    // reflet
    canvas.drawCircle(Offset(w * 0.24, h * 0.27), w * 0.05, Paint()..color = GG.a(Colors.white, 0.8));
    final dark = Paint()..color = GG.onAccent;
    final eyeY = h * 0.45, eyeR = w * 0.065;
    if (mood == 0) {
      canvas.drawCircle(Offset(w * 0.36, eyeY), eyeR, dark);
      canvas.drawCircle(Offset(w * 0.64, eyeY), eyeR, dark);
      final shine = Paint()..color = Colors.white;
      canvas.drawCircle(Offset(w * 0.345, eyeY - eyeR * 0.4), eyeR * 0.38, shine);
      canvas.drawCircle(Offset(w * 0.625, eyeY - eyeR * 0.4), eyeR * 0.38, shine);
    } else {
      final brow = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * 0.045
        ..color = GG.onAccent;
      canvas.drawLine(Offset(w * 0.30, eyeY), Offset(w * 0.42, eyeY - h * 0.03), brow);
      canvas.drawLine(Offset(w * 0.70, eyeY), Offset(w * 0.58, eyeY - h * 0.03), brow);
    }
    // joues
    final blush = Paint()..color = GG.a(Colors.white, 0.55);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.27, h * 0.56), width: w * 0.13, height: h * 0.07), blush);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.73, h * 0.56), width: w * 0.13, height: h * 0.07), blush);
    // bouche
    final mouth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.04
      ..color = GG.onAccent;
    final m = Path();
    if (mood == 0) {
      m.moveTo(w * 0.44, h * 0.60);
      m.quadraticBezierTo(w * 0.50, h * 0.67, w * 0.56, h * 0.60);
    } else if (mood == 1) {
      m.moveTo(w * 0.45, h * 0.64);
      m.lineTo(w * 0.55, h * 0.64);
    } else {
      m.moveTo(w * 0.44, h * 0.66);
      m.quadraticBezierTo(w * 0.50, h * 0.59, w * 0.56, h * 0.66);
      canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.30, h * 0.55), width: w * 0.05, height: h * 0.09),
          Paint()..color = GG.aqua);
    }
    canvas.drawPath(m, mouth);
  }

  @override
  bool shouldRepaint(covariant _HeartPainter old) => old.color != color || old.mood != mood;
}

class SectionTitle extends StatelessWidget {
  final String text;
  final IconData? icon;
  const SectionTitle(this.text, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 18, color: GG.neon), const SizedBox(width: 8)],
          Flexible(child: Text(text, style: GG.title(15, color: GG.neon, weight: 600))),
          const SizedBox(width: 8),
          Mascot(MascotKind.values[text.length % MascotKind.values.length], size: 22),
        ],
      ),
    );
  }
}

/// Pastille d'état (icône + texte).
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  const StatusChip({super.key, required this.label, required this.color, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: GG.a(color, 0.14),
        border: Border.all(color: GG.a(color, 0.6)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon ?? Icons.circle, size: icon == null ? 8 : 14, color: color),
          const SizedBox(width: 6),
          Text(label, style: GG.body(12, color: GG.text, weight: FontWeight.w500)),
        ],
      ),
    );
  }
}

InputDecoration ggInput(String label, {String? hint, String? suffix}) => InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffix,
      labelStyle: GG.body(13, color: GG.muted),
      hintStyle: GG.body(13, color: GG.a(GG.muted, 0.6)),
      suffixStyle: GG.body(13, color: GG.muted),
      enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: GG.a(GG.neon, 0.4))),
      focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: GG.neon, width: 1.6)),
    );

class _SparklePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(11);
    final colors = [GG.lime, GG.aqua, GG.yellowGreen, GG.mint, GG.emerald];
    for (var i = 0; i < 22; i++) {
      final c = colors[i % colors.length];
      final o = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
      final r = 2.5 + rnd.nextDouble() * 4;
      if (i % 3 == 0) {
        canvas.drawCircle(o, r + 3, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = GG.a(c, 0.45));
      } else {
        final p = Path()
          ..moveTo(o.dx, o.dy - r * 1.8)
          ..quadraticBezierTo(o.dx, o.dy, o.dx + r * 1.8, o.dy)
          ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r * 1.8)
          ..quadraticBezierTo(o.dx, o.dy, o.dx - r * 1.8, o.dy)
          ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r * 1.8);
        canvas.drawPath(p, Paint()..color = GG.a(c, 0.55));
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
