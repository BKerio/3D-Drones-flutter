import 'dart:math' as math;

import 'package:flutter/painting.dart';

import '../../core/render3d/math3d.dart';
import '../../core/render3d/mesh.dart';
import '../../core/render3d/renderer.dart';
import 'farm_layout.dart';

/// Static 3D farm for one county profile: terrain, crops, homestead,
/// helipad, trees, scenery and sky.
class FarmWorld {
  FarmWorld._(this.p) {
    _build();
  }

  final FarmProfile p;

  static final Map<County, FarmWorld> _cache = {};
  static FarmWorld of(FarmProfile p) => _cache.putIfAbsent(p.county, () => FarmWorld._(p));

  static const light = Light3D(
    sunDir: V3(0.62, 0.72, -0.32),
    ambient: 0.66,
    diffuse: 0.46,
    hemi: 0.34,
    fogColor: 0xFFBEDDCB,
    fogNear: 70,
    fogFar: 330,
    fogMax: 0.74,
  );

  static const skyTop = Color(0xFF6CB2E2);
  static const skyMid = Color(0xFFA6D2EC);
  static const skyHorizon = Color(0xFFD3ECEE);
  static const hazeGround = Color(0xFFBEDDCB);

  late final List<Mesh> _terrain;
  late final Mesh _ground, _detail, _decal, _treeShadows, _buildings, _orchard, _pole, _sock;
  late final Mesh _horizon, _clouds, _backdrop, _flamingos;
  late final Mesh _padLightBases, _padLights, _targetRing, _dust;
  late final Map<TreeKind, (Mesh, Mesh)> _protos;
  late final List<Xf> _treeXf;
  late final List<TreeSpot> _trees;

  // ------------------------------------------------------------------ build

  int grassAt(double x, double z) {
    final n = math.sin(x * 0.047 + 1.3) * math.cos(z * 0.041 - 0.7) * 0.6 + math.sin((x + z) * 0.019) * 0.4;
    final base = n >= 0 ? mixArgb(p.grass, p.grassLight, n * 0.8) : mixArgb(p.grass, p.grassDark, -n * 0.8);
    final inside = FarmLayout.block.inflate(7).contains(Offset(x, z));
    return inside ? mixArgb(base, p.margin, 0.4) : base;
  }

  void _build() {
    _trees = FarmLayout.trees(p);
    _buildTerrain();
    _buildGround();
    _buildHomestead();
    _buildTrees();
    _buildScenery();
    _buildPadExtras();
  }

  void _buildTerrain() {
    const extent = 340.0, cell = 17.0, chunkCells = 5;
    final cells = (extent * 2 / cell).ceil();
    double h(double x, double z) => FarmLayout.heightAt(p, x, z);
    _terrain = [];
    for (var cz = 0; cz < cells; cz += chunkCells) {
      for (var cx = 0; cx < cells; cx += chunkCells) {
        final b = MeshBuilder();
        for (var iz = cz; iz < math.min(cz + chunkCells, cells); iz++) {
          for (var ix = cx; ix < math.min(cx + chunkCells, cells); ix++) {
            final x0 = -extent + ix * cell, z0 = -extent + iz * cell;
            final x1 = x0 + cell, z1 = z0 + cell;
            final a = V3(x0, h(x0, z0), z0), bb = V3(x0, h(x0, z1), z1);
            final c = V3(x1, h(x1, z1), z1), d = V3(x1, h(x1, z0), z0);
            b.triUp(a, bb, c, grassAt(x0, z0), grassAt(x0, z1), grassAt(x1, z1));
            b.triUp(a, c, d, grassAt(x0, z0), grassAt(x1, z1), grassAt(x1, z0));
          }
        }
        _terrain.add(b.build());
      }
    }
  }

  void _buildGround() {
    final g = MeshBuilder(), det = MeshBuilder(), orch = MeshBuilder();
    for (final f in p.fields) {
      final s = f.style, r = f.rect;
      g.rectY(r.left, r.top, r.right, r.bottom, 0.02, s.soil);
      switch (s.form) {
        case CropForm.flat:
          final h = r.height / FarmLayout.rowCount;
          for (var i = 0; i < FarmLayout.rowCount; i += 2) {
            det.rectY(r.left + 0.35, r.top + i * h + h * 0.12, r.right - 0.35, r.top + (i + 1) * h - h * 0.05, 0.04,
                s.top);
          }
        case CropForm.tallRows:
        case CropForm.lowRows:
        case CropForm.hedges:
          final hedge = s.form == CropForm.hedges;
          for (var z = r.top + s.spacing / 2; z < r.bottom - 0.3; z += s.spacing) {
            det.prismX(r.left + 0.4, r.right - 0.4, z, s.width, s.width * (hedge ? 0.9 : 0.55), 0.02, s.height,
                s.side, s.top);
            if (s.accent != null) {
              final w = s.form == CropForm.tallRows && f.crop == Crop.maize ? 0.18 : s.width * 0.42;
              det.rectY(r.left + 0.6, z - w / 2, r.right - 0.6, z + w / 2, s.height + 0.03, s.accent!);
            }
          }
        case CropForm.shrubs:
          final rnd = math.Random(f.name.length);
          for (var z = r.top + s.spacing / 2; z < r.bottom - 0.4; z += s.spacing) {
            for (var x = r.left + s.spacing / 2; x < r.right - 0.4; x += s.spacing) {
              final k = 0.85 + rnd.nextDouble() * 0.3;
              det.ellipsoid(V3(x, s.height * 0.5 * k, z), s.width / 2 * k, s.height / 2 * k, s.width / 2 * k, s.top,
                  bottom: s.side, seg: 6, rings: 3);
            }
          }
        case CropForm.orchard:
          final rnd = math.Random(3);
          for (var z = r.top + s.spacing / 2; z < r.bottom; z += s.spacing) {
            for (var x = r.left + s.spacing / 2; x < r.right; x += s.spacing) {
              final k = 0.85 + rnd.nextDouble() * 0.3;
              orch.cylinder(V3(x, 0, z), 0.2 * k, 1.9 * k, 0xFF6B4A2E, seg: 5, caps: false);
              orch.ellipsoid(V3(x, 3.0 * k, z), 2.1 * k, 1.8 * k, 2.0 * k, s.top, bottom: s.side, seg: 8, rings: 5);
              orch.ellipsoid(V3(x + 0.8 * k, 2.4 * k, z - 0.5 * k), 1.3 * k, 1.2 * k, 1.3 * k, s.top,
                  bottom: s.side, seg: 6, rings: 4);
            }
          }
        case CropForm.greenhouses:
          for (var z = r.top + s.spacing / 2; z < r.bottom - 1; z += s.spacing) {
            _tunnel(det, r.left + 0.6, r.right - 0.6, z, s.spacing / 2 - 0.35, s.height, s.top, s.side, s.accent!);
          }
      }
    }
    // Murram paths and the apron round the helipad.
    for (final r in [FarmLayout.pathNS, FarmLayout.pathEW]) {
      g.rectY(r.left, r.top, r.right, r.bottom, 0.022, p.soil);
    }
    final a = FarmLayout.apron;
    g.rectY(a.left, a.top, a.right, a.bottom, 0.024, mixArgb(p.soil, 0xFFD8CCB0, 0.62));
    // Water.
    final w = FarmLayout.pond;
    g.disc(V3(w.dx, 0.02, w.dy), FarmLayout.pondRx + 1.1, p.lake ? 0xFFE6E1D0 : 0xFFAA7A55,
        rz: FarmLayout.pondRz + 1.1, seg: 30);
    det.disc(V3(w.dx, 0.04, w.dy), FarmLayout.pondRx, p.lake ? 0xFF7FA8C6 : 0xFF5E92C6,
        rz: FarmLayout.pondRz, seg: 30, edge: p.lake ? 0xFFA3C2D6 : 0xFF79A9D6);
    // Helipad slab.
    final pd = FarmLayout.pad, ph = FarmLayout.padHalf;
    det.rectY(pd.dx - ph, pd.dy - ph, pd.dx + ph, pd.dy + ph, 0.045, 0xFFC9C7C1);
    _ground = g.build();
    _detail = det.build();
    _orchard = orch.build();

    final dc = MeshBuilder();
    const white = 0xFFF4F4F1, yellow = 0xFFF2C230;
    dc.rectY(pd.dx - 2.1, pd.dy - 1.75, pd.dx + 2.1, pd.dy - 1.0, 0.06, white);
    dc.rectY(pd.dx - 2.1, pd.dy + 1.0, pd.dx + 2.1, pd.dy + 1.75, 0.06, white);
    dc.rectY(pd.dx - 0.38, pd.dy - 1.0, pd.dx + 0.38, pd.dy + 1.0, 0.06, white);
    for (var i = 0; i < 12; i++) {
      final ang = i * math.pi / 6 + math.pi / 12;
      dc.rectYRot(pd.dx + math.cos(ang) * 3.65, pd.dy + math.sin(ang) * 3.65, 0.24, 0.5, -ang, 0.06, yellow);
    }
    _decal = dc.build();
  }

  /// Greenhouse tunnel along x: half-ellipse arch of radius [rz] and height [h].
  void _tunnel(MeshBuilder b, double x0, double x1, double zc, double rz, double h, int plastic, int side, int rib) {
    const seg = 8;
    V3 arc(double x, int k) {
      final t = math.pi * k / seg;
      return V3(x, h * math.sin(t), zc - rz * math.cos(t));
    }

    const panels = 4;
    for (var pnl = 0; pnl < panels; pnl++) {
      final xa = x0 + (x1 - x0) * pnl / panels, xb = x0 + (x1 - x0) * (pnl + 1) / panels;
      final col = pnl.isEven ? plastic : mixArgb(plastic, side, 0.6);
      for (var k = 0; k < seg; k++) {
        final mid = arc((xa + xb) / 2, k) + arc((xa + xb) / 2, k + 1);
        final out = V3(0, mid.y / 2, mid.z / 2 - zc);
        b.quadOut(arc(xa, k), arc(xb, k), arc(xb, k + 1), arc(xa, k + 1), col, out);
      }
      // Rib between panels.
      if (pnl > 0) {
        for (var k = 0; k < seg; k++) {
          final mid = arc(xa, k) + arc(xa, k + 1);
          b.quadOut(arc(xa - 0.08, k) + const V3(0, 0.03, 0), arc(xa + 0.08, k) + const V3(0, 0.03, 0),
              arc(xa + 0.08, k + 1) + const V3(0, 0.03, 0), arc(xa - 0.08, k + 1) + const V3(0, 0.03, 0), rib,
              V3(0, mid.y / 2, mid.z / 2 - zc));
        }
      }
    }
    for (final (x, dir) in [(x0, -1.0), (x1, 1.0)]) {
      for (var k = 0; k < seg; k++) {
        final a = V3(x, 0, zc), c1 = arc(x, k), c2 = arc(x, k + 1);
        final n = (c1 - a).cross(c2 - a);
        if (n.x * dir < 0) {
          b.tri(a, c2, c1, side);
        } else {
          b.tri(a, c1, c2, side);
        }
      }
    }
  }

  void _buildHomestead() {
    final b = MeshBuilder();
    // Farmhouse: stone walls, mabati (corrugated iron) gable roof.
    final hs = FarmLayout.house;
    const wall = 0xFFE9DFC7, wallH = 2.9;
    final roof = p.roof, ribs = shadeArgb(p.roof, 0.78);
    b.box(V3(hs.left, 0, hs.top), V3(hs.right, wallH, hs.bottom), wall, top: wall);
    final mz = hs.center.dy, ridge = wallH + 1.7, ov = 0.45;
    final eaveN = V3(0, wallH - 0.1, hs.top - ov), eaveS = V3(0, wallH - 0.1, hs.bottom + ov);
    b.quadOut(V3(hs.left - ov, eaveN.y, eaveN.z), V3(hs.left - ov, ridge, mz), V3(hs.right + ov, ridge, mz),
        V3(hs.right + ov, eaveN.y, eaveN.z), roof, const V3(0, 1, -1));
    b.quadOut(V3(hs.left - ov, eaveS.y, eaveS.z), V3(hs.right + ov, eaveS.y, eaveS.z), V3(hs.right + ov, ridge, mz),
        V3(hs.left - ov, ridge, mz), roof, const V3(0, 1, 1));
    // Corrugation ribs down both slopes.
    for (var x = hs.left - ov + 0.3; x < hs.right + ov - 0.1; x += 0.62) {
      for (final ez in [eaveN.z, eaveS.z]) {
        final out = V3(0, 1, ez < mz ? -1 : 1);
        b.quadOut(V3(x, eaveN.y + 0.03, ez), V3(x + 0.12, eaveN.y + 0.03, ez), V3(x + 0.12, ridge + 0.03, mz),
            V3(x, ridge + 0.03, mz), ribs, out);
      }
    }
    b.tri(V3(hs.left, wallH, hs.top), V3(hs.left, wallH, hs.bottom), V3(hs.left, ridge - 0.05, mz), wall);
    b.tri(V3(hs.right, wallH, hs.bottom), V3(hs.right, wallH, hs.top), V3(hs.right, ridge - 0.05, mz), wall);
    b.boxC(V3(hs.right + 0.03, 1.05, mz + 0.4), const V3(0.08, 2.1, 1.1), 0xFF5B3A26);
    for (final z in [hs.top + 1.2, hs.bottom - 1.2]) {
      b.boxC(V3(hs.right + 0.03, 1.6, z), const V3(0.08, 0.9, 1.0), 0xFF6E8794);
    }
    for (final x in [hs.left + 1.8, hs.right - 2.4]) {
      b.boxC(V3(x, 1.6, hs.bottom + 0.03), const V3(1.0, 0.9, 0.08), 0xFF6E8794);
    }
    // Water tank on a stand.
    final t = FarmLayout.tank;
    b.boxC(V3(t.dx, 0.6, t.dy), const V3(1.9, 1.2, 1.9), 0xFF8E8A80);
    b.cylinder(V3(t.dx, 1.2, t.dy), 0.95, 1.9, 0xFF26292D, seg: 14, top: 0xFF33363A);
    b.cylinder(V3(t.dx, 3.1, t.dy), 0.3, 0.12, 0xFF33363A, seg: 8);
    _outbuilding(b);
    _buildings = b.build();

    final pole = MeshBuilder()
      ..cylinder(V3(FarmLayout.windsock.dx, 0, FarmLayout.windsock.dy), 0.055, 5.3, 0xFFC4CACF, seg: 8)
      ..sphere(V3(FarmLayout.windsock.dx, 5.32, FarmLayout.windsock.dy), 0.08, 0xFFE3E6E8, seg: 6, rings: 4);
    _pole = pole.build();
    final sk = MeshBuilder();
    for (var i = 0; i < 4; i++) {
      final r0 = 0.34 - 0.04 * i, r1 = 0.34 - 0.04 * (i + 1);
      sk.transform = Xf.rotZ(-math.pi / 2) * Xf.translate(0, i * 0.42, 0);
      sk.cylinder(V3.zero, r0, 0.42, i.isEven ? 0xFFF07534 : 0xFFF5F1E9, seg: 10, rTop: r1, caps: false);
    }
    sk.transform = null;
    _sock = sk.build(doubleSided: true);
  }

  void _outbuilding(MeshBuilder b) {
    final o = FarmLayout.outbuilding;
    final roof = p.roof;
    switch (p.extra) {
      case Outbuilding.cowShed:
        // Zero-grazing unit: half walls, posts and a lean-to mabati roof.
        const stone = 0xFFD9CFB8;
        b.box(V3(o.left, 0, o.top), V3(o.right, 1.0, o.top + 0.25), stone);
        b.box(V3(o.left, 0, o.top), V3(o.left + 0.25, 1.0, o.bottom), stone);
        b.box(V3(o.right - 0.25, 0, o.top), V3(o.right, 1.0, o.bottom), stone);
        for (final x in [o.left + 0.1, o.right - 0.1]) {
          for (final z in [o.top + 0.1, o.bottom - 0.1]) {
            b.boxC(V3(x, 1.4, z), V3(0.16, z < o.center.dy ? 2.8 : 2.3, 0.16), 0xFF6B5038);
          }
        }
        b.quadOut(V3(o.left - 0.3, 2.85, o.top - 0.3), V3(o.right + 0.3, 2.85, o.top - 0.3),
            V3(o.right + 0.3, 2.3, o.bottom + 0.4), V3(o.left - 0.3, 2.3, o.bottom + 0.4), roof, V3.up);
        // Two Friesian cows grazing outside.
        for (final (cx, cz, yaw) in [(o.left + 1.6, o.bottom + 3.0, 0.4), (o.right - 1.2, o.bottom + 4.2, -0.9)]) {
          b.transform = Xf.pose(V3(cx, 0, cz), yaw: yaw);
          b.ellipsoid(const V3(0, 1.05, 0), 0.42, 0.42, 0.85, 0xFFF3F1EA, bottom: 0xFFDCD8CE, seg: 8, rings: 5);
          b.ellipsoid(const V3(0.12, 1.2, 0.2), 0.34, 0.3, 0.42, 0xFF26272A, seg: 6, rings: 4);
          b.ellipsoid(const V3(-0.1, 1.1, -0.45), 0.36, 0.28, 0.3, 0xFF26272A, seg: 6, rings: 4);
          b.boxC(const V3(0, 1.15, -1.0), const V3(0.32, 0.36, 0.48), 0xFF2B2B2E);
          for (final lx in [-0.24, 0.24]) {
            for (final lz in [-0.55, 0.55]) {
              b.boxC(V3(lx, 0.36, lz), const V3(0.12, 0.72, 0.12), 0xFFEDEAE2);
            }
          }
          b.transform = null;
        }
      case Outbuilding.silos:
        for (final x in [o.left + 1.9, o.right - 1.9]) {
          final c = V3(x, 0, o.center.dy);
          b.cylinder(c, 1.75, 8.5, 0xFFC9CED3, seg: 16, sideTop: 0xFFDDE1E4);
          b.cone(c + const V3(0, 8.5, 0), 1.85, 1.6, 0xFFB7BDC2, seg: 16, smooth: true);
          for (final y in [2.5, 5.0, 7.5]) {
            b.cylinder(c + V3(0, y, 0), 1.79, 0.12, 0xFFA9B0B5, seg: 16, caps: false);
          }
        }
        b.box(V3(o.left + 3.3, 0, o.top + 0.6), V3(o.right - 3.3, 4.5, o.bottom - 0.6), 0xFF9EA5AA);
      case Outbuilding.store:
        const stone = 0xFFD8CDB5;
        b.box(V3(o.left, 0, o.top), V3(o.right, 3.2, o.bottom), stone);
        final mz = o.center.dy;
        b.quadOut(V3(o.left - 0.3, 3.1, o.top - 0.4), V3(o.left - 0.3, 4.4, mz), V3(o.right + 0.3, 4.4, mz),
            V3(o.right + 0.3, 3.1, o.top - 0.4), roof, const V3(0, 1, -1));
        b.quadOut(V3(o.left - 0.3, 3.1, o.bottom + 0.4), V3(o.right + 0.3, 3.1, o.bottom + 0.4),
            V3(o.right + 0.3, 4.4, mz), V3(o.left - 0.3, 4.4, mz), roof, const V3(0, 1, 1));
        b.tri(V3(o.left, 3.2, o.top), V3(o.left, 3.2, o.bottom), V3(o.left, 4.35, mz), stone);
        b.tri(V3(o.right, 3.2, o.bottom), V3(o.right, 3.2, o.top), V3(o.right, 4.35, mz), stone);
        b.boxC(V3(o.right + 0.03, 1.3, mz), const V3(0.08, 2.6, 2.4), 0xFF3F5B7A);
      case Outbuilding.maizeCrib:
        // Raised wire crib full of maize cobs, mabati roof.
        b.box(V3(o.left + 0.5, 0.6, o.center.dy - 0.8), V3(o.right - 0.5, 3.4, o.center.dy + 0.8), 0xFFE0A63A,
            top: 0xFFE8B54C);
        for (final x in [o.left + 0.5, o.right - 0.5, o.center.dx]) {
          for (final z in [o.center.dy - 0.85, o.center.dy + 0.85]) {
            b.boxC(V3(x, 1.8, z), const V3(0.12, 3.6, 0.12), 0xFF6B5038);
          }
        }
        b.quadOut(V3(o.left, 3.9, o.center.dy - 1.4), V3(o.right, 3.9, o.center.dy - 1.4),
            V3(o.right, 3.5, o.center.dy + 1.4), V3(o.left, 3.5, o.center.dy + 1.4), roof, V3.up);
    }
  }

  void _buildTrees() {
    const trunk = 0xFF7D4F2B;
    final cypress = MeshBuilder()
      ..cylinder(V3.zero, 0.2, 1.3, trunk, seg: 6)
      ..cone(const V3(0, 1.0, 0), 1.45, 2.8, 0xFF2F7E3C, tip: 0xFF44984C, seg: 7, bottom: 0xFF256A31)
      ..cone(const V3(0, 2.5, 0), 1.1, 2.4, 0xFF2F7E3C, tip: 0xFF44984C, seg: 7, bottom: 0xFF256A31)
      ..cone(const V3(0, 3.8, 0), 0.78, 2.0, 0xFF2F7E3C, tip: 0xFF44984C, seg: 7, bottom: 0xFF256A31);
    final cypressLo = MeshBuilder()
      ..cylinder(V3.zero, 0.2, 1.2, trunk, seg: 5, caps: false)
      ..cone(const V3(0, 1.0, 0), 1.35, 4.6, 0xFF2F7E3C, tip: 0xFF44984C, seg: 6);

    const leafTop = 0xFF6BB955, leafBottom = 0xFF3F8B37;
    final round = MeshBuilder()
      ..cylinder(V3.zero, 0.24, 2.3, trunk, seg: 6, rTop: 0.18)
      ..sphere(const V3(0, 3.35, 0), 1.75, leafTop, bottom: leafBottom, seg: 9, rings: 6)
      ..sphere(const V3(-1.0, 2.75, 0.45), 1.28, leafTop, bottom: leafBottom, seg: 8, rings: 5)
      ..sphere(const V3(1.0, 2.85, -0.35), 1.32, leafTop, bottom: leafBottom, seg: 8, rings: 5);
    final roundLo = MeshBuilder()
      ..cylinder(V3.zero, 0.24, 2.0, trunk, seg: 5, caps: false)
      ..ellipsoid(const V3(0, 3.1, 0), 2.2, 1.75, 2.0, leafTop, bottom: leafBottom, seg: 7, rings: 4);

    const gumTop = 0xFF84AA7E, gumBottom = 0xFF4E7D55, bark = 0xFFD8D0BF;
    final gum = MeshBuilder()
      ..cylinder(V3.zero, 0.24, 7.6, bark, seg: 6, rTop: 0.12)
      ..ellipsoid(const V3(0, 8.3, 0), 1.6, 2.4, 1.5, gumTop, bottom: gumBottom, seg: 8, rings: 5)
      ..ellipsoid(const V3(0.7, 6.6, 0.3), 1.2, 1.6, 1.1, gumTop, bottom: gumBottom, seg: 7, rings: 4)
      ..ellipsoid(const V3(-0.5, 9.8, -0.2), 1.0, 1.5, 1.0, gumTop, bottom: gumBottom, seg: 7, rings: 4);
    final gumLo = MeshBuilder()
      ..cylinder(V3.zero, 0.22, 6.5, bark, seg: 5, caps: false)
      ..ellipsoid(const V3(0, 8.0, 0), 1.8, 3.0, 1.7, gumTop, bottom: gumBottom, seg: 6, rings: 4);

    const acTop = 0xFF8BAA52, acBottom = 0xFF5B7C36, acBark = 0xFF5E4632;
    final acacia = MeshBuilder()
      ..cylinder(V3.zero, 0.17, 2.4, acBark, seg: 6, rTop: 0.12)
      ..ellipsoid(const V3(0, 3.75, 0), 3.4, 0.72, 3.1, acTop, bottom: acBottom, seg: 10, rings: 4)
      ..ellipsoid(const V3(1.1, 4.0, 0.7), 2.0, 0.5, 1.8, acTop, bottom: acBottom, seg: 8, rings: 3);
    for (final (dx, dz) in [(1.2, 0.3), (-1.1, -0.4), (0.2, 1.0)]) {
      acacia.transform = Xf.alongY(const V3(0, 2.2, 0), V3(dx, 3.5, dz));
      acacia.box(const V3(-0.07, 0, -0.07), V3(0.07, math.sqrt(dx * dx + 1.69 + dz * dz), 0.07), acBark);
    }
    acacia.transform = null;
    final acaciaLo = MeshBuilder()
      ..cylinder(V3.zero, 0.17, 3.4, acBark, seg: 5, caps: false)
      ..ellipsoid(const V3(0, 3.75, 0), 3.4, 0.75, 3.1, acTop, bottom: acBottom, seg: 8, rings: 3);

    MeshBuilder banana(int leaves) {
      final b = MeshBuilder()..cylinder(V3.zero, 0.2, 2.0, 0xFF7D8E48, seg: 6, rTop: 0.15);
      for (var i = 0; i < leaves; i++) {
        final a = i * math.pi * 2 / leaves + 0.3;
        final c = math.cos(a), s = math.sin(a);
        final px = -s * 0.28, pz = c * 0.28; // leaf half-width direction
        final base = const V3(0, 2.0, 0);
        final mid = V3(c * 1.1, 2.75, s * 1.1);
        final tip = V3(c * 2.2, 2.15, s * 2.2);
        b.tri(base, mid + V3(px, 0, pz), mid - V3(px, 0, pz), 0xFF6DB540);
        b.tri(mid + V3(px, 0, pz), tip, mid - V3(px, 0, pz), 0xFF86C952);
      }
      return b;
    }

    _protos = {
      TreeKind.round: (round.build(), roundLo.build()),
      TreeKind.pine: (cypress.build(), cypressLo.build()),
      TreeKind.eucalyptus: (gum.build(), gumLo.build()),
      TreeKind.acacia: (acacia.build(), acaciaLo.build()),
      TreeKind.banana: (banana(7).build(doubleSided: true), banana(4).build(doubleSided: true)),
    };

    final shadows = MeshBuilder();
    final shadowCol = withAlpha(0xFF1E3A18, 0.17);
    _treeXf = [];
    for (final t in _trees) {
      _treeXf.add(Xf.pose(V3(t.x, t.y, t.z), yaw: t.yaw, scale: t.scale));
      if (t.y == 0 && math.sqrt(t.x * t.x + t.z * t.z) < 110) {
        final r = switch (t.kind) {
              TreeKind.acacia => 3.3,
              TreeKind.round || TreeKind.eucalyptus => 2.0,
              TreeKind.banana => 1.6,
              TreeKind.pine => 1.45,
            } *
            t.scale;
        shadows.disc(V3(t.x + 0.7 * t.scale, 0.07, t.z + 0.45 * t.scale), r, shadowCol,
            seg: 10, rz: r * 0.82, edge: withAlpha(0xFF1E3A18, 0.02));
      }
    }
    // Orchard trees cast shadows too.
    for (final f in p.fields.where((f) => f.style.form == CropForm.orchard)) {
      final s = f.style;
      for (var z = f.rect.top + s.spacing / 2; z < f.rect.bottom; z += s.spacing) {
        for (var x = f.rect.left + s.spacing / 2; x < f.rect.right; x += s.spacing) {
          shadows.disc(V3(x + 0.6, 0.07, z + 0.4), 2.1, shadowCol, seg: 10, rz: 1.8, edge: withAlpha(0xFF1E3A18, 0.02));
        }
      }
    }
    _treeShadows = shadows.build();
  }

  void _buildScenery() {
    // Distant tree line hugging the horizon (drawn around the camera).
    final hz = MeshBuilder();
    final hr = math.Random(5);
    for (var i = 0; i < 64; i++) {
      final ang = i / 64 * math.pi * 2 + hr.nextDouble() * 0.05;
      final d = 330 + hr.nextDouble() * 30;
      final rx = 14 + hr.nextDouble() * 14, ry = 4 + hr.nextDouble() * 5;
      final col = mixArgb(0xFF86B68A, 0xFF9AC59C, hr.nextDouble());
      hz.ellipsoid(V3(math.cos(ang) * d, p.hills * 0.5 - 1.5, math.sin(ang) * d), rx, ry, rx * 0.7, col,
          bottom: col, seg: 6, rings: 2, phiMax: math.pi / 2, smooth: false);
    }
    _horizon = hz.build(unlit: true);

    final cl = MeshBuilder();
    final cr = math.Random(3);
    for (final ang in const [-0.25, 0.35, 0.9, 1.9, 2.7, 3.6, 4.4, 5.3]) {
      final d = 430 + cr.nextDouble() * 60;
      final cx = math.cos(ang) * d, cz = math.sin(ang) * d, cy = 80 + cr.nextDouble() * 55;
      final n = 3 + cr.nextInt(3);
      for (var k = 0; k < n; k++) {
        final r = 14 + cr.nextDouble() * 12;
        final off = (k - n / 2) * 15.0;
        cl.ellipsoid(V3(cx - math.sin(ang) * off, cy + cr.nextDouble() * 8, cz + math.cos(ang) * off), r, r * 0.72, r,
            0xFFFFFFFF,
            bottom: 0xFFE2EDF3, seg: 7, rings: 4);
      }
    }
    _clouds = cl.build(unlit: true);

    // County backdrop: highland ridges, the Rift escarpment or Mt Elgon.
    final bd = MeshBuilder();
    final br = math.Random(9);
    void ridge(V3 from, V3 to, double hMin, double hMax, int top, int base, {int n = 40, double flat = 0}) {
      double hAt(int i) {
        final t = i / n;
        final wave = 0.5 + 0.3 * math.sin(t * 9 + 1.3) + 0.2 * math.sin(t * 23);
        final raw = hMin + (hMax - hMin) * (wave + br.nextDouble() * 0.15);
        return flat > 0 ? math.min(raw, hMin + (hMax - hMin) * flat) : raw;
      }

      final hs = [for (var i = 0; i <= n; i++) hAt(i)];
      for (var i = 0; i < n; i++) {
        final a = V3.lerp(from, to, i / n), b2 = V3.lerp(from, to, (i + 1) / n);
        final ta = a + V3(0, hs[i], 0), tb = b2 + V3(0, hs[i + 1], 0);
        bd.tri(a, ta, tb, base, top, top);
        bd.tri(a, tb, b2, base, top, base);
      }
    }

    switch (p.backdrop) {
      case Backdrop.hills:
        ridge(const V3(-520, -2, -420), const V3(520, -2, -440), 45, 95, 0xFF9DBBA3, 0xFF7FA683);
        ridge(const V3(470, -2, -380), const V3(480, -2, 420), 30, 70, 0xFFA5C1AA, 0xFF86AB8A);
      case Backdrop.flat:
        ridge(const V3(-520, -2, -470), const V3(520, -2, -470), 14, 30, 0xFFAFC7B3, 0xFF97B79C);
        ridge(const V3(-520, -2, 470), const V3(520, -2, 470), 10, 24, 0xFFAFC7B3, 0xFF97B79C);
      case Backdrop.escarpment:
        // The Mau escarpment to the west, the far Rift wall to the east.
        ridge(const V3(-330, -2, -560), const V3(-330, -2, 560), 70, 115, 0xFF9DB29C, 0xFF7E9A7E,
            n: 46, flat: 0.75);
        ridge(const V3(420, -2, -560), const V3(420, -2, 560), 45, 75, 0xFFB3C3B4, 0xFF98AD99, n: 40, flat: 0.8);
      case Backdrop.mountain:
        // Mt Elgon: a broad shield to the north-west.
        bd.cylinder(const V3(-300, -4, -470), 330, 175, 0xFF8FA6A8,
            rTop: 85, seg: 18, smooth: false, top: 0xFFB2C3C4, sideTop: 0xFFA8BBBD);
        bd.cylinder(const V3(-180, -4, -420), 150, 95, 0xFF95ACAD, rTop: 40, seg: 14, smooth: false, top: 0xFFB2C3C4);
        ridge(const V3(300, -2, -470), const V3(520, -2, 300), 20, 45, 0xFFAFC5B3, 0xFF97B79C);
    }
    _backdrop = bd.build(doubleSided: true, unlit: true);

    // Flamingos on the lake shore (Nakuru).
    final fl = MeshBuilder();
    if (p.lake) {
      final r = math.Random(21);
      for (var i = 0; i < 46; i++) {
        final a = -0.4 + r.nextDouble() * 2.6;
        final k = 0.72 + r.nextDouble() * 0.22;
        final x = FarmLayout.pond.dx + math.cos(a) * FarmLayout.pondRx * k;
        final z = FarmLayout.pond.dy + math.sin(a) * FarmLayout.pondRz * k;
        fl.ellipsoid(V3(x, 0.55, z), 0.22, 0.16, 0.32, 0xFFF4A6BE, bottom: 0xFFE07F9F, seg: 5, rings: 3);
        fl.cylinder(V3(x, 0.05, z), 0.025, 0.45, 0xFFE07F9F, seg: 3, caps: false);
        fl.sphere(V3(x, 0.85, z - 0.18), 0.07, 0xFFF4A6BE, seg: 5, rings: 3);
      }
    }
    _flamingos = fl.build();
  }

  void _buildPadExtras() {
    final pd = FarmLayout.pad;
    const edge = 4.25;
    final spots = [
      for (final (dx, dz) in [(-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0)])
        V3(pd.dx + dx * edge, 0, pd.dy + dz * edge),
    ];
    final base = MeshBuilder(), glow = MeshBuilder();
    for (final s in spots) {
      base.cylinder(s, 0.16, 0.14, 0xFF3A3E43, seg: 8, top: 0xFF55595E);
      glow.disc(s + const V3(0, 0.16, 0), 0.32, 0xFF7BFFA9, seg: 10, edge: withAlpha(0xFF7BFFA9, 0));
    }
    _padLightBases = base.build();
    _padLights = glow.build(unlit: true, doubleSided: true);
    _targetRing = (MeshBuilder()..ring(V3(pd.dx, 0.075, pd.dy), 2.45, 2.8, 0xFF5BE38F, seg: 48)).build(unlit: true);
    _dust = (MeshBuilder()
          ..ring(V3.zero, 0.7, 1.0, withAlpha(0xFFE3D2B0, 0.0), outer: withAlpha(0xFFE3D2B0, 0.55), seg: 32)
          ..disc(V3.zero, 0.7, withAlpha(0xFFE3D2B0, 0.25), seg: 32, edge: withAlpha(0xFFE3D2B0, 0.0)))
        .build(unlit: true, doubleSided: true);
  }

  // ----------------------------------------------------------------- render

  /// Paints the sky gradient, haze and sun behind the 3D scene.
  static void paintSky(Canvas canvas, Size size, Renderer3D r) {
    final hy = r.horizonY;
    final top = hy - r.focal * 1.4;
    final sky = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [skyTop, skyMid, skyHorizon],
        stops: [0, 0.55, 1],
      ).createShader(Rect.fromLTRB(0, top, size.width, hy + 1));
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, hy.clamp(0, size.height) + 1), sky);
    if (hy < size.height) {
      canvas.drawRect(Rect.fromLTRB(0, math.max(0, hy), size.width, size.height), Paint()..color = hazeGround);
    }
    final sun = r.projectDir(light.sunDir.normalized());
    if (sun != null && sun.dy < hy) {
      final g = Paint()
        ..shader = RadialGradient(colors: [
          const Color(0xFFFFF4C2).withValues(alpha: 0.85),
          const Color(0xFFFFF4C2).withValues(alpha: 0.0),
        ]).createShader(Rect.fromCircle(center: sun, radius: 62));
      canvas.drawCircle(sun, 62, g);
      canvas.drawCircle(sun, 17, Paint()..color = const Color(0xFFFFE07C));
      canvas.drawCircle(sun, 13, Paint()..color = const Color(0xFFFFE89A));
    }
  }

  /// [landing] (0..1) lights up the helipad guidance; [dustAge] (seconds
  /// since touchdown) plays the rotor-wash dust ring.
  void addTo(Renderer3D r, V3 eye, double time, {double treeLod = 80, double landing = 0, double? dustAge}) {
    final id = Xf.identity();
    r.add(_backdrop, id, layer: Layer.object, fog: false);
    r.add(_horizon, Xf.translate(eye.x, 0, eye.z), layer: Layer.object, fog: false);
    r.add(_clouds, Xf.translate(eye.x * 0.6, 0, eye.z * 0.6), layer: Layer.object, fog: false);
    for (final t in _terrain) {
      r.add(t, id, layer: Layer.terrain);
    }
    r.add(_ground, id, layer: Layer.ground);
    r.add(_detail, id, layer: Layer.detail);
    r.add(_decal, id, layer: Layer.decal);
    r.add(_treeShadows, id, layer: Layer.shadow);
    r.add(_buildings, id);
    r.add(_orchard, id);
    r.add(_flamingos, id);
    r.add(_pole, id);
    r.add(_padLightBases, id);
    final ws = FarmLayout.windsock;
    final flutter = math.sin(time * 2.3) * 0.12 + math.sin(time * 5.1) * 0.04;
    r.add(_sock, Xf.pose(V3(ws.dx, 5.05, ws.dy), yaw: 0.35 + flutter, roll: -0.12 + flutter * 0.4));

    if (landing > 0.01) {
      final pulse = 0.55 + 0.45 * math.sin(time * 5.5);
      r.add(_targetRing, id, layer: Layer.decal, opacity: landing * (0.55 + 0.45 * pulse));
      final blink = (time * 2.2).floor().isEven ? 1.0 : 0.35;
      r.add(_padLights, id, layer: Layer.glass, opacity: landing * blink, fog: false);
    }
    if (dustAge != null && dustAge < 1.6) {
      final k = dustAge / 1.6;
      final pd = FarmLayout.pad;
      r.add(_dust, Xf.translate(pd.dx, 0.12, pd.dy) * Xf.scale(1.5 + k * 5.5, 1, 1.5 + k * 5.5),
          layer: Layer.glass, opacity: (1 - k) * 0.9);
    }

    final lod2 = treeLod * treeLod;
    for (var i = 0; i < _trees.length; i++) {
      final t = _trees[i];
      final dx = t.x - eye.x, dz = t.z - eye.z;
      final (hi, lo) = _protos[t.kind]!;
      r.add(dx * dx + dz * dz < lod2 ? hi : lo, _treeXf[i]);
    }
  }
}
