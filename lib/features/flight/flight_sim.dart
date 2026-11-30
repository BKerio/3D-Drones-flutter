import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../core/render3d/math3d.dart';
import '../drones/drone_catalog.dart';
import '../drones/drone_models.dart';
import 'farm_layout.dart';
import 'flight_models.dart';

/// Polyline path with arc-length lookup.
class PathTrack {
  PathTrack(this.points) : _cum = List.filled(points.length, 0) {
    for (var i = 1; i < points.length; i++) {
      _cum[i] = _cum[i - 1] + (points[i] - points[i - 1]).length;
    }
  }

  final List<V3> points;
  final List<double> _cum;

  double get length => _cum.isEmpty ? 0 : _cum.last;

  int _seg(double s) {
    var lo = 0, hi = points.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (_cum[mid] <= s) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  V3 at(double s) {
    if (points.length == 1) return points.first;
    s = s.clamp(0, length);
    final i = _seg(s);
    final l = _cum[i + 1] - _cum[i];
    final t = l < 1e-9 ? 0.0 : (s - _cum[i]) / l;
    return V3.lerp(points[i], points[i + 1], t);
  }

  V3 tangent(double s) {
    final a = at(math.max(0, s - 0.8)), b = at(math.min(length, s + 0.8));
    final d = b - a;
    return d.lengthXZ < 1e-6 ? const V3(0, 0, -1) : d;
  }

  /// Catmull-Rom smoothing through control points.
  static List<V3> smooth(List<V3> c, {int samples = 12}) {
    final out = <V3>[];
    for (var i = 0; i < c.length - 1; i++) {
      final p0 = c[math.max(0, i - 1)], p1 = c[i], p2 = c[i + 1], p3 = c[math.min(c.length - 1, i + 2)];
      for (var k = 0; k < samples; k++) {
        final t = k / samples, t2 = t * t, t3 = t2 * t;
        double comp(double a, double b, double cc, double d) =>
            0.5 * (2 * b + (-a + cc) * t + (2 * a - 5 * b + 4 * cc - d) * t2 + (-a + 3 * b - 3 * cc + d) * t3);
        out.add(V3(comp(p0.x, p1.x, p2.x, p3.x), comp(p0.y, p1.y, p2.y, p3.y), comp(p0.z, p1.z, p2.z, p3.z)));
      }
    }
    out.add(c.last);
    return out;
  }
}

/// Trapezoidal speed profile over normalized time u in 0..1.
class MotionProfile {
  const MotionProfile({this.accel = 0.15, this.decel = 0.15, this.v0 = 0, this.v1 = 0});

  final double accel, decel, v0, v1;

  double get _total => accel * (v0 + 1) / 2 + (1 - accel - decel) + decel * (1 + v1) / 2;

  /// Speed as a fraction of cruise.
  double velocity(double u) {
    u = clamp01(u);
    if (u < accel) return v0 + (1 - v0) * u / accel;
    if (u > 1 - decel) return 1 - (1 - v1) * (u - (1 - decel)) / decel;
    return 1;
  }

  double _area(double u) {
    final a = accel, d = decel;
    if (u <= a) return v0 * u + (1 - v0) * u * u / (2 * a);
    final aa = v0 * a + (1 - v0) * a / 2;
    if (u <= 1 - d) return aa + (u - a);
    final w = u - (1 - d);
    return aa + (1 - d - a) + w - (1 - v1) * w * w / (2 * d);
  }

  /// Distance covered as a fraction of the path.
  double distance(double u) => _area(clamp01(u)) / _total;

  /// Cruise speed (path units per second) for a path of [length] in [duration].
  double cruise(double length, double duration) => length / (_total * duration);
}

enum _StepKind { path, hold, vertical }

class _Step {
  _Step.path(this.track, this.duration, this.profile, {this.lookAt, this.faceYaw, this.label})
      : kind = _StepKind.path,
        at = V3.zero,
        spray = null,
        y0 = 0,
        y1 = 0,
        easeOut = false;

  _Step.hold(this.at, this.duration, {this.spray})
      : kind = _StepKind.hold,
        track = null,
        profile = const MotionProfile(),
        lookAt = null,
        faceYaw = null,
        label = null,
        y0 = 0,
        y1 = 0,
        easeOut = false;

  _Step.vertical(this.at, this.y0, this.y1, this.duration, {this.label, this.easeOut = false})
      : kind = _StepKind.vertical,
        track = null,
        profile = const MotionProfile(),
        spray = null,
        lookAt = null,
        faceYaw = null;

  final _StepKind kind;
  final PathTrack? track;
  final double duration;
  final MotionProfile profile;
  final V3 at;
  final double y0, y1;
  final Finding? spray;
  final V3? lookAt;
  final double? faceYaw;
  final String? label;
  final bool easeOut;
}

/// The whole flight: autopilot mission, manual flying, spraying, landing,
/// telemetry and events, on one county farm.
class FlightSim extends ChangeNotifier {
  FlightSim({required this.spec, required this.startBattery, FarmProfile? profile})
      : profile = profile ?? FarmProfile.current,
        model = DroneModel.of(spec.kind),
        rotors = RotorState(spec.rotors),
        battery = startBattery,
        tank = spec.tankLitres,
        pos = V3(FarmLayout.pad.dx, 0, FarmLayout.pad.dy) {
    yaw = V3.yawOf(1, 0);
    _camYaw = yaw;
    _hidden = _makeFindings();
    _lastField = this.profile.fields.first.name;
    _enter(FlightPhase.takeoff);
  }

  final DroneSpec spec;
  final FarmProfile profile;
  final DroneModel model;
  final RotorState rotors;
  final double startBattery;

  // ---------------------------------------------------------------- state
  double time = 0;
  FlightPhase phase = FlightPhase.takeoff;
  double phaseTime = 0;
  double _phaseDuration = 1;
  List<_Step> _steps = [];

  double speedMul = 1;
  V3 pos;
  double yaw = 0, pitch = 0, roll = 0;
  double _yawRate = 0;
  V3 _vel = V3.zero;
  double displayKmh = 0;
  double battery;
  int gps = 17;
  double _gpsTimer = 0;
  double distance = 0;
  double maxHeight = 0;
  String? field;
  bool hintVisible = false;
  bool _hintShown = false;
  FlightToast? toast;
  double _toastUntil = 0;
  int _toastId = 0;
  bool manual = false;
  bool finished = false;
  double _landedAt = -1;
  double sprayAmount = 0;
  double scanBeam = 0;
  double tint = 0;
  double landingGlow = 0;

  /// Height the final descent starts from (for the landing guide).
  double landingFrom = 16;
  bool _landNowUsed = false;

  late final List<Finding> _hidden;
  final List<Finding> findings = [];
  final List<Offset> trail = [];
  final List<List<Offset>> swath = [];
  int swathVersion = 0;
  int findingsVersion = 0;

  // Spray system.
  SprayMix mix = SprayMix.pest;
  bool sprayOn = false;
  double tank;
  double sprayedM2 = 0;
  final List<List<Offset>> sprayStrips = [];
  int sprayVersion = 0;
  bool _tooHighWarned = false;
  static const sprayMaxHeight = 12.0;

  // Manual control.
  Offset leftStick = Offset.zero; // x: yaw, y: climb (up = positive)
  Offset rightStick = Offset.zero; // x: strafe, y: forward
  V3 _manualVel = V3.zero;
  V3 _offset = V3.zero;
  double _offsetYaw = 0;

  // Camera / view.
  ViewMode view = ViewMode.follow;
  double followZoom = 1;
  double fpvZoom = 1;
  double mapZoom = 1;
  double orbitYaw = 0;
  double orbitPitch = 0;
  double _lastOrbit = -10;
  bool userOrbited = false;
  V3? camEye;
  V3? camTarget;
  double _camYaw = 0;

  static const swathWidth = 7.7;

  // ------------------------------------------------------------- derived
  double get height => pos.y;
  V3 get vel => _vel;

  int get pests => findings.where((f) => f.type == FindingType.pest).length;
  int get unhealthy => findings.where((f) => f.type == FindingType.unhealthy).length;
  int get water => findings.where((f) => f.type == FindingType.water).length;

  bool get showBadges => phase.index >= FlightPhase.scan.index || findings.isNotEmpty;
  bool get canFlyMyself =>
      !finished && phase != FlightPhase.takeoff && phase != FlightPhase.landing && phase != FlightPhase.landed;
  bool get canLand => !finished && pos.y > 1.5 && phase != FlightPhase.landing && phase != FlightPhase.landed;
  bool get airborne => pos.y > 0.05 || (phase == FlightPhase.takeoff && phaseTime > 0.4);

  double get phaseProgress {
    if (phase == FlightPhase.takeoff) return clamp01(pos.y / FarmLayout.cruiseAltitude);
    if (phase == FlightPhase.landed) return 1;
    return clamp01(phaseTime / _phaseDuration);
  }

  int get phaseIndex => phase == FlightPhase.landed ? missionPhases.length - 1 : missionPhases.indexOf(phase);

  String get phaseTitle => switch (phase) {
        FlightPhase.takeoff => 'Takeoff',
        FlightPhase.explore => 'Farm exploration',
        FlightPhase.scan => 'Crop scanning',
        FlightPhase.spray => 'Spot spraying',
        FlightPhase.water => 'Water check',
        FlightPhase.returnHome => 'Returning home',
        FlightPhase.landing => 'Landing on the helipad',
        FlightPhase.landed => 'Landed',
      };

  /// Current landing stage: approach, align, descend or touchdown.
  String? get landingStage => phase == FlightPhase.landing ? _currentStep?.label : null;

  V3 get padCenter => V3(FarmLayout.pad.dx, 0, FarmLayout.pad.dy);

  double get padOffset => (pos - padCenter.withY(pos.y)).lengthXZ;

  String get phaseSubtitle {
    if (manual) return 'Paused · you have the sticks';
    final pct = (phaseProgress * 100).round();
    switch (phase) {
      case FlightPhase.takeoff:
        return 'Climbing · ${pos.y.round()} m';
      case FlightPhase.explore:
        return 'Flying over ${profile.farmName}';
      case FlightPhase.scan:
        return '${field ?? _lastField} · $pct% of farm';
      case FlightPhase.spray:
        final targets = [for (final s in _steps) if (s.spray != null) s.spray!];
        final next = _nextSprayTarget();
        final k = next == null ? targets.length : targets.indexOf(next) + 1;
        return 'Treating ${math.max(1, k)} of ${math.max(1, targets.length)} hotspots';
      case FlightPhase.water:
        return 'Checking ${profile.waterName}';
      case FlightPhase.returnHome:
        return '${padOffset.round()} m to the helipad';
      case FlightPhase.landing:
        final h = pos.y.toStringAsFixed(pos.y < 10 ? 1 : 0);
        return switch (landingStage) {
          'approach' => 'Flying back · ${padOffset.round()} m to the H',
          'align' => 'Lining up over the H',
          'descend' => 'Descending slowly · $h m',
          _ => 'Touching down · $h m',
        };
      case FlightPhase.landed:
        return 'On the helipad · rotors stopping';
    }
  }

  late String _lastField;

  double get scanPct =>
      phase.index > FlightPhase.scan.index && !_landNowUsed ? 100 : (phase == FlightPhase.scan ? phaseProgress * 100 : _scanDone);
  double _scanDone = 0;

  Duration get flightTime => Duration(milliseconds: (time * 1000).round());

  // ------------------------------------------------------------ spraying

  bool get _autoSpraying => !manual && phase == FlightPhase.spray && _currentStep?.spray != null;

  bool get sprayTooHigh => pos.y > sprayMaxHeight + 0.5;

  /// True while liquid is actually leaving the nozzles.
  bool get spraying =>
      (sprayOn || _autoSpraying) &&
      tank > 0 &&
      pos.y > 1.0 &&
      !sprayTooHigh &&
      phase != FlightPhase.landing &&
      phase != FlightPhase.landed &&
      phase != FlightPhase.takeoff;

  SprayMix get activeMix => _autoSpraying ? SprayMix.pest : mix;

  double get sprayedAcres => sprayedM2 / 4046.86;

  double get litresUsed => spec.tankLitres - tank;

  bool get canSpray => phase != FlightPhase.takeoff && phase != FlightPhase.landing && phase != FlightPhase.landed && tank > 0;

  String get sprayStatus {
    if (tank <= 0) return 'Tank empty';
    if (phase == FlightPhase.landing || phase == FlightPhase.landed) return 'Sprayer off for landing';
    if (phase == FlightPhase.takeoff) return 'Ready after takeoff';
    if (_autoSpraying) return 'Auto-pilot spraying';
    if (sprayOn && sprayTooHigh) return 'Too high · fly under ${sprayMaxHeight.round()} m';
    if (sprayOn) return 'Spraying · ${mix.label}';
    return 'Sprayer ready';
  }

  void toggleSpray() {
    if (!sprayOn && !canSpray) return;
    sprayOn = !sprayOn;
    if (sprayOn) {
      _tooHighWarned = false;
      _toast(
          sprayTooHigh ? 'Fly lower to spray' : 'Spraying',
          sprayTooHigh
              ? 'Nozzles start under ${sprayMaxHeight.round()} m to avoid drift'
              : '${mix.label} · ${spec.sprayWidth} m swath',
          ToastKind.spray);
    } else {
      _toast('Sprayer off', '${litresUsed.toStringAsFixed(1)} L used so far', ToastKind.spray);
    }
    notifyListeners();
  }

  void setMix(SprayMix m) {
    mix = m;
    notifyListeners();
  }

  // ------------------------------------------------------------- controls

  void cycleSpeed() {
    speedMul = speedMul >= 4 ? 1 : speedMul * 2;
    notifyListeners();
  }

  void setView(ViewMode v) {
    view = v;
    notifyListeners();
  }

  void zoomIn() => _zoom(0.8);
  void zoomOut() => _zoom(1.25);

  void _zoom(double k) {
    switch (view) {
      case ViewMode.follow:
      case ViewMode.spray:
        followZoom = (followZoom * k).clamp(0.45, 2.6);
      case ViewMode.camera:
        fpvZoom = (fpvZoom / k).clamp(1.0, 4.0);
        fpvZoom = (fpvZoom * 2).roundToDouble() / 2;
      case ViewMode.map:
        mapZoom = (mapZoom / k).clamp(0.6, 3.0);
    }
    notifyListeners();
  }

  void pinch(double scale) {
    if (view == ViewMode.camera) {
      fpvZoom = (fpvZoom * scale).clamp(1.0, 4.0);
    } else if (view == ViewMode.map) {
      mapZoom = (mapZoom * scale).clamp(0.6, 3.0);
    } else {
      followZoom = (followZoom / scale).clamp(0.45, 2.6);
    }
    _lastOrbit = time;
  }

  void orbit(double dx, double dy) {
    if (view != ViewMode.follow && view != ViewMode.spray) return;
    orbitYaw -= dx * 0.008;
    orbitPitch = (orbitPitch + dy * 0.006).clamp(-0.35, 0.9);
    _lastOrbit = time;
    userOrbited = true;
    hintVisible = false;
  }

  void takeControls() {
    if (!canFlyMyself || manual) return;
    manual = true;
    _manualVel = _vel;
    _toast('You have the sticks', 'Left stick climbs and turns · right stick moves', ToastKind.sparkle);
    notifyListeners();
  }

  void resumeAutopilot() {
    if (!manual) return;
    manual = false;
    leftStick = Offset.zero;
    rightStick = Offset.zero;
    final auto = _autoPose();
    _offset = pos - auto.$1;
    _offsetYaw = wrapAngle(yaw - auto.$2);
    _toast('Auto-pilot is back', 'Rejoining the route', ToastKind.ok);
    notifyListeners();
  }

  /// Flies back to the helipad and lands on the H, slowly.
  void landNow() {
    if (!canLand) return;
    manual = false;
    sprayOn = false;
    leftStick = Offset.zero;
    rightStick = Offset.zero;
    _offset = V3.zero;
    _offsetYaw = 0;
    _landNowUsed = true;
    if (phase == FlightPhase.scan) _scanDone = phaseProgress * 100;
    _enter(FlightPhase.landing);
    _toast('Heading to the helipad', 'The drone will line up and land slowly on the H', ToastKind.land);
    notifyListeners();
  }

  FlightReport report() => FlightReport(
        spec: spec,
        profile: profile,
        seconds: time,
        distanceM: distance,
        batteryStart: startBattery,
        batteryEnd: battery,
        findings: List.of(findings),
        scannedPct: scanPct,
        maxHeight: maxHeight,
        trail: List.of(trail),
        completed: _completedMission,
        sprayedAcres: sprayedAcres,
        litresUsed: litresUsed,
      );

  bool _completedMission = false;

  // -------------------------------------------------------------- mission

  List<Finding> _makeFindings() {
    final s = profile.findings;
    final f = profile.fields;
    Finding make(int i, FindingType type, FarmField field, Offset c, Size size) => Finding(
          type: type,
          name: s[i].name,
          field: field.name,
          center: c,
          size: size,
          advice: s[i].advice,
          fungicide: s[i].fungicide,
        );
    return [
      make(0, FindingType.pest, f[0], const Offset(-5.5, -23.6), const Size(6.6, 6.6)),
      make(1, FindingType.unhealthy, f[0], const Offset(-20, -14.5), const Size(9, 6.4)),
      make(2, FindingType.water, f[1], const Offset(22, -9.2), const Size(8, 5.6)),
      make(3, FindingType.pest, f[3], const Offset(17, 15.5), const Size(6, 6)),
      make(4, FindingType.unhealthy, f[2], const Offset(-24, 17.5), const Size(7.5, 5.4)),
    ];
  }

  static List<V3> _explorePath() => PathTrack.smooth(const [
        V3(-55, 18, 0),
        V3(-44, 18, 0),
        V3(-22, 18, 0.5),
        V3(-6, 17.6, -1.5),
        V3(0, 17, -12),
        V3(-1, 16.2, -27),
        V3(-10, 15, -33.5),
        V3(-24, 13.5, -33),
        V3(-37, 12.4, -28.5),
        V3(-37.5, 12, -23),
        V3(-33, 12, -22.2),
      ], samples: 14);

  static List<V3> _scanPath() {
    const y = FarmLayout.scanAltitude;
    const lanes = [-22.2, -14.5, -6.8];
    final pts = <V3>[];
    void uTurn(double x, double zFrom, double zTo, bool east) {
      final cz = (zFrom + zTo) / 2, r = (zTo - zFrom).abs() / 2;
      final s = zTo > zFrom ? 1 : -1;
      for (var k = 1; k < 12; k++) {
        final a = math.pi * k / 12;
        pts.add(V3(x + (east ? 1 : -1) * math.sin(a) * r * 0.9, y, cz - s * math.cos(a) * r));
      }
    }

    void lane(double z, double x0, double x1) {
      pts
        ..add(V3(x0, y, z))
        ..add(V3(x1, y, z));
    }

    // NW field: E, W, E.
    lane(lanes[0], -33, -3);
    uTurn(-3, lanes[0], lanes[1], true);
    lane(lanes[1], -3, -33);
    uTurn(-33, lanes[1], lanes[2], false);
    lane(lanes[2], -33, -3);
    // NE field bottom to top: E, W, E.
    lane(lanes[2], 3, 33);
    uTurn(33, lanes[2], lanes[1], true);
    lane(lanes[1], 33, 3);
    uTurn(3, lanes[1], lanes[0], false);
    lane(lanes[0], 3, 33);
    // SE field top to bottom: W, E, W.
    pts.add(const V3(37, y, -12));
    pts.add(const V3(37, y, 4));
    lane(-lanes[2], 33, 3);
    uTurn(3, -lanes[2], -lanes[1], false);
    lane(-lanes[1], 3, 33);
    uTurn(33, -lanes[1], -lanes[0], true);
    lane(-lanes[0], 33, 3);
    // SW field bottom to top: W, E, W.
    lane(-lanes[0], -3, -33);
    uTurn(-33, -lanes[0], -lanes[1], false);
    lane(-lanes[1], -33, -3);
    uTurn(-3, -lanes[1], -lanes[2], true);
    lane(-lanes[2], -3, -33);
    final out = <V3>[pts.first];
    for (final p in pts.skip(1)) {
      if ((p - out.last).length > 0.05) out.add(p);
    }
    return out;
  }

  Finding? _nextSprayTarget() {
    for (final s in _steps) {
      if (s.spray != null && !s.spray!.treated) return s.spray;
    }
    return null;
  }

  void _enter(FlightPhase p) {
    phase = p;
    phaseTime = 0;
    _steps = [];
    switch (p) {
      case FlightPhase.takeoff:
        _steps = [_Step.vertical(padCenter, 0, FarmLayout.cruiseAltitude, 4.35)];
        rotors.setAll(1);
        _toast('Lifting off', 'Spinning up ${spec.rotors} rotors', ToastKind.ok);
      case FlightPhase.explore:
        _steps = [
          _Step.path(PathTrack(_explorePath()), 9.0, const MotionProfile(accel: 0.14, decel: 0.12, v0: 0.05, v1: 0.22)),
        ];
        _toast('Exploring the farm', 'Take the sticks any time to fly yourself', ToastKind.sparkle);
      case FlightPhase.scan:
        _steps = [
          _Step.path(PathTrack(_scanPath()), 42.0, const MotionProfile(accel: 0.03, decel: 0.03, v0: 0.3, v1: 0.2)),
        ];
        _toast('Scanning ${profile.fields.first.name}',
            'Thermal + multispectral sweep at ${FarmLayout.scanAltitude.round()} m', ToastKind.scan);
      case FlightPhase.spray:
        var from = pos;
        final targets = findings.where((f) => f.type == FindingType.pest && !f.treated);
        if (tank > 0) {
          for (final f in targets) {
            final over = V3(f.center.dx, 7, f.center.dy);
            final mid = V3.lerp(from, over, 0.5).withY(math.max(from.y, over.y) + 1.5);
            final d = (over - from).length;
            _steps.add(_Step.path(PathTrack(PathTrack.smooth([from, mid, over], samples: 10)), math.max(2.6, d / 11),
                const MotionProfile(accel: 0.25, decel: 0.35, v0: 0.2)));
            _steps.add(_Step.hold(over, 2.8, spray: f));
            from = over;
          }
        }
        if (_steps.isEmpty) {
          _enter(FlightPhase.water);
          return;
        }
        _toast('Spot spraying', 'Treating ${_steps.where((s) => s.spray != null).length} pest hotspots',
            ToastKind.spray);
      case FlightPhase.water:
        const pond = FarmLayout.pond;
        const r = 12.5, y = 10.0;
        final ang0 = math.atan2(pos.z - pond.dy, pos.x - pond.dx);
        final entry = V3(pond.dx + math.cos(ang0) * r, y, pond.dy + math.sin(ang0) * r);
        final d = (entry - pos).length;
        _steps.add(_Step.path(PathTrack(PathTrack.smooth([pos, V3.lerp(pos, entry, 0.5), entry], samples: 10)),
            math.max(2.5, d / 12), const MotionProfile(accel: 0.25, decel: 0.15, v0: 0.2, v1: 0.6)));
        final circle = <V3>[
          for (var k = 0; k <= 48; k++)
            V3(pond.dx + math.cos(ang0 - k / 48 * math.pi * 2) * r, y,
                pond.dy + math.sin(ang0 - k / 48 * math.pi * 2) * r * 0.85),
        ];
        _steps.add(_Step.path(PathTrack(circle), 7.0, const MotionProfile(accel: 0.08, decel: 0.15, v0: 0.6, v1: 0.3),
            lookAt: V3(pond.dx, 0, pond.dy)));
        _toast('Checking water', profile.lake ? 'Lake shore and irrigation lines' : 'Farm dam and irrigation lines',
            ToastKind.water);
      case FlightPhase.returnHome:
        final home = padCenter.withY(16);
        final mid = V3.lerp(pos, home, 0.5).withY(17);
        final d = (home - pos).length;
        _steps.add(_Step.path(PathTrack(PathTrack.smooth([pos, mid, home], samples: 16)), math.max(4.0, d / 13),
            const MotionProfile(accel: 0.18, decel: 0.3, v0: 0.2)));
        _toast('Heading home', 'Mission done · flying back to the helipad', ToastKind.home);
      case FlightPhase.landing:
        _steps = _landingSteps();
      case FlightPhase.landed:
        rotors.setAll(0);
        _landedAt = time;
        _toast('Touched down', 'Right on the H · rotors stopping', ToastKind.ok);
    }
    _phaseDuration = _steps.fold(0.0, (a, s) => a + s.duration);
    if (_phaseDuration <= 0) _phaseDuration = 1;
  }

  /// Approach (if away from the pad), line up, slow descent and a gentle flare.
  List<_Step> _landingSteps() {
    final steps = <_Step>[];
    const east = -math.pi / 2;
    var at = pos;
    final away = padOffset;
    if (away > 2.5) {
      final y = pos.y.clamp(10.0, 20.0);
      final above = padCenter.withY(y);
      final mid = V3.lerp(pos, above, 0.5).withY(math.max(pos.y, y) + 1);
      steps.add(_Step.path(PathTrack(PathTrack.smooth([pos, mid, above], samples: 14)), math.max(4.0, away / 5.2),
          const MotionProfile(accel: 0.2, decel: 0.45, v0: 0.15),
          label: 'approach'));
      at = above;
    }
    landingFrom = at.y;
    final over = padCenter.withY(at.y);
    steps.add(_Step.path(PathTrack([at, over]), 2.0, const MotionProfile(accel: 0.5, decel: 0.5),
        faceYaw: east, label: 'align'));
    steps.add(_Step.vertical(padCenter, at.y, 2.0, math.max(2.0, (at.y - 2) / 1.3), label: 'descend'));
    steps.add(_Step.vertical(padCenter, 2.0, 0, 4.4, label: 'touchdown', easeOut: true));
    return steps;
  }

  _Step? get _currentStep {
    var t = phaseTime;
    for (final s in _steps) {
      if (t < s.duration) return s;
      t -= s.duration;
    }
    return _steps.isEmpty ? null : _steps.last;
  }

  /// Autopilot pose at the current phase time: (position, yaw, speed m/s).
  (V3, double, double) _autoPose() {
    var t = phaseTime;
    for (var i = 0; i < _steps.length; i++) {
      final s = _steps[i];
      final last = i == _steps.length - 1;
      if (t <= s.duration || last) {
        final u = clamp01(t / s.duration);
        switch (s.kind) {
          case _StepKind.path:
            final tr = s.track!;
            final d = s.profile.distance(u) * tr.length;
            final p = tr.at(d);
            final tan = tr.tangent(d);
            var y = V3.yawOf(tan.x, tan.z);
            if (s.lookAt != null) y = V3.yawOf(s.lookAt!.x - p.x, s.lookAt!.z - p.z);
            if (s.faceYaw != null) y = s.faceYaw!;
            if (tr.length < 0.05 && s.faceYaw == null) y = yaw;
            final v = tr.length < 1e-6 ? 0.0 : s.profile.velocity(u) * s.profile.cruise(tr.length, s.duration);
            return (p, y, v);
          case _StepKind.hold:
            final bob = math.sin(time * 2.1) * 0.06;
            return (s.at + V3(0, bob, 0), yaw, 0);
          case _StepKind.vertical:
            final double e;
            if (phase == FlightPhase.takeoff) {
              e = smoothstep(0.45, 3.55, t);
            } else if (s.easeOut) {
              e = 1 - (1 - u) * (1 - u);
            } else {
              e = easeInOut(u);
            }
            return (s.at.withY(lerpD(s.y0, s.y1, e)), yaw, 0);
        }
      }
      t -= s.duration;
    }
    return (pos, yaw, 0);
  }

  void _toast(String title, String message, ToastKind kind) {
    toast = FlightToast(++_toastId, title, message, kind);
    _toastUntil = time + 2.7;
  }

  // ----------------------------------------------------------------- tick

  void tick(double realDt) {
    if (finished) return;
    final dt = realDt.clamp(0.0, 0.05) * speedMul;
    if (dt <= 0) return;
    time += dt;
    final prev = pos;
    final prevYaw = yaw;

    if (manual) {
      _tickManual(dt);
    } else {
      phaseTime += dt;
      final (p, y, _) = _autoPose();
      final decay = math.exp(-2.2 * dt);
      _offset = _offset * decay;
      _offsetYaw *= decay;
      pos = p + _offset;
      final rate = phase == FlightPhase.takeoff ? 10.0 : (phase == FlightPhase.landing ? 3.0 : 6.0);
      yaw = dampAngle(yaw, y + _offsetYaw, rate, dt);
      if (phaseTime >= _phaseDuration && phase != FlightPhase.landed) _advance();
    }

    // Velocity, tilt, telemetry.
    final v = (pos - prev) * (1 / dt);
    _vel = dampV(_vel, v, 8, dt);
    _yawRate = damp(_yawRate, wrapAngle(yaw - prevYaw) / dt, 6, dt);
    final fwd = V3.heading(yaw);
    final along = _vel.x * fwd.x + _vel.z * fwd.z;
    final horiz = math.sqrt(_vel.x * _vel.x + _vel.z * _vel.z);
    pitch = damp(pitch, -(along * 0.016).clamp(-0.26, 0.26), 5, dt);
    roll = damp(roll, (_yawRate * horiz * 0.035).clamp(-0.38, 0.38), 5, dt);
    displayKmh = damp(displayKmh, _nominalKmh(horiz), 6, dt);
    final moved = math.sqrt(math.pow(pos.x - prev.x, 2) + math.pow(pos.z - prev.z, 2));
    distance += moved;
    maxHeight = math.max(maxHeight, pos.y);
    if (trail.isEmpty || (Offset(pos.x, pos.z) - trail.last).distance > 1.5) {
      trail.add(Offset(pos.x, pos.z));
    }

    // Battery & GPS.
    if (airborne && phase != FlightPhase.landed) {
      final rate = manual ? 0.45 : (phase.index <= FlightPhase.scan.index ? 0.55 : 0.3);
      battery = math.max(0, battery - rate * dt);
      if (battery <= 15 && !manual && phase.index < FlightPhase.returnHome.index) {
        _toast('Battery low', 'Heading home to land safely', ToastKind.battery);
        _enter(FlightPhase.returnHome);
      }
    }
    _gpsTimer += dt;
    if (_gpsTimer > 4.5) {
      _gpsTimer = 0;
      final r = math.Random(time.round());
      gps = 16 + r.nextInt(3);
    }

    // Field tracking, swath & findings while scanning.
    final f = FarmLayout.fieldAt(profile, pos.x, pos.z)?.name;
    if (f != null) _lastField = f;
    field = phase == FlightPhase.scan ? (f ?? _lastField) : f;
    final scanning = phase == FlightPhase.scan && pos.y > 4;
    scanBeam = damp(scanBeam, scanning ? 1 : 0, 5, dt);
    tint = damp(tint, scanning ? 1 : 0, 3.5, dt);
    if (scanning) _recordSwath(f != null);
    for (final fd in findings) {
      fd.reveal = math.min(1, fd.reveal + dt * 2.2);
    }

    // Spraying.
    _tickSpray(dt, horiz);

    // Landing guidance.
    final landingNow = phase == FlightPhase.landing || (phase == FlightPhase.landed && time - _landedAt < 1.6);
    landingGlow = damp(landingGlow, landingNow ? 1 : 0, 3, dt);

    // Takeoff hint.
    if (phase == FlightPhase.takeoff && !_hintShown && phaseTime > 1.5 && !userOrbited) {
      _hintShown = true;
      hintVisible = true;
    }
    if (hintVisible && (phase != FlightPhase.takeoff || phaseTime > 3.8)) hintVisible = false;
    if (toast != null && time > _toastUntil) toast = null;

    if (time - _lastOrbit > 3.5) {
      orbitYaw = damp(orbitYaw, 0, 0.8, dt);
      orbitPitch = damp(orbitPitch, 0, 0.8, dt);
    }

    rotors.update(dt, rate: phase == FlightPhase.landed ? 1.6 : 3.2);
    if (phase == FlightPhase.landed && time - _landedAt > 2.2) finished = true;
    notifyListeners();
  }

  /// Seconds since touchdown (for the rotor-wash dust), or null.
  double? get dustAge => phase == FlightPhase.landed ? time - _landedAt : null;

  void _tickSpray(double dt, double horiz) {
    final on = spraying;
    sprayAmount = damp(sprayAmount, on ? 1 : 0, 6, dt);
    if (sprayOn && sprayTooHigh && !_tooHighWarned) {
      _tooHighWarned = true;
      _toast('Too high to spray', 'Drop under ${sprayMaxHeight.round()} m · the mist would drift', ToastKind.spray);
    }
    if (sprayOn && tank <= 0) {
      sprayOn = false;
      _toast('Tank empty', 'Land and refill to keep spraying', ToastKind.battery);
    }
    final here = Offset(pos.x, pos.z);
    if (!on) {
      if (sprayStrips.isNotEmpty && sprayStrips.last.isNotEmpty) sprayStrips.add([]);
      return;
    }
    tank = math.max(0, tank - spec.flowLpm / 60 * dt);
    // Area at the real ground speed shown on the HUD (the 3D farm is a
    // compact miniature), so litres per acre stay realistic (~7-8 L/acre).
    sprayedM2 += math.max(displayKmh / 3.6, 0.5) * dt * spec.sprayWidth;
    if (sprayStrips.isEmpty) sprayStrips.add([]);
    final strip = sprayStrips.last;
    if (strip.isEmpty || (strip.last - here).distance > 0.8) {
      strip.add(here);
      sprayVersion++;
    }
    final m = activeMix;
    for (final fd in _hidden) {
      if (fd.treated || !fd.treatableBy(m)) continue;
      final reach = math.max(fd.size.width, fd.size.height) / 2 + spec.sprayWidth / 2;
      if ((fd.center - here).distance > reach) continue;
      fd.exposure += dt;
      if (fd.exposure < 0.6) continue;
      fd.treated = true;
      if (!fd.spotted) {
        fd.spotted = true;
        fd.spottedAt = time;
        findings.add(fd);
      }
      findingsVersion++;
      _toast('${fd.name} treated', fd.field, ToastKind.ok);
    }
  }

  double _nominalKmh(double horiz) {
    if (manual) return horiz * 3.6;
    final step = _currentStep;
    if (step == null || step.kind != _StepKind.path) return horiz * 1.2;
    final cruise = step.profile.cruise(step.track!.length, step.duration);
    final nominal = switch (phase) {
      FlightPhase.explore => 27.0,
      FlightPhase.scan => 17.0,
      FlightPhase.spray => 14.0,
      FlightPhase.water => 15.0,
      FlightPhase.returnHome => 31.0,
      FlightPhase.landing => 14.0,
      _ => 10.0,
    };
    return cruise < 1e-6 ? 0 : nominal * (horiz / cruise).clamp(0.0, 1.3);
  }

  void _advance() {
    switch (phase) {
      case FlightPhase.takeoff:
        _enter(FlightPhase.explore);
      case FlightPhase.explore:
        _enter(FlightPhase.scan);
      case FlightPhase.scan:
        _scanDone = 100;
        _enter(FlightPhase.spray);
      case FlightPhase.spray:
        _enter(FlightPhase.water);
      case FlightPhase.water:
        _enter(FlightPhase.returnHome);
        _toast('Water looks good', '${profile.lake ? 'Lake' : 'Dam'} level normal · channels flowing',
            ToastKind.water);
      case FlightPhase.returnHome:
        _completedMission = true;
        _enter(FlightPhase.landing);
        _toast('Landing', 'Lining up with the helipad', ToastKind.land);
      case FlightPhase.landing:
        pos = padCenter;
        _enter(FlightPhase.landed);
      case FlightPhase.landed:
        break;
    }
  }

  void _tickManual(double dt) {
    yaw = wrapAngle(yaw - leftStick.dx * 1.7 * dt);
    final fwd = V3.heading(yaw);
    final right = V3(math.cos(yaw), 0, -math.sin(yaw));
    final target = fwd * (rightStick.dy * 10) + right * (rightStick.dx * 7.5);
    _manualVel = dampV(_manualVel.withY(0), target, 2.6, dt);
    var p = pos + _manualVel * dt;
    final y = (p.y + leftStick.dy * 4.5 * dt).clamp(1.5, 60.0);
    p = V3(p.x.clamp(-230.0, 230.0), y, p.z.clamp(-230.0, 230.0));
    pos = p;
  }

  void _recordSwath(bool overField) {
    final here = Offset(pos.x, pos.z);
    if (!overField) {
      if (swath.isNotEmpty && swath.last.isNotEmpty) swath.add([]);
    } else {
      if (swath.isEmpty) swath.add([]);
      final strip = swath.last;
      if (strip.isEmpty || (strip.last - here).distance > 1.0) {
        strip.add(here);
        swathVersion++;
      }
    }
    for (final f in _hidden) {
      if (f.spotted) continue;
      final dx = (f.center.dx - pos.x).abs(), dz = (f.center.dy - pos.z).abs();
      if (dx < f.size.width * 0.35 + 1.5 && dz < swathWidth / 2 + f.size.height * 0.3) {
        f.spotted = true;
        f.spottedAt = time;
        findings.add(f);
        findingsVersion++;
        _toast('${f.name} spotted', f.field, switch (f.type) {
          FindingType.pest => ToastKind.pest,
          FindingType.unhealthy => ToastKind.leaf,
          FindingType.water => ToastKind.water,
        });
      }
    }
  }

  // --------------------------------------------------------------- camera

  /// Updates the smoothed camera for the current view.
  void updateCamera(double realDt) {
    final dt = realDt.clamp(0.0, 0.05);
    if (view == ViewMode.camera) return;

    // Cinematic landing shot: low, off to the south-west of the helipad,
    // watching the drone settle onto the H.
    final stage = landingStage;
    if ((phase == FlightPhase.landing && stage != 'approach') || phase == FlightPhase.landed) {
      // From the farm side (east, a little south) so the line of sight is
      // clear of trees; pulls back while high so the drone and the H both
      // sit between the top and bottom HUD cards, then closes in.
      final h = pos.y;
      final a = 0.35 + orbitYaw;
      final r = (12 + h * 2.1) * followZoom;
      final ty = h * 0.55 - r * 0.028;
      final eye = padCenter + V3(math.cos(a) * r, ty + r * (0.21 + orbitPitch * 0.5), math.sin(a) * r);
      final target = padCenter + V3(0, ty, 0);
      camEye = camEye == null ? eye : dampV(camEye!, eye, 1.4, dt);
      camTarget = camTarget == null ? target : dampV(camTarget!, target, 2.2, dt);
      return;
    }

    final scanLook = phase == FlightPhase.scan ? smoothstep(0, 2.2, phaseTime) * 5.0 : 0.0;
    var target = pos + V3(0, 0.55 - scanLook, 0);
    _camYaw = dampAngle(_camYaw, yaw, phase == FlightPhase.scan ? 1.6 : 1.15, dt * speedMul.clamp(1, 2));
    double dist, pitchDeg, side = 0;
    switch (phase) {
      case FlightPhase.takeoff:
        final k = clamp01(pos.y / FarmLayout.cruiseAltitude);
        dist = lerpD(15, 14, k);
        pitchDeg = lerpD(19, 24, k);
      case FlightPhase.scan:
        final k = smoothstep(0, 2.2, phaseTime);
        dist = lerpD(12, 25, k);
        pitchDeg = lerpD(22, 52, k);
      case FlightPhase.spray:
        dist = 13;
        pitchDeg = 38;
      case FlightPhase.water:
        dist = 16;
        pitchDeg = 26;
      case FlightPhase.landing:
        dist = 14;
        pitchDeg = 24;
      default:
        dist = 11.5;
        pitchDeg = 21;
    }
    if (manual) {
      dist = 11;
      pitchDeg = 20;
    }
    if (view == ViewMode.spray) {
      // Low side-on chase that shows the mist reaching the crops.
      dist = 10;
      pitchDeg = 14;
      side = 1.2;
      target = pos + const V3(0, -1.6, 0);
    }
    dist *= followZoom;
    final pitchR = (pitchDeg * math.pi / 180 + orbitPitch).clamp(0.02, 1.45);
    final yawC = _camYaw + orbitYaw + side;
    final back = V3.heading(yawC) * -1;
    var eye = target + back * (dist * math.cos(pitchR)) + V3(0, dist * math.sin(pitchR), 0);
    final ground = FarmLayout.heightAt(profile, eye.x, eye.z) + 1.2;
    if (eye.y < ground) eye = eye.withY(ground);
    camEye = camEye == null ? eye : dampV(camEye!, eye, 5, dt);
    camTarget = camTarget == null ? target : dampV(camTarget!, target, 9, dt);
  }
}

@visibleForTesting
List<V3> debugScanPath() => FlightSim._scanPath();
