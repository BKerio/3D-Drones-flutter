import 'dart:math' as math;
import 'dart:typed_data';

/// Small immutable 3D vector. World space is right handed:
/// x = east, y = up, z = south (so north is -z).
class V3 {
  const V3(this.x, this.y, this.z);

  final double x, y, z;

  static const zero = V3(0, 0, 0);
  static const up = V3(0, 1, 0);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double s) => V3(x * s, y * s, z * s);
  V3 operator -() => V3(-x, -y, -z);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  double get length => math.sqrt(x * x + y * y + z * z);
  double get lengthXZ => math.sqrt(x * x + z * z);

  V3 normalized() {
    final l = length;
    return l < 1e-9 ? const V3(0, 1, 0) : V3(x / l, y / l, z / l);
  }

  V3 withY(double ny) => V3(x, ny, z);

  static V3 lerp(V3 a, V3 b, double t) =>
      V3(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t);

  /// Unit vector pointing where something with [yaw] faces (yaw 0 = north).
  static V3 heading(double yaw) => V3(-math.sin(yaw), 0, -math.cos(yaw));

  /// Yaw that faces along the XZ direction (dx, dz).
  static double yawOf(double dx, double dz) => math.atan2(-dx, -dz);

  @override
  String toString() =>
      'V3(${x.toStringAsFixed(2)}, ${y.toStringAsFixed(2)}, ${z.toStringAsFixed(2)})';
}

/// Row-major 3x4 affine transform.
///
/// | m0 m1 m2  m3  |
/// | m4 m5 m6  m7  |
/// | m8 m9 m10 m11 |
class Xf {
  Xf._(this.m);

  final Float64List m;

  factory Xf.identity() => Xf._(Float64List.fromList(
      [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0]));

  factory Xf.translate(double x, double y, double z) => Xf._(
      Float64List.fromList([1, 0, 0, x, 0, 1, 0, y, 0, 0, 1, z]));

  factory Xf.at(V3 p) => Xf.translate(p.x, p.y, p.z);

  /// Transform whose local x/y/z axes map to [x], [y], [z], placed at [t].
  factory Xf.basis(V3 x, V3 y, V3 z, V3 t) => Xf._(Float64List.fromList(
      [x.x, y.x, z.x, t.x, x.y, y.y, z.y, t.y, x.z, y.z, z.z, t.z]));

  /// Maps the local +y axis onto the segment [a] -> [b] (length kept as 1 unit
  /// per meter, so build geometry along y from 0 to |b - a|).
  factory Xf.alongY(V3 a, V3 b) {
    final d = b - a;
    final l = d.length;
    final y = l < 1e-9 ? V3.up : d * (1 / l);
    var x = y.cross(const V3(0, 0, 1));
    if (x.length < 1e-4) x = y.cross(const V3(1, 0, 0));
    x = x.normalized();
    final z = x.cross(y);
    return Xf.basis(x, y, z, a);
  }

  factory Xf.scale(double sx, [double? sy, double? sz]) => Xf._(Float64List.fromList(
      [sx, 0, 0, 0, 0, sy ?? sx, 0, 0, 0, 0, sz ?? sx, 0]));

  /// Rotation about +Y (counter-clockwise seen from above).
  factory Xf.rotY(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Xf._(Float64List.fromList([c, 0, s, 0, 0, 1, 0, 0, -s, 0, c, 0]));
  }

  /// Rotation about +X (positive pitches -z (forward) up).
  factory Xf.rotX(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Xf._(Float64List.fromList([1, 0, 0, 0, 0, c, -s, 0, 0, s, c, 0]));
  }

  /// Rotation about +Z (positive rolls +x (right) up).
  factory Xf.rotZ(double a) {
    final c = math.cos(a), s = math.sin(a);
    return Xf._(Float64List.fromList([c, -s, 0, 0, s, c, 0, 0, 0, 0, 1, 0]));
  }

  /// Position + yaw/pitch/roll, applied roll, then pitch, then yaw.
  factory Xf.pose(V3 p, {double yaw = 0, double pitch = 0, double roll = 0, double scale = 1}) {
    var r = Xf.rotY(yaw);
    if (pitch != 0) r = r * Xf.rotX(pitch);
    if (roll != 0) r = r * Xf.rotZ(roll);
    if (scale != 1) r = r * Xf.scale(scale);
    r.m[3] = p.x;
    r.m[7] = p.y;
    r.m[11] = p.z;
    return r;
  }

  /// Composition: (a * b).apply(p) == a.apply(b.apply(p)).
  Xf operator *(Xf o) {
    final a = m, b = o.m;
    return Xf._(Float64List.fromList([
      a[0] * b[0] + a[1] * b[4] + a[2] * b[8],
      a[0] * b[1] + a[1] * b[5] + a[2] * b[9],
      a[0] * b[2] + a[1] * b[6] + a[2] * b[10],
      a[0] * b[3] + a[1] * b[7] + a[2] * b[11] + a[3],
      a[4] * b[0] + a[5] * b[4] + a[6] * b[8],
      a[4] * b[1] + a[5] * b[5] + a[6] * b[9],
      a[4] * b[2] + a[5] * b[6] + a[6] * b[10],
      a[4] * b[3] + a[5] * b[7] + a[6] * b[11] + a[7],
      a[8] * b[0] + a[9] * b[4] + a[10] * b[8],
      a[8] * b[1] + a[9] * b[5] + a[10] * b[9],
      a[8] * b[2] + a[9] * b[6] + a[10] * b[10],
      a[8] * b[3] + a[9] * b[7] + a[10] * b[11] + a[11],
    ]));
  }

  V3 apply(V3 p) => V3(
        m[0] * p.x + m[1] * p.y + m[2] * p.z + m[3],
        m[4] * p.x + m[5] * p.y + m[6] * p.z + m[7],
        m[8] * p.x + m[9] * p.y + m[10] * p.z + m[11],
      );

  V3 applyDir(V3 d) => V3(
        m[0] * d.x + m[1] * d.y + m[2] * d.z,
        m[4] * d.x + m[5] * d.y + m[6] * d.z,
        m[8] * d.x + m[9] * d.y + m[10] * d.z,
      );

  /// Largest axis scale (for bounding spheres).
  double get maxScale {
    double col(int i) => math.sqrt(m[i] * m[i] + m[i + 4] * m[i + 4] + m[i + 8] * m[i + 8]);
    return math.max(col(0), math.max(col(1), col(2)));
  }
}

double clamp01(double v) => v < 0 ? 0 : (v > 1 ? 1 : v);

double lerpD(double a, double b, double t) => a + (b - a) * t;

double smoothstep(double e0, double e1, double x) {
  final t = clamp01((x - e0) / (e1 - e0));
  return t * t * (3 - 2 * t);
}

double easeInOut(double t) {
  t = clamp01(t);
  return t < 0.5 ? 2 * t * t : 1 - math.pow(-2 * t + 2, 2) / 2;
}

/// Wraps an angle to (-pi, pi].
double wrapAngle(double a) {
  while (a > math.pi) {
    a -= 2 * math.pi;
  }
  while (a <= -math.pi) {
    a += 2 * math.pi;
  }
  return a;
}

/// Frame-rate independent exponential approach.
double damp(double current, double target, double rate, double dt) =>
    target + (current - target) * math.exp(-rate * dt);

double dampAngle(double current, double target, double rate, double dt) =>
    current + wrapAngle(target - current) * (1 - math.exp(-rate * dt));

V3 dampV(V3 current, V3 target, double rate, double dt) =>
    V3.lerp(target, current, math.exp(-rate * dt));
