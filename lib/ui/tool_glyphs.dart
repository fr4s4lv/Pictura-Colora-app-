import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Illustrazioni degli strumenti (disegnate in vettoriale), con la punta
/// colorata del colore in uso: matita, penna, pennarello, pennello, spray,
/// gomma, secchiello, contagocce, spirografo.
enum ToolGlyph { pencil, pen, marker, brush, spray, eraser, bucket, picker, spiro, select, machine }

class ToolGlyphPainter extends CustomPainter {
  final ToolGlyph glyph;
  final Color color;
  final bool selected;
  ToolGlyphPainter(this.glyph, this.color, {this.selected = false});

  @override
  void paint(Canvas canvas, Size size) {
    // Area di lavoro normalizzata 100×100, strumento disteso in diagonale.
    final s = math.min(size.width, size.height) / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2);
    canvas.scale(s);
    switch (glyph) {
      case ToolGlyph.pencil:
        _diag(canvas, _pencil);
        break;
      case ToolGlyph.pen:
        _diag(canvas, _pen);
        break;
      case ToolGlyph.marker:
        _diag(canvas, _marker);
        break;
      case ToolGlyph.brush:
        _diag(canvas, _brush);
        break;
      case ToolGlyph.spray:
        _spray(canvas);
        break;
      case ToolGlyph.eraser:
        _diag(canvas, _eraser);
        break;
      case ToolGlyph.bucket:
        _bucket(canvas);
        break;
      case ToolGlyph.picker:
        _diag(canvas, _picker);
        break;
      case ToolGlyph.select:
        _select(canvas);
        break;
      case ToolGlyph.spiro:
        _spiro(canvas);
        break;
      case ToolGlyph.machine:
        _machine(canvas);
        break;
    }
    canvas.restore();
  }

  /// Disegna lo strumento orizzontale (punta a destra) ruotato di 45°.
  void _diag(Canvas c, void Function(Canvas) draw) {
    c.save();
    c.translate(50, 50);
    c.rotate(-math.pi / 4);
    c.translate(-50, -50);
    // ombra morbida
    c.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(8, 56, 84, 8), const Radius.circular(4)),
      Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    draw(c);
    c.restore();
  }

  Shader _cyl(Rect r, Color base) {
    final hsl = HSLColor.fromColor(base);
    Color l(double d) => hsl.withLightness((hsl.lightness + d).clamp(0.0, 1.0)).toColor();
    return LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [l(0.18), l(0.06), base, l(-0.12), l(-0.22)],
      stops: const [0, 0.25, 0.5, 0.8, 1],
    ).createShader(r);
  }

  Paint _fill(Rect r, Color base) => Paint()..shader = _cyl(r, base);

  Color get _tip => color;

  /// Contorno a inchiostro, come in un'illustrazione.
  static const _inchiostro = Color(0x992A1E14);
  void _ink(Canvas c, Path p, [double w = 1.1]) => c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeJoin = StrokeJoin.round
        ..color = _inchiostro);
  Path _rr(Rect r, double rad) => Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(rad)));

  /// Riflesso di luce lungo un cilindro.
  void _luce(Canvas c, Offset a, Offset b, [double w = 1.8]) => c.drawLine(
      a,
      b,
      Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w
        ..color = const Color(0x99FFFFFF));

  void _pencil(Canvas c) {
    // legno temperato, sotto il corpo
    final wood = Path()
      ..moveTo(64, 42)
      ..lineTo(86, 48.6)
      ..lineTo(86, 51.4)
      ..lineTo(64, 58)
      ..close();
    c.drawPath(wood, _fill(const Rect.fromLTWH(64, 42, 22, 16), const Color(0xFFEBCB9E)));
    // venature del legno
    final grain = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = const Color(0x55A0703A);
    c.drawLine(const Offset(70, 46), const Offset(84, 49.4), grain);
    c.drawLine(const Offset(70, 54), const Offset(84, 50.6), grain);
    // mina
    final lead = Path()
      ..moveTo(79, 46.9)
      ..lineTo(94, 50)
      ..lineTo(79, 53.1)
      ..quadraticBezierTo(80.5, 50, 79, 46.9)
      ..close();
    c.drawPath(lead, _fill(const Rect.fromLTWH(79, 46, 15, 8), _tip));
    // corpo verniciato con il bordo «a smerlo» dove il temperino ha tagliato
    final body = Path()
      ..moveTo(14, 42)
      ..lineTo(66, 42)
      ..quadraticBezierTo(71, 44.5, 66.5, 47)
      ..quadraticBezierTo(71.5, 50, 66.5, 53)
      ..quadraticBezierTo(71, 55.5, 66, 58)
      ..lineTo(14, 58)
      ..close();
    c.drawPath(body, _fill(const Rect.fromLTWH(14, 42, 58, 16), _tip));
    final edge = Paint()
      ..color = const Color(0x33000000)
      ..strokeWidth = 0.8;
    c.drawLine(const Offset(14, 47), const Offset(67, 47), edge);
    c.drawLine(const Offset(14, 53), const Offset(67, 53), edge);
    _luce(c, const Offset(17, 44.2), const Offset(62, 44.2), 1.4);
    // ghiera con le pieghe e gommino
    const fer = Rect.fromLTWH(8, 41.5, 8, 17);
    c.drawRect(fer, _fill(fer, const Color(0xFFC2B48E)));
    for (final x in [10.0, 12.5, 15.0]) {
      c.drawLine(Offset(x, 42), Offset(x, 58), Paint()
        ..strokeWidth = 0.7
        ..color = const Color(0x55000000));
    }
    const rub = Rect.fromLTWH(2, 42.5, 7, 15);
    final rubP = Path()
      ..addRRect(RRect.fromRectAndCorners(rub, topLeft: const Radius.circular(3), bottomLeft: const Radius.circular(3)));
    c.drawPath(rubP, _fill(rub, const Color(0xFFF08A9A)));
    _ink(c, rubP);
    _ink(c, Path()..addRect(fer));
    _ink(c, body);
    _ink(c, wood, 0.9);
  }

  void _pen(Canvas c) {
    const body = Rect.fromLTWH(6, 44, 62, 12);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(6)), _fill(body, const Color(0xFF2F3340)));
    _luce(c, const Offset(10, 46.2), const Offset(58, 46.2), 1.3);
    // anello colorato
    const ring = Rect.fromLTWH(60, 44, 6, 12);
    c.drawRect(ring, _fill(ring, _tip));
    final grip = Path()
      ..moveTo(66, 44.5)
      ..lineTo(84, 48)
      ..lineTo(84, 52)
      ..lineTo(66, 55.5)
      ..close();
    c.drawPath(grip, _fill(const Rect.fromLTWH(66, 44, 18, 12), const Color(0xFFD4D8DE)));
    for (final x in [70.0, 73.0, 76.0]) {
      c.drawLine(Offset(x, 46), Offset(x, 54), Paint()
        ..strokeWidth = 0.6
        ..color = const Color(0x44000000));
    }
    c.drawLine(const Offset(84, 50), const Offset(88, 50), Paint()
      ..color = const Color(0xFF888C94)
      ..strokeWidth = 2);
    c.drawCircle(const Offset(88.5, 50), 2.4, Paint()..color = _tip);
    // fermaglio
    const clip = Rect.fromLTWH(12, 40, 26, 4);
    c.drawRRect(RRect.fromRectAndRadius(clip, const Radius.circular(2)), _fill(clip, const Color(0xFFC9CED6)));
    _ink(c, _rr(body, 6));
    _ink(c, _rr(clip, 2), 0.8);
    _ink(c, grip, 0.9);
  }

  void _marker(Canvas c) {
    const body = Rect.fromLTWH(6, 39, 58, 22);
    c.drawRRect(RRect.fromRectAndRadius(body, const Radius.circular(7)), _fill(body, const Color(0xFFEDEDED)));
    const band = Rect.fromLTWH(14, 39, 10, 22);
    c.drawRect(band, _fill(band, _tip));
    _luce(c, const Offset(10, 42.5), const Offset(58, 42.5), 2);
    const cap = Rect.fromLTWH(62, 41, 10, 18);
    c.drawRRect(RRect.fromRectAndRadius(cap, const Radius.circular(3)), _fill(cap, const Color(0xFFBDBDBD)));
    for (final y in [45.0, 50.0, 55.0]) {
      c.drawLine(Offset(63, y), Offset(71, y), Paint()
        ..strokeWidth = 0.7
        ..color = const Color(0x44000000));
    }
    final nib = Path()
      ..moveTo(72, 44)
      ..lineTo(88, 46)
      ..lineTo(90, 52)
      ..lineTo(72, 56)
      ..close();
    c.drawPath(nib, _fill(const Rect.fromLTWH(72, 44, 18, 12), _tip));
    _ink(c, _rr(body, 7));
    _ink(c, _rr(cap, 3), 0.9);
    _ink(c, nib, 0.9);
  }

  void _brush(Canvas c) {
    final handle = Path()
      ..moveTo(2, 47.5)
      ..quadraticBezierTo(30, 45, 56, 44)
      ..lineTo(56, 56)
      ..quadraticBezierTo(30, 55, 2, 52.5)
      ..close();
    c.drawPath(handle, _fill(const Rect.fromLTWH(2, 44, 54, 12), const Color(0xFFB5452B)));
    _luce(c, const Offset(8, 48.2), const Offset(52, 46.4), 1.3);
    const fer = Rect.fromLTWH(56, 43, 14, 14);
    c.drawRect(fer, _fill(fer, const Color(0xFFC9CCD2)));
    for (final x in [59.0, 62.0]) {
      c.drawLine(Offset(x, 43.5), Offset(x, 56.5), Paint()
        ..strokeWidth = 0.8
        ..color = const Color(0x55000000));
    }
    final hair = Path()
      ..moveTo(70, 43.5)
      ..quadraticBezierTo(84, 42, 96, 50)
      ..quadraticBezierTo(84, 58, 70, 56.5)
      ..close();
    c.drawPath(hair, _fill(const Rect.fromLTWH(70, 42, 26, 16), const Color(0xFF8A6A48)));
    // setole
    final pelo = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5
      ..color = const Color(0x553A2A1A);
    for (var i = -2; i <= 2; i++) {
      c.drawLine(Offset(71, 50 + i * 2.4), Offset(86, 50 + i * 1.1), pelo);
    }
    final tip = Path()
      ..moveTo(82, 45)
      ..quadraticBezierTo(90, 46.5, 96, 50)
      ..quadraticBezierTo(90, 53.5, 82, 55)
      ..quadraticBezierTo(85, 50, 82, 45)
      ..close();
    c.drawPath(tip, _fill(const Rect.fromLTWH(82, 45, 14, 10), _tip));
    _ink(c, handle);
    _ink(c, Path()..addRect(fer), 0.9);
    _ink(c, hair, 0.9);
  }

  void _eraser(Canvas c) {
    const sleeve = Rect.fromLTWH(10, 38, 44, 24);
    // gomma consumata: punta arrotondata e qualche briciola
    final rub = Path()
      ..moveTo(48, 39)
      ..lineTo(82, 39)
      ..quadraticBezierTo(90, 40, 89, 50)
      ..quadraticBezierTo(88, 61, 80, 61)
      ..lineTo(48, 61)
      ..close();
    c.drawPath(rub, _fill(const Rect.fromLTWH(48, 39, 42, 22), const Color(0xFFF3F1EC)));
    c.drawRRect(RRect.fromRectAndRadius(sleeve, const Radius.circular(4)), _fill(sleeve, const Color(0xFF3D7BD9)));
    c.drawRect(const Rect.fromLTWH(18, 46, 26, 3), Paint()..color = const Color(0x55FFFFFF));
    c.drawRect(const Rect.fromLTWH(18, 51, 18, 2), Paint()..color = const Color(0x40FFFFFF));
    _ink(c, rub, 0.9);
    _ink(c, _rr(sleeve, 4));
    final bric = Paint()..color = const Color(0xFFD9D4CA);
    for (final o in const [Offset(92, 60), Offset(95, 56), Offset(90, 64), Offset(96, 62)]) {
      c.drawCircle(o, 1.2, bric);
    }
  }

  void _select(Canvas c) {
    // cornice tratteggiata con un ritaglio colorato e la freccia che lo sposta
    final box = RRect.fromRectAndRadius(const Rect.fromLTWH(14, 16, 56, 50), const Radius.circular(4));
    c.drawRRect(box, Paint()..color = const Color(0x332E6FE0));
    final blob = Path()
      ..moveTo(24, 52)
      ..cubicTo(22, 34, 40, 22, 54, 30)
      ..cubicTo(64, 36, 60, 56, 46, 58)
      ..cubicTo(36, 60, 26, 60, 24, 52)
      ..close();
    c.drawPath(blob, _fill(const Rect.fromLTWH(22, 24, 42, 36), color));
    _ink(c, blob, 0.8);
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF2E6FE0);
    final outline = Path()..addRRect(box);
    for (final m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        c.drawPath(m.extractPath(d, d + 6), dash);
      }
    }
    final arrow = Path()
      ..moveTo(58, 54)
      ..lineTo(58, 86)
      ..lineTo(66, 78)
      ..lineTo(72, 90)
      ..lineTo(77, 88)
      ..lineTo(71, 76)
      ..lineTo(82, 76)
      ..close();
    c.drawPath(arrow, Paint()..color = const Color(0xFFFAFAFA));
    _ink(c, arrow, 1.2);
  }

  void _picker(Canvas c) {
    const bulb = Rect.fromLTWH(6, 40, 24, 20);
    c.drawRRect(RRect.fromRectAndRadius(bulb, const Radius.circular(10)), _fill(bulb, const Color(0xFFD84B3A)));
    c.drawOval(const Rect.fromLTWH(11, 43, 10, 4), Paint()..color = const Color(0x77FFFFFF));
    const collar = Rect.fromLTWH(28, 42, 8, 16);
    c.drawRect(collar, _fill(collar, const Color(0xFFBDBDBD)));
    final glass = Path()
      ..moveTo(36, 44)
      ..lineTo(80, 47)
      ..lineTo(92, 50)
      ..lineTo(80, 53)
      ..lineTo(36, 56)
      ..close();
    c.drawPath(glass, Paint()..color = const Color(0x55DDEEFF));
    final liquid = Path()
      ..moveTo(60, 46)
      ..lineTo(80, 47.6)
      ..lineTo(90, 50)
      ..lineTo(80, 52.4)
      ..lineTo(60, 54)
      ..close();
    c.drawPath(liquid, _fill(const Rect.fromLTWH(60, 46, 30, 8), _tip));
    _luce(c, const Offset(40, 46.4), const Offset(76, 48.4), 1.1);
    _ink(c, _rr(bulb, 10));
    _ink(c, Path()..addRect(collar), 0.9);
    _ink(c, glass, 0.8);
  }

  void _spray(Canvas c) {
    // bomboletta in piedi con nuvola di colore
    c.drawOval(const Rect.fromLTWH(24, 84, 44, 8), Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    const can = Rect.fromLTWH(26, 36, 38, 52);
    c.drawRRect(RRect.fromRectAndRadius(can, const Radius.circular(6)),
        Paint()..shader = LinearGradient(colors: [
          const Color(0xFF9EA3AB), const Color(0xFFE4E7EB), const Color(0xFF8A8F97)
        ]).createShader(can));
    const label = Rect.fromLTWH(26, 50, 38, 24);
    c.drawRect(label, Paint()..shader = LinearGradient(colors: [
      HSLColor.fromColor(_tip).withLightness((HSLColor.fromColor(_tip).lightness - 0.15).clamp(0.0, 1.0)).toColor(),
      _tip,
      HSLColor.fromColor(_tip).withLightness((HSLColor.fromColor(_tip).lightness - 0.2).clamp(0.0, 1.0)).toColor(),
    ]).createShader(label));
    const capR = Rect.fromLTWH(34, 26, 22, 12);
    c.drawRRect(RRect.fromRectAndRadius(capR, const Radius.circular(4)), _fill(capR, const Color(0xFF2E2E33)));
    c.drawRect(const Rect.fromLTWH(54, 29, 6, 4), Paint()..color = const Color(0xFF1A1A1A));
    final rnd = math.Random(3);
    for (var i = 0; i < 34; i++) {
      final a = -0.6 + rnd.nextDouble() * 0.9;
      final d = 8 + rnd.nextDouble() * 30;
      c.drawCircle(Offset(62 + math.cos(a) * d, 31 + math.sin(a) * d), 0.8 + rnd.nextDouble() * 1.4,
          Paint()..color = _tip.withAlpha(120 + rnd.nextInt(130)));
    }
  }

  void _bucket(Canvas c) {
    c.save();
    c.translate(46, 54);
    c.rotate(-0.45);
    // secchio
    final pail = Path()
      ..moveTo(-24, -20)
      ..lineTo(24, -20)
      ..lineTo(19, 26)
      ..lineTo(-19, 26)
      ..close();
    c.drawPath(pail, _fill(const Rect.fromLTWH(-24, -20, 48, 46), const Color(0xFFB9BEC6)));
    c.drawOval(const Rect.fromLTWH(-24, -25, 48, 10), Paint()..color = const Color(0xFF6C717A));
    c.drawOval(const Rect.fromLTWH(-21, -23.5, 42, 7), Paint()..color = _tip);
    final handle = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = const Color(0xFF8C9199);
    c.drawArc(const Rect.fromLTWH(-24, -44, 48, 48), math.pi, math.pi, false, handle);
    c.restore();
    // colata
    final pour = Path()
      ..moveTo(70, 34)
      ..quadraticBezierTo(84, 40, 82, 62)
      ..quadraticBezierTo(81, 74, 86, 84)
      ..lineTo(78, 84)
      ..quadraticBezierTo(76, 70, 76, 58)
      ..quadraticBezierTo(76, 44, 66, 38)
      ..close();
    c.drawPath(pour, Paint()..color = _tip);
    c.drawOval(const Rect.fromLTWH(66, 82, 30, 8), Paint()..color = _tip);
  }

  void _spiro(Canvas c) {
    void gear(Offset center, double r, int teeth, Color col, {bool ring = false}) {
      final path = Path();
      for (var i = 0; i <= teeth * 2; i++) {
        final a = i * math.pi / teeth;
        final rr = i.isEven ? r : r - 3;
        final p = center + Offset(math.cos(a) * rr, math.sin(a) * rr);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
      c.drawPath(path, Paint()..color = col);
    }

    gear(const Offset(50, 50), 44, 36, const Color(0x8C7FA7E8));
    c.drawCircle(const Offset(50, 50), 33, Paint()..color = const Color(0xFF26262B));
    gear(const Offset(62, 50), 19, 14, const Color(0xCCFFB074));
    c.drawCircle(const Offset(66, 44), 2.6, Paint()..color = const Color(0xFF26262B));
    c.drawCircle(const Offset(58, 56), 2.6, Paint()..color = const Color(0xFF26262B));
    // traccia colorata
    final trace = Path();
    for (var i = 0; i <= 200; i++) {
      final t = i / 200 * math.pi * 2 * 3;
      const rr = 13.0, rr2 = 9.0;
      final x = 50 + (rr + rr2) * math.cos(t) * 0.9 + 6 * math.cos(t * 3.3);
      final y = 50 + (rr + rr2) * math.sin(t) * 0.9 - 6 * math.sin(t * 3.3);
      if (i == 0) {
        trace.moveTo(x, y);
      } else {
        trace.lineTo(x, y);
      }
    }
    c.drawPath(
        trace,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = _tip);
  }

  /// Macchine da disegno: un pendolo d'ottone e la sua figura che si smorza.
  void _machine(Canvas c) {
    // braccio e pendolo
    c.drawLine(
        const Offset(14, 14),
        const Offset(50, 50),
        Paint()
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF8C96A3));
    c.drawCircle(const Offset(14, 14), 9, Paint()..color = const Color(0xFFC9A24A));
    c.drawCircle(const Offset(14, 14), 3.5, Paint()..color = const Color(0xFF6B5216));
    final trace = Path();
    for (var i = 0; i <= 420; i++) {
      final t = i / 420 * 26;
      final a = 30 * math.exp(-0.06 * t);
      final x = 54 + a * math.sin(2 * t + 1.2);
      final y = 54 + a * math.sin(3.02 * t);
      if (i == 0) {
        trace.moveTo(x, y);
      } else {
        trace.lineTo(x, y);
      }
    }
    c.drawPath(
        trace,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = _tip);
    c.drawCircle(const Offset(50, 50), 3.4, Paint()..color = const Color(0xFFD50000));
  }

  @override
  bool shouldRepaint(covariant ToolGlyphPainter old) =>
      old.glyph != glyph || old.color != color || old.selected != selected;
}

class ToolGlyphView extends StatelessWidget {
  final ToolGlyph glyph;
  final Color color;
  final double size;
  const ToolGlyphView({super.key, required this.glyph, required this.color, this.size = 56});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: ToolGlyphPainter(glyph, color));
}
