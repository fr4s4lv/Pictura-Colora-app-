import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'stroke.dart';
import 'util.dart';

/// Lavoro di etichettatura delle zone delimitate dalle linee del disegno.
class LabelJob {
  final Uint8List rgba;
  final int w, h, threshold, gap;
  LabelJob(this.rgba, this.w, this.h, this.threshold, this.gap);
}

/// Mappa delle zone: ogni pixel ha il numero della sua zona (0 = linea).
class LabelMap {
  final Int32List labels;
  final Int32List boxes; // 4 valori per zona: minX, minY, maxX, maxY
  final int count, w, h;
  LabelMap(this.labels, this.boxes, this.count, this.w, this.h);

  int labelAt(int x, int y) {
    if (x < 0 || y < 0 || x >= w || y >= h) return 0;
    return labels[y * w + x];
  }

  /// Zona più vicina al punto (entro [radius] pixel), utile se si tocca una linea.
  int findNear(int x, int y, int radius) {
    final l = labelAt(x, y);
    if (l > 0) return l;
    var best = 0;
    var bestD = 1 << 30;
    for (var dy = -radius; dy <= radius; dy++) {
      for (var dx = -radius; dx <= radius; dx++) {
        final d = dx * dx + dy * dy;
        if (d >= bestD || d > radius * radius) continue;
        final v = labelAt(x + dx, y + dy);
        if (v > 0) {
          best = v;
          bestD = d;
        }
      }
    }
    return best;
  }
}

/// Eseguita in un isolate: individua le zone chiuse del disegno al tratto.
LabelMap computeLabels(LabelJob j) {
  final w = j.w, h = j.h, n = w * h;
  final px = j.rgba;
  var barrier = Uint8List(n);
  for (var i = 0, p = 0; i < n; i++, p += 4) {
    final a = px[p + 3];
    final lum = (px[p] * 299 + px[p + 1] * 587 + px[p + 2] * 114) ~/ 1000;
    final eff = 255 - ((255 - lum) * a) ~/ 255;
    if (eff < j.threshold) barrier[i] = 1;
  }
  // Chiusura delle piccole aperture: ingrossa le linee di [gap] pixel.
  for (var g = 0; g < j.gap; g++) {
    final nb = Uint8List.fromList(barrier);
    for (var y = 0; y < h; y++) {
      final row = y * w;
      for (var x = 0; x < w; x++) {
        final i = row + x;
        if (barrier[i] == 1) continue;
        if ((x > 0 && barrier[i - 1] == 1) ||
            (x < w - 1 && barrier[i + 1] == 1) ||
            (y > 0 && barrier[i - w] == 1) ||
            (y < h - 1 && barrier[i + w] == 1)) {
          nb[i] = 1;
        }
      }
    }
    barrier = nb;
  }

  final labels = Int32List(n);
  final stack = Int32List(n);
  final boxes = <int>[0, 0, 0, 0];
  var count = 0;
  for (var start = 0; start < n; start++) {
    if (barrier[start] == 1 || labels[start] != 0) continue;
    count++;
    var minX = w, minY = h, maxX = -1, maxY = -1;
    var sp = 0;
    stack[sp++] = start;
    labels[start] = count;
    while (sp > 0) {
      final i = stack[--sp];
      final x = i % w;
      final y = i ~/ w;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
      if (x > 0) {
        final k = i - 1;
        if (barrier[k] == 0 && labels[k] == 0) {
          labels[k] = count;
          stack[sp++] = k;
        }
      }
      if (x < w - 1) {
        final k = i + 1;
        if (barrier[k] == 0 && labels[k] == 0) {
          labels[k] = count;
          stack[sp++] = k;
        }
      }
      if (y > 0) {
        final k = i - w;
        if (barrier[k] == 0 && labels[k] == 0) {
          labels[k] = count;
          stack[sp++] = k;
        }
      }
      if (y < h - 1) {
        final k = i + w;
        if (barrier[k] == 0 && labels[k] == 0) {
          labels[k] = count;
          stack[sp++] = k;
        }
      }
    }
    boxes.addAll([minX, minY, maxX, maxY]);
  }
  return LabelMap(labels, Int32List.fromList(boxes), count, w, h);
}

/// Crea la maschera di una zona, allargata di [grow] pixel sotto le linee
/// (così il colore arriva fin sotto il tratto nero, senza aloni bianchi).
Future<Region> buildLabelRegion(LabelMap m, int label, int grow) async {
  final w = m.w, h = m.h;
  final b = m.boxes;
  final x0 = math.max(0, b[label * 4] - grow);
  final y0 = math.max(0, b[label * 4 + 1] - grow);
  final x1 = math.min(w - 1, b[label * 4 + 2] + grow);
  final y1 = math.min(h - 1, b[label * 4 + 3] + grow);
  final bw = x1 - x0 + 1, bh = y1 - y0 + 1;
  var mask = Uint8List(bw * bh);
  final labels = m.labels;
  for (var y = 0; y < bh; y++) {
    final src = (y0 + y) * w + x0;
    final dst = y * bw;
    for (var x = 0; x < bw; x++) {
      if (labels[src + x] == label) mask[dst + x] = 1;
    }
  }
  for (var g = 0; g < grow; g++) {
    final nm = Uint8List.fromList(mask);
    for (var y = 0; y < bh; y++) {
      final src = (y0 + y) * w + x0;
      final row = y * bw;
      for (var x = 0; x < bw; x++) {
        final idx = row + x;
        if (mask[idx] == 1) continue;
        if (labels[src + x] != 0) continue; // si allarga solo sotto le linee
        if ((x > 0 && mask[idx - 1] == 1) ||
            (x < bw - 1 && mask[idx + 1] == 1) ||
            (y > 0 && mask[idx - bw] == 1) ||
            (y < bh - 1 && mask[idx + bw] == 1)) {
          nm[idx] = 1;
        }
      }
    }
    mask = nm;
  }
  final rgba = Uint8List(bw * bh * 4);
  for (var i = 0; i < mask.length; i++) {
    if (mask[i] == 1) rgba[i * 4 + 3] = 255;
  }
  final img = await imageFromRgba(rgba, bw, bh);
  return Region(img, Rect.fromLTWH(x0.toDouble(), y0.toDouble(), bw.toDouble(), bh.toDouble()));
}

// ---------------------------------------------------------------------------
// Secchiello classico (per colore simile), usato quando non c'è un disegno al tratto.

/// Zona già riempita col secchiello (maschera di un byte per pixel dentro il suo rettangolo).
class ZonaRiempita {
  final int x0, y0, w, h;
  final Uint8List mask;
  const ZonaRiempita(this.x0, this.y0, this.w, this.h, this.mask);

  bool contiene(int x, int y) =>
      x >= x0 && y >= y0 && x < x0 + w && y < y0 + h && mask[(y - y0) * w + (x - x0)] != 0;
}

class FloodJob {
  final Uint8List rgba;
  final int w, h, x, y, tol;

  /// Zone riempite prima, dalla più vecchia alla più recente: il secchiello le rispetta
  /// come se fossero zone chiuse, così una sfumatura nuova non si mangia quelle vicine.
  final List<ZonaRiempita> zone;
  FloodJob(this.rgba, this.w, this.h, this.x, this.y, this.tol, [this.zone = const []]);
}

class FloodResult {
  final int x0, y0, w, h;
  final Uint8List rgba;
  FloodResult(this.x0, this.y0, this.w, this.h, this.rgba);
}

FloodResult? floodByColor(FloodJob j) {
  final w = j.w, h = j.h, n = w * h;
  if (j.x < 0 || j.y < 0 || j.x >= w || j.y >= h) return null;
  final px = j.rgba;
  final s = (j.y * w + j.x) * 4;
  final sr = px[s], sg = px[s + 1], sb = px[s + 2];
  final tol3 = j.tol * 3;
  final visited = Uint8List(n);
  // zone già riempite: quella più recente che contiene il punto toccato è la «propria»;
  // le zone riempite dopo di lei, e tutte le altre, fanno da muro
  var propria = -1;
  for (var k = j.zone.length - 1; k >= 0; k--) {
    if (j.zone[k].contiene(j.x, j.y)) {
      propria = k;
      break;
    }
  }
  final muro = Uint8List(j.zone.isEmpty ? 0 : n);
  for (var k = 0; k < j.zone.length; k++) {
    if (k == propria) continue;
    final z = j.zone[k];
    // una zona più vecchia di quella propria è stata ricoperta: non conta
    if (propria >= 0 && k < propria) continue;
    for (var yy = 0; yy < z.h; yy++) {
      final gy = z.y0 + yy;
      if (gy < 0 || gy >= h) continue;
      for (var xx = 0; xx < z.w; xx++) {
        final gx = z.x0 + xx;
        if (gx < 0 || gx >= w || z.mask[yy * z.w + xx] == 0) continue;
        muro[gy * w + gx] = 1;
      }
    }
  }
  if (propria >= 0) {
    // fuori dalla propria zona è tutto muro
    final z = j.zone[propria];
    for (var i = 0; i < n; i++) {
      if (!z.contiene(i % w, i ~/ w)) muro[i] = 1;
    }
  }
  final dentroZona = propria >= 0;
  final stack = Int32List(n);
  var sp = 0;
  final start = j.y * w + j.x;
  stack[sp++] = start;
  visited[start] = 1;
  var minX = j.x, maxX = j.x, minY = j.y, maxY = j.y;

  bool ok(int i, int da) {
    if (muro.isNotEmpty && muro[i] == 1) return false;
    final p = i * 4;
    if (dentroZona) {
      // dentro una zona già riempita (magari con una sfumatura) si va avanti finché il colore
      // cambia a poco a poco; ci si ferma solo a un salto netto, come una linea disegnata sopra
      final q = da * 4;
      return (px[p] - px[q]).abs() + (px[p + 1] - px[q + 1]).abs() + (px[p + 2] - px[q + 2]).abs() <= 90 &&
          (px[p] - sr).abs() + (px[p + 1] - sg).abs() + (px[p + 2] - sb).abs() <= tol3 * 5 ~/ 2;
    }
    return (px[p] - sr).abs() + (px[p + 1] - sg).abs() + (px[p + 2] - sb).abs() <= tol3;
  }

  while (sp > 0) {
    final i = stack[--sp];
    final x = i % w, y = i ~/ w;
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
    if (x > 0 && visited[i - 1] == 0 && ok(i - 1, i)) {
      visited[i - 1] = 1;
      stack[sp++] = i - 1;
    }
    if (x < w - 1 && visited[i + 1] == 0 && ok(i + 1, i)) {
      visited[i + 1] = 1;
      stack[sp++] = i + 1;
    }
    if (y > 0 && visited[i - w] == 0 && ok(i - w, i)) {
      visited[i - w] = 1;
      stack[sp++] = i - w;
    }
    if (y < h - 1 && visited[i + w] == 0 && ok(i + w, i)) {
      visited[i + w] = 1;
      stack[sp++] = i + w;
    }
  }

  // Allarga di 1 pixel per coprire il bordo sfumato.
  final x0 = math.max(0, minX - 1), y0 = math.max(0, minY - 1);
  final x1 = math.min(w - 1, maxX + 1), y1 = math.min(h - 1, maxY + 1);
  final bw = x1 - x0 + 1, bh = y1 - y0 + 1;
  final out = Uint8List(bw * bh * 4);
  for (var y = 0; y < bh; y++) {
    final gy = y0 + y;
    for (var x = 0; x < bw; x++) {
      final gx = x0 + x;
      final i = gy * w + gx;
      var on = visited[i] == 1;
      if (!on) {
        on = (gx > 0 && visited[i - 1] == 1) ||
            (gx < w - 1 && visited[i + 1] == 1) ||
            (gy > 0 && visited[i - w] == 1) ||
            (gy < h - 1 && visited[i + w] == 1);
      }
      if (on) out[(y * bw + x) * 4 + 3] = 255;
    }
  }
  return FloodResult(x0, y0, bw, bh, out);
}
