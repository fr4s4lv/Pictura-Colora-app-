import 'dart:math' as math;
import 'dart:typed_data';

/// Vettorializzazione: riduce l'immagine a pochi colori e ne ricava i contorni
/// come tracciati SVG (zone piene, con i buchi), semplificati e arrotondati.
class VectorizeJob {
  final Uint8List rgba;
  final int width, height;
  final int colors; // numero di colori (2-32)
  final double detail; // 0 = molto semplificato, 1 = fedele
  final bool keepTransparent;
  VectorizeJob(this.rgba, this.width, this.height, {this.colors = 12, this.detail = 0.6, this.keepTransparent = true});
}

String vectorizeToSvg(VectorizeJob j) {
  final w = j.width, h = j.height, n = w * h;
  final px = j.rgba;
  // --- 1. palette con k-medie su un campione
  final k = j.colors.clamp(2, 32);
  final sample = <int>[];
  final step = math.max(1, n ~/ 40000);
  for (var i = 0; i < n; i += step) {
    if (j.keepTransparent && px[i * 4 + 3] < 128) continue;
    sample.add(i);
  }
  if (sample.isEmpty) {
    return '<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h"/>';
  }
  final cen = <List<double>>[];
  double d2(List<double> c, int i) {
    final r = px[i * 4] - c[0], g = px[i * 4 + 1] - c[1], b = px[i * 4 + 2] - c[2];
    return r * r + g * g + b * b;
  }
  List<double> rgbOf(int i) => [px[i * 4].toDouble(), px[i * 4 + 1].toDouble(), px[i * 4 + 2].toDouble()];
  cen.add(rgbOf(sample[sample.length ~/ 2]));
  while (cen.length < k) {
    var best = sample.first;
    var bd = -1.0;
    for (var s = 0; s < sample.length; s += 2) {
      final i = sample[s];
      var m = double.infinity;
      for (final c in cen) {
        m = math.min(m, d2(c, i));
      }
      if (m > bd) {
        bd = m;
        best = i;
      }
    }
    if (bd < 4) break; // meno colori distinti di quelli chiesti
    cen.add(rgbOf(best));
  }
  final kk = cen.length;
  for (var it = 0; it < 8; it++) {
    final sum = List.generate(kk, (_) => [0.0, 0.0, 0.0, 0.0]);
    for (final i in sample) {
      var bi = 0;
      var bd = double.infinity;
      for (var c = 0; c < kk; c++) {
        final d = d2(cen[c], i);
        if (d < bd) {
          bd = d;
          bi = c;
        }
      }
      sum[bi][0] += px[i * 4];
      sum[bi][1] += px[i * 4 + 1];
      sum[bi][2] += px[i * 4 + 2];
      sum[bi][3]++;
    }
    for (var c = 0; c < kk; c++) {
      if (sum[c][3] > 0) cen[c] = [sum[c][0] / sum[c][3], sum[c][1] / sum[c][3], sum[c][2] / sum[c][3]];
    }
  }
  // --- 2. etichette (-1 = trasparente)
  var lab = Int16List(n);
  for (var i = 0; i < n; i++) {
    if (j.keepTransparent && px[i * 4 + 3] < 128) {
      lab[i] = -1;
      continue;
    }
    var bi = 0;
    var bd = double.infinity;
    for (var c = 0; c < kk; c++) {
      final d = d2(cen[c], i);
      if (d < bd) {
        bd = d;
        bi = c;
      }
    }
    lab[i] = bi;
  }
  // --- 3. pulizia: filtro di maggioranza 3×3 (toglie i pixel isolati)
  final passes = j.detail > 0.85 ? 1 : (j.detail > 0.4 ? 2 : 3);
  for (var p = 0; p < passes; p++) {
    final out = Int16List.fromList(lab);
    final cnt = <int, int>{};
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        cnt.clear();
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final l = lab[(y + dy) * w + x + dx];
            cnt[l] = (cnt[l] ?? 0) + 1;
          }
        }
        var bl = lab[y * w + x];
        var bc = cnt[bl]!;
        cnt.forEach((l, c) {
          if (c > bc) {
            bc = c;
            bl = l;
          }
        });
        if (bc >= 5) out[y * w + x] = bl;
      }
    }
    lab = out;
  }
  // --- 4. contorni di ogni colore: si seguono i bordi tra pixel
  final tol = 0.4 + (1 - j.detail) * 1.6;
  final sb = StringBuffer()
    ..write('<svg xmlns="http://www.w3.org/2000/svg" width="$w" height="$h" viewBox="0 0 $w $h">\n');
  // si disegnano prima i colori più estesi (fanno da fondo)
  final area = List.filled(kk, 0);
  for (var i = 0; i < n; i++) {
    if (lab[i] >= 0) area[lab[i]]++;
  }
  final order = List.generate(kk, (i) => i)..sort((a, b) => area[b].compareTo(area[a]));
  for (final c in order) {
    if (area[c] == 0) continue;
    final loops = _traceLabel(lab, w, h, c);
    if (loops.isEmpty) continue;
    final col = cen[c];
    final hex = '#${[col[0], col[1], col[2]].map((v) => v.round().clamp(0, 255).toRadixString(16).padLeft(2, '0')).join()}';
    final d = StringBuffer();
    final minArea = 2 + (1 - j.detail) * 30;
    for (final l in loops) {
      // le briciole di pochi pixel (grana, rumore) non diventano forme
      var area = 0.0;
      for (var i = 0; i < l.length; i++) {
        final a = l[i], b = l[(i + 1) % l.length];
        area += a.x * b.y - b.x * a.y;
      }
      if (area.abs() / 2 < minArea) continue;
      final s = _simplify(l, tol);
      if (s.length < 3) continue;
      d.write(_smoothPath(s));
    }
    if (d.isEmpty) continue;
    // il bordo dello stesso colore chiude le sottili fessure fra zone vicine
    sb.write('<path fill="$hex" stroke="$hex" stroke-width="0.8" stroke-linejoin="round" fill-rule="evenodd" d="$d"/>\n');
  }
  sb.write('</svg>\n');
  return sb.toString();
}

/// Anelli di bordo (vertici sulla griglia dei pixel) della zona con etichetta [c].
List<List<math.Point<double>>> _traceLabel(Int16List lab, int w, int h, int c) {
  bool inside(int x, int y) => x >= 0 && y >= 0 && x < w && y < h && lab[y * w + x] == c;
  // spigoli orientati con la zona a destra; chiave = vertice di partenza
  final W = w + 1;
  final next = <int, List<int>>{};
  void edge(int x0, int y0, int x1, int y1) {
    (next[y0 * W + x0] ??= []).add(y1 * W + x1);
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (lab[y * w + x] != c) continue;
      if (!inside(x, y - 1)) edge(x, y, x + 1, y); // sopra
      if (!inside(x + 1, y)) edge(x + 1, y, x + 1, y + 1); // destra
      if (!inside(x, y + 1)) edge(x + 1, y + 1, x, y + 1); // sotto
      if (!inside(x - 1, y)) edge(x, y + 1, x, y); // sinistra
    }
  }
  final loops = <List<math.Point<double>>>[];
  while (next.isNotEmpty) {
    final start = next.keys.first;
    final loop = <math.Point<double>>[];
    var cur = start;
    var prevDir = -1;
    var guard = 0;
    while (true) {
      final outs = next[cur];
      if (outs == null || outs.isEmpty) break;
      // all'incrocio si gira sempre nello stesso verso (destra), così gli anelli non si attorcigliano
      var pick = 0;
      if (outs.length > 1 && prevDir >= 0) {
        for (var i = 0; i < outs.length; i++) {
          if (_dir(cur, outs[i], W) == (prevDir + 1) % 4) pick = i;
        }
      }
      final nx = outs.removeAt(pick);
      if (outs.isEmpty) next.remove(cur);
      loop.add(math.Point((cur % W).toDouble(), (cur ~/ W).toDouble()));
      prevDir = _dir(cur, nx, W);
      cur = nx;
      if (cur == start || ++guard > 4000000) break;
    }
    if (loop.length >= 4) loops.add(loop);
  }
  return loops;
}

int _dir(int a, int b, int W) {
  final dx = (b % W) - (a % W), dy = (b ~/ W) - (a ~/ W);
  if (dx > 0) return 0; // destra
  if (dy > 0) return 1; // giù
  if (dx < 0) return 2; // sinistra
  return 3; // su
}

/// Douglas–Peucker su un anello chiuso.
List<math.Point<double>> _simplify(List<math.Point<double>> pts, double tol) {
  if (pts.length < 8) return pts;
  final keep = List.filled(pts.length, false);
  // si spezza l'anello nei due punti più lontani
  var far = 0;
  var fd = 0.0;
  for (var i = 1; i < pts.length; i++) {
    final d = pts[i].squaredDistanceTo(pts[0]);
    if (d > fd) {
      fd = d;
      far = i;
    }
  }
  void dp(int a, int b) {
    // tratto da a a b (b può superare la lunghezza: si gira)
    final n = pts.length;
    final pa = pts[a % n], pb = pts[b % n];
    var md = 0.0;
    var mi = -1;
    final dx = pb.x - pa.x, dy = pb.y - pa.y;
    final len = math.sqrt(dx * dx + dy * dy);
    for (var i = a + 1; i < b; i++) {
      final p = pts[i % n];
      final d = len == 0 ? p.distanceTo(pa) : ((p.x - pa.x) * dy - (p.y - pa.y) * dx).abs() / len;
      if (d > md) {
        md = d;
        mi = i;
      }
    }
    if (md > tol && mi > 0) {
      keep[mi % n] = true;
      dp(a, mi);
      dp(mi, b);
    }
  }

  keep[0] = true;
  keep[far] = true;
  dp(0, far);
  dp(far, pts.length);
  return [for (var i = 0; i < pts.length; i++) if (keep[i]) pts[i]];
}

String _f(double v) {
  final r = (v * 10).round() / 10;
  return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
}

/// Tracciato chiuso morbido: curve quadratiche dai punti medi dei lati.
String _smoothPath(List<math.Point<double>> p) {
  final n = p.length;
  final sb = StringBuffer();
  math.Point<double> mid(int i) {
    final a = p[i % n], b = p[(i + 1) % n];
    return math.Point((a.x + b.x) / 2, (a.y + b.y) / 2);
  }

  final m0 = mid(n - 1);
  sb.write('M${_f(m0.x)} ${_f(m0.y)}');
  for (var i = 0; i < n; i++) {
    final c = p[i], m = mid(i);
    final a = p[(i - 1 + n) % n], b = p[(i + 1) % n];
    final v1x = c.x - a.x, v1y = c.y - a.y, v2x = b.x - c.x, v2y = b.y - c.y;
    final l1 = math.sqrt(v1x * v1x + v1y * v1y), l2 = math.sqrt(v2x * v2x + v2y * v2y);
    final cos = (l1 == 0 || l2 == 0) ? 1.0 : (v1x * v2x + v1y * v2y) / (l1 * l2);
    // spigolo vivo (svolta oltre ~55° tra lati non minuscoli): resta un angolo, non si arrotonda
    if (cos < 0.57 && l1 > 3 && l2 > 3) {
      sb.write('L${_f(c.x)} ${_f(c.y)}L${_f(m.x)} ${_f(m.y)}');
    } else {
      sb.write('Q${_f(c.x)} ${_f(c.y)} ${_f(m.x)} ${_f(m.y)}');
    }
  }
  sb.write('Z');
  return sb.toString();
}
