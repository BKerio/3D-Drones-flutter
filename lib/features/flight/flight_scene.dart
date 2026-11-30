import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/render3d/math3d.dart';
import '../../core/render3d/mesh.dart';
import '../../core/render3d/renderer.dart';
import 'farm_layout.dart';
import 'farm_world.dart';
import 'flight_models.dart';
import 'flight_sim.dart';

/// Paints the 3D farm for the Follow, Camera and Spray views.
class FlightScenePainter extends CustomPainter {
  FlightScenePainter(this.sim, this.renderer, this.cache) : super(repaint: sim);

  final FlightSim sim;
  final Renderer3D renderer;
  final FlightSceneCache cache;

  static const fpvTilt = 32 * math.pi / 180;

  @override
  void paint(Canvas canvas, Size size) {
    final fpv = sim.view == ViewMode.camera;
    final Camera3D cam;
    if (fpv) {
      final fwd = V3.heading(sim.yaw);
      final eye = sim.pos + const V3(0, 0.15, 0) + fwd * 0.55;
      final dir = fwd * math.cos(fpvTilt) + V3(0, -math.sin(fpvTilt), 0);
      cam = Camera3D(eye: eye, target: eye + dir, fovY: 66 * math.pi / 180 / sim.fpvZoom, near: 0.2);
    } else {
      final eye = sim.camEye ?? sim.pos + const V3(-10, 4, 0);
      final target = sim.camTarget ?? sim.pos;
      cam = Camera3D(eye: eye, target: target, fovY: 52 * math.pi / 180);
    }

    final r = renderer;
    r.begin(cam, size.width, size.height, FarmWorld.light);
    FarmWorld.paintSky(canvas, size, r);
    FarmWorld.of(sim.profile).addTo(r, cam.eye, sim.time,
        treeLod: fpv ? 60 : 85, landing: sim.landingGlow, dustAge: sim.dustAge);

    // Scanned swath, spray coverage and findings, all riding on the canopy.
    final id = Xf.identity();
    r.add(cache.swath(sim), id, layer: Layer.overlay);
    r.add(cache.sprayCover(sim), id, layer: Layer.overlay);
    final (decals, rings) = cache.findings(sim);
    r.add(decals, id, layer: Layer.decal);
    r.add(rings, id, layer: Layer.overlay);

    // Drone, its shadow, the scan beam and spray.
    final h = sim.pos.y;
    final under = FarmLayout.canopyAt(sim.profile, sim.pos.x, sim.pos.z);
    final shadowK = (1 - h / 46).clamp(0.12, 1.0);
    r.add(
        cache.shadowDisc,
        Xf.pose(V3(sim.pos.x + 0.25, under + 0.1, sim.pos.z + 0.18),
            yaw: sim.yaw, scale: sim.model.span * 0.42 * (1 + h * 0.012)),
        layer: Layer.shadow,
        opacity: 0.85 * shadowK);
    if (!fpv) {
      final world = Xf.pose(sim.pos, yaw: sim.yaw, pitch: sim.pitch, roll: sim.roll);
      sim.model.addTo(r, world, sim.rotors);
    }
    if (sim.scanBeam > 0.02) r.add(cache.beam(sim, under), id, layer: Layer.glass, fog: false);
    if (sim.sprayAmount > 0.02) r.add(cache.spray(sim, under), id, layer: Layer.glass, fog: false);
    r.flush(canvas);

    // Multispectral wash while scanning.
    if (sim.tint > 0.01) {
      canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF4FB255).withValues(alpha: 0.3 * sim.tint));
    }
  }

  @override
  bool shouldRepaint(FlightScenePainter old) => true;
}

/// Meshes that change during the flight, rebuilt only when needed.
class FlightSceneCache {
  int _swathVersion = -1;
  Mesh _swath = Mesh.empty;
  int _sprayVersion = -1;
  Mesh _spray = Mesh.empty;
  int _findVersion = -1;
  double _findReveal = -1;
  (Mesh, Mesh) _find = (Mesh.empty, Mesh.empty);

  final Mesh shadowDisc = (MeshBuilder()
        ..disc(V3.zero, 1, withAlpha(0xFF1D2A1A, 0.3), seg: 20, edge: withAlpha(0xFF1D2A1A, 0.0)))
      .build(unlit: true);

  static void _strip(MeshBuilder b, FlightSim sim, List<Offset> pts, double width, double lift, int color) {
    for (var i = 0; i < pts.length - 1; i++) {
      final m = (pts[i] + pts[i + 1]) / 2;
      final y = FarmLayout.canopyAt(sim.profile, m.dx, m.dy) + lift;
      b.stripY([pts[i], pts[i + 1]], width, y, color);
    }
  }

  Mesh swath(FlightSim sim) {
    if (sim.swathVersion == _swathVersion) return _swath;
    _swathVersion = sim.swathVersion;
    final b = MeshBuilder();
    final col = withAlpha(0xFFB9F5DC, 0.42);
    for (final strip in sim.swath) {
      if (strip.length >= 2) _strip(b, sim, strip, FlightSim.swathWidth * 0.86, 0.09, col);
    }
    _swath = b.build(unlit: true);
    return _swath;
  }

  Mesh sprayCover(FlightSim sim) {
    if (sim.sprayVersion == _sprayVersion) return _spray;
    _sprayVersion = sim.sprayVersion;
    final b = MeshBuilder();
    final col = withAlpha(0xFF8ED2F4, 0.4);
    for (final strip in sim.sprayStrips) {
      if (strip.length >= 2) _strip(b, sim, strip, sim.spec.sprayWidth, 0.13, col);
    }
    _spray = b.build(unlit: true);
    return _spray;
  }

  (Mesh, Mesh) findings(FlightSim sim) {
    var reveal = 0.0;
    for (final f in sim.findings) {
      reveal += f.reveal + (f.treated ? 10 : 0);
    }
    if (sim.findingsVersion == _findVersion && reveal == _findReveal) return _find;
    _findVersion = sim.findingsVersion;
    _findReveal = reveal;
    final d = MeshBuilder(), o = MeshBuilder();
    for (final f in sim.findings) {
      final a = f.reveal;
      final base = FarmLayout.canopyAt(sim.profile, f.center.dx, f.center.dy);
      final c = V3(f.center.dx, base, f.center.dy);
      switch (f.type) {
        case FindingType.pest:
          final r = f.size.width / 2;
          final col = f.treated ? 0xFF6F8A4A : 0xFF8A6A3A;
          d.disc(c + const V3(0, 0.07, 0), r, withAlpha(col, 0.62 * a), seg: 22, edge: withAlpha(col, 0.2 * a));
          final rnd = math.Random(f.center.dx.round());
          for (var i = 0; i < 9; i++) {
            final ang = rnd.nextDouble() * math.pi * 2, rr = rnd.nextDouble() * r * 0.7;
            d.disc(V3(c.x + math.cos(ang) * rr, base + 0.075, c.z + math.sin(ang) * rr), 0.35 + rnd.nextDouble() * 0.3,
                withAlpha(0xFF5E4424, (f.treated ? 0.3 : 0.7) * a),
                seg: 7);
          }
          o.ring(c + const V3(0, 0.11, 0), r + 0.15, r + 0.5, withAlpha(f.treated ? 0xFF6FE39A : 0xFFFFFFFF, 0.95 * a),
              seg: 40);
        case FindingType.unhealthy:
          final w = f.size.width / 2, hh = f.size.height / 2;
          final col = f.treated ? 0xFFB9C58C : 0xFFD3B48C;
          d.rectY(c.x - w, c.z - hh, c.x + w, c.z + hh, base + 0.07, withAlpha(col, 0.82 * a));
          d.rectY(c.x - w * 0.6, c.z - hh * 0.5, c.x + w * 0.3, c.z + hh * 0.6, base + 0.072,
              withAlpha(f.treated ? 0xFFA8B97C : 0xFFC79F78, 0.7 * a));
          if (f.treated) {
            o.stripY([
              Offset(c.x - w, c.z - hh),
              Offset(c.x + w, c.z - hh),
              Offset(c.x + w, c.z + hh),
              Offset(c.x - w, c.z + hh),
              Offset(c.x - w, c.z - hh),
            ], 0.3, base + 0.11, withAlpha(0xFF6FE39A, 0.95 * a));
          }
        case FindingType.water:
          final w = f.size.width / 2, hh = f.size.height / 2;
          d.rectY(c.x - w, c.z - hh, c.x + w, c.z + hh, base + 0.07, withAlpha(0xFFC2B48E, 0.78 * a));
          o.stripY([
            Offset(c.x - w, c.z - hh),
            Offset(c.x + w, c.z - hh),
            Offset(c.x + w, c.z + hh),
            Offset(c.x - w, c.z + hh),
            Offset(c.x - w, c.z - hh),
          ], 0.35, base + 0.11, withAlpha(0xFFA899F0, 0.95 * a));
      }
    }
    _find = (d.build(unlit: true), o.build(unlit: true));
    return _find;
  }

  Mesh beam(FlightSim sim, double ground) {
    final b = MeshBuilder();
    final k = sim.scanBeam;
    final fwd = V3.heading(sim.yaw);
    final right = V3(math.cos(sim.yaw), 0, -math.sin(sim.yaw));
    final apex = sim.pos + const V3(0, 0.22, 0) + fwd * 0.15;
    final c = V3(sim.pos.x, ground + 0.12, sim.pos.z) + fwd * 2.6;
    const hw = FlightSim.swathWidth * 0.26, hd = 0.8;
    final p0 = c + right * hw + fwd * hd, p1 = c - right * hw + fwd * hd;
    final p2 = c - right * hw - fwd * hd, p3 = c + right * hw - fwd * hd;
    final side = withAlpha(0xFF9CF0C8, 0.3 * k), sideBright = withAlpha(0xFFD5FFE9, 0.5 * k);
    b.tri(apex, p0, p1, sideBright, side, side);
    b.tri(apex, p1, p2, side);
    b.tri(apex, p2, p3, side);
    b.tri(apex, p3, p0, sideBright, side, side);
    b.quad(p0, p3, p2, p1, withAlpha(0xFFE6FFF1, 0.42 * k));
    b.stripY([Offset(p0.x, p0.z), Offset(p1.x, p1.z)], 0.35, ground + 0.14, withAlpha(0xFFFFFFFF, 0.85 * k));
    return b.build(doubleSided: true, unlit: true);
  }

  Mesh spray(FlightSim sim, double ground) {
    final b = MeshBuilder();
    final k = sim.sprayAmount;
    final w = sim.spec.sprayWidth / 2;
    final h = math.max(0.5, sim.pos.y - 0.25 - ground);
    // Droplets falling from the nozzles in a widening fan.
    for (var i = 0; i < 48; i++) {
      final phase = (sim.time * 1.5 + i * 0.6180339) % 1.0;
      final ang = i * 2.39996 + sim.time * 0.7;
      final rr = 0.25 + phase * w;
      final p = V3(sim.pos.x + math.cos(ang) * rr, sim.pos.y + 0.2 - phase * h, sim.pos.z + math.sin(ang) * rr);
      final col = withAlpha(0xFFEAFBFF, 0.8 * (1 - phase) * k);
      const s = 0.09;
      final top = p + const V3(0, s, 0), bot = p - const V3(0, s, 0);
      final e = p + const V3(s, 0, 0), wv = p - const V3(s, 0, 0);
      final n = p - const V3(0, 0, s), so = p + const V3(0, 0, s);
      b.tri(top, e, n, col);
      b.tri(top, n, wv, col);
      b.tri(top, wv, so, col);
      b.tri(top, so, e, col);
      b.tri(bot, n, e, col);
      b.tri(bot, wv, n, col);
    }
    // Mist cone and the wet footprint on the crop.
    final cone = MeshBuilder()
      ..cylinder(V3(sim.pos.x, ground + 0.15, sim.pos.z), w, h, withAlpha(0xFFE3F7FF, 0.18 * k),
          rTop: 0.25, seg: 16, caps: false, sideTop: withAlpha(0xFFE3F7FF, 0.34 * k));
    b.addMesh(cone.build());
    b.disc(V3(sim.pos.x, ground + 0.16, sim.pos.z), w, withAlpha(0xFFBFE9FA, 0.4 * k),
        seg: 20, edge: withAlpha(0xFFBFE9FA, 0.05 * k));
    return b.build(doubleSided: true, unlit: true);
  }
}
