import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color, Offset;

import 'math3d.dart';

/// Triangle soup with per-vertex normals and per-vertex colors.
///
/// Front faces wind counter-clockwise seen from outside.
class Mesh {
  Mesh._({
    required this.pos,
    required this.nrm,
    required this.col,
    required this.doubleSided,
    required this.unlit,
    required this.center,
    required this.radius,
  });

  /// 9 floats per triangle.
  final Float32List pos;

  /// 9 floats per triangle (unit vertex normals).
  final Float32List nrm;

  /// 3 ARGB ints per triangle.
  final Int32List col;

  final bool doubleSided;
  final bool unlit;
  final V3 center;
  final double radius;

  int get triCount => col.length ~/ 3;

  static final empty = MeshBuilder().build();
}

int argb(Color c) => c.toARGB32();

int withAlpha(int c, double a) =>
    ((a.clamp(0.0, 1.0) * 255).round() << 24) | (c & 0x00FFFFFF);

int mixArgb(int a, int b, double t) {
  int ch(int s) {
    final x = (a >> s) & 0xFF, y = (b >> s) & 0xFF;
    return (x + (y - x) * t).round().clamp(0, 255);
  }

  return (ch(24) << 24) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

/// Scales the RGB of an ARGB color.
int shadeArgb(int c, double k) {
  int ch(int s) => (((c >> s) & 0xFF) * k).round().clamp(0, 255);
  return (c & 0xFF000000) | (ch(16) << 16) | (ch(8) << 8) | ch(0);
}

class MeshBuilder {
  final List<double> _p = [];
  final List<double> _n = [];
  final List<int> _c = [];
  Xf? _xf;

  /// Transform applied to everything added until changed (null = identity).
  set transform(Xf? xf) => _xf = xf;

  V3 _tp(V3 p) => _xf == null ? p : _xf!.apply(p);
  V3 _tn(V3 n) => _xf == null ? n : _xf!.applyDir(n).normalized();

  void triN(V3 a, V3 b, V3 c, V3 na, V3 nb, V3 nc, int ca, int cb, int cc) {
    a = _tp(a);
    b = _tp(b);
    c = _tp(c);
    na = _tn(na);
    nb = _tn(nb);
    nc = _tn(nc);
    _p.addAll([a.x, a.y, a.z, b.x, b.y, b.z, c.x, c.y, c.z]);
    _n.addAll([na.x, na.y, na.z, nb.x, nb.y, nb.z, nc.x, nc.y, nc.z]);
    _c.addAll([ca, cb, cc]);
  }

  /// Flat-shaded triangle.
  void tri(V3 a, V3 b, V3 c, int color, [int? cb, int? cc]) {
    final n = (b - a).cross(c - a).normalized();
    triN(a, b, c, n, n, n, color, cb ?? color, cc ?? color);
  }

  /// Flat triangle forced to face up (+y). For ground decals.
  void triUp(V3 a, V3 b, V3 c, int color, [int? cb, int? cc]) {
    final n = (b - a).cross(c - a);
    if (n.y < 0) {
      tri(a, c, b, color, cc, cb);
    } else {
      tri(a, b, c, color, cb, cc);
    }
  }

  void quad(V3 a, V3 b, V3 c, V3 d, int color) {
    tri(a, b, c, color);
    tri(a, c, d, color);
  }

  /// Quad wound so its face normal points along [out].
  void quadOut(V3 a, V3 b, V3 c, V3 d, int color, V3 out) {
    final n = (b - a).cross(c - a);
    if (n.dot(out) < 0) {
      quad(a, d, c, b, color);
    } else {
      quad(a, b, c, d, color);
    }
  }

  /// A crop row / hedge running along x: trapezoid cross-section from
  /// bottom width [wb] to top width [wt], [h] tall, standing on [y0].
  void prismX(double x0, double x1, double zc, double wb, double wt, double y0, double h, int side, int top) {
    final yb = y0, yt = y0 + h;
    final b0 = zc - wb / 2, b1 = zc + wb / 2, t0 = zc - wt / 2, t1 = zc + wt / 2;
    rectY(x0, t0, x1, t1, yt, top);
    quadOut(V3(x0, yb, b0), V3(x0, yt, t0), V3(x1, yt, t0), V3(x1, yb, b0), side, const V3(0, 0, -1));
    quadOut(V3(x0, yb, b1), V3(x1, yb, b1), V3(x1, yt, t1), V3(x0, yt, t1), side, const V3(0, 0, 1));
    quadOut(V3(x0, yb, b0), V3(x0, yb, b1), V3(x0, yt, t1), V3(x0, yt, t0), side, const V3(-1, 0, 0));
    quadOut(V3(x1, yb, b0), V3(x1, yt, t0), V3(x1, yt, t1), V3(x1, yb, b1), side, const V3(1, 0, 0));
  }

  /// Horizontal rectangle facing up.
  void rectY(double x0, double z0, double x1, double z1, double y, int color,
      {int? colorFar}) {
    final a = V3(x0, y, z0), b = V3(x0, y, z1), c = V3(x1, y, z1), d = V3(x1, y, z0);
    final cf = colorFar ?? color;
    tri(a, b, c, cf, color, color);
    tri(a, c, d, cf, color, cf);
  }

  /// Horizontal rotated rectangle (center, half extents, yaw) facing up.
  void rectYRot(double cx, double cz, double hx, double hz, double yaw, double y, int color) {
    final c = math.cos(yaw), s = math.sin(yaw);
    V3 p(double lx, double lz) => V3(cx + c * lx + s * lz, y, cz - s * lx + c * lz);
    final a = p(-hx, -hz), b = p(-hx, hz), cc = p(hx, hz), d = p(hx, -hz);
    triUp(a, b, cc, color);
    triUp(a, cc, d, color);
  }

  void box(V3 min, V3 max, int color, {int? top, int? bottom}) {
    final x0 = min.x, y0 = min.y, z0 = min.z, x1 = max.x, y1 = max.y, z1 = max.z;
    final t = top ?? color;
    quad(V3(x0, y1, z0), V3(x0, y1, z1), V3(x1, y1, z1), V3(x1, y1, z0), t);
    quad(V3(x0, y0, z0), V3(x1, y0, z0), V3(x1, y0, z1), V3(x0, y0, z1), bottom ?? color);
    quad(V3(x1, y0, z0), V3(x1, y1, z0), V3(x1, y1, z1), V3(x1, y0, z1), color);
    quad(V3(x0, y0, z0), V3(x0, y0, z1), V3(x0, y1, z1), V3(x0, y1, z0), color);
    quad(V3(x0, y0, z1), V3(x1, y0, z1), V3(x1, y1, z1), V3(x0, y1, z1), color);
    quad(V3(x0, y0, z0), V3(x0, y1, z0), V3(x1, y1, z0), V3(x1, y0, z0), color);
  }

  /// Box centered at [c] with full [size].
  void boxC(V3 c, V3 size, int color, {int? top, int? bottom}) => box(
      V3(c.x - size.x / 2, c.y - size.y / 2, c.z - size.z / 2),
      V3(c.x + size.x / 2, c.y + size.y / 2, c.z + size.z / 2),
      color,
      top: top,
      bottom: bottom);

  /// Vertical cylinder / frustum standing on [base].
  void cylinder(V3 base, double r, double h, int side,
      {int seg = 12,
      double? rTop,
      int? top,
      int? bottom,
      bool smooth = true,
      bool caps = true,
      int? sideTop,
      double phase = 0}) {
    final rt = rTop ?? r;
    final st = sideTop ?? side;
    final slope = r - rt;
    for (var i = 0; i < seg; i++) {
      final a0 = phase + 2 * math.pi * i / seg, a1 = phase + 2 * math.pi * (i + 1) / seg;
      final c0 = math.cos(a0), s0 = math.sin(a0), c1 = math.cos(a1), s1 = math.sin(a1);
      final b0 = V3(base.x + r * c0, base.y, base.z + r * s0);
      final b1 = V3(base.x + r * c1, base.y, base.z + r * s1);
      final t0 = V3(base.x + rt * c0, base.y + h, base.z + rt * s0);
      final t1 = V3(base.x + rt * c1, base.y + h, base.z + rt * s1);
      if (smooth) {
        final n0 = V3(c0 * h, slope, s0 * h).normalized();
        final n1 = V3(c1 * h, slope, s1 * h).normalized();
        if (rt > 1e-6) {
          triN(b0, t0, t1, n0, n0, n1, side, st, st);
          triN(b0, t1, b1, n0, n1, n1, side, st, side);
        } else {
          final nm = V3((c0 + c1) * h / 2, slope, (s0 + s1) * h / 2).normalized();
          triN(b0, t0, b1, n0, nm, n1, side, st, side);
        }
      } else {
        if (rt > 1e-6) {
          tri(b0, t0, t1, side, st, st);
          tri(b0, t1, b1, side, st, side);
        } else {
          tri(b0, t0, b1, side, st, side);
        }
      }
      if (caps) {
        final ct = V3(base.x, base.y + h, base.z);
        if (rt > 1e-6) tri(ct, t1, t0, top ?? st);
        if (bottom != null) tri(base, b0, b1, bottom);
      }
    }
  }

  void cone(V3 base, double r, double h, int color,
          {int seg = 8, int? tip, bool smooth = false, int? bottom, double phase = 0}) =>
      cylinder(base, r, h, color,
          seg: seg, rTop: 0, smooth: smooth, sideTop: tip, bottom: bottom, phase: phase);

  /// Ellipsoid with vertex colors blending from [top] to [bottom].
  void ellipsoid(V3 c, double rx, double ry, double rz, int top,
      {int? bottom, int seg = 10, int rings = 6, bool smooth = true, double phiMax = math.pi}) {
    final bot = bottom ?? top;
    V3 p(int j, int i) {
      final phi = phiMax * j / rings, th = 2 * math.pi * i / seg;
      return V3(c.x + rx * math.sin(phi) * math.cos(th), c.y + ry * math.cos(phi),
          c.z + rz * math.sin(phi) * math.sin(th));
    }

    V3 n(V3 q) => V3((q.x - c.x) / (rx * rx), (q.y - c.y) / (ry * ry), (q.z - c.z) / (rz * rz))
        .normalized();
    int col(int j) => mixArgb(top, bot, phiMax * j / rings / math.pi);

    for (var j = 0; j < rings; j++) {
      for (var i = 0; i < seg; i++) {
        final a = p(j, i), b = p(j + 1, i), cc = p(j + 1, i + 1), d = p(j, i + 1);
        final ca = col(j), cb = col(j + 1);
        if (smooth) {
          if (j > 0) triN(a, d, cc, n(a), n(d), n(cc), ca, ca, cb);
          if (j < rings - 1 || phiMax < math.pi) triN(a, cc, b, n(a), n(cc), n(b), ca, cb, cb);
        } else {
          if (j > 0) tri(a, d, cc, ca, ca, cb);
          if (j < rings - 1 || phiMax < math.pi) tri(a, cc, b, ca, cb, cb);
        }
      }
    }
  }

  void sphere(V3 c, double r, int color, {int? bottom, int seg = 10, int rings = 6, bool smooth = true}) =>
      ellipsoid(c, r, r, r, color, bottom: bottom, seg: seg, rings: rings, smooth: smooth);

  /// Flat disc facing up.
  void disc(V3 c, double r, int color, {int seg = 24, double? rz, int? edge}) {
    final rzz = rz ?? r;
    for (var i = 0; i < seg; i++) {
      final a0 = 2 * math.pi * i / seg, a1 = 2 * math.pi * (i + 1) / seg;
      final p0 = V3(c.x + r * math.cos(a0), c.y, c.z + rzz * math.sin(a0));
      final p1 = V3(c.x + r * math.cos(a1), c.y, c.z + rzz * math.sin(a1));
      tri(c, p1, p0, color, edge ?? color, edge ?? color);
    }
  }

  /// Flat annulus facing up.
  void ring(V3 c, double r0, double r1, int color, {int seg = 32, int? outer}) {
    for (var i = 0; i < seg; i++) {
      final a0 = 2 * math.pi * i / seg, a1 = 2 * math.pi * (i + 1) / seg;
      final c0 = math.cos(a0), s0 = math.sin(a0), c1 = math.cos(a1), s1 = math.sin(a1);
      final i0 = V3(c.x + r0 * c0, c.y, c.z + r0 * s0), i1 = V3(c.x + r0 * c1, c.y, c.z + r0 * s1);
      final o0 = V3(c.x + r1 * c0, c.y, c.z + r1 * s0), o1 = V3(c.x + r1 * c1, c.y, c.z + r1 * s1);
      final oc = outer ?? color;
      tri(i0, i1, o1, color, color, oc);
      tri(i0, o1, o0, color, oc, oc);
    }
  }

  /// Convex polygon on the ground plane (any winding), facing up.
  void polygonY(List<Offset> pts, double y, int color) {
    final c0 = V3(pts[0].dx, y, pts[0].dy);
    for (var i = 1; i < pts.length - 1; i++) {
      triUp(c0, V3(pts[i].dx, y, pts[i].dy), V3(pts[i + 1].dx, y, pts[i + 1].dy), color);
    }
  }

  /// A flat strip on the ground following [pts] with [width].
  void stripY(List<Offset> pts, double width, double y, int color) {
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i], b = pts[i + 1];
      final d = b - a;
      final l = d.distance;
      if (l < 1e-6) continue;
      final nx = -d.dy / l * width / 2, nz = d.dx / l * width / 2;
      final p0 = V3(a.dx + nx, y, a.dy + nz), p1 = V3(a.dx - nx, y, a.dy - nz);
      final p2 = V3(b.dx - nx, y, b.dy - nz), p3 = V3(b.dx + nx, y, b.dy + nz);
      triUp(p0, p1, p2, color);
      triUp(p0, p2, p3, color);
    }
  }

  void addMesh(Mesh m) {
    for (var t = 0; t < m.triCount; t++) {
      final b = t * 9;
      V3 v(int k) => V3(m.pos[b + k * 3], m.pos[b + k * 3 + 1], m.pos[b + k * 3 + 2]);
      V3 n(int k) => V3(m.nrm[b + k * 3], m.nrm[b + k * 3 + 1], m.nrm[b + k * 3 + 2]);
      triN(v(0), v(1), v(2), n(0), n(1), n(2), m.col[t * 3], m.col[t * 3 + 1], m.col[t * 3 + 2]);
    }
  }

  bool get isEmpty => _c.isEmpty;

  Mesh build({bool doubleSided = false, bool unlit = false}) {
    var minX = double.infinity, minY = double.infinity, minZ = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity, maxZ = -double.infinity;
    for (var i = 0; i < _p.length; i += 3) {
      minX = math.min(minX, _p[i]);
      maxX = math.max(maxX, _p[i]);
      minY = math.min(minY, _p[i + 1]);
      maxY = math.max(maxY, _p[i + 1]);
      minZ = math.min(minZ, _p[i + 2]);
      maxZ = math.max(maxZ, _p[i + 2]);
    }
    var center = V3.zero;
    var radius = 0.0;
    if (_p.isNotEmpty) {
      center = V3((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2);
      for (var i = 0; i < _p.length; i += 3) {
        final dx = _p[i] - center.x, dy = _p[i + 1] - center.y, dz = _p[i + 2] - center.z;
        radius = math.max(radius, dx * dx + dy * dy + dz * dz);
      }
      radius = math.sqrt(radius);
    }
    return Mesh._(
      pos: Float32List.fromList(_p),
      nrm: Float32List.fromList(_n),
      col: Int32List.fromList(_c),
      doubleSided: doubleSided,
      unlit: unlit,
      center: center,
      radius: radius,
    );
  }
}
