import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'farm_layout.dart';
import 'flight_models.dart';

/// Top-down illustrated farm map with the flight trail, drone marker and findings.
class FarmMapPainter extends CustomPainter {
  FarmMapPainter({
    required this.pxPerMeter,
    required this.center,
    FarmProfile? profile,
    this.sprayStrips = const [],
    this.sprayWidth = 4,
    this.trail = const [],
    this.findings = const [],
    this.drone,
    this.heading = 0,
    this.plan = const [],
    this.showChrome = true,
    this.labelScale = 1,
    super.repaint,
  }) : profile = profile ?? FarmProfile.current;

  final FarmProfile profile;
  final List<List<Offset>> sprayStrips;
  final double sprayWidth;
  final double pxPerMeter;

  /// World point (x, z) shown at the middle of the canvas.
  final Offset center;
  final List<Offset> trail;
  final List<Finding> findings;
  final Offset? drone;

  /// Drone yaw (0 = north, counter-clockwise positive).
  final double heading;
  final List<Offset> plan;
  final bool showChrome;
  final double labelScale;

  static const trailColor = Color(0xFF4FB8D0);
  static const marker = Color(0xFF3F65DF);

  late Size _size;

  Offset _p(Offset w) => Offset(
        _size.width / 2 + (w.dx - center.dx) * pxPerMeter,
        _size.height / 2 + (w.dy - center.dy) * pxPerMeter,
      );

  Rect _r(Rect w) => Rect.fromPoints(_p(w.topLeft), _p(w.bottomRight));

  @override
  void paint(Canvas canvas, Size size) {
    _size = size;
    final p = profile;
    canvas.drawRect(Offset.zero & size, Paint()..color = p.mapGrass);
    final k = pxPerMeter;

    // Margin around the fields.
    canvas.drawRRect(RRect.fromRectAndRadius(_r(FarmLayout.block), Radius.circular(2 * k)), Paint()..color = p.mapMargin);

    for (final f in p.fields) {
      _field(canvas, f);
    }

    // Murram paths.
    final pp = Paint()..color = p.mapSoil;
    canvas.drawRect(_r(FarmLayout.pathNS), pp);
    canvas.drawRect(_r(FarmLayout.pathEW), pp);

    // Water: a farm dam, or a soda lake with flamingos.
    final pc = _p(FarmLayout.pond);
    canvas.drawOval(
        Rect.fromCenter(center: pc, width: (FarmLayout.pondRx + 1.1) * 2 * k, height: (FarmLayout.pondRz + 1.1) * 2 * k),
        Paint()..color = p.lake ? const Color(0xFFEAE5D6) : const Color(0xFFB98D66));
    canvas.drawOval(Rect.fromCenter(center: pc, width: FarmLayout.pondRx * 2 * k, height: FarmLayout.pondRz * 2 * k),
        Paint()..color = p.lake ? const Color(0xFF8DB3CF) : const Color(0xFF6FA2D2));
    if (p.lake) {
      final r = math.Random(21);
      final pink = Paint()..color = const Color(0xFFF29CB5);
      for (var i = 0; i < 46; i++) {
        final a = -0.4 + r.nextDouble() * 2.6, kk = 0.72 + r.nextDouble() * 0.22;
        canvas.drawCircle(
            _p(FarmLayout.pond + Offset(math.cos(a) * FarmLayout.pondRx * kk, math.sin(a) * FarmLayout.pondRz * kk)),
            0.32 * k,
            pink);
      }
    }

    // Spray coverage.
    if (sprayStrips.isNotEmpty) {
      final sp = Paint()
        ..color = const Color(0xFF5FB8E6).withValues(alpha: 0.38)
        ..style = PaintingStyle.stroke
        ..strokeWidth = sprayWidth * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final s in sprayStrips) {
        if (s.length < 2) continue;
        final path = ui.Path()..moveTo(_p(s.first).dx, _p(s.first).dy);
        for (final q in s.skip(1)) {
          path.lineTo(_p(q).dx, _p(q).dy);
        }
        canvas.drawPath(path, sp);
      }
    }

    _homestead(canvas);

    // Trees.
    final view = (Offset.zero & size).inflate(14);
    for (final t in FarmLayout.trees(p)) {
      final c = _p(Offset(t.x, t.z));
      if (!view.contains(c)) continue;
      _tree(canvas, c, t);
    }

    // Field labels.
    for (final f in p.fields) {
      final r = _r(f.rect);
      _label(canvas, f.name, r.topLeft + Offset(1.3 * k, 1.2 * k));
    }

    // Findings.
    for (final f in findings) {
      final c = _p(f.center);
      final col = switch (f.type) {
        FindingType.pest => const Color(0xFFD9534F),
        FindingType.unhealthy => const Color(0xFFCF9A1E),
        FindingType.water => const Color(0xFF7468C8),
      };
      final rr = math.max(f.size.width, f.size.height) / 2 * k;
      canvas.drawCircle(c, rr, Paint()..color = col.withValues(alpha: 0.18));
      canvas.drawCircle(
          c,
          rr,
          Paint()
            ..color = col.withValues(alpha: 0.85)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6);
      canvas.drawCircle(c, 4.2, Paint()..color = Colors.white);
      canvas.drawCircle(c, 3, Paint()..color = f.treated ? const Color(0xFF3FA66B) : col);
    }

    // Planned route ahead (dashed).
    if (plan.length > 1) {
      final dash = Paint()
        ..color = const Color(0xFF4F7A3A).withValues(alpha: 0.8)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      var carry = 0.0;
      for (var i = 0; i < plan.length - 1; i++) {
        final a = _p(plan[i]), b = _p(plan[i + 1]);
        final len = (b - a).distance;
        if (len < 0.01) continue;
        var t = carry;
        while (t < len) {
          final e = math.min(len, t + 4.5);
          canvas.drawLine(a + (b - a) * (t / len), a + (b - a) * (e / len), dash);
          t += 9;
        }
        carry = t - len;
      }
    }

    // Trail.
    if (trail.length > 1) {
      final path = ui.Path()..moveTo(_p(trail.first).dx, _p(trail.first).dy);
      for (final t in trail.skip(1)) {
        final q = _p(t);
        path.lineTo(q.dx, q.dy);
      }
      if (drone != null) path.lineTo(_p(drone!).dx, _p(drone!).dy);
      canvas.drawPath(
          path,
          Paint()
            ..color = Colors.white.withValues(alpha: 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.6
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
      canvas.drawPath(
          path,
          Paint()
            ..color = trailColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
    }

    // Drone marker.
    if (drone != null) {
      final c = _p(drone!);
      canvas.drawCircle(c + const Offset(0, 1.5), 13, Paint()..color = const Color(0x33000000));
      canvas.drawCircle(c, 12.5, Paint()..color = Colors.white);
      canvas.drawCircle(c, 10, Paint()..color = marker);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      // Screen rotation: yaw 0 faces up (north); yaw is CCW so rotate by -yaw.
      canvas.rotate(-heading);
      final arrow = ui.Path()
        ..moveTo(0, -6)
        ..lineTo(4.6, 4.6)
        ..lineTo(0, 2.4)
        ..lineTo(-4.6, 4.6)
        ..close();
      canvas.drawPath(arrow, Paint()..color = Colors.white);
      canvas.restore();
    }

    if (showChrome) paintChrome(canvas, size);
  }

  /// Scale bar (bottom-left) and compass (bottom-right) of [size].
  void paintChrome(Canvas canvas, Size size) {
    _scaleBar(canvas, size);
    _compass(canvas, size);
  }

  void _field(Canvas canvas, FarmField f) {
    final s = f.style, r = _r(f.rect), k = pxPerMeter;
    canvas.drawRect(r, Paint()..color = s.mapBase);
    final row = Paint()..color = s.mapRow;
    switch (s.form) {
      case CropForm.flat:
        final h = r.height / FarmLayout.rowCount;
        for (var i = 0; i < FarmLayout.rowCount; i += 2) {
          canvas.drawRect(Rect.fromLTWH(r.left, r.top + i * h + h * 0.15, r.width, h * 0.8), row);
        }
      case CropForm.tallRows:
      case CropForm.lowRows:
      case CropForm.hedges:
        final accent = s.mapAccent == null ? null : (Paint()..color = s.mapAccent!);
        for (var z = f.rect.top + s.spacing / 2; z < f.rect.bottom - 0.3; z += s.spacing) {
          final y = _p(Offset(0, z)).dy;
          final w = s.width * k;
          canvas.drawRect(Rect.fromLTRB(r.left + 0.4 * k, y - w / 2, r.right - 0.4 * k, y + w / 2), row);
          if (accent != null) {
            for (var x = r.left + 1.0 * k; x < r.right - 0.6 * k; x += 1.6 * k) {
              canvas.drawCircle(Offset(x, y), w * 0.22, accent);
            }
          }
        }
      case CropForm.shrubs:
        for (var z = f.rect.top + s.spacing / 2; z < f.rect.bottom - 0.4; z += s.spacing) {
          for (var x = f.rect.left + s.spacing / 2; x < f.rect.right - 0.4; x += s.spacing) {
            canvas.drawCircle(_p(Offset(x, z)), s.width / 2 * k, row);
          }
        }
      case CropForm.orchard:
        final hi = Paint()..color = Color.lerp(s.mapRow, Colors.white, 0.18)!;
        for (var z = f.rect.top + s.spacing / 2; z < f.rect.bottom; z += s.spacing) {
          for (var x = f.rect.left + s.spacing / 2; x < f.rect.right; x += s.spacing) {
            final c = _p(Offset(x, z));
            canvas.drawCircle(c + Offset(0.4 * k, 0.4 * k), 2.1 * k, Paint()..color = const Color(0x22000000));
            canvas.drawCircle(c, 2.1 * k, row);
            canvas.drawCircle(c - Offset(0.6 * k, 0.6 * k), 1.0 * k, hi);
          }
        }
      case CropForm.greenhouses:
        final seam = Paint()
          ..color = const Color(0xFFB5C1C7)
          ..strokeWidth = 1;
        for (var z = f.rect.top + s.spacing / 2; z < f.rect.bottom - 1; z += s.spacing) {
          final c = _p(Offset(0, z)).dy;
          final half = (s.spacing / 2 - 0.35) * k;
          final rr = RRect.fromRectAndRadius(
              Rect.fromLTRB(r.left + 0.6 * k, c - half, r.right - 0.6 * k, c + half), Radius.circular(half * 0.5));
          canvas.drawRRect(rr, row);
          canvas.drawLine(Offset(r.left + 0.6 * k, c), Offset(r.right - 0.6 * k, c), seam);
          for (var i = 1; i < 4; i++) {
            final x = r.left + 0.6 * k + (r.width - 1.2 * k) * i / 4;
            canvas.drawLine(Offset(x, c - half), Offset(x, c + half), seam);
          }
        }
    }
  }

  void _homestead(Canvas canvas) {
    final p = profile, k = pxPerMeter;
    canvas.drawRRect(RRect.fromRectAndRadius(_r(FarmLayout.apron), Radius.circular(0.8 * k)),
        Paint()..color = Color.lerp(p.mapSoil, const Color(0xFFE6DCC4), 0.65)!);
    final pad = Rect.fromCenter(
        center: _p(FarmLayout.pad), width: FarmLayout.padHalf * 2 * k, height: FarmLayout.padHalf * 2 * k);
    canvas.drawRRect(RRect.fromRectAndRadius(pad, Radius.circular(0.6 * k)), Paint()..color = const Color(0xFFCBC8C1));
    _text(canvas, 'H', pad.center, 3.2 * k, const Color(0xFFF7F7F4), FontWeight.w800, center: true);

    // House: mabati roof seen from above with its ridge.
    final h = _r(FarmLayout.house.inflate(0.45));
    canvas.drawRect(h.shift(Offset(0.5 * k, 0.6 * k)), Paint()..color = const Color(0x26000000));
    canvas.drawRect(Rect.fromLTRB(h.left, h.top, h.right, h.center.dy), Paint()..color = p.mapRoof);
    canvas.drawRect(Rect.fromLTRB(h.left, h.center.dy, h.right, h.bottom),
        Paint()..color = Color.lerp(p.mapRoof, Colors.black, 0.16)!);
    canvas.drawCircle(_p(FarmLayout.tank), 0.95 * k, Paint()..color = const Color(0xFF2A2D31));

    final o = _r(FarmLayout.outbuilding);
    switch (p.extra) {
      case Outbuilding.cowShed:
        canvas.drawRect(o, Paint()..color = Color.lerp(p.mapRoof, Colors.white, 0.1)!);
        for (final c in [Offset(o.left + 1.6 * k, o.bottom + 3 * k), Offset(o.right - 1.2 * k, o.bottom + 4.2 * k)]) {
          canvas.drawOval(Rect.fromCenter(center: c, width: 0.9 * k, height: 1.7 * k), Paint()..color = Colors.white);
          canvas.drawCircle(c + Offset(0.1 * k, 0.2 * k), 0.3 * k, Paint()..color = const Color(0xFF26272A));
        }
      case Outbuilding.silos:
        for (final x in [o.left + 1.9 * k, o.right - 1.9 * k]) {
          canvas.drawCircle(Offset(x, o.center.dy), 1.8 * k, Paint()..color = const Color(0xFFC9CED3));
          canvas.drawCircle(Offset(x, o.center.dy), 0.5 * k, Paint()..color = const Color(0xFFA9B0B5));
        }
      case Outbuilding.store:
        canvas.drawRect(o.inflate(0.3 * k), Paint()..color = p.mapRoof);
      case Outbuilding.maizeCrib:
        canvas.drawRect(Rect.fromCenter(center: o.center, width: o.width, height: 2.8 * k), Paint()..color = p.mapRoof);
        canvas.drawRect(Rect.fromCenter(center: o.center, width: o.width - 1.2 * k, height: 1.2 * k),
            Paint()..color = const Color(0xFFE0A63A));
    }
    canvas.drawCircle(_p(FarmLayout.windsock), 0.8 * k, Paint()..color = const Color(0xFFF07534));
  }

  void _tree(Canvas canvas, Offset c, TreeSpot t) {
    final k = pxPerMeter * t.scale;
    final (r, col, hi) = switch (t.kind) {
      TreeKind.round => (1.9, const Color(0xFF6B9A50), const Color(0xFF7FAE62)),
      TreeKind.pine => (1.35, const Color(0xFF3E7A42), const Color(0xFF4F8E52)),
      TreeKind.eucalyptus => (1.7, const Color(0xFF6F9A72), const Color(0xFF86AE86)),
      TreeKind.acacia => (3.1, const Color(0xFF8AA552), const Color(0xFF9DB866)),
      TreeKind.banana => (1.8, const Color(0xFF77BF4A), const Color(0xFF8FD062)),
    };
    final rr = r * k;
    canvas.drawCircle(c + Offset(rr * 0.18, rr * 0.22), rr, Paint()..color = const Color(0x22000000));
    if (t.kind == TreeKind.banana) {
      final leaf = Paint()
        ..color = col
        ..strokeWidth = rr * 0.42
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3 + t.yaw;
        canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * rr, leaf);
      }
      return;
    }
    canvas.drawCircle(c, rr, Paint()..color = col);
    canvas.drawCircle(c - Offset(rr * 0.25, rr * 0.25), rr * 0.55, Paint()..color = hi);
  }

  void _label(Canvas canvas, String text, Offset at) {
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: AppText.style(10.5 * labelScale,
              weight: FontWeight.w700, color: const Color(0xFF2E3320), height: 1.1)),
      textDirection: TextDirection.ltr,
    )..layout();
    final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(at.dx, at.dy, tp.width + 10 * labelScale, tp.height + 5 * labelScale),
        Radius.circular(5 * labelScale));
    canvas.drawRRect(r, Paint()..color = Colors.white.withValues(alpha: 0.72));
    tp.paint(canvas, at + Offset(5 * labelScale, 2.5 * labelScale));
  }

  void _text(Canvas canvas, String s, Offset at, double size, Color color, FontWeight w, {bool center = false}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontSize: size, color: color, fontWeight: w, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center ? at - Offset(tp.width / 2, tp.height / 2) : at);
  }

  void _scaleBar(Canvas canvas, Size size) {
    final w = 20 * pxPerMeter;
    final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(14, size.height - 44, w + 24, 30), const Radius.circular(9));
    canvas.drawRRect(box, Paint()..color = Colors.white.withValues(alpha: 0.92));
    final tp = TextPainter(
      text: TextSpan(text: '20 m', style: AppText.style(10, weight: FontWeight.w600, color: const Color(0xFF2B2F2A))),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(14 + 12 + w / 2 - tp.width / 2, size.height - 41));
    final y = size.height - 21.0;
    final line = Paint()
      ..color = const Color(0xFF2B2F2A)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(26, y), Offset(26 + w, y), line);
    canvas.drawLine(Offset(26, y - 4), Offset(26, y + 1), line);
    canvas.drawLine(Offset(26 + w, y - 4), Offset(26 + w, y + 1), line);
  }

  void _compass(Canvas canvas, Size size) {
    final c = Offset(size.width - 34, size.height - 30);
    canvas.drawCircle(c + const Offset(0, 1.5), 17, Paint()..color = const Color(0x22000000));
    canvas.drawCircle(c, 16, Paint()..color = Colors.white.withValues(alpha: 0.95));
    final north = ui.Path()
      ..moveTo(c.dx, c.dy - 11)
      ..lineTo(c.dx + 4.2, c.dy)
      ..lineTo(c.dx - 4.2, c.dy)
      ..close();
    final south = ui.Path()
      ..moveTo(c.dx, c.dy + 11)
      ..lineTo(c.dx + 4.2, c.dy)
      ..lineTo(c.dx - 4.2, c.dy)
      ..close();
    canvas.drawPath(north, Paint()..color = const Color(0xFFD9534F));
    canvas.drawPath(south, Paint()..color = const Color(0xFFB9BDC0));
    _text(canvas, 'N', c - const Offset(0, 25), 9, const Color(0xFF2B2F2A), FontWeight.w800, center: true);
  }

  @override
  bool shouldRepaint(FarmMapPainter old) => true;
}
