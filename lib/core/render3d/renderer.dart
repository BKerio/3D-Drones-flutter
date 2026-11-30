import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'math3d.dart';
import 'mesh.dart';

/// Draw layers. Lower layers are always painted first; inside a layer
/// triangles are painted far to near.
abstract final class Layer {
  static const terrain = 0;
  static const ground = 1; // fields, paths, pond, apron
  static const detail = 2; // crop rows, pad slab
  static const decal = 3; // pad markings, finding patches
  static const overlay = 4; // scanned swath, finding rings
  static const shadow = 5;
  static const object = 6;
  static const glass = 7; // translucent things: beams, rotor blur, spray
  static const count = 8;
}

class Camera3D {
  Camera3D({required this.eye, required this.target, this.fovY = 0.9, this.near = 0.12, this.far = 900});

  V3 eye;
  V3 target;

  /// Vertical field of view in radians.
  double fovY;
  double near;
  double far;
}

class Light3D {
  const Light3D({
    this.sunDir = const V3(0.45, 0.78, 0.35),
    this.ambient = 0.66,
    this.diffuse = 0.48,
    this.hemi = 0.35,
    this.fogColor = 0xFFBFDDD2,
    this.fogNear = 60,
    this.fogFar = 420,
    this.fogMax = 0.0,
  });

  /// Direction pointing towards the sun (need not be normalized).
  final V3 sunDir;
  final double ambient;
  final double diffuse;

  /// How much darker downward facing surfaces get (0..1).
  final double hemi;
  final int fogColor;
  final double fogNear;
  final double fogFar;
  final double fogMax;
}

/// A tiny software 3D pipeline: transforms, flat/Gouraud lighting, fog,
/// near-plane clipping and painter's-algorithm sorting. Output is a single
/// [ui.Vertices] batch drawn with [ui.Canvas.drawVertices].
class Renderer3D {
  static const _depthBuckets = 8192;

  // Camera.
  double _ex = 0, _ey = 0, _ez = 0;
  double _rx = 1, _ry = 0, _rz = 0;
  double _ux = 0, _uy = 1, _uz = 0;
  double _fx = 0, _fy = 0, _fz = -1;
  double _focal = 1, _cx = 0, _cy = 0, _w = 1, _h = 1;
  double _near = 0.1, _far = 900;
  double _tanX = 1, _tanY = 1;

  // Light.
  double _lx = 0, _ly = 1, _lz = 0, _amb = 0.6, _dif = 0.5, _hemi = 0.3;
  int _fogR = 0, _fogG = 0, _fogB = 0;
  double _fogNear = 0, _fogFar = 1, _fogMax = 0;

  // Per-triangle staging buffers.
  Float32List _xy = Float32List(6 * 4096);
  Int32List _cols = Int32List(3 * 4096);
  Int32List _keys = Int32List(4096);
  int _n = 0;

  Float32List _outXy = Float32List(6 * 4096);
  Int32List _outCols = Int32List(3 * 4096);
  final Int32List _counts = Int32List(Layer.count * _depthBuckets + 1);

  // Scratch for clipping (cx, cy, cz, argb) x 4.
  final Float64List _cv = Float64List(12);
  final Int32List _cc = Int32List(3);
  final Float64List _clipOut = Float64List(16);
  final Int32List _clipCol = Int32List(4);

  int get triangleCount => _n;

  double get focal => _focal;

  void begin(Camera3D cam, double width, double height, Light3D light) {
    _n = 0;
    _w = width;
    _h = height;
    _cx = width / 2;
    _cy = height / 2;
    _near = cam.near;
    _far = cam.far;
    _focal = (height / 2) / math.tan(cam.fovY / 2);
    _tanY = math.tan(cam.fovY / 2);
    _tanX = _tanY * width / height;

    _ex = cam.eye.x;
    _ey = cam.eye.y;
    _ez = cam.eye.z;
    final f = (cam.target - cam.eye).normalized();
    var r = f.cross(V3.up);
    if (r.length < 1e-6) r = const V3(1, 0, 0);
    r = r.normalized();
    final u = r.cross(f);
    _fx = f.x;
    _fy = f.y;
    _fz = f.z;
    _rx = r.x;
    _ry = r.y;
    _rz = r.z;
    _ux = u.x;
    _uy = u.y;
    _uz = u.z;

    final l = light.sunDir.normalized();
    _lx = l.x;
    _ly = l.y;
    _lz = l.z;
    _amb = light.ambient;
    _dif = light.diffuse;
    _hemi = light.hemi;
    _fogR = (light.fogColor >> 16) & 0xFF;
    _fogG = (light.fogColor >> 8) & 0xFF;
    _fogB = light.fogColor & 0xFF;
    _fogNear = light.fogNear;
    _fogFar = light.fogFar;
    _fogMax = light.fogMax;
  }

  /// Projects a world point. Returns null when behind the camera.
  ui.Offset? project(V3 p) {
    final dx = p.x - _ex, dy = p.y - _ey, dz = p.z - _ez;
    final z = dx * _fx + dy * _fy + dz * _fz;
    if (z < _near) return null;
    final x = dx * _rx + dy * _ry + dz * _rz;
    final y = dx * _ux + dy * _uy + dz * _uz;
    return ui.Offset(_cx + x / z * _focal, _cy - y / z * _focal);
  }

  /// Projects a direction at infinity (e.g. the sun).
  ui.Offset? projectDir(V3 d) {
    final z = d.x * _fx + d.y * _fy + d.z * _fz;
    if (z <= 1e-4) return null;
    final x = d.x * _rx + d.y * _ry + d.z * _rz;
    final y = d.x * _ux + d.y * _uy + d.z * _uz;
    return ui.Offset(_cx + x / z * _focal, _cy - y / z * _focal);
  }

  /// Screen-space y of the horizon (camera never rolls).
  double get horizonY {
    final horiz = math.sqrt(_fx * _fx + _fz * _fz);
    if (horiz < 1e-6) return _fy < 0 ? -1e6 : 1e6;
    // Direction straight ahead but level.
    final hx = _fx / horiz, hz = _fz / horiz;
    final z = hx * _fx + hz * _fz;
    final y = hx * _ux + hz * _uz;
    return _cy - y / z * _focal;
  }

  void _ensure(int extra) {
    final need = _n + extra;
    if (need <= _keys.length) return;
    var cap = _keys.length;
    while (cap < need) {
      cap *= 2;
    }
    _xy = Float32List(cap * 6)..setRange(0, _n * 6, _xy);
    _cols = Int32List(cap * 3)..setRange(0, _n * 3, _cols);
    _keys = Int32List(cap)..setRange(0, _n, _keys);
  }

  /// Adds a mesh instance.
  ///
  /// [opacity] multiplies vertex alpha. [tint] (ARGB, alpha = strength) is
  /// mixed into the lit color. [fog] can be disabled for sky objects.
  void add(Mesh mesh, Xf xf,
      {int layer = Layer.object,
      double opacity = 1,
      bool fog = true,
      int tint = 0,
      double lightBoost = 0}) {
    final tc = mesh.triCount;
    if (tc == 0 || opacity <= 0.003) return;
    final m = xf.m;

    // Bounding sphere culling.
    final bc = xf.apply(mesh.center);
    final br = mesh.radius * xf.maxScale + 0.01;
    final bdx = bc.x - _ex, bdy = bc.y - _ey, bdz = bc.z - _ez;
    final bz = bdx * _fx + bdy * _fy + bdz * _fz;
    if (bz < _near - br || bz > _far + br) return;
    final bx = bdx * _rx + bdy * _ry + bdz * _rz;
    final by = bdx * _ux + bdy * _uy + bdz * _uz;
    final kx = math.sqrt(1 + _tanX * _tanX), ky = math.sqrt(1 + _tanY * _tanY);
    if (bx.abs() - br * kx > bz * _tanX) return;
    if (by.abs() - br * ky > bz * _tanY) return;

    _ensure(tc * 2);
    final pos = mesh.pos, nrm = mesh.nrm, col = mesh.col;
    final cull = !mesh.doubleSided;
    final unlit = mesh.unlit;
    final m0 = m[0], m1 = m[1], m2 = m[2], m3 = m[3];
    final m4 = m[4], m5 = m[5], m6 = m[6], m7 = m[7];
    final m8 = m[8], m9 = m[9], m10 = m[10], m11 = m[11];
    final sc = xf.maxScale;
    final invS = sc > 1e-9 ? 1 / sc : 1.0;
    final tintA = ((tint >> 24) & 0xFF) / 255.0;
    final tintR = (tint >> 16) & 0xFF, tintG = (tint >> 8) & 0xFF, tintB = tint & 0xFF;
    final cv = _cv;
    final cc = _cc;

    for (var t = 0; t < tc; t++) {
      final b = t * 9;
      // World positions.
      final px0 = pos[b], py0 = pos[b + 1], pz0 = pos[b + 2];
      final px1 = pos[b + 3], py1 = pos[b + 4], pz1 = pos[b + 5];
      final px2 = pos[b + 6], py2 = pos[b + 7], pz2 = pos[b + 8];
      final wx0 = m0 * px0 + m1 * py0 + m2 * pz0 + m3;
      final wy0 = m4 * px0 + m5 * py0 + m6 * pz0 + m7;
      final wz0 = m8 * px0 + m9 * py0 + m10 * pz0 + m11;
      final wx1 = m0 * px1 + m1 * py1 + m2 * pz1 + m3;
      final wy1 = m4 * px1 + m5 * py1 + m6 * pz1 + m7;
      final wz1 = m8 * px1 + m9 * py1 + m10 * pz1 + m11;
      final wx2 = m0 * px2 + m1 * py2 + m2 * pz2 + m3;
      final wy2 = m4 * px2 + m5 * py2 + m6 * pz2 + m7;
      final wz2 = m8 * px2 + m9 * py2 + m10 * pz2 + m11;

      // Camera space.
      final ax = wx0 - _ex, ay = wy0 - _ey, az = wz0 - _ez;
      final bx1 = wx1 - _ex, by1 = wy1 - _ey, bz1 = wz1 - _ez;
      final cx2 = wx2 - _ex, cy2 = wy2 - _ey, cz2 = wz2 - _ez;
      final z0 = ax * _fx + ay * _fy + az * _fz;
      final z1 = bx1 * _fx + by1 * _fy + bz1 * _fz;
      final z2 = cx2 * _fx + cy2 * _fy + cz2 * _fz;
      if (z0 < _near && z1 < _near && z2 < _near) continue;

      // Face normal (world) for culling / double sided flipping.
      final e1x = wx1 - wx0, e1y = wy1 - wy0, e1z = wz1 - wz0;
      final e2x = wx2 - wx0, e2y = wy2 - wy0, e2z = wz2 - wz0;
      final fnx = e1y * e2z - e1z * e2y;
      final fny = e1z * e2x - e1x * e2z;
      final fnz = e1x * e2y - e1y * e2x;
      final facing = -(fnx * ax + fny * ay + fnz * az);
      var flip = 1.0;
      if (facing <= 0) {
        if (cull) continue;
        flip = -1.0;
      }

      final x0 = ax * _rx + ay * _ry + az * _rz;
      final y0 = ax * _ux + ay * _uy + az * _uz;
      final x1 = bx1 * _rx + by1 * _ry + bz1 * _rz;
      final y1 = bx1 * _ux + by1 * _uy + bz1 * _uz;
      final x2 = cx2 * _rx + cy2 * _ry + cz2 * _rz;
      final y2 = cx2 * _ux + cy2 * _uy + cz2 * _uz;

      // Shade the three vertices.
      for (var v = 0; v < 3; v++) {
        var c = col[t * 3 + v];
        final a0 = (c >> 24) & 0xFF;
        var r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, bl = c & 0xFF;
        double rr = r.toDouble(), gg = g.toDouble(), bb = bl.toDouble();
        if (!unlit) {
          final nb = b + v * 3;
          final lnx = nrm[nb], lny = nrm[nb + 1], lnz = nrm[nb + 2];
          var nx = (m0 * lnx + m1 * lny + m2 * lnz) * invS * flip;
          var ny = (m4 * lnx + m5 * lny + m6 * lnz) * invS * flip;
          var nz = (m8 * lnx + m9 * lny + m10 * lnz) * invS * flip;
          var ndl = nx * _lx + ny * _ly + nz * _lz;
          if (ndl < 0) ndl = 0;
          final k = _amb * (1 - _hemi * 0.5 + _hemi * 0.5 * ny) + _dif * ndl + lightBoost;
          rr *= k;
          gg *= k;
          bb *= k;
        }
        if (tintA > 0) {
          rr += (tintR - rr) * tintA;
          gg += (tintG - gg) * tintA;
          bb += (tintB - bb) * tintA;
        }
        if (fog && _fogMax > 0) {
          final dx = v == 0 ? ax : (v == 1 ? bx1 : cx2);
          final dy = v == 0 ? ay : (v == 1 ? by1 : cy2);
          final dz = v == 0 ? az : (v == 1 ? bz1 : cz2);
          final d = math.sqrt(dx * dx + dy * dy + dz * dz);
          if (d > _fogNear) {
            var f = (d - _fogNear) / (_fogFar - _fogNear);
            if (f > 1) f = 1;
            f = f * f * (3 - 2 * f) * _fogMax;
            rr += (_fogR - rr) * f;
            gg += (_fogG - gg) * f;
            bb += (_fogB - bb) * f;
          }
        }
        r = rr > 255 ? 255 : (rr < 0 ? 0 : rr.toInt());
        g = gg > 255 ? 255 : (gg < 0 ? 0 : gg.toInt());
        bl = bb > 255 ? 255 : (bb < 0 ? 0 : bb.toInt());
        final a = opacity >= 1 ? a0 : (a0 * opacity).round();
        cc[v] = (a << 24) | (r << 16) | (g << 8) | bl;
      }

      if (z0 >= _near && z1 >= _near && z2 >= _near) {
        _emit(x0, y0, z0, x1, y1, z1, x2, y2, z2, cc[0], cc[1], cc[2], layer);
      } else {
        cv[0] = x0;
        cv[1] = y0;
        cv[2] = z0;
        cv[3] = x1;
        cv[4] = y1;
        cv[5] = z1;
        cv[6] = x2;
        cv[7] = y2;
        cv[8] = z2;
        _clipAndEmit(layer);
      }
    }
  }

  void _clipAndEmit(int layer) {
    final cv = _cv, out = _clipOut, oc = _clipCol;
    var k = 0;
    for (var i = 0; i < 3; i++) {
      final j = (i + 1) % 3;
      final zi = cv[i * 3 + 2], zj = cv[j * 3 + 2];
      final inI = zi >= _near, inJ = zj >= _near;
      if (inI) {
        out[k * 4] = cv[i * 3];
        out[k * 4 + 1] = cv[i * 3 + 1];
        out[k * 4 + 2] = zi;
        oc[k] = _cc[i];
        k++;
      }
      if (inI != inJ) {
        final t = (_near - zi) / (zj - zi);
        out[k * 4] = cv[i * 3] + (cv[j * 3] - cv[i * 3]) * t;
        out[k * 4 + 1] = cv[i * 3 + 1] + (cv[j * 3 + 1] - cv[i * 3 + 1]) * t;
        out[k * 4 + 2] = _near;
        oc[k] = mixArgb(_cc[i], _cc[j], t);
        k++;
      }
    }
    if (k < 3) return;
    _emit(out[0], out[1], out[2], out[4], out[5], out[6], out[8], out[9], out[10], oc[0], oc[1],
        oc[2], layer);
    if (k == 4) {
      _emit(out[0], out[1], out[2], out[8], out[9], out[10], out[12], out[13], out[14], oc[0],
          oc[2], oc[3], layer);
    }
  }

  void _emit(double x0, double y0, double z0, double x1, double y1, double z1, double x2,
      double y2, double z2, int c0, int c1, int c2, int layer) {
    final sx0 = _cx + x0 / z0 * _focal, sy0 = _cy - y0 / z0 * _focal;
    final sx1 = _cx + x1 / z1 * _focal, sy1 = _cy - y1 / z1 * _focal;
    final sx2 = _cx + x2 / z2 * _focal, sy2 = _cy - y2 / z2 * _focal;
    const m = 4.0;
    if (sx0 < -m && sx1 < -m && sx2 < -m) return;
    if (sy0 < -m && sy1 < -m && sy2 < -m) return;
    if (sx0 > _w + m && sx1 > _w + m && sx2 > _w + m) return;
    if (sy0 > _h + m && sy1 > _h + m && sy2 > _h + m) return;
    if (_n >= _keys.length) _ensure(64);
    final i = _n;
    final o = i * 6;
    _xy[o] = sx0;
    _xy[o + 1] = sy0;
    _xy[o + 2] = sx1;
    _xy[o + 3] = sy1;
    _xy[o + 4] = sx2;
    _xy[o + 5] = sy2;
    final oc = i * 3;
    _cols[oc] = c0;
    _cols[oc + 1] = c1;
    _cols[oc + 2] = c2;
    final depth = (z0 + z1 + z2) / 3;
    var q = (depth / _far * (_depthBuckets - 1)).toInt();
    if (q < 0) q = 0;
    if (q >= _depthBuckets) q = _depthBuckets - 1;
    _keys[i] = layer * _depthBuckets + (_depthBuckets - 1 - q);
    _n++;
  }

  /// Sorts everything added since [begin] and draws it.
  void flush(ui.Canvas canvas) {
    final n = _n;
    if (n == 0) return;
    final counts = _counts;
    counts.fillRange(0, counts.length, 0);
    for (var i = 0; i < n; i++) {
      counts[_keys[i] + 1]++;
    }
    for (var i = 1; i < counts.length; i++) {
      counts[i] += counts[i - 1];
    }
    if (_outXy.length < n * 6) {
      var cap = _outXy.length ~/ 6;
      while (cap < n) {
        cap *= 2;
      }
      _outXy = Float32List(cap * 6);
      _outCols = Int32List(cap * 3);
    }
    final ox = _outXy, ocl = _outCols, xy = _xy, cl = _cols;
    for (var i = 0; i < n; i++) {
      final dst = counts[_keys[i]]++;
      final s6 = i * 6, d6 = dst * 6;
      ox[d6] = xy[s6];
      ox[d6 + 1] = xy[s6 + 1];
      ox[d6 + 2] = xy[s6 + 2];
      ox[d6 + 3] = xy[s6 + 3];
      ox[d6 + 4] = xy[s6 + 4];
      ox[d6 + 5] = xy[s6 + 5];
      final s3 = i * 3, d3 = dst * 3;
      ocl[d3] = cl[s3];
      ocl[d3 + 1] = cl[s3 + 1];
      ocl[d3 + 2] = cl[s3 + 2];
    }
    final vertices = ui.Vertices.raw(
      ui.VertexMode.triangles,
      Float32List.sublistView(ox, 0, n * 6),
      colors: Int32List.sublistView(ocl, 0, n * 3),
    );
    canvas.drawVertices(vertices, ui.BlendMode.dst, ui.Paint());
    vertices.dispose();
  }
}
