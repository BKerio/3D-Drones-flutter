import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../core/render3d/math3d.dart';
import '../../core/render3d/mesh.dart';
import '../../core/render3d/renderer.dart';
import 'drone_catalog.dart';
import 'drone_models.dart';

/// Runs a ticker and repaints a 3D scene every frame.
abstract class TickingSceneState<T extends StatefulWidget> extends State<T> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> clock = ValueNotifier(0);
  final Renderer3D renderer = Renderer3D();
  Duration _last = Duration.zero;

  void onTick(double dt) {}

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((e) {
      final dt = ((e - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
      _last = e;
      onTick(dt);
      clock.value += dt;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    clock.dispose();
    super.dispose();
  }
}

const _studio = Light3D(sunDir: V3(-0.45, 0.85, 0.55), ambient: 0.8, diffuse: 0.3, hemi: 0.28);

// Bodies go in the ground layer and their flat markings in the decal layer,
// so coplanar rings never fight with the surface under them.
final Mesh _pedestal = (MeshBuilder()
      ..cylinder(V3.zero, 1.25, 0.17, 0xFFD8D4CB, seg: 56, sideTop: 0xFFECE9E2, top: 0xFFFBFAF5))
    .build();

final Mesh _pedestalMarks = (MeshBuilder()
      ..ring(const V3(0, 0.1712, 0), 1.1, 1.17, 0xFFF0EDE6, seg: 56)
      ..ring(const V3(0, 0.1715, 0), 1.17, 1.235, 0xFFFFFFFC, seg: 56))
    .build();

final Mesh _softShadow = (MeshBuilder()
      ..disc(V3.zero, 1, withAlpha(0xFF6B6558, 0.16), seg: 24, edge: withAlpha(0xFF6B6558, 0.0)))
    .build(unlit: true);

// ---------------------------------------------------------------- showcase

/// The selected drone hovering over a white turntable.
class DroneShowcase extends StatefulWidget {
  const DroneShowcase({super.key, required this.spec});

  final DroneSpec spec;

  @override
  State<DroneShowcase> createState() => _DroneShowcaseState();
}

class _DroneShowcaseState extends TickingSceneState<DroneShowcase> {
  DroneSpec? _prev;
  double _mix = 1;
  final Map<DroneKind, RotorState> _rotors = {};

  RotorState _rotorsFor(DroneSpec s) => _rotors.putIfAbsent(s.kind, () => RotorState(s.rotors)..snapAll(0.55));

  @override
  void didUpdateWidget(DroneShowcase old) {
    super.didUpdateWidget(old);
    if (old.spec.kind != widget.spec.kind) {
      _prev = old.spec;
      _mix = 0;
    }
  }

  @override
  void onTick(double dt) {
    if (_mix < 1) _mix = math.min(1, _mix + dt / 0.42);
    for (final r in _rotors.values) {
      r.update(dt);
    }
  }

  static double scaleOf(DroneKind k) => switch (k) {
        DroneKind.sparrow => 1.22,
        DroneKind.kestrel => 1.04,
        DroneKind.condor => 0.88,
      };

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.infinite,
      painter: _ShowcasePainter(this),
    );
  }
}

class _ShowcasePainter extends CustomPainter {
  _ShowcasePainter(this.s) : super(repaint: s.clock);

  final _DroneShowcaseState s;

  @override
  void paint(Canvas canvas, Size size) {
    final t = s.clock.value;
    final spec = s.widget.spec;
    // Camera in front of the drone, a little to the right, looking down ~25 degrees.
    const elev = 25 * math.pi / 180, az = 0.42, dist = 9.2;
    const target = V3(0, 0.98, 0);
    final eye = target + V3(math.sin(az) * math.cos(elev), math.sin(elev), -math.cos(az) * math.cos(elev)) * dist;
    final cam = Camera3D(eye: eye, target: target, fovY: 26 * math.pi / 180);
    final r = s.renderer..begin(cam, size.width, size.height, _studio);

    // Accent glow behind the drone + soft floor shadow under the pedestal.
    final dronePt = r.project(const V3(0, 1.45, 0));
    final accent = Color.lerp(s._prev?.accent ?? spec.accent, spec.accent, s._mix)!;
    if (dronePt != null) {
      canvas.drawCircle(
        dronePt,
        size.width * 0.55,
        Paint()
          ..shader = RadialGradient(colors: [
            accent.withValues(alpha: 0.16),
            accent.withValues(alpha: 0.0),
          ]).createShader(Rect.fromCircle(center: dronePt, radius: size.width * 0.55)),
      );
    }
    final floor = r.project(const V3(0, -0.02, 0));
    final edge = r.project(const V3(1.25, -0.02, 0));
    if (floor != null && edge != null) {
      final w = (edge - floor).distance * 2.3;
      canvas.drawOval(
        Rect.fromCenter(center: floor + const Offset(0, 8), width: w, height: w * 0.34),
        Paint()
          ..color = const Color(0x33645E50)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
      );
    }

    r.add(_pedestal, Xf.identity(), layer: Layer.ground);
    r.add(_pedestalMarks, Xf.identity(), layer: Layer.decal);
    void drone(DroneSpec d, double k, bool incoming) {
      if (k <= 0.01) return;
      final sc = _DroneShowcaseState.scaleOf(d.kind) * (incoming ? 0.92 + 0.08 * k : 1 - 0.06 * (1 - k));
      final bob = math.sin(t * 1.7) * 0.035;
      final y = 0.62 + bob + (incoming ? (1 - k) * 0.12 : 0);
      final yaw = 0.55 + math.sin(t * 0.45) * 0.32;
      final world = Xf.pose(V3(0, y, 0), yaw: yaw, pitch: math.sin(t * 0.9) * 0.025, roll: math.sin(t * 0.7) * 0.03, scale: sc);
      DroneModel.of(d.kind).addTo(r, world, s._rotorsFor(d), opacity: k);
      r.add(_softShadow, Xf.pose(const V3(0.05, 0.176, 0.05), scale: 0.72 * sc * 1.1), layer: Layer.shadow, opacity: k);
    }

    if (s._prev != null && s._mix < 1) drone(s._prev!, 1 - easeInOut(s._mix), false);
    drone(spec, s._prev == null ? 1 : easeInOut(s._mix), true);
    r.flush(canvas);
  }

  @override
  bool shouldRepaint(_ShowcasePainter old) => true;
}

// --------------------------------------------------------------- pad stage

/// The pad mesh is modelled at r = 1.66 and drawn larger so the drone
/// covers about 60% of it, as in the original.
const _padScale = 1.22;

final Mesh _landingPad = (MeshBuilder()
      ..cylinder(V3.zero, 1.66, 0.13, 0xFF34383D, seg: 64, sideTop: 0xFF42464C, top: 0xFF4A4F55))
    .build();

final Mesh _landingPadMarks = () {
  final b = MeshBuilder();
  b.ring(const V3(0, 0.1312, 0), 1.46, 1.64, 0xFFF2C230, seg: 64);
  b.ring(const V3(0, 0.1312, 0), 1.03, 1.12, 0xFFE9EAE7, seg: 56);
  const w = 0xFFE4E5E1;
  b.rectY(-0.42, -0.5, -0.24, 0.5, 0.1315, w);
  b.rectY(0.24, -0.5, 0.42, 0.5, 0.1315, w);
  b.rectY(-0.24, -0.08, 0.24, 0.08, 0.1315, w);
  return b.build();
}();

/// The chosen drone parked on a landing pad (pre-flight check).
class PadStage extends StatefulWidget {
  const PadStage({super.key, required this.spec, required this.rotors, this.launch = 0});

  final DroneSpec spec;

  /// Target rotor speeds, driven by the checks.
  final List<double> rotors;

  /// 0..1 while taking off from this screen.
  final double launch;

  @override
  State<PadStage> createState() => _PadStageState();
}

class _PadStageState extends TickingSceneState<PadStage> {
  late final RotorState _state = RotorState(widget.spec.rotors);

  @override
  void onTick(double dt) {
    for (var i = 0; i < _state.count; i++) {
      _state.target[i] = i < widget.rotors.length ? widget.rotors[i] : 0;
    }
    _state.update(dt, rate: 4);
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _PadPainter(this));
}

class _PadPainter extends CustomPainter {
  _PadPainter(this.s) : super(repaint: s.clock);

  final _PadStageState s;

  @override
  void paint(Canvas canvas, Size size) {
    final t = s.clock.value;
    final launch = s.widget.launch;
    const elev = 36 * math.pi / 180, dist = 11.3;
    final az = 0.38 + launch * 0.9;
    const target = V3(0, 0.42, 0);
    final eye = target + V3(math.sin(az) * math.cos(elev), math.sin(elev), -math.cos(az) * math.cos(elev)) * dist;
    final cam = Camera3D(eye: eye, target: target, fovY: 27 * math.pi / 180);
    final r = s.renderer..begin(cam, size.width, size.height, _studio);

    final floor = r.project(const V3(0, -0.02, 0));
    final edge = r.project(const V3(_padScale * 1.66, -0.02, 0));
    if (floor != null && edge != null) {
      final w = (edge - floor).distance * 2.25;
      canvas.drawOval(
        Rect.fromCenter(center: floor + const Offset(0, 10), width: w, height: w * 0.42),
        Paint()
          ..color = const Color(0x2E3B4A36)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }
    final padXf = Xf.rotY(t * 0.05) * Xf.scale(_padScale);
    r.add(_landingPad, padXf, layer: Layer.ground);
    r.add(_landingPadMarks, padXf, layer: Layer.decal);
    final lift = easeInOut(launch) * 0.9;
    const top = 0.131 * _padScale;
    final world = Xf.pose(V3(0, top + lift, 0), yaw: 0.25 + t * 0.05, scale: 1.0);
    DroneModel.of(s.widget.spec.kind).addTo(r, world, s._state);
    r.add(_softShadow, Xf.pose(const V3(0, top + 0.004, 0), scale: 1.0 - lift * 0.3),
        layer: Layer.shadow, opacity: 1 - lift * 0.5);
    r.flush(canvas);
  }

  @override
  bool shouldRepaint(_PadPainter old) => true;
}
