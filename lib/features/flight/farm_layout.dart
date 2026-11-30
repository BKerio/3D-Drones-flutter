import 'dart:math' as math;
import 'dart:ui';

import 'farm_profiles.dart';

export 'farm_profiles.dart';

class TreeSpot {
  const TreeSpot(this.x, this.y, this.z, this.kind, this.scale, this.yaw);

  final double x, y, z;
  final TreeKind kind;
  final double scale;
  final double yaw;
}

/// Geometry every county farm shares (meters, x = east, z = south): a 2x2
/// field block crossed by murram paths, the helipad to the west, the
/// homestead behind it and water to the north-east. The scan route,
/// spraying and landing all rely on these positions.
abstract final class FarmLayout {
  static const rowCount = 30;
  static const scanAltitude = 12.0;
  static const cruiseAltitude = 18.0;

  /// Light grass margin around the four fields.
  static const block = Rect.fromLTRB(-36.5, -29.5, 36.5, 29.5);

  static const pathNS = Rect.fromLTRB(-2.6, -31, 2.6, 31);
  static const pathEW = Rect.fromLTRB(-58, -2.6, 41, 2.6);

  /// Helipad centre and half size.
  static const pad = Offset(-55, 0);
  static const padHalf = 4.6;
  static const apron = Rect.fromLTRB(-61.5, -6.5, -48.5, 6.5);

  static const pond = Offset(47, -15);
  static const pondRx = 7.5;
  static const pondRz = 4.8;

  /// Farmhouse, water tank and the county-specific outbuilding.
  static const house = Rect.fromLTRB(-75, 7, -66, 13.5);
  static const tank = Offset(-63.4, 10.6);
  static const outbuilding = Rect.fromLTRB(-67, -13.5, -60, -8);
  static const windsock = Offset(-50, 5.4);

  static FarmField? fieldAt(FarmProfile p, double x, double z) {
    for (final f in p.fields) {
      if (f.rect.inflate(1.5).contains(Offset(x, z))) return f;
    }
    return null;
  }

  /// Top of the crop canopy (m) where overlays should be drawn.
  static double canopyAt(FarmProfile p, double x, double z) {
    for (final f in p.fields) {
      if (f.rect.contains(Offset(x, z))) return f.style.overlayHeight;
    }
    return 0.05;
  }

  /// Terrain height: flat around the farm, rolling hills further out.
  static double heightAt(FarmProfile p, double x, double z) {
    if (p.hills <= 0) return 0;
    final d = math.sqrt((x + 10) * (x + 10) + z * z);
    if (d < 85) return 0;
    final k = _smooth(85, 155, d);
    final n = 0.55 +
        0.45 * math.sin(x * 0.018 + 0.7) * math.cos(z * 0.015 - 0.4) +
        0.25 * math.sin((x - z) * 0.031 + 1.1);
    return p.hills * k * n.clamp(0.0, 1.3);
  }

  static double _smooth(double a, double b, double x) {
    final t = ((x - a) / (b - a)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  /// Acres shown to the farmer for a field.
  static double acres(FarmProfile p, FarmField f) => p.acresPerField * f.rect.width * f.rect.height / 690;

  static final Map<County, List<TreeSpot>> _trees = {};

  static List<TreeSpot> trees(FarmProfile p) => _trees.putIfAbsent(p.county, () => _makeTrees(p));

  static List<TreeSpot> _makeTrees(FarmProfile p) {
    final r = math.Random(11 + p.county.index * 7);
    final out = <TreeSpot>[];
    double j(double a) => (r.nextDouble() * 2 - 1) * a;
    final kinds = p.trees.entries.toList();
    final total = kinds.fold(0.0, (a, e) => a + e.value);
    TreeKind pick() {
      var v = r.nextDouble() * total;
      for (final e in kinds) {
        v -= e.value;
        if (v <= 0) return e.key;
      }
      return kinds.last.key;
    }

    bool clear(double x, double z) {
      if (block.inflate(5).contains(Offset(x, z))) return false;
      if (pathEW.inflate(4).contains(Offset(x, z))) return false;
      if (apron.inflate(6).contains(Offset(x, z))) return false;
      if (house.inflate(4).contains(Offset(x, z)) || outbuilding.inflate(4).contains(Offset(x, z))) {
        return false;
      }
      if ((Offset(x, z) - tank).distance < 4) return false;
      final dx = (x - pond.dx) / (pondRx + 5), dz = (z - pond.dy) / (pondRz + 5);
      if (dx * dx + dz * dz < 1) return false;
      return true;
    }

    void add(double x, double z, double s) {
      if (!clear(x, z)) return;
      final kind = pick();
      final scale = kind == TreeKind.acacia ? s * 0.9 : s;
      out.add(TreeSpot(x, heightAt(p, x, z), z, kind, scale, r.nextDouble() * math.pi * 2));
    }

    double s() => 1.25 + r.nextDouble() * 0.5;

    // Tree belts (windbreaks) north and south of the fields.
    for (var x = -92.0; x <= 92; x += 4.6 + r.nextDouble() * 1.8) {
      add(x + j(1.2), -42 + j(2.6), s());
      add(x + j(1.2) + 2.2, 42 + j(2.6), s());
    }
    for (var x = -86.0; x <= 86; x += 8 + r.nextDouble() * 4) {
      add(x + j(2), -51 + j(3), s());
      add(x + j(2), 51 + j(3), s());
    }
    // East belt beyond the water.
    for (var z = -38.0; z <= 38; z += 5 + r.nextDouble() * 2) {
      add(60 + j(3), z + j(1), s());
      add(68 + j(3), z + j(2), s());
    }
    // Around the homestead, framing the path east.
    for (final q in const [
      Offset(-44, -12), Offset(-45, -19), Offset(-42, -25), Offset(-50, -21), Offset(-58, -20),
      Offset(-66, -23), Offset(-44, 12), Offset(-46, 19), Offset(-41, 25), Offset(-52, 22),
      Offset(-60, 24), Offset(-82, -4), Offset(-83, 6), Offset(-79, 18), Offset(-77, -16),
    ]) {
      add(q.dx + j(1), q.dy + j(1), s());
    }
    // Scattered woods further out.
    for (var i = 0; i < 210; i++) {
      final a = r.nextDouble() * math.pi * 2;
      final d = 88 + math.pow(r.nextDouble(), 0.8) * 150;
      add(math.cos(a) * d, math.sin(a) * d, 1.2 + r.nextDouble() * 0.8);
    }
    return out;
  }
}
