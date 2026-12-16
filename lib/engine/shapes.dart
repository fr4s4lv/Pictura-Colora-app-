import 'dart:math' as math;
import 'dart:ui';

import 'stroke.dart';

/// Forme geometriche e aiuti per tratti precisi.
enum ShapeKind {
  libera('Mano libera'),
  linea('Righello (linea dritta)'),
  cerchio('Cerchio'),
  ellisse('Ellisse'),
  rettangolo('Rettangolo'),
  triangolo('Triangolo'),
  poligono('Esagono'),
  stella('Stella'),
  curva('Curvilineo (curva morbida)'),
  timbro('Timbri');

  final String label;
  const ShapeKind(this.label);

  /// Forme che si disegnano trascinando da un punto all'altro.
  bool get dragged => this != libera && this != curva && this != timbro;
}

/// Angolo agganciato a multipli di [step] gradi.
Offset _snapAngle(Offset a, Offset b, double stepDeg) {
  final v = b - a;
  final step = stepDeg * math.pi / 180;
  final ang = (math.atan2(v.dy, v.dx) / step).round() * step;
  return a + Offset(math.cos(ang), math.sin(ang)) * v.distance;
}

List<Offset> _segment(Offset a, Offset b, [double gap = 3]) {
  final n = math.max(1, ((b - a).distance / gap).ceil());
  return [for (var i = 0; i <= n; i++) Offset.lerp(a, b, i / n)!];
}

List<Offset> _closed(List<Offset> corners) {
  final out = <Offset>[];
  for (var i = 0; i < corners.length; i++) {
    final s = _segment(corners[i], corners[(i + 1) % corners.length]);
    out.addAll(i == 0 ? s : s.skip(1));
  }
  return out;
}

List<Offset> _ellipse(Offset c, double rx, double ry) {
  final per = 2 * math.pi * math.sqrt((rx * rx + ry * ry) / 2);
  final n = math.max(24, (per / 3).ceil());
  return [for (var i = 0; i <= n; i++) c + Offset(math.cos(i * 2 * math.pi / n) * rx, math.sin(i * 2 * math.pi / n) * ry)];
}

List<Offset> _regular(Offset c, Offset tip, int sides, {double inner = 0}) {
  final r = (tip - c).distance;
  final a0 = math.atan2(tip.dy - c.dy, tip.dx - c.dx);
  final pts = <Offset>[];
  final n = inner > 0 ? sides * 2 : sides;
  for (var i = 0; i < n; i++) {
    final rr = inner > 0 && i.isOdd ? r * inner : r;
    final a = a0 + i * 2 * math.pi / n;
    pts.add(c + Offset(math.cos(a), math.sin(a)) * rr);
  }
  return _closed(pts);
}

/// Punti della forma trascinata da [a] a [b].
/// [vincola]: linee a scatti di 15°, cerchi/quadrati perfetti (tasto Maiusc).
List<Offset> shapePoints(ShapeKind k, Offset a, Offset b, {bool vincola = false}) {
  if ((b - a).distance < 0.5) return [a];
  switch (k) {
    case ShapeKind.libera:
    case ShapeKind.curva:
    case ShapeKind.timbro:
      return [a, b];
    case ShapeKind.linea:
      return _segment(a, vincola ? _snapAngle(a, b, 15) : b);
    case ShapeKind.cerchio:
      final r = (b - a).distance;
      return _ellipse(a, r, r);
    case ShapeKind.ellisse:
      var w = (b.dx - a.dx).abs(), h = (b.dy - a.dy).abs();
      if (vincola) w = h = math.max(w, h);
      final c = Offset(a.dx + (b.dx >= a.dx ? w : -w) / 2, a.dy + (b.dy >= a.dy ? h : -h) / 2);
      return _ellipse(c, w / 2, h / 2);
    case ShapeKind.rettangolo:
      var bb = b;
      if (vincola) {
        final s = math.max((b.dx - a.dx).abs(), (b.dy - a.dy).abs());
        bb = Offset(a.dx + s * (b.dx >= a.dx ? 1 : -1), a.dy + s * (b.dy >= a.dy ? 1 : -1));
      }
      return _closed([a, Offset(bb.dx, a.dy), bb, Offset(a.dx, bb.dy)]);
    case ShapeKind.triangolo:
      return _regular(a, vincola ? _snapAngle(a, b, 15) : b, 3);
    case ShapeKind.poligono:
      return _regular(a, vincola ? _snapAngle(a, b, 15) : b, 6);
    case ShapeKind.stella:
      return _regular(a, vincola ? _snapAngle(a, b, 15) : b, 5, inner: 0.42);
  }
}

/// Curvilineo: ricampiona il tratto a mano libera e lo arrotonda.
List<StrokePoint> smoothCurve(List<StrokePoint> pts) {
  if (pts.length < 4) return pts;
  // ricampionamento a passo regolare
  const step = 6.0;
  final res = <StrokePoint>[pts.first];
  var acc = 0.0;
  for (var i = 1; i < pts.length; i++) {
    var prev = pts[i - 1];
    final cur = pts[i];
    var d = (cur.o - prev.o).distance;
    while (acc + d >= step) {
      final t = (step - acc) / d;
      final q = StrokePoint(prev.x + (cur.x - prev.x) * t, prev.y + (cur.y - prev.y) * t, prev.p + (cur.p - prev.p) * t);
      res.add(q);
      prev = q;
      d = (cur.o - prev.o).distance;
      acc = 0;
    }
    acc += d;
  }
  res.add(pts.last);
  // media mobile ripetuta (estremi fermi), poi Chaikin
  var p = res;
  for (var it = 0; it < 6; it++) {
    p = [
      p.first,
      for (var i = 1; i < p.length - 1; i++)
        StrokePoint((p[i - 1].x + 2 * p[i].x + p[i + 1].x) / 4, (p[i - 1].y + 2 * p[i].y + p[i + 1].y) / 4, p[i].p),
      p.last,
    ];
  }
  for (var it = 0; it < 2; it++) {
    final q = <StrokePoint>[p.first];
    for (var i = 0; i < p.length - 1; i++) {
      final a = p[i], b = p[i + 1];
      q.add(StrokePoint(a.x * .75 + b.x * .25, a.y * .75 + b.y * .25, a.p * .75 + b.p * .25));
      q.add(StrokePoint(a.x * .25 + b.x * .75, a.y * .25 + b.y * .75, a.p * .25 + b.p * .75));
    }
    q.add(p.last);
    p = q;
  }
  return p;
}
