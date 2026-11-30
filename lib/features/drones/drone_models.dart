import 'dart:math' as math;
import 'dart:typed_data';

import '../../core/render3d/math3d.dart';
import '../../core/render3d/mesh.dart';
import '../../core/render3d/renderer.dart';
import 'drone_catalog.dart';

/// Spin state of every rotor. Speeds are 0..1 and ease toward their targets.
class RotorState {
  RotorState(int count)
      : angle = Float64List(count),
        speed = Float64List(count),
        target = Float64List(count);

  final Float64List angle;
  final Float64List speed;
  final Float64List target;

  int get count => angle.length;

  void setAll(double v) => target.fillRange(0, target.length, v);

  void snapAll(double v) {
    target.fillRange(0, target.length, v);
    speed.fillRange(0, speed.length, v);
  }

  double get average {
    var s = 0.0;
    for (final v in speed) {
      s += v;
    }
    return count == 0 ? 0 : s / count;
  }

  void update(double dt, {double rate = 3.2}) {
    final k = 1 - math.exp(-rate * dt);
    for (var i = 0; i < count; i++) {
      speed[i] += (target[i] - speed[i]) * k;
      angle[i] += dt * speed[i] * 62 * (i.isEven ? 1 : -1);
    }
  }
}

/// A drone: static body plus spinning props.
class DroneModel {
  DroneModel._(this.body, this.blade, this.blur, this.rotors, this.span);

  final Mesh body;
  final Mesh blade;
  final Mesh blur;
  final List<V3> rotors;

  /// Approximate tip-to-tip size in meters.
  final double span;

  static final Map<DroneKind, DroneModel> _cache = {};

  static DroneModel of(DroneKind kind) => _cache.putIfAbsent(kind, () {
        switch (kind) {
          case DroneKind.sparrow:
            return _sparrow();
          case DroneKind.kestrel:
            return _kestrel();
          case DroneKind.condor:
            return _condor();
        }
      });

  void addTo(Renderer3D r, Xf world, RotorState state,
      {double opacity = 1, int tint = 0, double lightBoost = 0}) {
    r.add(body, world, opacity: opacity, tint: tint, lightBoost: lightBoost);
    for (var i = 0; i < rotors.length; i++) {
      final s = i < state.count ? state.speed[i] : 0.0;
      final a = i < state.count ? state.angle[i] : 0.0;
      final p = rotors[i];
      final at = world * Xf.translate(p.x, p.y, p.z);
      final bladeOpacity = (1 - 0.82 * smoothstep(0.22, 0.85, s)) * opacity;
      r.add(blade, at * Xf.rotY(a),
          layer: bladeOpacity < 0.99 ? Layer.glass : Layer.object,
          opacity: bladeOpacity,
          tint: tint);
      if (s > 0.12) {
        // A second ghost blade sells the motion blur.
        r.add(blade, at * Xf.rotY(a + 1.1),
            layer: Layer.glass, opacity: 0.26 * smoothstep(0.12, 0.6, s) * opacity, tint: tint);
        r.add(blur, at,
            layer: Layer.glass, opacity: 0.46 * smoothstep(0.15, 0.9, s) * opacity, tint: tint);
      }
    }
  }

  // ---------------------------------------------------------------- helpers

  static void _beam(MeshBuilder b, V3 from, V3 to, double w, double t, int color) {
    final l = (to - from).length;
    b.transform = Xf.alongY(from, to);
    b.box(V3(-w / 2, 0, -t / 2), V3(w / 2, l, t / 2), color);
    b.transform = null;
  }

  static void _gear(MeshBuilder b,
      {required double x, required double z, required double top, required int color, double inset = 0.6}) {
    for (final sx in [-1.0, 1.0]) {
      b.box(V3(sx * x - 0.026, 0, -z), V3(sx * x + 0.026, 0.05, z), color);
      for (final sz in [-1.0, 1.0]) {
        _beam(b, V3(sx * x, 0.04, sz * z * 0.5), V3(sx * x * inset, top, sz * z * 0.32), 0.045, 0.045,
            color);
      }
    }
  }

  static Mesh _blade(double r, int color, {double width = 0.05}) {
    final b = MeshBuilder();
    // Two tapered blades.
    for (final s in [-1.0, 1.0]) {
      final tip = s * r, root = s * 0.03;
      b.quad(V3(root, 0.006, -width / 2), V3(root, 0.006, width / 2), V3(tip, 0.006, width * 0.28),
          V3(tip, 0.006, -width * 0.36), color);
      b.quad(V3(root, -0.004, -width / 2), V3(tip, -0.004, -width * 0.36), V3(tip, -0.004, width * 0.28),
          V3(root, -0.004, width / 2), color);
    }
    b.cylinder(const V3(0, -0.01, 0), 0.026, 0.03, color, seg: 8);
    return b.build(doubleSided: true);
  }

  static Mesh _blur(double r) {
    final b = MeshBuilder();
    const c = 0xFFA6ADB3;
    b.disc(V3.zero, r, withAlpha(c, 0.32), seg: 28, edge: withAlpha(c, 0.62));
    b.ring(V3.zero, r * 0.92, r, withAlpha(0xFF8C939A, 0.7), seg: 28);
    return b.build(doubleSided: true, unlit: true);
  }

  static List<V3> _ring(int n, double r, double y, double phase) => [
        for (var i = 0; i < n; i++)
          V3(r * math.cos(phase + 2 * math.pi * i / n), y, r * math.sin(phase + 2 * math.pi * i / n)),
      ];

  // ----------------------------------------------------------------- Condor

  static DroneModel _condor() {
    const black = 0xFF24272B, arm = 0xFF1C1F22, yellow = 0xFFF2C230, yellowTop = 0xFFF7CF45;
    const blue = 0xFF4A6DB0, motor = 0xFF2B2F35;
    final b = MeshBuilder();
    _gear(b, x: 0.38, z: 0.46, top: 0.37, color: arm, inset: 0.62);
    b.box(const V3(-0.17, 0.27, -0.25), const V3(0.17, 0.37, 0.25), 0xFF33373D);
    b.sphere(const V3(0, 0.25, -0.27), 0.075, 0xFF3A3F45, bottom: 0xFF1E2125, seg: 10, rings: 6);
    b.cylinder(const V3(0, 0.36, 0), 0.37, 0.14, black,
        seg: 8, smooth: false, top: black, bottom: 0xFF1E2125, phase: math.pi / 8);
    b.cylinder(const V3(0, 0.5, 0), 0.35, 0.075, yellow,
        seg: 8, rTop: 0.3, smooth: false, caps: false, phase: math.pi / 8);
    b.cylinder(const V3(0, 0.575, 0), 0.3, 0.09, yellow,
        seg: 8, rTop: 0.19, smooth: false, top: yellowTop, phase: math.pi / 8);
    b.ring(const V3(0, 0.6655, 0), 0.105, 0.13, 0xFFC7961C, seg: 16);
    final rotors = _ring(8, 0.98, 0.595, math.pi / 8);
    for (final p in rotors) {
      final dir = V3(p.x, 0, p.z).normalized();
      _beam(b, dir * 0.28 + const V3(0, 0.46, 0), dir * 0.96 + const V3(0, 0.46, 0), 0.052, 0.045, arm);
      b.cylinder(V3(p.x, 0.4, p.z), 0.078, 0.075, blue, seg: 10, bottom: blue);
      b.cylinder(V3(p.x, 0.475, p.z), 0.072, 0.085, motor, seg: 10, top: 0xFF3B4047);
      b.cylinder(V3(p.x, 0.56, p.z), 0.022, 0.03, 0xFF1A1C1F, seg: 6);
    }
    return DroneModel._(b.build(), _blade(0.34, 0xFF1D1F22), _blur(0.34), rotors, 2.6);
  }

  // ---------------------------------------------------------------- Kestrel

  static DroneModel _kestrel() {
    const dark = 0xFF2C2F33, arm = 0xFF23262A, orange = 0xFFE8823A, motor = 0xFF2B2E33;
    final b = MeshBuilder();
    _gear(b, x: 0.3, z: 0.4, top: 0.35, color: 0xFF1D2023, inset: 0.6);
    b.boxC(const V3(0, 0.27, -0.22), const V3(0.16, 0.11, 0.15), 0xFF2E3236);
    b.sphere(const V3(0, 0.26, -0.31), 0.055, 0xFF1B1E21, seg: 10, rings: 6);
    b.cylinder(const V3(0, 0.33, 0), 0.33, 0.21, dark,
        seg: 6, smooth: false, top: 0xFF34383D, bottom: 0xFF1F2225, phase: math.pi / 6);
    b.cylinder(const V3(0, 0.47, 0), 0.338, 0.032, orange,
        seg: 6, smooth: false, caps: false, phase: math.pi / 6);
    b.cylinder(const V3(0, 0.54, 0), 0.25, 0.055, 0xFF303438,
        seg: 6, rTop: 0.2, smooth: false, top: 0xFF383C41, phase: math.pi / 6);
    b.boxC(const V3(0, 0.598, -0.06), const V3(0.12, 0.008, 0.05), orange);
    final rotors = _ring(6, 0.82, 0.555, 0);
    for (final p in rotors) {
      final dir = V3(p.x, 0, p.z).normalized();
      _beam(b, dir * 0.26 + const V3(0, 0.45, 0), dir * 0.8 + const V3(0, 0.45, 0), 0.05, 0.045, arm);
      b.cylinder(V3(p.x, 0.4, p.z), 0.07, 0.11, motor, seg: 10, top: 0xFF3A3E44, bottom: motor);
      b.cylinder(V3(p.x, 0.445, p.z), 0.075, 0.026, orange, seg: 10, caps: false);
      b.cylinder(V3(p.x, 0.51, p.z), 0.02, 0.03, 0xFF1A1C1F, seg: 6);
    }
    return DroneModel._(b.build(), _blade(0.3, 0xFF2A2B2D), _blur(0.3), rotors, 2.2);
  }

  // ---------------------------------------------------------------- Sparrow

  static DroneModel _sparrow() {
    const white = 0xFFF4F5F2, shell = 0xFFBCC2C5, arm = 0xFF3A3F44, motor = 0xFF2E3236;
    final b = MeshBuilder();
    _gear(b, x: 0.25, z: 0.3, top: 0.38, color: 0xFF1D2023, inset: 0.55);
    b.ellipsoid(const V3(0, 0.4, 0), 0.2, 0.09, 0.25, shell, bottom: 0xFF9DA4A8, seg: 14, rings: 7);
    b.ellipsoid(const V3(0, 0.48, 0), 0.24, 0.165, 0.3, white, bottom: 0xFFD8DCD9, seg: 16, rings: 8);
    b.boxC(const V3(0, 0.335, -0.2), const V3(0.07, 0.05, 0.06), 0xFF2E3236);
    b.sphere(const V3(0, 0.3, -0.22), 0.058, 0xFF30353A, bottom: 0xFF1B1E21, seg: 10, rings: 6);
    final rotors = _ring(4, 0.58, 0.525, math.pi / 4);
    for (final p in rotors) {
      final dir = V3(p.x, 0, p.z).normalized();
      _beam(b, dir * 0.16 + const V3(0, 0.47, 0), dir * 0.56 + const V3(0, 0.47, 0), 0.045, 0.04, arm);
      b.cylinder(V3(p.x, 0.42, p.z), 0.055, 0.085, motor, seg: 10, top: 0xFF3C4147, bottom: motor);
      b.cylinder(V3(p.x, 0.452, p.z), 0.058, 0.02, 0xFFB5603E, seg: 10, caps: false);
      b.cylinder(V3(p.x, 0.5, p.z), 0.018, 0.03, 0xFF1A1C1F, seg: 6);
    }
    final glow = MeshBuilder();
    glow.ring(const V3(0, 0.6475, 0), 0.075, 0.108, 0xFF2CC0A6, seg: 24);
    glow.disc(const V3(0, 0.6465, 0), 0.075, 0xFFF4F5F2, seg: 16);
    final body = MeshBuilder()
      ..addMesh(b.build())
      ..addMesh(glow.build());
    return DroneModel._(body.build(), _blade(0.3, 0xFFCDD1D4, width: 0.045), _blur(0.3), rotors, 1.8);
  }
}
