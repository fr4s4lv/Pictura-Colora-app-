part of 'patterns.dart';

// Motivi allegri: animali, feste, dolci, cielo e forme colorate.
// In ognuno [main] è il colore che conta di più: con «col mio colore» cambia quello.

/// Chiama [f] per [o] e per le sue copie oltre i bordi, così la mattonella si ripete senza giunture.
void _ovunque(double w, double h, Offset o, void Function(Offset p) f) {
  for (final dx in [-w, 0.0, w]) {
    for (final dy in [-h, 0.0, h]) {
      f(o + Offset(dx, dy));
    }
  }
}

/// Punti sparsi ma ben distribuiti (griglia mossa a caso).
List<Offset> _sparsi(double w, double h, int nx, int ny, int seed, {double mossa = 0.6, bool sfalsa = true}) {
  final r = math.Random(seed);
  final cw = w / nx, ch = h / ny;
  return [
    for (var j = 0; j < ny; j++)
      for (var i = 0; i < nx; i++)
        Offset(
          (i + 0.5 + (sfalsa && j.isOdd ? 0.5 : 0) + (r.nextDouble() - 0.5) * mossa) * cw,
          (j + 0.5 + (r.nextDouble() - 0.5) * mossa) * ch,
        ),
  ];
}

Paint _p(Color c) => Paint()
  ..color = c
  ..isAntiAlias = true;

Paint _tratto(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = ui.StrokeJoin.round
  ..isAntiAlias = true;

/// Macchia morbida: un contorno chiuso con il raggio che ondeggia.
Path _macchia(Offset o, double r, int seed, {int n = 9, double irr = 0.35, double sx = 1, double sy = 1, double rot = 0}) {
  final rnd = math.Random(seed);
  final rr = [for (var i = 0; i < n; i++) r * (1 - irr / 2 + rnd.nextDouble() * irr)];
  Offset pt(int i) {
    final a = rot + i / n * 2 * math.pi;
    final k = rr[i % n];
    return o + Offset(math.cos(a) * k * sx, math.sin(a) * k * sy);
  }

  final path = Path();
  for (var i = 0; i < n; i++) {
    final p0 = pt(i), p1 = pt(i + 1);
    final m = (p0 + p1) / 2;
    if (i == 0) path.moveTo((pt(n - 1).dx + p0.dx) / 2, (pt(n - 1).dy + p0.dy) / 2);
    path.quadraticBezierTo(p0.dx, p0.dy, m.dx, m.dy);
  }
  return path..close();
}

ui.RRect _rr(Rect r, double k) => ui.RRect.fromRectAndRadius(r, Radius.circular(k));

const _vivaci = [
  Color(0xFFFF5A5F), Color(0xFFFFB400), Color(0xFF00A699), Color(0xFF7B61FF),
  Color(0xFF3DA5F4), Color(0xFFFF7EB6), Color(0xFF8BD346),
];

final List<PatternDef> kAllegriPatterns = [
  // ---------------------------------------------------------------- animali
  PatternDef('giraffa', 'Giraffa', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFF7C948));
    final pts = _sparsi(w, h, 4, 4, 11, mossa: 0.35);
    final r = math.Random(12);
    for (final o in pts) {
      final s = w / 4 * 0.78;
      final rot = (r.nextDouble() - 0.5) * 0.5;
      final seed = r.nextInt(999);
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        c.drawPath(_macchia(Offset.zero, s / 2, seed, n: 6, irr: 0.3), _p(main));
        c.drawPath(_macchia(Offset.zero, s / 2 * 0.55, seed + 1, n: 6, irr: 0.3), _p(_shade(main, -0.08)));
        c.restore();
      });
    }
  }),
  PatternDef('mucca', 'Mucca', PatternFamily.allegri, null, size: 240, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFFDFBF7));
    final r = math.Random(21);
    for (final o in _sparsi(w, h, 2, 2, 22, mossa: 0.7)) {
      final rad = w * (0.13 + r.nextDouble() * 0.08);
      final seed = r.nextInt(999);
      final sx = 0.8 + r.nextDouble() * 0.5;
      _ovunque(w, h, o, (p) => c.drawPath(_macchia(p, rad, seed, n: 11, irr: 0.6, sx: sx), _p(main)));
    }
    for (final o in _sparsi(w, h, 3, 3, 23, mossa: 0.9)) {
      _ovunque(w, h, o, (p) => c.drawPath(_macchia(p, w * 0.035, 5, n: 7, irr: 0.5), _p(main)));
    }
  }),
  PatternDef('coccodrillo', 'Pelle di coccodrillo', PatternFamily.allegri, null, size: 160, multi: (c, w, h, main) {
    _bg(c, w, h, _shade(main, -0.14));
    const nx = 4, ny = 4;
    final cw = w / nx, ch = h / ny;
    final r = math.Random(31);
    for (var j = 0; j < ny; j++) {
      for (var i = 0; i < nx; i++) {
        final o = Offset((i + 0.5 + (j.isOdd ? 0.5 : 0)) * cw, (j + 0.5) * ch);
        final k = 0.78 + r.nextDouble() * 0.12;
        _ovunque(w, h, o, (p) {
          final box = Rect.fromCenter(center: p, width: cw * k, height: ch * k);
          c.drawRRect(_rr(box, cw * 0.28), _p(main));
          c.drawRRect(_rr(box.deflate(cw * 0.16), cw * 0.2), _p(_shade(main, 0.07)));
          c.drawCircle(p - Offset(cw * 0.14, ch * 0.14), cw * 0.06, _p(_shade(main, 0.18)));
        });
      }
    }
  }),
  PatternDef('zampette', 'Impronte di zampette', PatternFamily.allegri, null, size: 170, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.93, sat: 0.5));
    final r = math.Random(41);
    final ink = _p(_shade(main, -0.05));
    for (final o in _sparsi(w, h, 3, 3, 42, mossa: 0.5)) {
      final rot = r.nextDouble() * 2 * math.pi;
      final s = w * (0.06 + r.nextDouble() * 0.025);
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        c.drawPath(_macchia(Offset(0, s * 0.5), s, 3, n: 8, irr: 0.12, sx: 1.15, sy: 0.9), ink);
        for (final (x, y) in [(-1.25, -0.55), (-0.45, -1.25), (0.45, -1.25), (1.25, -0.55)]) {
          c.drawOval(Rect.fromCenter(center: Offset(x * s, y * s), width: s * 0.62, height: s * 0.8), ink);
        }
        c.restore();
      });
    }
  }),
  PatternDef('topolini', 'Topolini e formaggio', PatternFamily.allegri, null, size: 230, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFFFF6E0));
    final r = math.Random(51);
    final pts = _sparsi(w, h, 2, 3, 52, mossa: 0.4);
    for (var k = 0; k < pts.length; k++) {
      final rot = (r.nextDouble() - 0.5) * 1.4;
      final s = w * 0.085;
      _ovunque(w, h, pts[k], (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        if (k.isEven) {
          // topolino: corpo a goccia, orecchie, coda arricciata
          final coda = Path()
            ..moveTo(s * 1.1, 0)
            ..cubicTo(s * 1.9, -s * 0.2, s * 1.9, s * 0.9, s * 1.4, s * 0.8);
          c.drawPath(coda, _tratto(_shade(main, -0.2), s * 0.12));
          c.drawOval(Rect.fromCenter(center: Offset.zero, width: s * 2.3, height: s * 1.5), _p(main));
          c.drawCircle(Offset(-s * 0.55, -s * 0.65), s * 0.42, _p(main));
          c.drawCircle(Offset(-s * 0.55, -s * 0.65), s * 0.25, _p(const Color(0xFFF7A8B8)));
          c.drawCircle(Offset(-s * 1.15, -s * 0.05), s * 0.11, _p(const Color(0xFF2B2B2B)));
          c.drawCircle(Offset(-s * 0.7, -s * 0.15), s * 0.09, _p(const Color(0xFF2B2B2B)));
        } else {
          // spicchio di formaggio con i buchi
          final f = Path()
            ..moveTo(-s, s * 0.6)
            ..lineTo(s * 1.1, s * 0.6)
            ..lineTo(s * 1.1, -s * 0.1)
            ..close();
          c.drawPath(f, _p(const Color(0xFFFFC93C)));
          c.drawPath(f, _tratto(const Color(0xFFE0A21B), s * 0.08));
          for (final (x, y, rr) in [(0.55, 0.3, 0.16), (0.05, 0.42, 0.1), (0.85, 0.12, 0.08)]) {
            c.drawCircle(Offset(x * s, y * s), rr * s, _p(const Color(0xFFE8A81F)));
          }
        }
        c.restore();
      });
    }
    for (final o in _sparsi(w, h, 4, 4, 53, mossa: 0.9)) {
      _ovunque(w, h, o, (p) => c.drawCircle(p, w * 0.012, _p(const Color(0xFF7EC8E3))));
    }
  }),

  // ------------------------------------------------------------ feste e dolci
  PatternDef('palloncini', 'Palloncini', PatternFamily.allegri, null, size: 230, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(61);
    final pts = _sparsi(w, h, 3, 2, 62, mossa: 0.4);
    for (var k = 0; k < pts.length; k++) {
      final col = _vivaci[(k * 3 + 1) % _vivaci.length];
      final s = w * (0.07 + r.nextDouble() * 0.02);
      final sway = (r.nextDouble() - 0.5) * s;
      _ovunque(w, h, pts[k], (p) {
        final filo = Path()
          ..moveTo(p.dx, p.dy + s * 1.25)
          ..cubicTo(p.dx + sway, p.dy + s * 2, p.dx - sway, p.dy + s * 2.6, p.dx + sway * 0.5, p.dy + s * 3.2);
        c.drawPath(filo, _tratto(const Color(0xCCFFFFFF), s * 0.06));
        c.drawOval(Rect.fromCenter(center: p, width: s * 1.8, height: s * 2.3), _p(col));
        final nodo = Path()
          ..moveTo(p.dx - s * 0.16, p.dy + s * 1.3)
          ..lineTo(p.dx + s * 0.16, p.dy + s * 1.3)
          ..lineTo(p.dx, p.dy + s * 1.1)
          ..close();
        c.drawPath(nodo, _p(col));
        c.drawOval(Rect.fromCenter(center: p + Offset(-s * 0.4, -s * 0.55), width: s * 0.4, height: s * 0.65),
            _p(const Color(0x66FFFFFF)));
      });
    }
    for (final o in _sparsi(w, h, 5, 5, 63, mossa: 1)) {
      _ovunque(w, h, o, (p) => c.drawPath(_star(p, w * 0.014, w * 0.006, 4, 0), _p(const Color(0xAAFFFFFF))));
    }
  }),
  PatternDef('cupcake', 'Cupcake', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final pts = _sparsi(w, h, 3, 3, 71, mossa: 0.25);
    const glasse = [Color(0xFFFFFFFF), Color(0xFFFFB3C7), Color(0xFFB9E4F7)];
    for (var k = 0; k < pts.length; k++) {
      final s = w * 0.05;
      _ovunque(w, h, pts[k], (p) {
        final pirottino = Path()
          ..moveTo(p.dx - s * 1.1, p.dy)
          ..lineTo(p.dx + s * 1.1, p.dy)
          ..lineTo(p.dx + s * 0.8, p.dy + s * 1.2)
          ..lineTo(p.dx - s * 0.8, p.dy + s * 1.2)
          ..close();
        c.drawPath(pirottino, _p(const Color(0xFFE9A86B)));
        for (var i = -2; i <= 2; i++) {
          c.drawLine(p + Offset(i * s * 0.38, s * 0.1), p + Offset(i * s * 0.3, s * 1.1),
              _tratto(const Color(0xFFC9874C), s * 0.08));
        }
        final g = glasse[k % 3];
        c.drawOval(Rect.fromCenter(center: p + Offset(0, -s * 0.2), width: s * 2.5, height: s * 1.1), _p(g));
        c.drawOval(Rect.fromCenter(center: p + Offset(0, -s * 0.7), width: s * 1.8, height: s * 0.9), _p(g));
        c.drawCircle(p + Offset(0, -s * 1.25), s * 0.3, _p(const Color(0xFFE53950)));
      });
    }
    for (final o in _sparsi(w, h, 4, 4, 72, mossa: 1)) {
      _ovunque(w, h, o, (p) => c.drawCircle(p, w * 0.01, _p(_shade(main, -0.15))));
    }
  }),
  PatternDef('gelati', 'Gelati', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(81);
    const gusti = [Color(0xFFFFB3C7), Color(0xFF9BE3C4), Color(0xFFFFE28A), Color(0xFF9B6B4A), Color(0xFFB9C9FF)];
    for (final o in _sparsi(w, h, 3, 2, 82, mossa: 0.35)) {
      final s = w * 0.055;
      final rot = (r.nextDouble() - 0.5) * 0.7;
      final g1 = gusti[r.nextInt(gusti.length)], g2 = gusti[r.nextInt(gusti.length)];
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        final cono = Path()
          ..moveTo(-s, 0)
          ..lineTo(s, 0)
          ..lineTo(0, s * 2.4)
          ..close();
        c.drawPath(cono, _p(const Color(0xFFE6A65D)));
        c.save();
        c.clipPath(cono);
        for (var i = -3; i <= 3; i++) {
          c.drawLine(Offset(i * s * 0.6 - s, 0), Offset(i * s * 0.6 + s, s * 2.4), _tratto(const Color(0xFFC6843E), s * 0.08));
          c.drawLine(Offset(i * s * 0.6 + s, 0), Offset(i * s * 0.6 - s, s * 2.4), _tratto(const Color(0xFFC6843E), s * 0.08));
        }
        c.restore();
        c.drawCircle(Offset(0, -s * 0.3), s * 1.05, _p(g1));
        c.drawCircle(Offset(0, -s * 1.5), s * 0.85, _p(g2));
        c.drawCircle(Offset(-s * 0.3, -s * 1.8), s * 0.2, _p(const Color(0x88FFFFFF)));
        c.restore();
      });
    }
    for (final o in _sparsi(w, h, 4, 4, 83, mossa: 1)) {
      _ovunque(w, h, o, (p) => c.drawCircle(p, w * 0.012, _p(_vivaci[(o.dx * 7).floor() % _vivaci.length])));
    }
  }),
  PatternDef('festa', 'Cappellini da festa', PatternFamily.allegri, null, size: 220, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(91);
    for (final o in _sparsi(w, h, 6, 6, 92, mossa: 1)) {
      final col = _vivaci[r.nextInt(_vivaci.length)];
      final a = r.nextDouble() * math.pi;
      final k = r.nextInt(3);
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(a);
        if (k == 0) {
          c.drawRect(Rect.fromCenter(center: Offset.zero, width: w * 0.03, height: w * 0.018), _p(col));
        } else if (k == 1) {
          c.drawCircle(Offset.zero, w * 0.011, _p(col));
        } else {
          final sp = Path()..moveTo(-w * 0.03, 0);
          for (var i = 0; i < 3; i++) {
            sp.relativeQuadraticBezierTo(w * 0.01, -w * 0.02, w * 0.02, 0);
          }
          c.drawPath(sp, _tratto(col, w * 0.006));
        }
        c.restore();
      });
    }
    final pts = _sparsi(w, h, 2, 2, 93, mossa: 0.4);
    for (var k = 0; k < pts.length; k++) {
      final s = w * 0.09;
      final rot = (r.nextDouble() - 0.5) * 0.8;
      final col = _vivaci[(k * 2 + 3) % _vivaci.length];
      _ovunque(w, h, pts[k], (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        final cap = Path()
          ..moveTo(-s * 0.7, s)
          ..lineTo(s * 0.7, s)
          ..lineTo(0, -s)
          ..close();
        c.drawPath(cap, _p(col));
        c.save();
        c.clipPath(cap);
        for (var i = 0; i < 4; i++) {
          c.drawLine(Offset(-s, -s * 0.4 + i * s * 0.5), Offset(s, -s * 0.9 + i * s * 0.5),
              _tratto(const Color(0xCCFFFFFF), s * 0.14));
        }
        c.restore();
        c.drawCircle(Offset(0, -s * 1.08), s * 0.2, _p(const Color(0xFFFFFFFF)));
        c.restore();
      });
    }
  }),
  PatternDef('zucche', 'Zucche di Halloween', PatternFamily.allegri, null, size: 210, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(101);
    for (final o in _sparsi(w, h, 3, 3, 102, mossa: 0.35)) {
      final s = w * 0.065;
      final rot = (r.nextDouble() - 0.5) * 0.6;
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        for (final (x, wd) in [(-0.55, 0.9), (0.55, 0.9), (0.0, 1.0)]) {
          c.drawOval(Rect.fromCenter(center: Offset(x * s, 0), width: s * wd * 1.4, height: s * 1.7),
              _p(x == 0 ? const Color(0xFFFF8C1A) : const Color(0xFFF07A0E)));
        }
        c.drawRRect(_rr(Rect.fromCenter(center: Offset(0, -s * 0.95), width: s * 0.25, height: s * 0.45), s * 0.08),
            _p(const Color(0xFF4E7A2B)));
        final occhio = _p(const Color(0xFF3A1A08));
        for (final x in [-0.35, 0.35]) {
          c.drawPath(
              Path()
                ..moveTo(x * s - s * 0.17, -s * 0.05)
                ..lineTo(x * s + s * 0.17, -s * 0.05)
                ..lineTo(x * s, -s * 0.32)
                ..close(),
              occhio);
        }
        final bocca = Path()
          ..moveTo(-s * 0.45, s * 0.25)
          ..quadraticBezierTo(0, s * 0.65, s * 0.45, s * 0.25)
          ..quadraticBezierTo(0, s * 0.42, -s * 0.45, s * 0.25);
        c.drawPath(bocca, occhio);
        c.restore();
      });
    }
    for (final o in _sparsi(w, h, 4, 4, 103, mossa: 1)) {
      _ovunque(w, h, o, (p) => c.drawCircle(p, w * 0.01, _p(const Color(0xFFFFB347))));
    }
  }),

  // ------------------------------------------------------------------ cielo
  PatternDef('spazio', 'Spazio', PatternFamily.allegri, null, size: 240, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(111);
    for (final o in _sparsi(w, h, 7, 7, 112, mossa: 1)) {
      final k = r.nextDouble();
      _ovunque(w, h, o, (p) {
        if (k < 0.55) {
          c.drawCircle(p, w * 0.004 + k * w * 0.004, _p(const Color(0xCCFFFFFF)));
        } else {
          c.drawPath(_star(p, w * 0.017, w * 0.007, 5, -math.pi / 2),
              _p(k < 0.8 ? const Color(0xFFFFFFFF) : const Color(0xFFB9A7FF)));
        }
      });
    }
    // pianeta con l'anello
    _ovunque(w, h, Offset(w * 0.28, h * 0.3), (p) {
      c.drawCircle(p, w * 0.07, _p(const Color(0xFFFF9F68)));
      c.drawCircle(p + Offset(-w * 0.02, -w * 0.02), w * 0.025, _p(const Color(0x33FFFFFF)));
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(-0.4);
      c.drawOval(Rect.fromCenter(center: Offset.zero, width: w * 0.24, height: w * 0.06), _tratto(const Color(0xFFFFD36E), w * 0.012));
      c.restore();
    });
    _ovunque(w, h, Offset(w * 0.78, h * 0.72), (p) {
      c.drawCircle(p, w * 0.045, _p(const Color(0xFF6FD3E8)));
      c.drawCircle(p + Offset(w * 0.012, w * 0.01), w * 0.012, _p(const Color(0x334A7FB8)));
    });
    // stella cadente
    _ovunque(w, h, Offset(w * 0.7, h * 0.22), (p) {
      for (var i = 0; i < 3; i++) {
        c.drawLine(p + Offset(-w * 0.03, w * (0.012 * i - 0.012)), p + Offset(-w * 0.17, w * (0.06 + 0.012 * i - 0.012)),
            _tratto(Color.fromARGB(150 - i * 40, 255, 255, 255), w * 0.006));
      }
      c.drawPath(_star(p, w * 0.03, w * 0.012, 5, -math.pi / 2), _p(const Color(0xFFFFE27A)));
    });
  }),
  PatternDef('nuvolette', 'Nuvolette a righine', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    for (final o in _sparsi(w, h, 3, 3, 121, mossa: 0.3)) {
      final s = w * 0.055;
      _ovunque(w, h, o, (p) {
        final n = Path()
          ..addOval(Rect.fromCenter(center: p + Offset(-s * 0.8, s * 0.15), width: s * 1.4, height: s * 1.1))
          ..addOval(Rect.fromCenter(center: p + Offset(0, -s * 0.2), width: s * 1.8, height: s * 1.6))
          ..addOval(Rect.fromCenter(center: p + Offset(s * 0.85, s * 0.15), width: s * 1.4, height: s * 1.1))
          ..addRRect(_rr(Rect.fromCenter(center: p + Offset(0, s * 0.3), width: s * 2.6, height: s * 0.7), s * 0.35));
        c.drawPath(n, _p(_tint(main, 0.92, sat: 0.4)));
        c.save();
        c.clipPath(n);
        for (var i = -4; i <= 4; i++) {
          c.drawLine(p + Offset(-s * 2, i * s * 0.28), p + Offset(s * 2, i * s * 0.28), _tratto(_tint(main, 0.8, sat: 0.6), s * 0.07));
        }
        c.restore();
        c.drawPath(n, _tratto(const Color(0xFFFFFFFF), s * 0.1));
      });
    }
  }),
  PatternDef('arcobalenini', 'Arcobaleni', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    const fasce = [Color(0xFFFF6B6B), Color(0xFFFFD166), Color(0xFF6BCB77), Color(0xFF4D96FF)];
    final r = math.Random(131);
    for (final o in _sparsi(w, h, 3, 3, 132, mossa: 0.4)) {
      final s = w * 0.07;
      final rot = (r.nextDouble() - 0.5) * 0.6;
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        for (var i = 0; i < fasce.length; i++) {
          final rr = s * (1 - i * 0.2);
          c.drawArc(Rect.fromCircle(center: Offset.zero, radius: rr), math.pi, math.pi, false,
              _tratto(fasce[i], s * 0.16)..strokeCap = StrokeCap.butt);
        }
        c.restore();
      });
    }
    for (final o in _sparsi(w, h, 4, 4, 133, mossa: 1)) {
      _ovunque(w, h, o, (p) => c.drawCircle(p, w * 0.011, _p(_tint(main, 0.88, sat: 0.4))));
    }
  }),

  // ------------------------------------------------------------------- forme
  PatternDef('arlecchino', 'Arlecchino', PatternFamily.allegri, null, size: 150, aspect: 1.4, multi: (c, w, h, main) {
    final cols = [main, const Color(0xFF4D96FF), const Color(0xFFFF6B6B), const Color(0xFFFFD166)];
    _bg(c, w, h, cols[1]);
    const nx = 2, ny = 2;
    final dw = w / nx, dh = h / ny;
    for (var j = -1; j <= ny * 2; j++) {
      for (var i = -1; i <= nx; i++) {
        final o = Offset((i + (j.isOdd ? 0.5 : 0)) * dw, j * dh / 2);
        final col = cols[(((j % 4 + 4) % 4) * 2 + (i % 2 + 2) % 2) % cols.length];
        final d = Path()
          ..moveTo(o.dx, o.dy - dh / 2)
          ..lineTo(o.dx + dw / 2, o.dy)
          ..lineTo(o.dx, o.dy + dh / 2)
          ..lineTo(o.dx - dw / 2, o.dy)
          ..close();
        c.drawPath(d, _p(col));
      }
    }
    for (var j = -1; j <= ny * 2; j++) {
      for (var i = -1; i <= nx; i++) {
        final o = Offset((i + (j.isOdd ? 0.5 : 0)) * dw, j * dh / 2);
        c.drawLine(o - Offset(dw / 2, 0), o + Offset(0, dh / 2), _tratto(const Color(0x55FFFFFF), w * 0.006));
      }
    }
  }),
  PatternDef('anni80', 'Anni Ottanta', PatternFamily.allegri, null, size: 220, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(141);
    final pts = _sparsi(w, h, 3, 3, 142, mossa: 0.5);
    for (var k = 0; k < pts.length; k++) {
      final col = k % 3 == 0 ? const Color(0xFFFFFFFF) : _vivaci[(k * 2) % _vivaci.length];
      final rot = r.nextDouble() * math.pi * 2;
      final s = w * 0.06;
      final tipo = k % 4;
      _ovunque(w, h, pts[k], (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        switch (tipo) {
          case 0:
            final z = Path()..moveTo(-s * 1.2, 0);
            for (var i = 0; i < 4; i++) {
              z.relativeLineTo(s * 0.3, i.isEven ? -s * 0.4 : s * 0.4);
            }
            c.drawPath(z, _tratto(col, s * 0.2));
          case 1:
            c.drawArc(Rect.fromCircle(center: Offset.zero, radius: s * 0.8), 0, math.pi, false, _tratto(col, s * 0.22));
          case 2:
            final v = Path()
              ..moveTo(-s, 0)
              ..cubicTo(-s * 0.5, -s, s * 0.5, s, s, 0);
            c.drawPath(v, _tratto(col, s * 0.22));
          default:
            for (var i = 0; i < 3; i++) {
              c.drawLine(Offset(-s * 0.7, i * s * 0.35), Offset(s * 0.7, i * s * 0.35), _tratto(col, s * 0.16));
            }
        }
        c.restore();
      });
    }
    for (final o in _sparsi(w, h, 4, 4, 143, mossa: 1)) {
      _ovunque(w, h, o, (p) => c.drawCircle(p, w * 0.012, _p(const Color(0xCCFFFFFF))));
    }
  }),
  PatternDef('scarabocchi', 'Scarabocchi', PatternFamily.allegri, null, size: 180, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(151);
    final ink = _tratto(_shade(main, -0.12), w * 0.016);
    for (final o in _sparsi(w, h, 6, 6, 152, mossa: 0.8)) {
      final a = r.nextDouble() * math.pi;
      final l = w * (0.03 + r.nextDouble() * 0.05);
      final curva = r.nextBool();
      _ovunque(w, h, o, (p) {
        final d = Offset(math.cos(a), math.sin(a)) * l;
        if (curva) {
          final n = Offset(-d.dy, d.dx) * 0.6;
          final path = Path()
            ..moveTo(p.dx - d.dx, p.dy - d.dy)
            ..quadraticBezierTo(p.dx + n.dx, p.dy + n.dy, p.dx + d.dx, p.dy + d.dy);
          c.drawPath(path, ink);
        } else {
          c.drawLine(p - d, p + d, ink);
        }
      });
    }
  }),
  PatternDef('sassolini', 'Sassolini pastello', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFFBF8F3));
    final cols = [main, const Color(0xFFF2C14E), const Color(0xFF8FB996), const Color(0xFFD6A77A), const Color(0xFF7FB7BE)];
    final r = math.Random(161);
    for (final o in _sparsi(w, h, 4, 4, 162, mossa: 0.7)) {
      final col = cols[r.nextInt(cols.length)];
      final rad = w * (0.04 + r.nextDouble() * 0.035);
      final seed = r.nextInt(999);
      final rot = r.nextDouble() * 3;
      _ovunque(w, h, o, (p) => c.drawPath(_macchia(p, rad, seed, n: 7, irr: 0.45, sx: 1.25, rot: rot), _p(col)));
    }
  }),
  PatternDef('onde_fasce', 'Onde a fasce', PatternFamily.allegri, null, size: 150, multi: (c, w, h, main) {
    final cols = [_tint(main, 0.86, sat: 0.6), main, _shade(main, -0.12), _tint(main, 0.72, sat: 0.7)];
    _bg(c, w, h, cols[0]);
    const n = 4;
    final band = h / n;
    for (var i = -1; i <= n; i++) {
      final path = Path()..moveTo(0, h + band);
      final y0 = i * band;
      for (var k = 0; k <= 32; k++) {
        final x = w * k / 32;
        path.lineTo(x, y0 + math.sin(k / 32 * 2 * math.pi * 2) * band * 0.35);
      }
      path
        ..lineTo(w, h + band)
        ..close();
      c.drawPath(path, _p(cols[(i + 4) % cols.length]));
    }
  }),
  PatternDef('ingranaggi', 'Ingranaggi', PatternFamily.allegri, null, size: 210, multi: (c, w, h, main) {
    _bg(c, w, h, _tint(main, 0.9, sat: 0.5));
    final r = math.Random(171);
    final cols = [main, const Color(0xFFFF8C42), const Color(0xFF2F80ED)];
    for (final o in _sparsi(w, h, 3, 3, 172, mossa: 0.4)) {
      final col = cols[r.nextInt(cols.length)];
      final rad = w * (0.045 + r.nextDouble() * 0.035);
      final denti = 8 + r.nextInt(4);
      final rot = r.nextDouble();
      _ovunque(w, h, o, (p) {
        final g = Path();
        for (var i = 0; i < denti * 2; i++) {
          final a0 = rot + i * math.pi / denti, a1 = rot + (i + 1) * math.pi / denti;
          final rr = i.isEven ? rad * 1.22 : rad;
          final pa = p + Offset(math.cos(a0), math.sin(a0)) * rr, pb = p + Offset(math.cos(a1), math.sin(a1)) * rr;
          if (i == 0) {
            g.moveTo(pa.dx, pa.dy);
          } else {
            g.lineTo(pa.dx, pa.dy);
          }
          g.lineTo(pb.dx, pb.dy);
        }
        g.close();
        c.drawPath(g, _p(col));
        c.drawCircle(p, rad * 0.42, _p(_tint(main, 0.9, sat: 0.5)));
      });
    }
  }),
  PatternDef('foglie_autunno', 'Foglie a linea', PatternFamily.allegri, null, size: 200, multi: (c, w, h, main) {
    _bg(c, w, h, main);
    final r = math.Random(181);
    final ink = _tratto(_shade(main, -0.22), w * 0.009);
    for (final o in _sparsi(w, h, 3, 3, 182, mossa: 0.4)) {
      final s = w * 0.075;
      final rot = r.nextDouble() * math.pi * 2;
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        final f = Path()
          ..moveTo(0, -s)
          ..quadraticBezierTo(s * 0.75, -s * 0.2, 0, s)
          ..quadraticBezierTo(-s * 0.75, -s * 0.2, 0, -s);
        c.drawPath(f, ink);
        c.drawLine(Offset(0, -s * 0.85), Offset(0, s * 1.25), ink);
        for (var i = 0; i < 4; i++) {
          final y = -s * 0.55 + i * s * 0.38;
          c.drawLine(Offset(0, y + s * 0.15), Offset(s * 0.32, y - s * 0.05), ink);
          c.drawLine(Offset(0, y + s * 0.15), Offset(-s * 0.32, y - s * 0.05), ink);
        }
        c.restore();
      });
    }
  }),
  PatternDef('bottoni', 'Bottoni a cuore', PatternFamily.allegri, null, size: 190, multi: (c, w, h, main) {
    _bg(c, w, h, const Color(0xFFFFFFFF));
    final r = math.Random(191);
    for (final o in _sparsi(w, h, 3, 3, 192, mossa: 0.35)) {
      final s = w * 0.06;
      final rot = (r.nextDouble() - 0.5) * 0.6;
      _ovunque(w, h, o, (p) {
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(rot);
        c.drawPath(_heart(Offset(0, s * 0.3), s * 1.25), _p(main));
        c.drawPath(_heart(Offset(0, s * 0.25), s * 0.95), _tratto(_shade(main, -0.12), s * 0.08));
        for (final (x, y) in [(-0.22, -0.32), (0.22, -0.32), (-0.22, 0.02), (0.22, 0.02)]) {
          c.drawCircle(Offset(x * s, y * s), s * 0.1, _p(const Color(0xFFFFFFFF)));
        }
        c.restore();
      });
    }
  }),
];

const Map<String, int> _originaliAllegri = {
  'giraffa': 0xFF8A4B1E, 'mucca': 0xFF2B2B2B, 'coccodrillo': 0xFF6A9A35, 'zampette': 0xFFE8B04A,
  'topolini': 0xFF9EA0AE, 'palloncini': 0xFF1E2A5A, 'cupcake': 0xFFD9CCF7, 'gelati': 0xFFFFF1F6,
  'festa': 0xFFFFD54F, 'zucche': 0xFF3B1F5E, 'spazio': 0xFF2A2154, 'nuvolette': 0xFF8EC5E6,
  'arcobalenini': 0xFF7CCF5A, 'arlecchino': 0xFFFFA726, 'anni80': 0xFFFF7A6B, 'scarabocchi': 0xFFF28CA6,
  'sassolini': 0xFFE58F9E, 'onde_fasce': 0xFF2E86A6, 'ingranaggi': 0xFF2BB3C0, 'foglie_autunno': 0xFFE9B949,
  'bottoni': 0xFF6EC6E6,
};
