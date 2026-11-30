import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:mmoney/features/flight/farm_profiles.dart';
import 'package:mmoney/features/flight/farm_world.dart';
import 'package:mmoney/core/render3d/math3d.dart';
import 'package:mmoney/core/render3d/mesh.dart';
import 'package:mmoney/core/render3d/renderer.dart';
import 'package:mmoney/features/drones/drone_catalog.dart';
import 'package:mmoney/features/flight/flight_models.dart';
import 'package:mmoney/features/flight/flight_sim.dart';

void main() {
  test('motion profile covers the whole path monotonically', () {
    const p = MotionProfile(accel: 0.14, decel: 0.12, v0: 0.05, v1: 0.22);
    var last = -1.0;
    for (var i = 0; i <= 100; i++) {
      final d = p.distance(i / 100);
      expect(d, greaterThanOrEqualTo(last));
      last = d;
    }
    expect(p.distance(0), closeTo(0, 1e-9));
    expect(p.distance(1), closeTo(1, 1e-9));
  });

  test('scan path snakes over all four fields and ends in South Soy', () {
    final path = debugScanPath();
    expect(path.first.x, -33);
    expect(path.last.x, closeTo(-33, 0.01));
    expect(path.last.z, closeTo(6.8, 0.01));
    expect(PathTrack(path).length, inInclusiveRange(450, 560));
  });

  test('a full autopilot flight runs every phase and lands', () {
    final sim = FlightSim(spec: droneCatalog.last, startBattery: 64);
    final seen = <FlightPhase>{};
    var guard = 0;
    while (!sim.finished && guard < 20000) {
      sim.tick(1 / 60);
      sim.updateCamera(1 / 60);
      seen.add(sim.phase);
      guard++;
    }
    expect(sim.finished, isTrue);
    expect(seen, containsAll(FlightPhase.values));
    expect(sim.findings.length, 5);
    expect(sim.findings.where((f) => f.type == FindingType.pest).every((f) => f.treated), isTrue);
    expect(sim.pos.y, closeTo(0, 0.01));
    expect(sim.padOffset, lessThan(0.05));
    expect(sim.battery, greaterThan(15));
    expect(sim.time, inInclusiveRange(90, 130));
    expect(sim.litresUsed, greaterThan(0));
    final report = sim.report();
    expect(report.completed, isTrue);
    expect(report.scannedPct, 100);
  });

  test('takeoff climbs to cruise altitude and shows the video timeline', () {
    final sim = FlightSim(spec: droneCatalog.last, startBattery: 64);
    expect(sim.phaseTitle, 'Takeoff');
    expect(sim.phaseSubtitle, 'Climbing · 0 m');
    for (var i = 0; i < 60 * 5; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.phase, FlightPhase.explore);
    expect(sim.height, closeTo(18, 0.6));
  });

  test('fly myself pauses the mission, moves with the sticks and hands back', () {
    final sim = FlightSim(spec: droneCatalog[1], startBattery: 90);
    expect(sim.canFlyMyself, isFalse); // not during takeoff
    for (var i = 0; i < 60 * 6; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.canFlyMyself, isTrue);
    sim.takeControls();
    expect(sim.manual, isTrue);
    final phaseTime = sim.phaseTime;
    final start = sim.pos;
    sim.rightStick = const Offset(0, 1); // full forward
    sim.leftStick = const Offset(0, 1); // climb
    for (var i = 0; i < 60 * 2; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.phaseTime, phaseTime);
    expect((sim.pos - start).lengthXZ, greaterThan(8));
    expect(sim.pos.y, greaterThan(start.y + 5));
    sim.resumeAutopilot();
    expect(sim.manual, isFalse);
    for (var i = 0; i < 60 * 4; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.phaseTime, greaterThan(phaseTime));
  });

  test('land now flies back and settles slowly onto the helipad', () {
    final sim = FlightSim(spec: droneCatalog.first, startBattery: 80);
    for (var i = 0; i < 60 * 20; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.padOffset, greaterThan(20)); // out over the fields
    expect(sim.canLand, isTrue);
    sim.landNow();
    expect(sim.phase, FlightPhase.landing);
    expect(sim.landingStage, 'approach');
    final stages = <String>[];
    var maxSink = 0.0, maxSinkLow = 0.0;
    var guard = 0;
    while (!sim.finished && guard < 60 * 60) {
      sim.tick(1 / 60);
      final s = sim.landingStage;
      if (s != null && (stages.isEmpty || stages.last != s)) stages.add(s);
      if (s == 'descend') maxSink = math.max(maxSink, -sim.vel.y);
      if (s == 'touchdown') maxSinkLow = math.max(maxSinkLow, -sim.vel.y);
      guard++;
    }
    expect(sim.finished, isTrue);
    expect(stages, ['approach', 'align', 'descend', 'touchdown']);
    expect(maxSink, lessThan(3.2)); // slow descent
    expect(maxSinkLow, lessThan(1.0)); // gentle flare
    expect(sim.padOffset, lessThan(0.05));
    expect(sim.report().completed, isFalse);
  });

  test('spraying over a pest hotspot treats it and drains the tank', () {
    final sim = FlightSim(spec: droneCatalog.last, startBattery: 90, profile: FarmProfile.transNzoia);
    // Fly until the scan is under way at 12 m, over the first field.
    while (sim.phase != FlightPhase.scan) {
      sim.tick(1 / 60);
    }
    sim.toggleSpray();
    expect(sim.sprayOn, isTrue);
    for (var i = 0; i < 60 * 4; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.spraying, isTrue);
    expect(sim.tank, lessThan(sim.spec.tankLitres));
    expect(sim.sprayedAcres, greaterThan(0));
    final armyworm = sim.findings.firstWhere((f) => f.name == 'Fall armyworm');
    expect(armyworm.treated, isTrue);
  });

  test('the sprayer will not run too high', () {
    final sim = FlightSim(spec: droneCatalog[1], startBattery: 90);
    while (sim.phase != FlightPhase.explore) {
      sim.tick(1 / 60);
    }
    sim.toggleSpray();
    for (var i = 0; i < 30; i++) {
      sim.tick(1 / 60);
    }
    expect(sim.height, greaterThan(FlightSim.sprayMaxHeight));
    expect(sim.spraying, isFalse);
    expect(sim.sprayStatus, startsWith('Too high'));
    expect(sim.tank, sim.spec.tankLitres);
  });

  test('every county farm builds its world and findings', () {
    for (final p in FarmProfile.all) {
      expect(p.fields.length, 4);
      expect(p.findings.length, 5);
      final world = FarmWorld.of(p);
      final r = Renderer3D()
        ..begin(Camera3D(eye: const V3(-70, 20, 30), target: V3.zero), 400, 800, FarmWorld.light);
      world.addTo(r, const V3(-70, 20, 30), 0);
      expect(r.triangleCount, greaterThan(1000), reason: p.countyName);
      final sim = FlightSim(spec: droneCatalog.last, startBattery: 64, profile: p);
      var guard = 0;
      while (!sim.finished && guard++ < 20000) {
        sim.tick(1 / 30);
      }
      expect(sim.findings.map((f) => f.name).toSet(), p.findings.map((f) => f.name).toSet(), reason: p.countyName);
    }
  });

  test('renderer projects and culls a box', () {
    final mesh = (MeshBuilder()..boxC(V3.zero, const V3(1, 1, 1), 0xFF888888)).build();
    final r = Renderer3D()
      ..begin(Camera3D(eye: const V3(0, 2, 6), target: V3.zero), 400, 300, const Light3D());
    r.add(mesh, Xf.identity());
    // A closed box shows at most three faces (six triangles).
    expect(r.triangleCount, inInclusiveRange(4, 6));
    final behind = Renderer3D()
      ..begin(Camera3D(eye: const V3(0, 2, 6), target: const V3(0, 2, 12)), 400, 300, const Light3D());
    behind.add(mesh, Xf.identity());
    expect(behind.triangleCount, 0);
  });
}
