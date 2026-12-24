part of 'patterns.dart';

// Damascati, tessuti (scozzesi, tweed), tirolesi, ornamenti, frutta e animalier.

void _bg(Canvas c, double w, double h, Color col) => c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = col);

// ------------------------------------------------------------- tessitura

/// Tessuto a saia 2/2: ogni cella mostra il filo d'ordito o di trama.
/// Così nascono scozzesi, pied-de-poule e principe di Galles «veri».
void _weave(Canvas c, double w, double h, List<Color> warp, List<Color> weft, {bool twillLines = true}) {
  final nx = warp.length, ny = weft.length;
  final cw = w / nx, ch = h / ny;
  final p = Paint();
  for (var y = 0; y < ny; y++) {
    for (var x = 0; x < nx; x++) {
      final up = (x + y) % 4 < 2;
      p.color = up ? warp[x] : weft[y];
      c.drawRect(Rect.fromLTWH(x * cw, y * ch, cw + 0.6, ch + 0.6), p);
    }
  }
  if (twillLines) {
    final l = _stroke(Paint()..color = const Color(0x16000000), math.max(0.6, cw * 0.25));
    for (var i = -nx; i < nx * 2; i += 2) {
      c.drawLine(Offset(i * cw, h), Offset(i * cw + h, 0), l);
    }
  }
}

/// Sequenza di fili da un «sett» (colore, numero di fili), ripetuta a specchio.
List<Color> _sett(List<(Color, int)> s) {
  final half = [for (final (col, n) in s) for (var i = 0; i < n; i++) col];
  return [...half, ...half.reversed];
}

void _tartan(Canvas c, double w, double h, List<(Color, int)> s) {
  final seq = _sett(s);
  _weave(c, w, h, seq, seq);
}

// --------------------------------------------------------------- damasco

/// Ornamento simmetrico del damasco, alto circa 2·[s], centrato in [o].
/// [p] colora l'ornamento, [cut] (il colore del fondo) incide i dettagli.
void _damask(Canvas c, Offset o, double s, Paint p, Paint cut) {
  c.save();
  c.translate(o.dx, o.dy);
  for (final side in [1.0, -1.0]) {
    c.save();
    c.scale(side, 1);
    // grande foglia d'acanto che si apre verso l'alto e si arriccia
    c.drawPath(
        Path()
          ..moveTo(s * 0.12, s * 0.3)
          ..cubicTo(s * 0.55, s * 0.35, s * 0.95, s * 0.1, s * 0.92, -s * 0.35)
          ..cubicTo(s * 0.9, -s * 0.7, s * 0.55, -s * 0.85, s * 0.42, -s * 0.6)
          ..cubicTo(s * 0.62, -s * 0.62, s * 0.7, -s * 0.4, s * 0.58, -s * 0.25)
          ..cubicTo(s * 0.45, -s * 0.1, s * 0.25, -s * 0.15, s * 0.12, -s * 0.05)
          ..close(),
        p);
    // foglia inferiore ricurva
    c.drawPath(
        Path()
          ..moveTo(s * 0.08, s * 0.45)
          ..cubicTo(s * 0.45, s * 0.5, s * 0.75, s * 0.75, s * 0.85, s * 0.6)
          ..cubicTo(s * 0.92, s * 0.45, s * 0.75, s * 0.35, s * 0.68, s * 0.48)
          ..cubicTo(s * 0.5, s * 0.62, s * 0.3, s * 0.62, s * 0.06, s * 0.62)
          ..close(),
        p);
    // venature incise
    final vein = _stroke(cut, s * 0.03);
    c.drawPath(
        Path()
          ..moveTo(s * 0.2, s * 0.15)
          ..cubicTo(s * 0.6, s * 0.15, s * 0.8, -s * 0.1, s * 0.78, -s * 0.38),
        vein);
    c.drawPath(
        Path()
          ..moveTo(s * 0.15, s * 0.52)
          ..cubicTo(s * 0.45, s * 0.56, s * 0.65, s * 0.62, s * 0.76, s * 0.56),
        vein);
    // petali laterali della corona
    c.drawPath(_leafPath(Offset(0, -s * 0.62), Offset(s * 0.34, -s * 0.95), s * 0.1), p);
    // riccioli e foglioline che arricchiscono il contorno
    final curl = _stroke(p, s * 0.035);
    c.drawPath(
        Path()
          ..moveTo(s * 0.55, -s * 0.7)
          ..cubicTo(s * 0.75, -s * 1.0, s * 1.05, -s * 0.85, s * 0.98, -s * 0.62)
          ..cubicTo(s * 0.93, -s * 0.48, s * 0.8, -s * 0.55, s * 0.84, -s * 0.64),
        curl);
    c.drawPath(_leafPath(Offset(s * 0.92, -s * 0.2), Offset(s * 1.12, -s * 0.38), s * 0.06), p);
    c.drawPath(_leafPath(Offset(s * 0.9, s * 0.05), Offset(s * 1.12, s * 0.12), s * 0.06), p);
    c.drawPath(
        Path()
          ..moveTo(s * 0.7, s * 0.68)
          ..cubicTo(s * 0.9, s * 0.95, s * 0.6, s * 1.1, s * 0.48, s * 0.95),
        curl);
    for (var i = 0; i < 4; i++) {
      c.drawCircle(Offset(s * (0.32 + i * 0.07), -s * (0.25 + i * 0.12)), s * 0.022, cut);
    }
    // piccola voluta alla base
    c.drawCircle(Offset(s * 0.22, s * 0.92), s * 0.07, p);
    c.drawPath(_leafPath(Offset(0, s * 0.8), Offset(s * 0.28, s * 1.0), s * 0.07), p);
    c.restore();
  }
  // medaglione centrale con fiore inciso
  c.drawOval(Rect.fromCenter(center: Offset(0, s * 0.12), width: s * 0.62, height: s * 0.9), p);
  c.drawOval(Rect.fromCenter(center: Offset(0, s * 0.12), width: s * 0.42, height: s * 0.68), _stroke(cut, s * 0.03));
  for (var i = 0; i < 4; i++) {
    final a = i * math.pi / 2;
    c.drawPath(_leafPath(Offset(0, s * 0.12), Offset(0, s * 0.12) + Offset(math.cos(a) * s * 0.17, math.sin(a) * s * 0.24), s * 0.06), cut);
  }
  c.drawCircle(Offset(0, s * 0.12), s * 0.05, p);
  // corona e pendente
  c.drawPath(_leafPath(Offset(0, -s * 0.35), Offset(0, -s * 1.08), s * 0.13), p);
  c.drawCircle(Offset(0, -s * 0.42), s * 0.1, p);
  c.drawPath(
      Path()
        ..moveTo(0, s * 0.55)
        ..cubicTo(s * 0.16, s * 0.7, s * 0.12, s * 0.9, 0, s * 1.08)
        ..cubicTo(-s * 0.12, s * 0.9, -s * 0.16, s * 0.7, 0, s * 0.55)
        ..close(),
      p);
  c.restore();
}

void _damaskTile(Canvas c, double w, double h, Paint p, Paint cut, double s) {
  _wrap2(c, w, h, () {
    _damask(c, Offset(w / 2, h / 2), s, p, cut);
    _damask(c, Offset.zero, s * 0.5, p, cut);
  });
}

// --------------------------------------------------------------- tirolese

void _edelweiss(Canvas c, Offset o, double r) {
  final petal = Paint()..color = const Color(0xFFF7F5EE);
  final edge = _stroke(Paint()..color = const Color(0xFFB9B4A6), r * 0.05);
  for (var i = 0; i < 9; i++) {
    final a = i * 2 * math.pi / 9 - math.pi / 2;
    final tip = o + Offset(math.cos(a), math.sin(a)) * r;
    final path = _leafPath(o, tip, r * 0.28);
    c.drawPath(path, petal);
    c.drawPath(path, edge);
  }
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * r * 0.14, r * 0.1, Paint()..color = const Color(0xFFF2C12E));
  }
  c.drawCircle(o, r * 0.1, Paint()..color = const Color(0xFFE0A100));
}

void _tulip(Canvas c, Offset o, double s, Color col) {
  c.drawLine(o, o + Offset(0, s * 1.1), _stroke(Paint()..color = const Color(0xFF2E7D32), s * 0.12));
  for (final side in [-1.0, 1.0]) {
    c.drawPath(_leafPath(o + Offset(0, s * 0.95), o + Offset(side * s * 0.55, s * 0.35), s * 0.18), Paint()..color = const Color(0xFF388E3C));
  }
  final cup = Path()
    ..moveTo(o.dx - s * 0.4, o.dy - s * 0.45)
    ..lineTo(o.dx - s * 0.2, o.dy - s * 0.15)
    ..lineTo(o.dx, o.dy - s * 0.5)
    ..lineTo(o.dx + s * 0.2, o.dy - s * 0.15)
    ..lineTo(o.dx + s * 0.4, o.dy - s * 0.45)
    ..quadraticBezierTo(o.dx + s * 0.45, o.dy + s * 0.15, o.dx, o.dy + s * 0.12)
    ..quadraticBezierTo(o.dx - s * 0.45, o.dy + s * 0.15, o.dx - s * 0.4, o.dy - s * 0.45)
    ..close();
  c.drawPath(cup, Paint()..color = col);
}

/// Motivo a punto croce da una piccola griglia (caratteri → colori).
void _crossStitch(Canvas c, Offset o, double cell, List<String> rows, Map<String, Color> cols) {
  for (var y = 0; y < rows.length; y++) {
    for (var x = 0; x < rows[y].length; x++) {
      final col = cols[rows[y][x]];
      if (col == null) continue;
      final p = _stroke(Paint()..color = col, cell * 0.28);
      final r = Rect.fromLTWH(o.dx + x * cell, o.dy + y * cell, cell, cell).deflate(cell * 0.16);
      c.drawLine(r.topLeft, r.bottomRight, p);
      c.drawLine(r.topRight, r.bottomLeft, p);
    }
  }
}

// ------------------------------------------------------------- ornamenti

Path _paisley(double s) => Path()
  ..moveTo(0, s)
  ..cubicTo(-s * 0.9, s * 0.95, -s * 0.85, -s * 0.2, -s * 0.2, -s * 0.55)
  ..cubicTo(s * 0.1, -s * 0.75, s * 0.15, -s * 1.1, s * 0.55, -s * 1.15)
  ..cubicTo(s * 0.3, -s * 0.9, s * 0.75, -s * 0.5, s * 0.7, s * 0.1)
  ..cubicTo(s * 0.65, s * 0.7, s * 0.3, s * 1.0, 0, s)
  ..close();

// ------------------------------------------------------------------ dati

final List<PatternDef> kExtraPatterns = [
  // ------------------------------------------------------------- damascati
  PatternDef('damasco', 'Damasco', PatternFamily.damascati, null, size: 220, aspect: 1.3, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    _damaskTile(c, w, h, Paint()..color = _shade(main, 0.14), Paint()..color = main, w * 0.34);
  }),
  PatternDef('damasco_scuro', 'Damasco tono su tono', PatternFamily.damascati, null, size: 220, aspect: 1.3,
      multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.06));
    _damaskTile(c, w, h, Paint()..color = _shade(main, -0.2), Paint()..color = _shade(main, -0.06), w * 0.34);
  }),
  PatternDef('damasco_oro', 'Damasco oro', PatternFamily.damascati, null, size: 220, aspect: 1.3, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.18));
    _damaskTile(
        c,
        w,
        h,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(w, h),
              const [Color(0xFFFFE9A8), Color(0xFFD4A62A), Color(0xFFF5D77A), Color(0xFFB8860B)], [0, 0.35, 0.65, 1],
              ui.TileMode.mirror),
        Paint()..color = _shade(main, -0.18),
        w * 0.34);
  }),
  PatternDef('broccato', 'Broccato', PatternFamily.damascati, null, size: 220, aspect: 1.3, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final rnd = math.Random(7);
    for (var i = 0; i < 1400; i++) {
      c.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 0.8, Paint()..color = _shade(main, (rnd.nextDouble() - 0.5) * 0.12));
    }
    _damaskTile(c, w, h, Paint()..color = const Color(0xFFE8C766), Paint()..color = main, w * 0.34);
  }),
  PatternDef('cachemire', 'Cachemire', PatternFamily.damascati, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.2));
    const cols = [Color(0xFFE53935), Color(0xFFFFB300), Color(0xFF00897B), Color(0xFF8E24AA), Color(0xFFF4511E)];
    _scatter(c, w, h, 201, 6, (p, u, r) {
      final s = 20 + u * 12;
      final col = cols[r.nextInt(cols.length)];
      final col2 = cols[r.nextInt(cols.length)];
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(r.nextDouble() * 6.28);
      c.drawPath(_paisley(s), Paint()..color = col);
      c.save();
      c.scale(0.7);
      c.drawPath(_paisley(s), Paint()..color = col2);
      c.restore();
      c.save();
      c.scale(0.42);
      c.drawPath(_paisley(s), Paint()..color = const Color(0xFFFFF3E0));
      c.restore();
      for (var i = 0; i < 14; i++) {
        final a = i / 14 * math.pi * 2;
        c.drawCircle(Offset(math.cos(a) * s * 0.95, math.sin(a) * s * 0.95 + s * 0.05), s * 0.06, Paint()..color = const Color(0xFFFFE082));
      }
      c.drawCircle(Offset(0, s * 0.3), s * 0.12, Paint()..color = col);
      c.restore();
    });
  }),
  PatternDef('azulejos', 'Azulejos', PatternFamily.damascati, null, size: 150, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFF6F3EA));
    final ink = Paint()..color = main;
    final ink2 = Paint()..color = _shade(main, 0.25);
    final ctr = Offset(w / 2, h / 2);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final d = Offset(math.cos(a), math.sin(a));
      c.drawPath(_leafPath(ctr, ctr + d * w * 0.36, w * 0.1), ink);
      c.drawPath(_leafPath(ctr + d * w * 0.05, ctr + d * w * 0.26, w * 0.04), ink2);
      final a2 = a + math.pi / 4;
      final d2 = Offset(math.cos(a2), math.sin(a2));
      c.drawPath(_leafPath(ctr + d2 * w * 0.08, ctr + d2 * w * 0.3, w * 0.06), ink2);
      final cor = Offset(i < 2 ? 0 : w, i.isEven ? 0 : h);
      c.drawCircle(cor, w * 0.17, ink);
      c.drawCircle(cor, w * 0.11, Paint()..color = const Color(0xFFF6F3EA));
      c.drawCircle(cor, w * 0.06, ink2);
    }
    c.drawCircle(ctr, w * 0.07, Paint()..color = const Color(0xFFF6F3EA));
    c.drawCircle(ctr, w * 0.045, ink);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), _stroke(Paint()..color = _shade(main, -0.1), w * 0.012));
  }),
  PatternDef('marocchino', 'Marocchino', PatternFamily.damascati, null, size: 140, aspect: 1.4, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    for (final pass in [0, 1]) {
      final p = _stroke(Paint()..color = pass == 0 ? const Color(0xFFFFFFFF) : const Color(0xFFE8C766), pass == 0 ? w * 0.05 : w * 0.012);
      for (final sgn in [1.0, -1.0]) {
        for (var k = -1; k <= 2; k++) {
          final path = Path();
          for (var y = 0.0; y <= h; y += 2) {
            final x = k * w / 2 + w / 4 + sgn * w * 0.25 * math.sin(y / h * 2 * math.pi);
            y == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
          }
          c.drawPath(path, p);
        }
      }
    }
  }),
  PatternDef('art_deco', 'Art déco', PatternFamily.damascati, null, size: 150, aspect: 0.5, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.25));
    final gold = Paint()..color = const Color(0xFFE2C15A);
    final r = w / 4;
    for (var row = 2; row >= -1; row--) {
      for (var col = -1; col <= 2; col++) {
        final o = Offset(col * w / 2 + (row.isOdd ? w / 4 : 0) + w / 4, row * h / 2 + h / 2);
        c.drawCircle(o, r, Paint()..color = _shade(main, -0.25 + (row % 2) * 0.06));
        for (var k = 1; k <= 3; k++) {
          c.drawArc(Rect.fromCircle(center: o, radius: r * k / 3.3), math.pi, math.pi, false, _stroke(gold, 1.4));
        }
        for (var k = 0; k <= 6; k++) {
          final a = math.pi + k * math.pi / 6;
          c.drawLine(o + Offset(math.cos(a), math.sin(a)) * r * 0.3, o + Offset(math.cos(a), math.sin(a)) * r * 0.95, _stroke(gold, 1));
        }
        c.drawArc(Rect.fromCircle(center: o, radius: r), math.pi, math.pi, false, _stroke(gold, 2.2));
      }
    }
  }),
  PatternDef('ikat', 'Ikat', PatternFamily.damascati, null, size: 170, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFF4EBDD));
    final cols = [main, const Color(0xFF1A3A5F), const Color(0xFFD9822B), const Color(0xFFB23A48)];
    final rnd = math.Random(5);
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 2; col++) {
        final o = Offset(col * w / 2 + w / 4 + (row.isOdd ? w / 4 : 0), row * h / 2 + h / 4);
        for (var k = 3; k >= 1; k--) {
          final s = w * 0.07 * k;
          final path = Path();
          for (var i = 0; i <= 24; i++) {
            final t = i / 24 * math.pi * 2;
            final jag = (i.isEven ? 1.0 : 0.82) + rnd.nextDouble() * 0.08;
            final q = o + Offset(math.cos(t) * s * 1.1 * jag, math.sin(t) * s * 1.6 * jag);
            i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
          }
          _wrap2(c, w, h, () {
            c.drawPath(path..close(), Paint()
              ..color = cols[(k + row + col) % cols.length]
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
          });
        }
      }
    }
    for (var i = 0; i < 40; i++) {
      final y = rnd.nextDouble() * h;
      c.drawLine(Offset(0, y), Offset(w, y), _stroke(Paint()..color = const Color(0x18FFFFFF), 1));
    }
  }),
  PatternDef('patchwork', 'Patchwork', PatternFamily.damascati, null, size: 200, multi: (c, w, h, main) {
    final g = w / 4;
    final rnd = math.Random(9);
    const cols = [Color(0xFFE57373), Color(0xFF81C784), Color(0xFF64B5F6), Color(0xFFFFD54F), Color(0xFFBA68C8), Color(0xFFFF8A65)];
    for (var j = 0; j < 4; j++) {
      for (var i = 0; i < 4; i++) {
        final r = Rect.fromLTWH(i * g, j * g, g, g);
        final col = (i + j) % 3 == 0 ? main : cols[rnd.nextInt(cols.length)];
        c.drawRect(r, Paint()..color = col);
        final light = Paint()..color = const Color(0xBBFFFFFF);
        switch ((i * 3 + j * 5) % 4) {
          case 0:
            for (var k = 0; k < 3; k++) {
              for (var m = 0; m < 3; m++) {
                c.drawCircle(r.topLeft + Offset((k + 0.5) * g / 3, (m + 0.5) * g / 3), g / 14, light);
              }
            }
          case 1:
            for (var k = 0; k < 4; k++) {
              c.drawRect(Rect.fromLTWH(r.left, r.top + k * g / 4, g, g / 10), light);
            }
          case 2:
            c.drawPath(_star(r.center, g * 0.3, g * 0.13, 5, -math.pi / 2), light);
          default:
            c.drawPath(_heart(r.center + Offset(0, g * 0.06), g * 0.24), light);
        }
        final dash = _stroke(Paint()..color = const Color(0x99FFFFFF), 1.2);
        for (var t = 0.0; t < g; t += 7) {
          c.drawLine(r.topLeft + Offset(t + 2, 3), r.topLeft + Offset(t + 5, 3), dash);
          c.drawLine(r.topLeft + Offset(3, t + 2), r.topLeft + Offset(3, t + 5), dash);
        }
      }
    }
  }),
  PatternDef('terrazzo', 'Terrazzo', PatternFamily.damascati, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.92, sat: 0.25));
    const cols = [Color(0xFFE07A5F), Color(0xFF3D405B), Color(0xFF81B29A), Color(0xFFF2CC8F), Color(0xFFB5838D), Color(0xFF6D6875)];
    _scatter(c, w, h, 211, 46, (p, u, r) {
      final s = 3 + u * 12;
      final path = Path();
      final n = 5 + r.nextInt(3);
      for (var i = 0; i < n; i++) {
        final a = i / n * math.pi * 2;
        final q = p + Offset(math.cos(a), math.sin(a)) * s * (0.6 + r.nextDouble() * 0.6);
        i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      c.drawPath(path..close(), Paint()..color = r.nextInt(4) == 0 ? main : cols[r.nextInt(cols.length)]);
    });
  }),

  // ---------------------------------------------- tessuti: scozzesi e tweed
  PatternDef('royal_stewart', 'Scozzese Royal Stewart', PatternFamily.tessuti, null, size: 220, multi: (c, w, h, main) {
    const r = Color(0xFFC8102E), n = Color(0xFF1B2A6B), g = Color(0xFF1E5631), y = Color(0xFFF2C12E), k = Color(0xFF101010), wt = Color(0xFFF5F5F0);
    _tartan(c, w, h, [(r, 10), (n, 4), (k, 1), (y, 1), (k, 1), (wt, 1), (k, 1), (g, 4), (r, 2), (k, 2), (r, 6)]);
  }),
  PatternDef('black_watch', 'Scozzese Black Watch', PatternFamily.tessuti, null, size: 220, multi: (c, w, h, main) {
    const n = Color(0xFF1C2841), k = Color(0xFF101418), g = Color(0xFF1F4D2B);
    _tartan(c, w, h, [(n, 6), (k, 2), (n, 2), (k, 2), (n, 2), (k, 6), (g, 8), (k, 1), (g, 2)]);
  }),
  PatternDef('macleod', 'Scozzese giallo MacLeod', PatternFamily.tessuti, null, size: 200, multi: (c, w, h, main) {
    const y = Color(0xFFF2C12E), k = Color(0xFF141414), r = Color(0xFFC8102E);
    _tartan(c, w, h, [(y, 10), (k, 6), (y, 2), (k, 6), (r, 1), (k, 3)]);
  }),
  PatternDef('scozzese', 'Scozzese nel colore scelto', PatternFamily.tessuti, null, size: 210, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    final comp = _fromHsl((hsl[0] + 150) % 360, 0.6, 0.35, 1);
    _tartan(c, w, h, [
      (main, 9), (_shade(main, -0.25), 4), (const Color(0xFFF5F5F0), 1), (_shade(main, -0.25), 4), (comp, 6),
      (const Color(0xFFF2C12E), 1), (comp, 2),
    ]);
  }),
  PatternDef('buffalo', 'Quadri boscaiolo', PatternFamily.tessuti, null, size: 240, multi: (c, w, h, main) {
    final dark = _shade(main, -0.38);
    final seq = [for (var i = 0; i < 96; i++) (i % 48) < 24 ? main : dark];
    _weave(c, w, h, seq, seq);
  }),
  PatternDef('vichy', 'Vichy', PatternFamily.tessuti, null, size: 160, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFFFFFFF));
    final half = Paint()..color = main.withAlpha(120);
    const n = 6;
    final g = w / n;
    for (var i = 0; i < n; i++) {
      c.drawRect(Rect.fromLTWH(i * g, 0, g / 2, h), half);
      c.drawRect(Rect.fromLTWH(0, i * g, w, g / 2), half);
    }
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        c.drawRect(Rect.fromLTWH(i * g, j * g, g / 2, g / 2), Paint()..color = main);
      }
    }
    final rnd = math.Random(3);
    for (var i = 0; i < 400; i++) {
      final y = rnd.nextDouble() * h;
      final x = rnd.nextDouble() * w;
      c.drawLine(Offset(x, y), Offset(x + 3, y), _stroke(Paint()..color = const Color(0x14000000), 0.8));
    }
  }),
  PatternDef('pied_de_poule', 'Pied-de-poule', PatternFamily.tessuti, null, size: 160, multi: (c, w, h, main) {
    final dark = _shade(main, -0.3), light = const Color(0xFFF3EFE6);
    final seq = [for (var i = 0; i < 32; i++) i % 8 < 4 ? dark : light];
    _weave(c, w, h, seq, seq, twillLines: false);
  }),
  PatternDef('galles', 'Principe di Galles', PatternFamily.tessuti, null, size: 220, multi: (c, w, h, main) {
    const d = Color(0xFF3A3A3D), l = Color(0xFFE9E5DC);
    final seq = <Color>[
      for (var r = 0; r < 2; r++) ...[d, d, d, d, l, l, l, l],
      for (var r = 0; r < 4; r++) ...[d, d, l, l],
    ];
    final warp = [...seq, ...seq];
    warp[20] = main;
    _weave(c, w, h, warp, [...seq, ...seq], twillLines: false);
  }),
  PatternDef('tweed', 'Tweed', PatternFamily.tessuti, null, size: 150, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.12));
    final rnd = math.Random(17);
    final cols = [
      _shade(main, -0.3), _shade(main, -0.15), _shade(main, 0.05), _shade(main, 0.2),
      const Color(0xFFE8DCC4), const Color(0xFFC0392B), const Color(0xFF2E86C1), const Color(0xFFF1C40F),
    ];
    for (var i = 0; i < 3200; i++) {
      final o = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final col = cols[i % 50 == 0 ? 4 + rnd.nextInt(4) : rnd.nextInt(4)];
      final horiz = rnd.nextBool();
      final l = 2 + rnd.nextDouble() * 4;
      c.drawLine(o, o + (horiz ? Offset(l, 0) : Offset(0, l)), _stroke(Paint()..color = col, 1.4));
    }
  }),
  PatternDef('spina_pesce', 'Spina di pesce', PatternFamily.tessuti, null, size: 110, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.15));
    final rnd = math.Random(23);
    const cols = 8;
    final cw = w / cols;
    for (var k = 0; k < cols; k++) {
      final dir = k.isEven ? 1.0 : -1.0;
      for (var y = -cw; y < h + cw; y += 5) {
        final x0 = k * cw;
        final col = rnd.nextInt(5) == 0 ? _shade(main, 0.18) : (rnd.nextBool() ? _shade(main, 0.04) : _shade(main, -0.3));
        c.save();
        c.clipRect(Rect.fromLTWH(x0, 0, cw, h));
        c.drawLine(Offset(x0, y), Offset(x0 + cw, y + dir * cw * 0.7), _stroke(Paint()..color = col, 2.2));
        c.restore();
      }
    }
  }),
  PatternDef('harris', 'Tweed a quadri', PatternFamily.tessuti, null, size: 170, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.1));
    final rnd = math.Random(29);
    for (var i = 0; i < 2600; i++) {
      final o = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
      final col = [_shade(main, -0.28), _shade(main, 0.08), const Color(0xFF7A6A53), const Color(0xFFD9CBB0)][rnd.nextInt(4)];
      c.drawLine(o, o + Offset(rnd.nextBool() ? 3 : 0, rnd.nextBool() ? 0 : 3), _stroke(Paint()..color = col, 1.3));
    }
    final over = Paint()..color = const Color(0x55E8B84A);
    c.drawRect(Rect.fromLTWH(0, h * 0.3, w, 2.5), over);
    c.drawRect(Rect.fromLTWH(w * 0.3, 0, 2.5, h), over);
    final over2 = Paint()..color = const Color(0x44A83232);
    c.drawRect(Rect.fromLTWH(0, h * 0.8, w, 2), over2);
    c.drawRect(Rect.fromLTWH(w * 0.8, 0, 2, h), over2);
  }),
  PatternDef('argyle_colorato', 'Argyle', PatternFamily.tessuti, null, size: 130, aspect: 1.3, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.12));
    final hsl = _hsl(main);
    final other = _fromHsl((hsl[0] + 180) % 360, 0.45, 0.45, 1);
    Path dia(Offset o) => Path()
      ..moveTo(o.dx, o.dy - h / 2)
      ..lineTo(o.dx + w / 2, o.dy)
      ..lineTo(o.dx, o.dy + h / 2)
      ..lineTo(o.dx - w / 2, o.dy)
      ..close();
    c.drawPath(dia(Offset(w / 2, h / 2)), Paint()..color = main);
    for (final o in [Offset.zero, Offset(w, 0), Offset(0, h), Offset(w, h)]) {
      c.drawPath(dia(o), Paint()..color = other);
    }
    final line = _stroke(Paint()..color = const Color(0xDDF5F0E6), 1.6);
    for (var t = 0.0; t < 1; t += 0.06) {
      c.drawLine(Offset(w * t, h * t), Offset(w * (t + 0.03), h * (t + 0.03)), line);
      c.drawLine(Offset(w * (1 - t), h * t), Offset(w * (1 - t - 0.03), h * (t + 0.03)), line);
    }
  }),
  PatternDef('nordico', 'Maglione nordico', PatternFamily.tessuti, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final cell = w / 24;
    const white = Color(0xFFF7F4EC);
    final red = _hsl(main)[0] > 330 || _hsl(main)[0] < 30 ? const Color(0xFF1B3A5C) : const Color(0xFFC62828);
    final band1 = ['..x.....x.....x.....x...', '.xxx...xxx...xxx...xxx..', 'xx.xx.xx.xx.xx.xx.xx.xx.', '.xxx...xxx...xxx...xxx..', '..x.....x.....x.....x...'];
    final star = [
      '.....x.....x.....x......', '..x..x..x..x..x..x..x...', '...x.x.x...x.x.x...x.x..', 'xxxxxxxxxxxxxxxxxxxxxxxx',
      '...x.x.x...x.x.x...x.x..', '..x..x..x..x..x..x..x...', '.....x.....x.....x......',
    ];
    void band(List<String> rows, double y0, Color col) {
      for (var y = 0; y < rows.length; y++) {
        for (var x = 0; x < 24; x++) {
          if (rows[y][x] == 'x') {
            c.drawRect(Rect.fromLTWH(x * cell, y0 + y * cell, cell * 0.92, cell * 0.92), Paint()..color = col);
          }
        }
      }
    }

    band(band1, cell, white);
    c.drawRect(Rect.fromLTWH(0, cell * 7, w, cell * 1.6), Paint()..color = red);
    band(star, cell * 10, white);
    c.drawRect(Rect.fromLTWH(0, cell * 18.5, w, cell * 1.6), Paint()..color = red);
    for (var x = 0; x < 24; x += 2) {
      c.drawRect(Rect.fromLTWH(x * cell, cell * 21.5, cell * 0.92, cell * 0.92), Paint()..color = white);
    }
  }),

  // --------------------------------------------------- tirolesi e folk
  PatternDef('stelle_alpine', 'Stelle alpine', PatternFamily.tirolesi, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    _scatter(c, w, h, 301, 6, (p, u, r) {
      for (var i = 0; i < 2; i++) {
        final a = r.nextDouble() * 6;
        c.drawPath(_leafPath(p, p + Offset(math.cos(a), math.sin(a)) * 28, 6), Paint()..color = const Color(0xFF6E8B5E));
      }
      _edelweiss(c, p, 16 + u * 10);
    });
    _scatter(c, w, h, 302, 8, (p, u, r) {
      for (var i = 0; i < 3; i++) {
        c.drawCircle(p + Offset(i * 5.0 - 5, (i % 2) * 4.0), 3.2, Paint()..color = const Color(0xFF3F51B5));
      }
    });
  }),
  PatternDef('cuori_tirolesi', 'Cuori e tulipani tirolesi', PatternFamily.tirolesi, null, size: 150, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFF7EEDC));
    for (var j = 0; j < 2; j++) {
      for (var i = 0; i < 2; i++) {
        final o = Offset((i + 0.5) * w / 2 + (j.isOdd ? w / 4 : 0), (j + 0.5) * h / 2);
        _wrap2(c, w, h, () {
          for (var k = 0; k < 8; k++) {
            final a = k / 8 * math.pi * 2;
            c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * w * 0.21, 2.4, Paint()..color = const Color(0xFF2E7D32));
          }
        });
        _wrap2(c, w, h, () {
          if ((i + j).isEven) {
            c.drawPath(_heart(o, w * 0.19), Paint()..color = main);
            for (var k = 0; k < 10; k++) {
              final a = k / 10 * math.pi * 2;
              c.drawCircle(o + Offset(math.cos(a) * w * 0.07, math.sin(a) * w * 0.065 - w * 0.03), 2.2, Paint()..color = const Color(0xFFFFFFFF));
            }
            c.drawPath(_leafPath(o + Offset(0, -w * 0.02), o + Offset(0, -w * 0.11), w * 0.03), Paint()..color = const Color(0xFF2E7D32));
          } else {
            _tulip(c, o - Offset(0, w * 0.07), w * 0.17, main);
          }
        });
      }
    }
  }),
  PatternDef('nastro_tirolese', 'Nastro tirolese', PatternFamily.tirolesi, null, size: 160, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final band = Rect.fromLTWH(0, h * 0.18, w, h * 0.64);
    c.drawRect(band, Paint()..color = const Color(0xFF1E4D2B));
    for (final y in [band.top + 4, band.bottom - 4]) {
      c.drawLine(Offset(0, y), Offset(w, y), _stroke(Paint()..color = const Color(0xFFF2C12E), 2));
    }
    for (var i = 0; i < 4; i++) {
      final o = Offset((i + 0.5) * w / 4, h / 2);
      if (i.isEven) {
        _edelweiss(c, o, w * 0.075);
      } else {
        for (var k = 0; k < 4; k++) {
          final a = k * math.pi / 2;
          c.drawPath(_heart(o + Offset(math.cos(a), math.sin(a)) * w * 0.045, w * 0.035), Paint()..color = const Color(0xFFE53935));
        }
        c.drawCircle(o, w * 0.018, Paint()..color = const Color(0xFFF2C12E));
      }
    }
    for (var i = 0; i < 8; i++) {
      final x = (i + 0.5) * w / 8;
      c.drawPath(_star(Offset(x, h * 0.09), w * 0.025, w * 0.01, 4, 0), Paint()..color = const Color(0xFFFFFFFF));
      c.drawPath(_star(Offset(x, h * 0.91), w * 0.025, w * 0.01, 4, 0), Paint()..color = const Color(0xFFFFFFFF));
    }
  }),
  PatternDef('bavarese', 'Rombi bavaresi', PatternFamily.tirolesi, null, size: 200, aspect: 0.6, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFFFFFFF));
    const n = 4;
    final dw = w / n, dh = h / n;
    Path dia(Offset o) => Path()
      ..moveTo(o.dx, o.dy - dh / 2)
      ..lineTo(o.dx + dw / 2, o.dy)
      ..lineTo(o.dx, o.dy + dh / 2)
      ..lineTo(o.dx - dw / 2, o.dy)
      ..close();
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final o = Offset((i + 0.5) * dw, (j + 0.5) * dh);
        c.drawPath(dia(o), Paint()..shader = ui.Gradient.linear(o - Offset(dw / 2, 0), o + Offset(dw / 2, 0), [_shade(main, 0.08), main]));
        c.drawPath(dia(o), _stroke(Paint()..color = _shade(main, -0.18), 1));
      }
    }
  }),
  PatternDef('punto_croce', 'Punto croce', PatternFamily.tirolesi, null, size: 150, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFF7F1E3));
    final cell = w / 16;
    const motif = [
      '................',
      '...rr......rr...',
      '..rrrr....rrrr..',
      '..rrrrr..rrrrr..',
      '..rrrrrrrrrrrr..',
      '...rrrrrrrrrr...',
      '....rrrrrrrr....',
      '.g...rrrrrr...g.',
      '.gg...rrrr...gg.',
      '..gg...rr...gg..',
      '...gg..gg..gg...',
      '....gggggggg....',
      '.......gg.......',
      '......yggy......',
      '.....y.gg.y.....',
      '................',
    ];
    _crossStitch(c, Offset.zero, cell, motif, {'r': main, 'g': const Color(0xFF2E7D32), 'y': const Color(0xFFE0A100)});
  }),
  PatternDef('genziane', 'Fiori di montagna', PatternFamily.tirolesi, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.93, sat: 0.4));
    _scatter(c, w, h, 311, 6, (p, u, r) => _edelweiss(c, p, 12 + u * 8));
    _scatter(c, w, h, 312, 7, (p, u, r) {
      final s = 12 + u * 8;
      c.drawLine(p, p + Offset(0, s * 1.2), _stroke(Paint()..color = const Color(0xFF4E7D3A), 2));
      c.drawPath(
          Path()
            ..moveTo(p.dx - s * 0.45, p.dy - s * 0.7)
            ..lineTo(p.dx - s * 0.2, p.dy - s * 0.35)
            ..lineTo(p.dx, p.dy - s * 0.75)
            ..lineTo(p.dx + s * 0.2, p.dy - s * 0.35)
            ..lineTo(p.dx + s * 0.45, p.dy - s * 0.7)
            ..quadraticBezierTo(p.dx + s * 0.4, p.dy + s * 0.1, p.dx, p.dy + s * 0.1)
            ..quadraticBezierTo(p.dx - s * 0.4, p.dy + s * 0.1, p.dx - s * 0.45, p.dy - s * 0.7)
            ..close(),
          Paint()..color = const Color(0xFF2847A8));
    });
    _scatter(c, w, h, 313, 9, (p, u, r) {
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5;
        c.drawCircle(p + Offset(math.cos(a), math.sin(a)) * 4, 3, Paint()..color = const Color(0xFFE91E63));
      }
      c.drawCircle(p, 2, Paint()..color = const Color(0xFFFFEB3B));
    });
  }),

  // --------------------------------------- frutta, foglie e animalier
  PatternDef('limoni', 'Limoni', PatternFamily.frutta, null, size: 220, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.94, sat: 0.4));
    _scatter(c, w, h, 401, 12, (p, u, r) {
      final s = 13 + u * 6;
      final a = r.nextDouble() * 6;
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(a);
      c.drawPath(_leafPath(Offset(s * 0.6, 0), Offset(s * 2.1, -s * 0.4), s * 0.35), Paint()..color = const Color(0xFF2E7D32));
      c.drawPath(_leafPath(Offset(s * 0.6, 0), Offset(s * 1.9, s * 0.6), s * 0.3), Paint()..color = const Color(0xFF43A047));
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: s * 1.9, height: s * 1.35),
          Paint()..shader = ui.Gradient.radial(Offset(-s * 0.3, -s * 0.3), s * 1.2, const [Color(0xFFFFF59D), Color(0xFFFDD835), Color(0xFFF9A825)], [0, 0.55, 1]));
      c.drawCircle(Offset(-s * 0.98, 0), s * 0.12, Paint()..color = const Color(0xFFF9A825));
      c.drawCircle(Offset(s * 0.98, 0), s * 0.1, Paint()..color = const Color(0xFF8D6E63));
      c.drawOval(Rect.fromCenter(center: Offset(-s * 0.35, -s * 0.32), width: s * 0.4, height: s * 0.18), Paint()..color = const Color(0x99FFFFFF));
      c.restore();
    });
    _scatter(c, w, h, 402, 10, (p, u, r) {
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5;
        c.drawCircle(p + Offset(math.cos(a), math.sin(a)) * 4, 3.4, Paint()..color = const Color(0xFFFFFFFF));
      }
      c.drawCircle(p, 2, Paint()..color = const Color(0xFFFFC107));
    });
  }),
  PatternDef('ciliegie', 'Ciliegie', PatternFamily.frutta, null, size: 190, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.94, sat: 0.4));
    _scatter(c, w, h, 411, 13, (p, u, r) {
      final s = 8 + u * 4;
      final top = p + Offset(s * 0.4, -s * 3);
      for (final dx in [-1.0, 1.0]) {
        final b = p + Offset(dx * s * 1.1, 0);
        c.drawPath(Path()
          ..moveTo(b.dx, b.dy - s * 0.8)
          ..quadraticBezierTo(b.dx + dx * s * 0.2, top.dy + s, top.dx, top.dy), _stroke(Paint()..color = const Color(0xFF5D4037), 1.6));
        c.drawCircle(b, s, Paint()..shader = ui.Gradient.radial(b - Offset(s * 0.35, s * 0.35), s * 1.4, const [Color(0xFFFF5252), Color(0xFFC62828), Color(0xFF7F0000)], [0, 0.5, 1]));
        c.drawCircle(b - Offset(s * 0.35, s * 0.35), s * 0.2, Paint()..color = const Color(0xBBFFFFFF));
      }
      c.drawPath(_leafPath(top, top + Offset(s * 1.6, -s * 0.5), s * 0.45), Paint()..color = const Color(0xFF43A047));
    });
  }),
  PatternDef('fragole', 'Fragole', PatternFamily.frutta, null, size: 190, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.94, sat: 0.4));
    _scatter(c, w, h, 421, 14, (p, u, r) {
      final s = 10 + u * 6;
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate((r.nextDouble() - 0.5) * 0.9);
      final berry = Path()
        ..moveTo(0, s * 1.1)
        ..cubicTo(-s * 1.1, s * 0.3, -s * 1.0, -s * 0.8, 0, -s * 0.7)
        ..cubicTo(s * 1.0, -s * 0.8, s * 1.1, s * 0.3, 0, s * 1.1)
        ..close();
      c.drawPath(berry, Paint()..shader = ui.Gradient.radial(Offset(-s * 0.3, -s * 0.3), s * 1.6, const [Color(0xFFFF6E6E), Color(0xFFE53935), Color(0xFFB71C1C)], [0, 0.5, 1]));
      for (var i = 0; i < 9; i++) {
        final q = Offset((i % 3 - 1) * s * 0.45, (i ~/ 3) * s * 0.45 - s * 0.2);
        c.drawOval(Rect.fromCenter(center: q, width: s * 0.1, height: s * 0.16), Paint()..color = const Color(0xFFFFEB3B));
      }
      for (var i = 0; i < 5; i++) {
        final a = -math.pi / 2 + (i - 2) * 0.55;
        c.drawPath(_leafPath(Offset(0, -s * 0.65), Offset(0, -s * 0.65) + Offset(math.cos(a), math.sin(a)) * s * 0.7, s * 0.18), Paint()..color = const Color(0xFF2E7D32));
      }
      c.restore();
    });
  }),
  PatternDef('tropicale', 'Foglie tropicali', PatternFamily.frutta, null, size: 230, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    const greens = [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF388E3C), Color(0xFF43A047), Color(0xFF00695C)];
    _scatter(c, w, h, 431, 9, (p, u, r) {
      final len = 60 + u * 40;
      final a = r.nextDouble() * 6.28;
      final d = Offset(math.cos(a), math.sin(a));
      final n = Offset(-d.dy, d.dx);
      final col = greens[r.nextInt(greens.length)];
      c.drawPath(_leafPath(p, p + d * len, len * 0.35), Paint()..color = col);
      final vein = _stroke(Paint()..color = _shade(col, 0.15), 1.4);
      c.drawLine(p, p + d * len * 0.95, vein);
      for (var k = 1; k < 7; k++) {
        final b = p + d * len * (k / 7);
        final wdt = math.sin(k / 7 * math.pi) * len * 0.3;
        c.drawLine(b, b + n * wdt + d * len * 0.05, vein);
        c.drawLine(b, b - n * wdt + d * len * 0.05, vein);
      }
    });
    _scatter(c, w, h, 432, 4, (p, u, r) {
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5;
        c.drawPath(_leafPath(p, p + Offset(math.cos(a), math.sin(a)) * 13, 5), Paint()..color = const Color(0xFFFF7043));
      }
      c.drawCircle(p, 3, Paint()..color = const Color(0xFFFFEB3B));
    });
  }),
  PatternDef('leopardo', 'Leopardo', PatternFamily.frutta, null, size: 180, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFD9A35B));
    final rnd = math.Random(441);
    for (var i = 0; i < 500; i++) {
      c.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 2, Paint()..color = const Color(0x22FFFFFF));
    }
    _scatter(c, w, h, 442, 22, (p, u, r) {
      final s = 7 + u * 7;
      c.drawCircle(p, s * 0.7, Paint()..color = const Color(0xFFA0602A));
      final ring = _stroke(Paint()..color = const Color(0xFF2B1B10), s * 0.35);
      final start = r.nextDouble() * 6;
      for (var k = 0; k < 3; k++) {
        c.drawArc(Rect.fromCircle(center: p, radius: s), start + k * 2.1, 1.4 + r.nextDouble() * 0.4, false, ring);
      }
    });
    _scatter(c, w, h, 443, 18, (p, u, r) => c.drawCircle(p, 2 + u * 2, Paint()..color = const Color(0xFF2B1B10)));
  }),
  PatternDef('zebra', 'Zebra', PatternFamily.frutta, null, size: 220, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFF7F5EF));
    const k = 9;
    for (var i = 0; i < k; i++) {
      final x0 = i * w / k;
      final ph = i * 1.7;
      final path = Path();
      for (var y = 0.0; y <= h; y += 3) {
        final x = x0 + math.sin(y / h * 2 * math.pi + ph) * w * 0.05 + math.sin(y / h * 6 * math.pi + ph * 2) * w * 0.015;
        y == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      final wd = w / k * (0.38 + 0.18 * math.sin(ph));
      _wrap2(c, w, h, () => c.drawPath(path, _stroke(Paint()..color = const Color(0xFF151515), wd)));
    }
  }),
];
