import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'stroke.dart';
import 'textures.dart';

/// Timbri: forme pronte (nel quadrato da -1 a 1) che si stampano con il colore scelto.
class Timbro {
  final String id, nome;
  final Path Function() forma;
  const Timbro(this.id, this.nome, this.forma);
}

Offset _p(double r, double a) => Offset(math.cos(a) * r, math.sin(a) * r);

Path _stella(int n, double interno) {
  final p = Path();
  for (var i = 0; i < n * 2; i++) {
    final q = _p(i.isEven ? 1 : interno, -math.pi / 2 + i * math.pi / n);
    if (i == 0) {
      p.moveTo(q.dx, q.dy);
    } else {
      p.lineTo(q.dx, q.dy);
    }
  }
  return p..close();
}

Path _cuore() => Path()
  ..moveTo(0, 0.95)
  ..cubicTo(-0.55, 0.55, -1.05, 0.2, -1.0, -0.3)
  ..cubicTo(-0.95, -0.8, -0.3, -1.0, 0, -0.5)
  ..cubicTo(0.3, -1.0, 0.95, -0.8, 1.0, -0.3)
  ..cubicTo(1.05, 0.2, 0.55, 0.55, 0, 0.95)
  ..close();

Path _fiore(int n, double lungo, double largo) {
  var p = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.28));
  for (var i = 0; i < n; i++) {
    final a = i * 2 * math.pi / n;
    final pet = Path()..addOval(Rect.fromCenter(center: Offset(0, -lungo / 2 - 0.15), width: largo, height: lungo));
    final m = Float64List.fromList([math.cos(a), math.sin(a), 0, 0, -math.sin(a), math.cos(a), 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
    p = Path.combine(PathOperation.union, p, pet.transform(m));
  }
  // il bottone del fiore resta vuoto: si vede il colore sotto
  return Path.combine(PathOperation.difference, p, Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.16)));
}

Path _foglia() => Path()
  ..moveTo(0, 1)
  ..cubicTo(-0.75, 0.4, -0.75, -0.5, 0, -1)
  ..cubicTo(0.75, -0.5, 0.75, 0.4, 0, 1)
  ..close()
  ..addRect(const Rect.fromLTWH(-0.03, 0.7, 0.06, 0.3));

Path _acero() {
  const prof = [1.0, 0.55, 0.8, 0.5, 0.95, 0.45, 0.75, 0.42, 0.62, 0.0];
  final half = <Offset>[];
  for (var i = 0; i < prof.length; i++) {
    final a = i * math.pi / (prof.length - 1);
    half.add(Offset(math.sin(a) * prof[i], -math.cos(a) * prof[i] + 0.1));
  }
  final pts = [...half, ...half.reversed.skip(1).map((p) => Offset(-p.dx, p.dy))];
  return Path()
    ..addPolygon(pts, true)
    ..addRect(const Rect.fromLTWH(-0.03, 0.1, 0.06, 0.9));
}

Path _goccia() => Path()
  ..moveTo(0, -1)
  ..cubicTo(0.35, -0.45, 0.75, -0.05, 0.75, 0.3)
  ..arcToPoint(const Offset(-0.75, 0.3), radius: const Radius.circular(0.75), clockwise: true)
  ..cubicTo(-0.75, -0.05, -0.35, -0.45, 0, -1)
  ..close();

Path _nuvola() => Path()
  ..addOval(Rect.fromCircle(center: const Offset(-0.45, 0.15), radius: 0.42))
  ..addOval(Rect.fromCircle(center: const Offset(0.05, -0.15), radius: 0.55))
  ..addOval(Rect.fromCircle(center: const Offset(0.55, 0.15), radius: 0.4))
  ..addRect(const Rect.fromLTRB(-0.45, 0.1, 0.55, 0.57));

Path _luna() => Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.95)),
    Path()..addOval(Rect.fromCircle(center: const Offset(0.42, -0.25), radius: 0.8)));

Path _sole() {
  var p = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 0.5));
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    p = Path.combine(PathOperation.union, p,
        Path()..addPolygon([_p(0.58, a - 0.12), _p(1.0, a), _p(0.58, a + 0.12)], true));
  }
  return p;
}

Path _neve() {
  var p = Path();
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    final m = Float64List.fromList([math.cos(a), math.sin(a), 0, 0, -math.sin(a), math.cos(a), 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
    final braccio = Path()
      ..addRect(const Rect.fromLTRB(-0.05, -1, 0.05, 0))
      ..addPolygon([const Offset(0, -0.55), const Offset(-0.32, -0.85), const Offset(-0.26, -0.9), const Offset(0, -0.66)], true)
      ..addPolygon([const Offset(0, -0.55), const Offset(0.32, -0.85), const Offset(0.26, -0.9), const Offset(0, -0.66)], true);
    p = Path.combine(PathOperation.union, p, braccio.transform(m));
  }
  return p;
}

Path _farfalla() => Path()
  ..addOval(Rect.fromCenter(center: const Offset(-0.48, -0.32), width: 0.9, height: 0.95))
  ..addOval(Rect.fromCenter(center: const Offset(0.48, -0.32), width: 0.9, height: 0.95))
  ..addOval(Rect.fromCenter(center: const Offset(-0.38, 0.45), width: 0.65, height: 0.7))
  ..addOval(Rect.fromCenter(center: const Offset(0.38, 0.45), width: 0.65, height: 0.7))
  ..addOval(Rect.fromCenter(center: const Offset(0, 0.05), width: 0.16, height: 1.4));

Path _zampa() => Path()
  ..addOval(Rect.fromCenter(center: const Offset(0, 0.4), width: 0.95, height: 0.8))
  ..addOval(Rect.fromCenter(center: const Offset(-0.62, -0.18), width: 0.34, height: 0.44))
  ..addOval(Rect.fromCenter(center: const Offset(-0.24, -0.6), width: 0.34, height: 0.46))
  ..addOval(Rect.fromCenter(center: const Offset(0.24, -0.6), width: 0.34, height: 0.46))
  ..addOval(Rect.fromCenter(center: const Offset(0.62, -0.18), width: 0.34, height: 0.44));

Path _nota() => Path()
  ..addOval(Rect.fromCenter(center: const Offset(-0.35, 0.7), width: 0.6, height: 0.42))
  ..addRect(const Rect.fromLTRB(-0.11, -0.95, -0.02, 0.68))
  ..moveTo(-0.11, -0.95)
  ..cubicTo(0.3, -0.75, 0.55, -0.55, 0.45, -0.1)
  ..cubicTo(0.35, -0.45, 0.15, -0.55, -0.02, -0.6)
  ..close();

Path _albero() => Path()
  ..addPolygon(const [Offset(0, -1), Offset(-0.5, -0.35), Offset(-0.25, -0.35), Offset(-0.7, 0.3), Offset(-0.35, 0.3),
    Offset(-0.85, 0.75), Offset(0.85, 0.75), Offset(0.35, 0.3), Offset(0.7, 0.3), Offset(0.25, -0.35), Offset(0.5, -0.35)], true)
  ..addRect(const Rect.fromLTRB(-0.12, 0.75, 0.12, 1));

Path _uccello() => Path()
  ..moveTo(-0.95, 0.1)
  ..cubicTo(-0.6, -0.35, -0.2, -0.3, 0.05, -0.05)
  ..cubicTo(0.2, -0.55, 0.55, -0.7, 0.8, -0.55)
  ..lineTo(1.0, -0.5)
  ..lineTo(0.82, -0.42)
  ..cubicTo(0.75, 0.1, 0.45, 0.45, -0.1, 0.45)
  ..lineTo(-0.6, 0.75)
  ..lineTo(-0.45, 0.35)
  ..cubicTo(-0.7, 0.3, -0.85, 0.22, -0.95, 0.1)
  ..close();

Path _conchiglia() {
  final p = Path()..moveTo(0, 0.85);
  for (var i = 0; i <= 8; i++) {
    final a = math.pi + 0.3 + i * (math.pi - 0.6) / 8;
    final q = _p(1, a) + const Offset(0, 0.6);
    p.lineTo(q.dx, q.dy * 1.1);
  }
  p.close();
  return Path.combine(PathOperation.union, p, Path()..addRect(const Rect.fromLTRB(-0.25, 0.6, 0.25, 0.95)));
}

Path _goccioloneCuori() => Path.combine(PathOperation.union, _cuore().transform(_scala(0.62, -0.35, -0.3)), _cuore().transform(_scala(0.45, 0.45, 0.4)));

Float64List _scala(double k, double dx, double dy) => Float64List.fromList([k, 0, 0, 0, 0, k, 0, 0, 0, 0, 1, 0, dx, dy, 0, 1]);

final List<Timbro> kTimbri = [
  Timbro('stella', 'Stella', () => _stella(5, 0.42)),
  Timbro('stellina', 'Stellina a 8 punte', () => _stella(8, 0.45)),
  Timbro('cuore', 'Cuore', _cuore),
  Timbro('cuori', 'Due cuori', _goccioloneCuori),
  Timbro('fiore', 'Fiore', () => _fiore(5, 0.85, 0.55)),
  Timbro('margherita', 'Margherita', () => _fiore(12, 0.85, 0.22)),
  Timbro('foglia', 'Foglia', _foglia),
  Timbro('acero', 'Foglia d\'acero', _acero),
  Timbro('goccia', 'Goccia', _goccia),
  Timbro('nuvola', 'Nuvola', _nuvola),
  Timbro('luna', 'Luna', _luna),
  Timbro('sole', 'Sole', _sole),
  Timbro('neve', 'Fiocco di neve', _neve),
  Timbro('farfalla', 'Farfalla', _farfalla),
  Timbro('uccello', 'Uccellino', _uccello),
  Timbro('zampa', 'Zampa', _zampa),
  Timbro('nota', 'Nota musicale', _nota),
  Timbro('albero', 'Abete', _albero),
  Timbro('conchiglia', 'Conchiglia', _conchiglia),
  Timbro('cerchio', 'Cerchio', () => Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 1))),
];

Timbro timbroDa(String id) => kTimbri.firstWhere((t) => t.id == id, orElse: () => kTimbri.first);

final Map<String, Path> _cache = {};
Path formaTimbro(String id) => _cache.putIfAbsent(id, () => timbroDa(id).forma());

/// Un timbro stampato: forma, posizione, grandezza (raggio), rotazione e colore.
class StampOp extends PaintOp {
  final String id;
  final Offset centro;
  final double raggio, angolo, opacita;
  final Color colore;
  StampOp(this.id, this.centro, this.raggio, this.angolo, this.colore, this.opacita);

  @override
  Future<void> get ready => Future<void>.value();

  @override
  bool get isNoop => raggio < 1;

  @override
  void paint(Canvas c, BrushTextures tex) {
    c.save();
    c.translate(centro.dx, centro.dy);
    c.rotate(angolo);
    c.scale(raggio);
    c.drawPath(formaTimbro(id), Paint()..color = colore.withValues(alpha: colore.a * opacita));
    c.restore();
  }
}
