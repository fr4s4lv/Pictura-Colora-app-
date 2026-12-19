import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart' show HSLColor;

import 'brushes.dart';
import 'textures.dart';

class StrokePoint {
  final double x, y, p;
  const StrokePoint(this.x, this.y, this.p);
  Offset get o => Offset(x, y);
}

/// Zona del disegno (maschera alfa) entro cui confinare tratti e riempimenti.
class Region {
  final ui.Image mask;
  final Rect rect;
  Region(this.mask, this.rect);
}

/// Stato della bomboletta (posizione dell'ultimo spruzzo) per disegnare a pezzi.
class SprayState {
  final double carry;
  final int dab;
  const SprayState(this.carry, this.dab);
}

class Stroke {
  final BrushPreset brush;
  final Color color;
  final double size;
  final double opacity;
  final int seed;
  final List<StrokePoint> points = [];

  /// Modalità guidata: maschera della zona (null = nessun limite).
  Region? clip;
  Future<Region?>? clipFuture;
  bool clipPending = false;

  /// Motivo che sostituisce il colore del tratto (BlendMode.srcIn).
  Paint? pattern;

  /// Tratto senza effetto (es. annullato prima di iniziare).
  bool blocked = false;

  bool _uniform = true;
  double _minX = double.infinity, _minY = double.infinity;
  double _maxX = -double.infinity, _maxY = -double.infinity;

  /// Parte del tratto già disegnata in un'immagine (per restare fluidi con tratti lunghi).
  ui.Image? cache;
  int cachedUpTo = 0;
  SprayState sprayState = const SprayState(0, 0);

  Stroke({
    required this.brush,
    required this.color,
    required this.size,
    required this.opacity,
    required this.seed,
  });

  void add(StrokePoint p) {
    if (points.isNotEmpty && (p.p - points.first.p).abs() > 0.02) _uniform = false;
    points.add(p);
    if (p.x < _minX) _minX = p.x;
    if (p.y < _minY) _minY = p.y;
    if (p.x > _maxX) _maxX = p.x;
    if (p.y > _maxY) _maxY = p.y;
  }

  bool get uniformPressure => _uniform;

  /// Stili disegnati segmento per segmento, che conviene memorizzare a pezzi.
  bool get cacheable {
    switch (brush.style) {
      case BrushStyle.flat:
      case BrushStyle.bristle:
      case BrushStyle.spray:
      case BrushStyle.glitter:
        return true;
      case BrushStyle.round:
        return !_uniform && brush.pressureSize > 0;
      case BrushStyle.soft:
      case BrushStyle.watercolor:
      case BrushStyle.neon:
        return false;
    }
  }

  Rect bounds() {
    final st = brush.style;
    final k = (st == BrushStyle.neon || st == BrushStyle.soft || st == BrushStyle.watercolor) ? 2.8 : 1.2;
    final pad = size * k + 6;
    return Rect.fromLTRB(_minX - pad, _minY - pad, _maxX + pad, _maxY + pad);
  }

  void disposeCache() {
    cache?.dispose();
    cache = null;
  }
}

double _w(Stroke s, double p) {
  final ps = s.brush.pressureSize;
  var q = p.clamp(0.0, 1.0);
  final c = s.brush.pressureCurve;
  if (c != 1) q = math.pow(q, c).toDouble();
  return math.max(0.5, s.size * (1 - ps + ps * q));
}

double _avgP(Stroke s) {
  if (s.points.isEmpty) return 1;
  double t = 0;
  final n = math.min(s.points.length, 200);
  for (var i = 0; i < n; i++) {
    t += s.points[i].p;
  }
  return t / n;
}

Path _smoothPath(List<StrokePoint> pts, [int from = 0]) {
  final path = Path()..moveTo(pts[from].x, pts[from].y);
  if (pts.length - from < 3) {
    for (var i = from + 1; i < pts.length; i++) {
      path.lineTo(pts[i].x, pts[i].y);
    }
    return path;
  }
  for (var i = from + 1; i < pts.length - 1; i++) {
    final mx = (pts[i].x + pts[i + 1].x) / 2;
    final my = (pts[i].y + pts[i + 1].y) / 2;
    path.quadraticBezierTo(pts[i].x, pts[i].y, mx, my);
  }
  path.lineTo(pts.last.x, pts.last.y);
  return path;
}

Color _bodyColor(Stroke s) => s.brush.eraser ? const Color(0xFF000000) : s.color;

/// Memorizza in un'immagine la parte del tratto disegnata finora.
void cacheStroke(Stroke s, int width, int height) {
  if (s.points.length < 2) return;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec, Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()));
  final old = s.cache;
  if (old != null) c.drawImage(old, Offset.zero, Paint());
  final st = _body(c, s, _bodyColor(s), s.cachedUpTo, s.sprayState);
  final pic = rec.endRecording();
  s.cache = pic.toImageSync(width, height);
  pic.dispose();
  old?.dispose();
  s.cachedUpTo = s.points.length;
  s.sprayState = st;
}

/// Disegna un tratto completo sul canvas (coordinate del disegno).
void drawStroke(Canvas canvas, Stroke s, BrushTextures tex) {
  if (s.points.isEmpty || s.clipPending || s.blocked) return;
  final b = s.brush;
  var r = s.bounds();
  final clip = s.clip;
  if (clip != null) {
    r = r.intersect(clip.rect);
    if (r.width <= 0 || r.height <= 0) return;
  }
  final layer = Paint()
    ..color = Color.fromRGBO(0, 0, 0, s.opacity.clamp(0.0, 1.0))
    ..blendMode = b.eraser ? BlendMode.dstOut : b.blend;
  canvas.saveLayer(r, layer);
  canvas.clipRect(r);
  final cached = s.cache;
  if (cached != null && s.cachedUpTo > 0) {
    canvas.drawImage(cached, Offset.zero, Paint());
    if (s.cachedUpTo < s.points.length) _body(canvas, s, _bodyColor(s), s.cachedUpTo, s.sprayState);
  } else {
    _body(canvas, s, _bodyColor(s), 0, const SprayState(0, 0));
  }
  final pat = s.pattern;
  if (pat != null) canvas.drawRect(r, pat);
  if (b.texture != TextureKind.none) {
    canvas.drawRect(r, tex.maskPaint(b.texture));
  }
  if (clip != null) {
    canvas.drawImage(clip.mask, clip.rect.topLeft, Paint()..blendMode = BlendMode.dstIn);
  }
  canvas.restore();
}

/// Corpo del tratto dai punti [from] in poi. Restituisce lo stato dello spray.
SprayState _body(Canvas c, Stroke s, Color color, int from, SprayState spray) {
  switch (s.brush.style) {
    case BrushStyle.round:
      _round(c, s, color, from: from);
      break;
    case BrushStyle.flat:
      _flat(c, s, color, from);
      break;
    case BrushStyle.bristle:
      _bristle(c, s, color, from);
      break;
    case BrushStyle.soft:
      _soft(c, s, color);
      break;
    case BrushStyle.spray:
      return _spray(c, s, color, glitter: false, from: from, state: spray);
    case BrushStyle.glitter:
      return _spray(c, s, color, glitter: true, from: from, state: spray);
    case BrushStyle.watercolor:
      _watercolor(c, s, color);
      break;
    case BrushStyle.neon:
      _neon(c, s, color);
      break;
  }
  return spray;
}

void _round(Canvas c, Stroke s, Color color, {double widthMul = 1, int from = 0}) {
  final pts = s.points;
  if (pts.length == 1) {
    c.drawCircle(pts.first.o, _w(s, pts.first.p) * widthMul / 2, Paint()..color = color);
    return;
  }
  final paint = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (s.uniformPressure || s.brush.pressureSize == 0) {
    paint.strokeWidth = _w(s, pts.first.p) * widthMul;
    c.drawPath(_smoothPath(pts, math.max(0, from - 1)), paint);
    return;
  }
  for (var i = math.max(1, from); i < pts.length; i++) {
    final a = pts[i - 1], b = pts[i];
    paint.strokeWidth = _w(s, (a.p + b.p) / 2) * widthMul;
    c.drawLine(a.o, b.o, paint);
  }
}

void _flat(Canvas c, Stroke s, Color color, int from) {
  final ang = s.brush.angle * math.pi / 180;
  final nx = math.cos(ang), ny = math.sin(ang);
  final fill = Paint()
    ..color = color
    ..style = PaintingStyle.fill;
  final pts = s.points;
  if (pts.length == 1) {
    final p = pts.first;
    final w = _w(s, p.p) / 2;
    c.drawLine(
      Offset(p.x + nx * w, p.y + ny * w),
      Offset(p.x - nx * w, p.y - ny * w),
      Paint()
        ..color = color
        ..strokeWidth = math.max(1.0, s.size * 0.18)
        ..strokeCap = StrokeCap.round,
    );
    return;
  }
  final thin = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeWidth = math.max(1.0, s.size * 0.18);
  for (var i = math.max(1, from); i < pts.length; i++) {
    final a = pts[i - 1], b = pts[i];
    final wa = _w(s, a.p) / 2, wb = _w(s, b.p) / 2;
    final path = Path()
      ..moveTo(a.x + nx * wa, a.y + ny * wa)
      ..lineTo(b.x + nx * wb, b.y + ny * wb)
      ..lineTo(b.x - nx * wb, b.y - ny * wb)
      ..lineTo(a.x - nx * wa, a.y - ny * wa)
      ..close();
    c.drawPath(path, fill);
    // filo sottile: evita interruzioni quando si muove lungo la punta
    c.drawLine(a.o, b.o, thin);
  }
}

Offset _normalAt(List<StrokePoint> pts, int i) {
  for (var k = 2; k <= 8; k++) {
    final a = pts[math.max(0, i - k)];
    final b = pts[math.min(pts.length - 1, i + k)];
    final dx = b.x - a.x, dy = b.y - a.y;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len > 0.5) return Offset(-dy / len, dx / len);
  }
  return const Offset(0, 1);
}

void _bristle(Canvas c, Stroke s, Color color, int from) {
  final pts = s.points;
  if (pts.length < 2) {
    _round(c, s, color);
    return;
  }
  final count = (s.size / 2.2).clamp(6, 26).round();
  final rnd = math.Random(s.seed);
  final start = math.max(0, from - 1);
  final normals = <Offset>[for (var i = start; i < pts.length; i++) _normalAt(pts, i)];
  final avg = _w(s, _avgP(s));
  final paint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  // corpo pieno al centro
  paint
    ..color = color
    ..strokeWidth = avg * 0.55;
  c.drawPath(_smoothPath(pts, start), paint);
  final hsl = HSLColor.fromColor(color);
  for (var j = 0; j < count; j++) {
    final off = (j / (count - 1) - 0.5) + (rnd.nextDouble() - 0.5) * 0.08;
    final alpha = 0.5 + rnd.nextDouble() * 0.5;
    final light = rnd.nextDouble() < 0.25;
    final varied = hsl
        .withLightness((hsl.lightness + (light ? 0.08 : -0.06) * rnd.nextDouble()).clamp(0.0, 1.0))
        .toColor();
    final widthK = 1.2 + rnd.nextDouble() * 1.4;
    final path = Path();
    for (var i = start; i < pts.length; i++) {
      final w = _w(s, pts[i].p);
      final p = pts[i].o + normals[i - start] * (off * w);
      if (i == start) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    paint
      ..color = varied.withAlpha((alpha * 255).round())
      ..strokeWidth = math.max(0.8, avg / count * widthK);
    c.drawPath(path, paint);
  }
}

void _soft(Canvas c, Stroke s, Color color) {
  final pts = s.points;
  final w = _w(s, _avgP(s));
  final blur = MaskFilter.blur(BlurStyle.normal, math.max(0.5, w * 0.28));
  if (pts.length == 1) {
    c.drawCircle(pts.first.o, w * 0.3, Paint()
      ..color = color
      ..maskFilter = blur);
    return;
  }
  c.drawPath(
    _smoothPath(pts),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * 0.55
      ..maskFilter = blur,
  );
}

void _watercolor(Canvas c, Stroke s, Color color) {
  final pts = s.points;
  final w = _w(s, _avgP(s));
  final blur = MaskFilter.blur(BlurStyle.normal, math.max(0.5, w * 0.10));
  if (pts.length == 1) {
    c.drawCircle(pts.first.o, w / 2, Paint()
      ..color = color
      ..maskFilter = blur);
    return;
  }
  final path = _smoothPath(pts);
  c.drawPath(
    path,
    Paint()
      ..color = color.withAlpha(210)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w
      ..maskFilter = blur,
  );
  final hsl = HSLColor.fromColor(color);
  final edge = hsl.withLightness((hsl.lightness - 0.12).clamp(0.0, 1.0)).toColor();
  c.drawPath(
    path,
    Paint()
      ..color = edge.withAlpha(90)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w * 1.02
      ..maskFilter = MaskFilter.blur(BlurStyle.outer, math.max(0.5, w * 0.04)),
  );
}

void _neon(Canvas c, Stroke s, Color color) {
  final pts = s.points;
  final w = _w(s, _avgP(s));
  final core = Color.lerp(color, const Color(0xFFFFFFFF), 0.7)!;
  if (pts.length == 1) {
    c.drawCircle(pts.first.o, w, Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.6));
    c.drawCircle(pts.first.o, w * 0.25, Paint()..color = core);
    return;
  }
  final path = _smoothPath(pts);
  Paint line(Color col, double width, [MaskFilter? mf]) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = col
      ..strokeWidth = width;
    if (mf != null) p.maskFilter = mf;
    return p;
  }

  c.drawPath(path, line(color, w * 1.8, MaskFilter.blur(BlurStyle.normal, w * 0.7)));
  c.drawPath(path, line(color, w * 0.8));
  c.drawPath(path, line(core, w * 0.35));
}

SprayState _spray(Canvas c, Stroke s, Color color,
    {required bool glitter, required int from, required SprayState state}) {
  final pts = s.points;
  final spacing = math.max(1.5, s.size * 0.12);
  final dot = math.max(0.8, s.size * (glitter ? 0.06 : 0.025));
  final perDab = (s.size * (glitter ? 0.35 : 0.8)).clamp(5, 60).round();
  final main = <Offset>[];
  final light = <Offset>[];
  final dark = <Offset>[];
  final sparkle = <Offset>[];
  var dabIndex = state.dab;

  void dab(Offset center, double w) {
    final rnd = math.Random(s.seed ^ (dabIndex * 7919));
    dabIndex++;
    for (var k = 0; k < perDab; k++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final rr = math.sqrt(rnd.nextDouble()) * w / 2;
      final p = center + Offset(math.cos(a) * rr, math.sin(a) * rr);
      if (!glitter) {
        main.add(p);
      } else {
        final t = rnd.nextDouble();
        if (t < 0.4) {
          main.add(p);
        } else if (t < 0.7) {
          light.add(p);
        } else if (t < 0.92) {
          dark.add(p);
        } else {
          sparkle.add(p);
        }
      }
    }
  }

  var carry = state.carry;
  if (from == 0) {
    dab(pts.first.o, _w(s, pts.first.p));
    carry = 0;
  }
  for (var i = math.max(1, from); i < pts.length; i++) {
    final a = pts[i - 1], b = pts[i];
    final seg = (b.o - a.o).distance;
    var d = spacing - carry;
    while (d <= seg) {
      final t = seg > 0 ? d / seg : 0.0;
      dab(Offset.lerp(a.o, b.o, t)!, _w(s, a.p + (b.p - a.p) * t));
      d += spacing;
    }
    carry = seg - (d - spacing);
  }

  final paint = Paint()
    ..strokeCap = StrokeCap.round
    ..strokeWidth = dot;
  if (main.isNotEmpty) c.drawPoints(ui.PointMode.points, main, paint..color = color);
  if (glitter) {
    final hsl = HSLColor.fromColor(color);
    if (light.isNotEmpty) {
      c.drawPoints(ui.PointMode.points, light,
          paint..color = hsl.withLightness((hsl.lightness + 0.25).clamp(0.0, 1.0)).toColor());
    }
    if (dark.isNotEmpty) {
      c.drawPoints(ui.PointMode.points, dark,
          paint..color = hsl.withLightness((hsl.lightness - 0.2).clamp(0.0, 1.0)).toColor());
    }
    if (sparkle.isNotEmpty) {
      c.drawPoints(
          ui.PointMode.points,
          sparkle,
          paint
            ..color = const Color(0xFFFFFFFF)
            ..strokeWidth = dot * 1.3);
    }
  }
  return SprayState(carry, dabIndex);
}

// ---------------------------------------------------------------------------
// Operazioni di pittura (applicate al livello colore)

enum FillStyle { solid, texture, gradient, linear, pattern }

/// Forma della sfumatura del secchiello.
enum TipoSfumatura {
  lineare('Lineare'),
  radiale('Radiale'),
  conica('Conica'),
  riflessa('Riflessa');

  final String label;
  const TipoSfumatura(this.label);
}

/// Shader della sfumatura da [from] a [to] con i colori dati (distribuiti in modo uniforme).
Shader shaderSfumatura(TipoSfumatura t, Offset from, Offset to, List<Color> colors) {
  final cols = colors.length >= 2 ? colors : [colors.first, colors.first];
  final stops = [for (var i = 0; i < cols.length; i++) i / (cols.length - 1)];
  final len = math.max(1.0, (to - from).distance);
  switch (t) {
    case TipoSfumatura.lineare:
      return ui.Gradient.linear(from, to, cols, stops);
    case TipoSfumatura.riflessa:
      final back = from - (to - from);
      final rc = [...cols.reversed, ...cols.skip(1)];
      final rs = [for (var i = 0; i < rc.length; i++) i / (rc.length - 1)];
      return ui.Gradient.linear(back, to, rc, rs);
    case TipoSfumatura.radiale:
      return ui.Gradient.radial(from, len, cols, stops);
    case TipoSfumatura.conica:
      final a = math.atan2(to.dy - from.dy, to.dx - from.dx);
      final co = math.cos(a), si = math.sin(a);
      // rotazione attorno al centro, per far partire il giro nella direzione trascinata
      final m = Float64List.fromList([
        co, si, 0, 0, //
        -si, co, 0, 0, //
        0, 0, 1, 0, //
        from.dx - co * from.dx + si * from.dy, from.dy - si * from.dx - co * from.dy, 0, 1,
      ]);
      final cc = [...cols, cols.first];
      final cs = [for (var i = 0; i < cc.length; i++) i / (cc.length - 1)];
      return ui.Gradient.sweep(from, cc, cs, TileMode.clamp, 0, 2 * math.pi, m);
  }
}

abstract class PaintOp {
  Future<void> get ready;
  bool get isNoop;
  void paint(Canvas c, BrushTextures tex);
  void dispose() {}
}

class StrokeOp extends PaintOp {
  final Stroke stroke;
  StrokeOp(this.stroke);

  @override
  Future<void> get ready => stroke.clipFuture ?? Future<void>.value();

  @override
  bool get isNoop => stroke.blocked || stroke.points.isEmpty;

  @override
  void paint(Canvas c, BrushTextures tex) => drawStroke(c, stroke, tex);

  @override
  void dispose() => stroke.disposeCache();
}

/// Più operazioni salvate insieme: un solo passo da annullare.
class GroupOp extends PaintOp {
  final List<PaintOp> ops;
  GroupOp(this.ops);

  @override
  Future<void> get ready => Future.wait([for (final o in ops) o.ready]);

  @override
  bool get isNoop => ops.every((o) => o.isNoop);

  @override
  void paint(Canvas c, BrushTextures tex) {
    for (final o in ops) {
      if (!o.isNoop) o.paint(c, tex);
    }
  }

  @override
  void dispose() {
    for (final o in ops) {
      o.dispose();
    }
  }
}

/// Pittura già pronta (tecniche pittoriche) da fondere nel livello.
class PictureOp extends PaintOp {
  final ui.Picture picture;
  PictureOp(this.picture);

  @override
  Future<void> get ready => Future<void>.value();

  @override
  bool get isNoop => false;

  @override
  void paint(Canvas c, BrushTextures tex) => c.drawPicture(picture);

  @override
  void dispose() => picture.dispose();
}

class FillOp extends PaintOp {
  final Region region;
  final Color color;
  final double opacity;
  final FillStyle style;
  final TextureKind texture;
  final Offset origin;
  final BlendMode blend;

  /// Motivo (per FillStyle.pattern).
  final Paint? pattern;

  /// Sfumatura scelta: colori, forma e direzione (se trascinata).
  final List<Color>? gradColors;
  final TipoSfumatura gradTipo;
  final Offset? gradTo;

  FillOp({
    this.gradColors,
    this.gradTipo = TipoSfumatura.radiale,
    this.gradTo,
    required this.region,
    required this.color,
    required this.opacity,
    required this.style,
    required this.texture,
    required this.origin,
    this.blend = BlendMode.srcOver,
    this.pattern,
  });

  @override
  Future<void> get ready => Future<void>.value();

  @override
  bool get isNoop => false;

  @override
  void paint(Canvas c, BrushTextures tex) {
    final r = region.rect;
    c.saveLayer(
        r,
        Paint()
          ..color = Color.fromRGBO(0, 0, 0, opacity.clamp(0.0, 1.0))
          ..blendMode = blend);
    final hsl = HSLColor.fromColor(color);
    final light = hsl.withLightness((hsl.lightness + 0.28).clamp(0.0, 1.0)).toColor();
    final dark = hsl.withLightness((hsl.lightness - 0.18).clamp(0.0, 1.0)).toColor();
    switch (style) {
      case FillStyle.gradient:
        final cols = gradColors ?? [light, color, dark];
        Offset from = origin, to;
        if (gradTo != null) {
          to = gradTo!;
        } else if (gradTipo == TipoSfumatura.lineare || gradTipo == TipoSfumatura.riflessa) {
          // senza trascinare: dall'alto in basso della zona (riflessa: dal centro)
          from = gradTipo == TipoSfumatura.riflessa ? r.center : r.topCenter;
          to = r.bottomCenter;
        } else {
          double radius = 1;
          for (final corner in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
            radius = math.max(radius, (corner - origin).distance);
          }
          to = origin + Offset(radius, 0);
        }
        c.drawRect(r, Paint()..shader = shaderSfumatura(gradTipo, from, to, cols));
        break;
      case FillStyle.linear:
        c.drawRect(r, Paint()..shader = ui.Gradient.linear(r.topCenter, r.bottomCenter, [light, color, dark], [0.0, 0.5, 1.0]));
        break;
      case FillStyle.solid:
      case FillStyle.texture:
        c.drawRect(r, Paint()..color = color);
        break;
      case FillStyle.pattern:
        c.drawRect(r, pattern ?? (Paint()..color = color));
        break;
    }
    if (style == FillStyle.texture || (texture != TextureKind.none && style != FillStyle.solid)) {
      final k = texture == TextureKind.none ? TextureKind.crayon : texture;
      c.drawRect(r, tex.maskPaint(k));
    }
    c.drawImage(region.mask, r.topLeft, Paint()..blendMode = BlendMode.dstIn);
    c.restore();
  }
}

class ClearOp extends PaintOp {
  @override
  Future<void> get ready => Future<void>.value();

  @override
  bool get isNoop => false;

  @override
  void paint(Canvas c, BrushTextures tex) {
    c.drawPaint(Paint()..blendMode = BlendMode.clear);
  }
}
