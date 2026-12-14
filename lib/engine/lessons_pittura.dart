import 'dart:math' as math;
import 'dart:ui';

import 'lesson_core.dart';

// ============================ CORSO DI PITTURA ============================
// Le illustrazioni sono di due tipi: le tavole e le opere in pubblico dominio
// (assets/pittura) e le dimostrazioni dipinte qui, a colori veri. Ogni
// dimostrazione è completa in sé: copre il foglio e ridisegna tutto.

const kPitturaAree = [
  LessonArea('Materiali', 'Colori e leganti, supporti, pennelli e tavolozza: cosa serve e come sceglierlo.', course: 'pittura'),
  LessonArea('Tecnica del colore',
      'Il cerchio, tinta, valore e saturazione, il contrasto simultaneo, le complementari, la mescolanza ottica, caldi e freddi.',
      course: 'pittura'),
  LessonArea('Le tecniche', 'Acquerello, guazzo, acrilico e olio: come si stende ciascun colore.', course: 'pittura'),
  LessonArea('Soggetti', 'Cielo, acqua, paesaggio, natura morta, fiori, luce da finestra e incarnato.', course: 'pittura'),
  LessonArea('Esercizi', 'Scale di valori, tavolozza limitata e copia da un maestro.', course: 'pittura'),
];

// ---------------------------------------------------------------------------
// Aiuti per dipingere le dimostrazioni

const _carta = Color(0xFFF8F3E8);

/// Foglio con la sua grana: piccole ombre e luci irregolari.
void _fondo(Canvas c, [Color col = _carta]) {
  c.drawRect(const Rect.fromLTWH(0, 0, 1000, 1000), Paint()..color = col);
  final r = math.Random(77);
  final scuro = Paint()..color = const Color(0x0C3A2A10);
  final chiaro = Paint()..color = const Color(0x14FFFFFF);
  for (var i = 0; i < 1400; i++) {
    final o = Offset(r.nextDouble() * 1000, r.nextDouble() * 1000);
    c.drawCircle(o, 0.8 + r.nextDouble() * 2.2, i.isEven ? scuro : chiaro);
  }
}

Color _a(Color col, double a) => col.withValues(alpha: a);

Paint _p(Color col, [double a = 1]) => Paint()..color = _a(col, a);

/// Forma irregolare intorno a un centro, come una macchia di colore.
Path _blob(double cx, double cy, double r, int seed, {double irr = 0.18, int n = 11, double sy = 1}) {
  final rnd = math.Random(seed);
  final xy = <double>[];
  for (var i = 0; i < n; i++) {
    final a = i / n * math.pi * 2;
    final rr = r * (1 - irr + rnd.nextDouble() * irr * 2);
    xy..add(cx + math.cos(a) * rr)..add(cy + math.sin(a) * rr * sy);
  }
  return curvePath(xy, close: true);
}

/// Rettangolo dal bordo mosso, come una stesura a pennello.
Path _irregolare(Rect r, int seed, {double amp = 7}) {
  final rnd = math.Random(seed);
  final pts = <Offset>[];
  void lato(Offset a, Offset b, Offset n) {
    final steps = math.max(4, ((b - a).distance / 38).round());
    for (var i = 0; i < steps; i++) {
      final t = i / steps;
      pts.add(Offset.lerp(a, b, t)! + n * ((rnd.nextDouble() - 0.5) * 2 * amp));
    }
  }

  lato(r.topLeft, r.topRight, const Offset(0, 1));
  lato(r.topRight, r.bottomRight, const Offset(1, 0));
  lato(r.bottomRight, r.bottomLeft, const Offset(0, 1));
  lato(r.bottomLeft, r.topLeft, const Offset(1, 0));
  return curvePath([for (final p in pts) ...[p.dx, p.dy]], close: true);
}

/// Granuli di pigmento depositati nelle valli della carta.
void _granulazione(Canvas c, Path area, Color col, int seed, {double densita = 1, double a = 0.35}) {
  final b = area.getBounds();
  final rnd = math.Random(seed);
  c.save();
  c.clipPath(area);
  final n = (b.width * b.height / 260 * densita).round().clamp(0, 2400);
  final paint = Paint()..color = _a(Color.lerp(col, const Color(0xFF1A1410), 0.35)!, a);
  for (var i = 0; i < n; i++) {
    c.drawCircle(Offset(b.left + rnd.nextDouble() * b.width, b.top + rnd.nextDouble() * b.height),
        0.7 + rnd.nextDouble() * 1.8, paint);
  }
  c.restore();
}

/// Velatura d'acquerello: trasparente, non uniforme, con il bordo più scuro dove il colore
/// si è asciugato, qualche fioritura chiara e la granulazione del pigmento.
void _acquerello(Canvas c, Path p, Color col, {double a = 0.5, bool bagnato = false, int seed = 1}) {
  final b = p.getBounds();
  final rnd = math.Random(seed);
  if (bagnato) {
    c.drawPath(p, Paint()
      ..color = _a(col, a)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 26));
    for (var i = 0; i < 3; i++) {
      final o = Offset(b.left + rnd.nextDouble() * b.width, b.top + rnd.nextDouble() * b.height);
      c.drawCircle(o, b.shortestSide * (0.15 + rnd.nextDouble() * 0.2), Paint()
        ..color = _a(col, a * 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
    }
    _granulazione(c, p, col, seed, densita: 0.5, a: 0.18);
    return;
  }
  c.saveLayer(b.inflate(40), Paint()..blendMode = BlendMode.multiply);
  // Il colore si accumula in modo irregolare: più denso in basso, dove scende la goccia.
  c.drawPath(p, Paint()
    ..shader = Gradient.linear(b.topCenter, b.bottomCenter, [_a(col, a * 0.82), _a(col, a * 1.08)])
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2));
  c.save();
  c.clipPath(p);
  for (var i = 0; i < 5; i++) {
    final o = Offset(b.left + rnd.nextDouble() * b.width, b.top + rnd.nextDouble() * b.height);
    final dark = rnd.nextBool();
    c.drawCircle(o, b.shortestSide * (0.12 + rnd.nextDouble() * 0.3), Paint()
      ..color = dark ? _a(col, a * 0.3) : const Color(0x33FFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 24));
  }
  c.restore();
  // Bordo asciugato.
  c.drawPath(p, Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..color = _a(Color.lerp(col, const Color(0xFF000000), 0.15)!, math.min(1, a + 0.25))
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
  _granulazione(c, p, col, seed);
  c.restore();
}

/// Pennellata coprente lungo una curva: corpo pieno, setole che lasciano righe e
/// un finale «a secco» dove il colore si esaurisce.
void _pennellata(Canvas c, List<double> xy, Color col, double w, {bool impasto = false, int seed = 1}) {
  final rnd = math.Random(seed);
  final pts = sampleCurve(xy);
  if (pts.length < 2) return;
  Path filo(double off, double fine) {
    final q = Path();
    final last = (pts.length * fine).round().clamp(2, pts.length);
    for (var i = 0; i < last; i++) {
      final a = pts[math.max(0, i - 1)], b = pts[math.min(pts.length - 1, i + 1)];
      final d = b - a;
      final len = d.distance == 0 ? 1.0 : d.distance;
      final pt = pts[i] + Offset(-d.dy / len, d.dx / len) * off;
      i == 0 ? q.moveTo(pt.dx, pt.dy) : q.lineTo(pt.dx, pt.dy);
    }
    return q;
  }

  // Il corpo è fatto di tante setole: le esterne finiscono prima.
  final setole = (w / 2.2).round().clamp(8, 60);
  for (var s = 0; s < setole; s++) {
    final t = s / (setole - 1) - 0.5;
    final fine = 1 - math.pow(t.abs() * 2, 3) * (0.25 + rnd.nextDouble() * 0.35);
    final shade = (rnd.nextDouble() - 0.5) * 0.16;
    final cc = shade > 0 ? Color.lerp(col, const Color(0xFFFFFFFF), shade)! : Color.lerp(col, const Color(0xFF000000), -shade)!;
    c.drawPath(filo(t * w, fine.toDouble()), Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = w / setole * 2.1
      ..color = cc);
  }
  // Righe chiare e scure lasciate dalle setole.
  for (var s = 0; s < 8; s++) {
    final off = (rnd.nextDouble() - 0.5) * w * 0.85;
    c.drawPath(filo(off, 0.55 + rnd.nextDouble() * 0.45), Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = impasto ? 3 : 1.5
      ..color = rnd.nextBool() ? const Color(0x40FFFFFF) : const Color(0x2A000000));
  }
  if (impasto) {
    // Il rilievo: luce su un lato, ombra sull'altro.
    c.drawPath(filo(-w * 0.38, 0.9), Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.12
      ..color = const Color(0x70FFFFFF));
    c.drawPath(filo(w * 0.46, 0.85), Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = w * 0.1
      ..color = const Color(0x40000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
  }
}

/// Campitura opaca (guazzo, acrilico): bordo mosso e leggere strisciate del pennello.
void _campitura(Canvas c, Rect r, Color col, {int seed = 3}) {
  final p = _irregolare(r, seed, amp: math.min(6, r.shortestSide * 0.05));
  c.drawPath(p, Paint()..color = col);
  c.save();
  c.clipPath(p);
  final rnd = math.Random(seed);
  for (var y = r.top; y < r.bottom; y += 7 + rnd.nextDouble() * 6) {
    c.drawLine(Offset(r.left, y), Offset(r.right, y + (rnd.nextDouble() - 0.5) * 8), Paint()
      ..strokeWidth = 2 + rnd.nextDouble() * 3
      ..color = rnd.nextBool() ? const Color(0x14FFFFFF) : const Color(0x10000000));
  }
  c.restore();
}

/// Mescola due pigmenti: la media perde un po' di luce, come succede sulla tavolozza.
Color _mescola(Color a, Color b, double t) {
  final m = Color.lerp(a, b, t)!;
  final loss = 1 - 0.28 * math.sin(math.pi * t) * _distanza(a, b);
  return Color.from(alpha: 1, red: m.r * loss, green: m.g * loss, blue: m.b * loss);
}

double _distanza(Color a, Color b) =>
    math.min(1, math.sqrt(math.pow(a.r - b.r, 2) + math.pow(a.g - b.g, 2) + math.pow(a.b - b.b, 2)) / 1.2);

Color _hsv(double h, double s, double v) {
  h = h % 360;
  final cc = v * s;
  final x = cc * (1 - ((h / 60) % 2 - 1).abs());
  final m = v - cc;
  final (r, g, b) = switch ((h / 60).floor()) {
    0 => (cc, x, 0.0),
    1 => (x, cc, 0.0),
    2 => (0.0, cc, x),
    3 => (0.0, x, cc),
    4 => (x, 0.0, cc),
    _ => (cc, 0.0, x),
  };
  return Color.from(alpha: 1, red: r + m, green: g + m, blue: b + m);
}

Path _settore(double cx, double cy, double r0, double r1, double a0, double a1) {
  final p = Path()..moveTo(cx + math.cos(a0) * r0, cy + math.sin(a0) * r0);
  p.lineTo(cx + math.cos(a0) * r1, cy + math.sin(a0) * r1);
  p.arcTo(Rect.fromCircle(center: Offset(cx, cy), radius: r1), a0, a1 - a0, false);
  p.lineTo(cx + math.cos(a1) * r0, cy + math.sin(a1) * r0);
  p.arcTo(Rect.fromCircle(center: Offset(cx, cy), radius: r0), a1, a0 - a1, false);
  return p..close();
}

// Cerchio dei pittori (giallo, rosso, blu come primari), dal giallo in alto.
const _ryb = [52.0, 40.0, 28.0, 14.0, 2.0, 340.0, 290.0, 245.0, 215.0, 185.0, 140.0, 80.0];
Color _tinta(int i, [double s = 0.88, double v = 0.92]) => _hsv(_ryb[i % 12], s, v);

void _cerchio(Canvas c, {required bool primari, bool secondari = false, bool terziari = false}) {
  _fondo(c);
  for (var i = 0; i < 12; i++) {
    final a0 = -math.pi / 2 - math.pi / 12 + i * math.pi / 6;
    final isP = i % 4 == 0, isS = i % 4 == 2;
    final show = (isP && primari) || (isS && secondari) || (!isP && !isS && terziari);
    final p = _settore(500, 500, 200, 390, a0 + 0.015, a0 + math.pi / 6 - 0.015);
    c.drawPath(p, show ? _p(_tinta(i)) : _p(const Color(0xFFE8E1D3)));
  }
  if (primari && !secondari) {
    c.drawPath(polyPath([500, 155, 799, 672, 201, 672], close: true), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = const Color(0x88403830));
  }
}

/// Scala di [n] valori da chiaro a scuro di un colore.
void _scala(Canvas c, double x, double y, double w, double h, int n, Color base, {bool grigio = false}) {
  for (var i = 0; i < n; i++) {
    final t = i / (n - 1);
    final col = grigio
        ? Color.from(alpha: 1, red: 1 - t * 0.94, green: 1 - t * 0.94, blue: 1 - t * 0.94)
        : (t < 0.5
            ? Color.lerp(const Color(0xFFFFFFFF), base, t * 2)!
            : Color.lerp(base, const Color(0xFF15120F), (t - 0.5) * 2)!);
    c.drawRect(Rect.fromLTWH(x + i * w / n, y, w / n + 0.5, h), Paint()..color = col);
  }
  c.drawRect(Rect.fromLTWH(x, y, w, h), Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2
    ..color = const Color(0x55403830));
}

/// Sfera dipinta: luce calda e ombra fredda, con riflesso e ombra portata.
void _sfera(Canvas c, double cx, double cy, double r, Color luce, Color ombra, {Color? riflesso}) {
  c.drawOval(Rect.fromCenter(center: Offset(cx + r * 0.35, cy + r * 0.95), width: r * 2.2, height: r * 0.45),
      Paint()
        ..color = _a(ombra, 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
  c.drawCircle(
      Offset(cx, cy),
      r,
      Paint()
        ..shader = Gradient.radial(Offset(cx - r * 0.4, cy - r * 0.45), r * 1.5,
            [Color.lerp(luce, const Color(0xFFFFFFFF), 0.5)!, luce, ombra, riflesso ?? ombra], [0, 0.35, 0.82, 1]));
}

// --- Dimostrazioni dei materiali

void _mucchietto(Canvas c, double cx, double cy, Color col) {
  final p = Path()
    ..moveTo(cx - 70, cy)
    ..quadraticBezierTo(cx - 40, cy - 70, cx, cy - 72)
    ..quadraticBezierTo(cx + 40, cy - 70, cx + 70, cy)
    ..close();
  c.drawPath(p, Paint()..color = col);
  for (var i = 0; i < 40; i++) {
    final r = math.Random(i * 7 + col.toARGB32());
    c.drawCircle(Offset(cx - 55 + r.nextDouble() * 110, cy - r.nextDouble() * 60), 2.2,
        Paint()..color = r.nextBool() ? const Color(0x30FFFFFF) : const Color(0x30000000));
  }
}

void _demoPigmenti(Canvas c, LessonInk k) {
  _fondo(c);
  const cols = [Color(0xFFD9A21E), Color(0xFFB8361E), Color(0xFF213C8C), Color(0xFF6D4022), Color(0xFF2E6B45)];
  for (var i = 0; i < 5; i++) {
    _mucchietto(c, 140 + i * 180.0, 330, cols[i]);
  }
  // Sotto: lo stesso pigmento legato in modi diversi.
  for (var i = 0; i < 5; i++) {
    final x = 70 + i * 180.0;
    final col = cols[i];
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 470, 140, 400), const Radius.circular(14)),
        Paint()..color = const Color(0xFFEDE6D8));
    _acquerello(c, _blob(x + 70, 540, 52, i), col, a: 0.45); // acquerello
    _campitura(c, Rect.fromLTWH(x + 22, 620, 96, 70), Color.lerp(col, const Color(0xFFFFFFFF), 0.12)!); // guazzo
    _pennellata(c, [x + 22, 780, x + 70, 760, x + 118, 785], col, 46, impasto: true, seed: i); // olio
  }
}

void _demoTrasparenza(Canvas c, LessonInk k) {
  _fondo(c);
  // Una riga nera sotto due colori: l'acquerello la lascia vedere, il guazzo la copre.
  c.drawRect(const Rect.fromLTWH(80, 470, 840, 60), Paint()..color = const Color(0xFF202020));
  _acquerello(c, _blob(290, 500, 170, 3, irr: 0.08), const Color(0xFFE0A020), a: 0.6);
  _campitura(c, const Rect.fromLTWH(560, 340, 300, 320), const Color(0xFFE6B030));
}

void _demoSupporti(Canvas c, LessonInk k) {
  _fondo(c, const Color(0xFFEFE9DE));
  // Carta da acquerello: grana.
  const carta = Rect.fromLTWH(60, 150, 260, 560);
  c.drawRect(carta, Paint()..color = const Color(0xFFFBF8F1));
  final r = math.Random(4);
  for (var i = 0; i < 900; i++) {
    c.drawCircle(Offset(carta.left + r.nextDouble() * carta.width, carta.top + r.nextDouble() * carta.height),
        1 + r.nextDouble() * 2.4, Paint()..color = const Color(0x16000000));
  }
  _acquerello(c, _blob(190, 600, 80, 2), const Color(0xFF3060A0), a: 0.5);
  // Tela: trama e ordito.
  const tela = Rect.fromLTWH(370, 150, 260, 560);
  c.drawRect(tela, Paint()..color = const Color(0xFFE9DFCB));
  for (var y = tela.top; y < tela.bottom; y += 7) {
    c.drawLine(Offset(tela.left, y), Offset(tela.right, y), Paint()
      ..strokeWidth = 2.6
      ..color = const Color(0x22806040));
  }
  for (var x = tela.left; x < tela.right; x += 7) {
    c.drawLine(Offset(x, tela.top), Offset(x, tela.bottom), Paint()
      ..strokeWidth = 2.2
      ..color = const Color(0x1A604020));
  }
  _pennellata(c, [420, 610, 500, 580, 590, 615], const Color(0xFFB03A28), 50, seed: 3);
  // Tavola: venature del legno sotto la preparazione.
  const tav = Rect.fromLTWH(680, 150, 260, 560);
  c.drawRect(tav, Paint()..color = const Color(0xFFC8955E));
  for (var i = 0; i < 14; i++) {
    final x = tav.left + 10 + i * 18.0;
    curve(c, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0x40603010), [x, tav.top, x + 8, tav.top + 180, x - 6, tav.top + 360, x + 5, tav.bottom]);
  }
  c.drawRect(Rect.fromLTWH(tav.left, tav.top, tav.width, tav.height * 0.62), Paint()..color = const Color(0xFFF2EEE4));
  _pennellata(c, [730, 330, 810, 300, 900, 335], const Color(0xFF2F6E4A), 50, seed: 5);
}

void _manico(Canvas c, double x, double y, double len) {
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x - 9, y, 18, len), const Radius.circular(9)),
      Paint()..color = const Color(0xFF8A2E22));
  c.drawRect(Rect.fromLTWH(x - 11, y - 70, 22, 74), Paint()..color = const Color(0xFFB9B4AC));
}

void _demoPennelli(Canvas c, LessonInk k) {
  _fondo(c);
  const setole = Color(0xFF3A2A1E);
  // Tondo
  _manico(c, 150, 430, 380);
  c.drawPath(leaf(const Offset(150, 360), const Offset(150, 190), 26), Paint()..color = setole);
  // Piatto
  _manico(c, 330, 430, 380);
  c.drawRect(const Rect.fromLTWH(305, 250, 50, 112), Paint()..color = setole);
  // Lingua di gatto
  _manico(c, 510, 430, 380);
  c.drawRRect(RRect.fromRectAndCorners(const Rect.fromLTWH(485, 240, 50, 122), topLeft: const Radius.circular(25), topRight: const Radius.circular(25)),
      Paint()..color = setole);
  // Ventaglio
  _manico(c, 690, 430, 380);
  c.drawPath(_settore(690, 370, 10, 130, -math.pi * 0.78, -math.pi * 0.22), Paint()..color = setole);
  // Spatola
  c.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(861, 520, 18, 290), const Radius.circular(9)), Paint()..color = const Color(0xFF7A5A3A));
  c.drawPath(polyPath([870, 520, 870, 470, 840, 400, 870, 230, 900, 400, 870, 470], close: true), Paint()..color = const Color(0xFFC9C6C0));
  // Il segno di ciascuno
  _pennellata(c, [110, 880, 150, 860, 190, 885], const Color(0xFF2B57A0), 18, seed: 1);
  _pennellata(c, [290, 870, 370, 870], const Color(0xFF2B57A0), 44, seed: 2);
  _pennellata(c, [470, 875, 550, 868], const Color(0xFF2B57A0), 34, seed: 3);
  for (var i = 0; i < 9; i++) {
    c.drawLine(Offset(640 + i * 12.0, 900), Offset(650 + i * 12.0, 840), Paint()
      ..strokeWidth = 3
      ..color = const Color(0xAA2B57A0));
  }
  _pennellata(c, [830, 880, 910, 878], const Color(0xFF2B57A0), 30, impasto: true, seed: 4);
}

void _tavolozza(Canvas c, List<Color> colori, {bool mescole = false}) {
  _fondo(c);
  final p = Path()..addOval(const Rect.fromLTWH(100, 220, 800, 560));
  final foro = Path()..addOval(const Rect.fromLTWH(200, 560, 90, 70));
  final t = Path.combine(PathOperation.difference, p, foro);
  c.drawPath(t.shift(const Offset(0, 12)), Paint()
    ..color = const Color(0x33000000)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
  c.drawPath(t, Paint()..color = const Color(0xFFC79A64));
  for (var i = 0; i < colori.length; i++) {
    final a = math.pi * 1.1 + i / (colori.length - 1) * math.pi * 0.95;
    final o = Offset(500 + math.cos(a) * 330, 500 + math.sin(a) * 210);
    c.drawPath(_blob(o.dx, o.dy, 34, i + 10, irr: 0.25), Paint()..color = colori[i]);
  }
  if (mescole) {
    for (var i = 0; i < colori.length - 1; i++) {
      final m = _mescola(colori[i], const Color(0xFFF5F2EA), 0.55);
      c.drawPath(_blob(420 + (i % 3) * 110.0, 520 + (i ~/ 3) * 100.0, 40, i + 40, irr: 0.3), Paint()..color = m);
    }
  }
}

const _tavolozzaBase = [
  Color(0xFFF7F4EC), // bianco di titanio
  Color(0xFFF2C81E), // giallo di cadmio chiaro
  Color(0xFFC8962E), // ocra gialla
  Color(0xFFD0391E), // rosso di cadmio
  Color(0xFF9E1F3A), // cremisi d'alizarina
  Color(0xFF7A3A1E), // terra di Siena bruciata
  Color(0xFF233C94), // blu oltremare
  Color(0xFF1E6FA0), // ceruleo
  Color(0xFF1E5C48), // verde smeraldo
  Color(0xFF26221E), // nero avorio
];

// --- Dimostrazioni di colore

void _demoValori(Canvas c, LessonInk k, {bool colore = false}) {
  _fondo(c);
  _scala(c, 80, 150, 840, 150, 9, const Color(0xFF888888), grigio: true);
  if (colore) {
    _scala(c, 80, 360, 840, 150, 9, const Color(0xFFC03020));
    _scala(c, 80, 570, 840, 150, 9, const Color(0xFF2A5AA8));
    _scala(c, 80, 780, 840, 150, 9, const Color(0xFFE0B020));
  }
}

void _demoSaturazione(Canvas c, LessonInk k) {
  _fondo(c);
  const grigio = Color(0xFF8B8580);
  const pieni = [Color(0xFFD0301C), Color(0xFF1E6FA0), Color(0xFFE6B41E), Color(0xFF2E8048)];
  for (var r = 0; r < 4; r++) {
    for (var i = 0; i < 7; i++) {
      final col = Color.lerp(pieni[r], grigio, i / 6)!;
      c.drawRect(Rect.fromLTWH(80 + i * 120.0, 150 + r * 190.0, 112, 160), Paint()..color = col);
    }
  }
}

void _demoComplementari(Canvas c, LessonInk k) {
  _fondo(c);
  const coppie = [
    (Color(0xFFD0301C), Color(0xFF1E8A5A)),
    (Color(0xFF2E4FB0), Color(0xFFE88A1E)),
    (Color(0xFFE6C21E), Color(0xFF6A2E9A)),
  ];
  for (var r = 0; r < 3; r++) {
    final (a, b) = coppie[r];
    for (var i = 0; i < 7; i++) {
      final col = _mescola(a, b, i / 6);
      c.drawPath(_blob(110 + i * 130.0, 230 + r * 270.0, 58, r * 10 + i, irr: 0.12), Paint()..color = col);
    }
  }
}

void _demoAccostamento(Canvas c, LessonInk k) {
  _fondo(c);
  // Lo stesso grigio su fondi complementari diversi.
  const grigio = Color(0xFF8F8A84);
  const fondi = [Color(0xFFE0581E), Color(0xFF1E64B4), Color(0xFF2E9A48), Color(0xFFC0306A)];
  for (var i = 0; i < 4; i++) {
    final r = Rect.fromLTWH(70 + (i % 2) * 440.0, 120 + (i ~/ 2) * 400.0, 420, 360);
    c.drawRect(r, Paint()..color = fondi[i]);
    c.drawRect(Rect.fromCenter(center: r.center, width: 150, height: 150), Paint()..color = grigio);
  }
}

void _demoOttica(Canvas c, LessonInk k) {
  _fondo(c);
  // A sinistra: verde mescolato sulla tavolozza. A destra: punti blu e gialli accostati.
  _campitura(c, const Rect.fromLTWH(70, 200, 400, 600), const Color(0xFF5A9440), seed: 70);
  final r = math.Random(9);
  c.drawRect(const Rect.fromLTWH(530, 200, 400, 600), Paint()..color = const Color(0xFFF2EDE2));
  for (var y = 210.0; y < 800; y += 17) {
    for (var x = 540.0; x < 925; x += 17) {
      final blu = r.nextDouble() < 0.5;
      c.drawCircle(Offset(x + r.nextDouble() * 5, y + r.nextDouble() * 5), 7.5,
          Paint()..color = blu ? const Color(0xFF2650A8) : const Color(0xFFF0C81E));
    }
  }
}

void _demoCaldiFreddi(Canvas c, LessonInk k) {
  _fondo(c);
  for (var i = 0; i < 12; i++) {
    final a0 = -math.pi / 2 - math.pi / 12 + i * math.pi / 6;
    c.drawPath(_settore(300, 330, 90, 210, a0 + 0.02, a0 + math.pi / 6 - 0.02), _p(_tinta(i)));
  }
  // La linea che separa caldi (giallo-rosso-viola rossastro) e freddi.
  c.drawLine(const Offset(300 + 230 * 0.97, 330 - 230 * 0.26), const Offset(300 - 230 * 0.97, 330 + 230 * 0.26), Paint()
    ..strokeWidth = 4
    ..color = const Color(0xAA403830));
  _sfera(c, 700, 300, 150, const Color(0xFFF2B860), const Color(0xFF5A4A8A), riflesso: const Color(0xFF8A6A9A));
  // Stesso oggetto a luce fredda: ombre calde.
  _sfera(c, 500, 760, 150, const Color(0xFFB8D0E8), const Color(0xFF8A4A2A), riflesso: const Color(0xFFA0603A));
}

// --- Dimostrazioni delle tecniche

void _demoAcquerelloStesure(Canvas c, LessonInk k, int fase) {
  _fondo(c);
  // 1 stesura piatta, 2 sfumata, 3 bagnato su bagnato, 4 bagnato su asciutto, 5 riserve, 6 velature
  if (fase >= 1) {
    _acquerello(c, _irregolare(const Rect.fromLTWH(70, 80, 400, 250), 11), const Color(0xFF3A70B0), a: 0.5, seed: 11);
  }
  if (fase >= 2) {
    final sf = _irregolare(const Rect.fromLTWH(530, 80, 400, 250), 12);
    c.drawPath(sf, Paint()
      ..shader = Gradient.linear(const Offset(0, 80), const Offset(0, 330), [_a(const Color(0xFFB03030), 0.75), _a(const Color(0xFFB03030), 0)]));
    _granulazione(c, Path()..addRect(const Rect.fromLTWH(530, 80, 400, 130)), const Color(0xFFB03030), 12, a: 0.25);
  }
  if (fase >= 3) {
    _acquerello(c, _blob(200, 510, 100, 3), const Color(0xFFE0A020), a: 0.6, bagnato: true, seed: 3);
    _acquerello(c, _blob(300, 540, 90, 4), const Color(0xFF2A60B0), a: 0.55, bagnato: true, seed: 4);
  }
  if (fase >= 4) {
    _acquerello(c, _blob(640, 500, 90, 5), const Color(0xFFE0A020), a: 0.6, seed: 5);
    _acquerello(c, _blob(760, 540, 90, 6), const Color(0xFF2A60B0), a: 0.55, seed: 6);
  }
  if (fase >= 5) {
    final fondo = _irregolare(const Rect.fromLTWH(70, 700, 400, 240), 15);
    final buchi = Path()
      ..addOval(const Rect.fromLTWH(140, 760, 90, 60))
      ..addOval(const Rect.fromLTWH(300, 820, 110, 70));
    _acquerello(c, Path.combine(PathOperation.difference, fondo, buchi), const Color(0xFF406A3A), a: 0.6, seed: 15);
  }
  if (fase >= 6) {
    for (var i = 0; i < 3; i++) {
      _acquerello(c, _irregolare(Rect.fromLTWH(540 + i * 80.0, 700 + i * 40.0, 220, 160), 20 + i), const Color(0xFF7A4AA0), a: 0.32, seed: 20 + i);
    }
  }
}

void _demoGuazzo(Canvas c, LessonInk k) {
  _fondo(c);
  _campitura(c, const Rect.fromLTWH(70, 120, 860, 380), const Color(0xFF1F2E5A));
  // Chiaro su scuro: il guazzo copre.
  for (var i = 0; i < 9; i++) {
    _campitura(c, Rect.fromLTWH(110 + i * 90.0, 200 + (i % 2) * 120.0, 70, 70), _tinta(i, 0.7, 0.98), seed: 30 + i);
  }
  // Campiture piatte affiancate, come un manifesto.
  const cols = [Color(0xFFE85A30), Color(0xFFF2C640), Color(0xFF3A8A6A), Color(0xFFEDE4D2)];
  for (var i = 0; i < 4; i++) {
    _campitura(c, Rect.fromLTWH(70 + i * 218.0, 560, 208, 330), cols[i], seed: 40 + i);
  }
}

void _demoAcrilico(Canvas c, LessonInk k, int fase) {
  _fondo(c);
  // Fondo tonalizzato: si dipinge su un colore medio, non sul bianco.
  c.drawRect(const Rect.fromLTWH(60, 80, 880, 840), Paint()..color = const Color(0xFFB5714A));
  if (fase >= 1) {
    _pennellata(c, [120, 260, 400, 220, 640, 250, 880, 210], const Color(0xFF2B4E8C), 120, seed: 2);
  }
  if (fase >= 2) {
    // Strati coprenti: il chiaro sopra lo scuro.
    _pennellata(c, [160, 520, 420, 480, 680, 520], const Color(0xFFF0D26A), 90, seed: 4);
    _pennellata(c, [220, 650, 480, 610, 820, 660], const Color(0xFFEDEAE2), 70, seed: 6);
  }
  if (fase >= 3) {
    // Sfumare in fretta: a bande, finché il colore è fresco.
    for (var i = 0; i < 8; i++) {
      _campitura(c, Rect.fromLTWH(120 + i * 95.0, 760, 100, 120), Color.lerp(const Color(0xFF2B4E8C), const Color(0xFFF0D26A), i / 7)!, seed: 50 + i);
    }
  }
}

void _demoOlio(Canvas c, LessonInk k, int fase) {
  _fondo(c, const Color(0xFFE9DFCB));
  if (fase >= 1) {
    // Abbozzo magro a terra d'ombra, molto diluito.
    c.drawCircle(const Offset(500, 470), 270, Paint()..color = _a(const Color(0xFF6A4A30), 0.25));
    c.drawCircle(const Offset(560, 520), 220, Paint()
      ..color = _a(const Color(0xFF4A3020), 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
  }
  if (fase >= 2) {
    // Colore pieno: masse di luce e di ombra.
    _sfera(c, 500, 470, 270, const Color(0xFFD86A3A), const Color(0xFF5A2A30), riflesso: const Color(0xFF7A4A50));
  }
  if (fase >= 3) {
    // Impasto sulle luci.
    _pennellata(c, [370, 330, 410, 300, 460, 290], const Color(0xFFF8D8A8), 36, impasto: true, seed: 8);
    _pennellata(c, [390, 380, 430, 350], const Color(0xFFF2B888), 26, impasto: true, seed: 9);
  }
  if (fase >= 4) {
    // Velatura finale sull'ombra.
    c.drawPath(_blob(610, 600, 150, 11, irr: 0.15), Paint()
      ..color = _a(const Color(0xFF3A2060), 0.25)
      ..blendMode = BlendMode.multiply);
  }
}

void _demoGrassoMagro(Canvas c, LessonInk k) {
  _fondo(c);
  // Sezione degli strati, dal supporto alla vernice.
  const strati = [
    (Color(0xFFC8955E), 120.0), // tela o tavola
    (Color(0xFFF4F0E6), 70.0), // preparazione
    (Color(0xFF9A7650), 60.0), // abbozzo magro
    (Color(0xFF6E8AA8), 80.0), // colore
    (Color(0xFFD9763A), 90.0), // colore più grasso
    (Color(0x55E8C070), 50.0), // velatura
  ];
  var y = 820.0;
  for (var i = 0; i < strati.length; i++) {
    final (col, h) = strati[i];
    final inset = i * 34.0;
    c.drawRect(Rect.fromLTWH(140 + inset, y - h, 720 - inset * 2, h), Paint()..color = col);
    y -= h;
  }
}

// --- Dimostrazioni dei soggetti

void _demoCielo(Canvas c, LessonInk k, int fase) {
  _fondo(c);
  final cielo = const Rect.fromLTWH(60, 80, 880, 620);
  c.drawRect(cielo, Paint()
    ..shader = Gradient.linear(cielo.topCenter, cielo.bottomCenter, const [Color(0xFF3A6EB0), Color(0xFF9CC0DE), Color(0xFFF1E2C8)], const [0, 0.6, 1]));
  if (fase >= 2) {
    for (var i = 0; i < 4; i++) {
      final cx = 200 + i * 200.0, cy = 260 + (i % 2) * 120.0;
      c.drawPath(_blob(cx, cy, 120, i + 20, irr: 0.3, sy: 0.45), Paint()
        ..color = const Color(0xF0FFFFFF)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      if (fase >= 3) {
        c.drawPath(_blob(cx + 10, cy + 30, 100, i + 30, irr: 0.25, sy: 0.25), Paint()
          ..color = const Color(0x667A7A90)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16));
      }
    }
  }
  c.drawRect(const Rect.fromLTWH(60, 700, 880, 220), Paint()..color = const Color(0xFF4A5A3A));
  c.drawPath(polyPath([60, 700, 260, 660, 420, 690, 640, 640, 940, 690, 940, 710, 60, 710], close: true), Paint()..color = const Color(0xFF6A7A8A));
}

void _demoRiflessi(Canvas c, LessonInk k) {
  _fondo(c);
  c.drawRect(const Rect.fromLTWH(60, 80, 880, 420), Paint()..color = const Color(0xFFBFD4E4));
  // Case sulla riva
  const cols = [Color(0xFFD9A070), Color(0xFFB05A40), Color(0xFFE8D4A8), Color(0xFF9A6A50)];
  for (var i = 0; i < 4; i++) {
    final r = Rect.fromLTWH(110 + i * 200.0, 230 - (i % 2) * 60.0, 170, 270 + (i % 2) * 60.0);
    c.drawRect(r, Paint()..color = cols[i]);
    // Riflesso: capovolto, un po' più scuro e spezzato dalle increspature.
    for (var y = 0.0; y < r.height * 0.9; y += 22) {
      final off = math.sin(y * 0.09 + i) * 10;
      c.drawRect(Rect.fromLTWH(r.left + off, 520 + y, r.width, 14), Paint()..color = _mescola(cols[i], const Color(0xFF2A4A5A), 0.35));
    }
  }
  c.drawRect(const Rect.fromLTWH(60, 500, 880, 8), Paint()..color = const Color(0xFF3A3028));
  for (var i = 0; i < 18; i++) {
    final y = 540 + i * 22.0;
    c.drawLine(Offset(80 + (i % 3) * 40.0, y), Offset(300 + (i % 4) * 160.0, y), Paint()
      ..strokeWidth = 3
      ..color = const Color(0x66FFFFFF));
  }
}

void _demoIncarnato(Canvas c, LessonInk k) {
  _fondo(c);
  const bianco = Color(0xFFF5F0E6), ocra = Color(0xFFC8962E), rosso = Color(0xFFC8401E), terra = Color(0xFF7A3A1E), verde = Color(0xFF4A6A50);
  final base = _mescola(_mescola(bianco, ocra, 0.35), rosso, 0.18);
  final riga = [
    _mescola(base, bianco, 0.5),
    base,
    _mescola(base, rosso, 0.25),
    _mescola(base, terra, 0.4),
    _mescola(_mescola(base, terra, 0.45), verde, 0.25),
  ];
  for (var i = 0; i < riga.length; i++) {
    c.drawPath(_blob(140 + i * 180.0, 220, 70, i + 50, irr: 0.12), Paint()..color = riga[i]);
  }
  _sfera(c, 500, 640, 230, riga[0], riga[4], riflesso: riga[3]);
  c.drawCircle(const Offset(420, 560), 40, Paint()
    ..color = _a(rosso, 0.18)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30));
}

void _demoTavolozzaLimitata(Canvas c, LessonInk k) {
  _fondo(c);
  // Bianco, ocra, rosso, nero: la tavolozza «di Zorn».
  const tubi = [Color(0xFFF5F2EA), Color(0xFFC8962E), Color(0xFFC0301E), Color(0xFF22201E)];
  for (var i = 0; i < 4; i++) {
    c.drawPath(_blob(170 + i * 220.0, 150, 60, i + 60, irr: 0.1), Paint()..color = tubi[i]);
  }
  final mix = <Color>[];
  for (var a = 1; a < 4; a++) {
    for (var b = 0; b < 4; b++) {
      if (a == b) continue;
      mix.add(_mescola(tubi[a], tubi[b], b == 0 ? 0.6 : 0.4));
    }
  }
  // Il nero con il bianco dà un blu-grigio: il «freddo» della tavolozza.
  mix.add(_mescola(tubi[3], tubi[0], 0.75));
  mix.add(_mescola(_mescola(tubi[3], tubi[0], 0.7), tubi[1], 0.2));
  for (var i = 0; i < mix.length; i++) {
    c.drawRect(Rect.fromLTWH(90 + (i % 5) * 168.0, 300 + (i ~/ 5) * 190.0, 150, 170), Paint()..color = mix[i]);
  }
}

void _demoCopia(Canvas c, LessonInk k, int fase) {
  _fondo(c);
  // Copia per masse: prima le zone di colore grandi, poi le medie, poi i dettagli.
  if (fase >= 1) {
    _campitura(c, const Rect.fromLTWH(60, 120, 880, 280), const Color(0xFF8AA08A), seed: 61);
    _campitura(c, const Rect.fromLTWH(60, 400, 880, 480), const Color(0xFF6E9A3A), seed: 62);
    c.drawPath(polyPath([60, 330, 300, 300, 60, 520], close: true), Paint()..color = const Color(0xFF9AB0D0));
  }
  if (fase >= 2) {
    c.drawPath(polyPath([600, 300, 700, 300, 720, 860, 580, 860], close: true), Paint()..color = const Color(0xFF5A4060));
    c.drawPath(polyPath([760, 480, 900, 480, 930, 860, 740, 860], close: true), Paint()..color = const Color(0xFF4A2A3A));
    _campitura(c, const Rect.fromLTWH(60, 700, 880, 180), const Color(0x553A5A2A), seed: 63);
  }
  if (fase >= 3) {
    final r = math.Random(3);
    for (var i = 0; i < 260; i++) {
      final x = 60 + r.nextDouble() * 880, y = 400 + r.nextDouble() * 480;
      c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 12, height: 7),
          Paint()..color = [const Color(0xFFE0B040), const Color(0xFF2A6A8A), const Color(0xFFD8786A)][i % 3].withValues(alpha: 0.8));
    }
  }
}

// ---------------------------------------------------------------------------

const _matAcquerello = 'Acquerelli in godet o tubetto, carta per acquerello da 300 g/m² (grana fine), '
    'due pennelli tondi in sintetico (n. 4 e n. 10), due barattoli d\'acqua, carta assorbente. '
    'In Pictura: pennello Acquerello su carta per acquerello.';
const _matOlio = 'Colori a olio (bianco, giallo, ocra, rosso, cremisi, terra di Siena, oltremare, nero), '
    'tela preparata o cartone telato, setole piatte e a lingua di gatto, spatola, essenza inodore e olio di lino. '
    'In Pictura: pennello Pittura a olio su tela.';
const _matAcrilico = 'Acrilici, cartone telato, pennelli sintetici piatti, spruzzino d\'acqua, tavolozza umida o carta forno. '
    'In Pictura: pennello Acrilico su tela.';

final List<Lesson> kPittura = [
  // ============================= MATERIALI =============================
  Lesson(
    id: 'p_colori',
    course: 'pittura',
    area: 'Materiali',
    title: 'I colori e i leganti',
    subtitle: 'Pigmento + legante = colore',
    minutes: 15,
    brush: 'tempera',
    paper: 'ivory',
    guideOverlay: false,
    plate: 'durer_lepre',
    intro: 'Ogni colore da pittura è fatto di due cose: un pigmento, cioè una polvere colorata, e un legante che la tiene '
        'attaccata al supporto. Cambiando il legante cambia la tecnica: gomma arabica per l\'acquerello e il guazzo, '
        'resina acrilica per l\'acrilico, olio di lino per l\'olio, tuorlo d\'uovo per la tempera antica.',
    goals: ['Riconoscere le famiglie di colori.', 'Capire perché alcuni sono trasparenti e altri coprenti.'],
    materials: 'Nessun materiale: basta guardare. Se si hanno a disposizione, aprire una scatola di acquerelli e una di acrilici e confrontarli.',
    tips: [
      'Sui tubetti cercare il codice del pigmento (per esempio PB29 è il blu oltremare): due marche diverse con lo stesso codice danno lo stesso colore.',
      'Le scritte «hue» o «tonalità» indicano un pigmento sostituito, più economico ma spesso meno intenso.',
    ],
    mistakes: ['Comprare troppi colori: con sei o sette tubetti ben scelti si mescola quasi tutto.'],
    exercises: ['Su un foglio, stendere lo stesso colore come acquerello, come guazzo e (se si ha) come acrilico: osservare le differenze.'],
    steps: [
      LessonStep('Il pigmento', 'I pigmenti sono polveri: terre (ocra, Siena, ombra), minerali (oltremare, cadmi) o sintetici moderni. '
          'Da soli non aderiscono a nulla: serve un legante.', _demoPigmenti),
      LessonStep('Trasparente o coprente', 'L\'acquerello è trasparente: lascia vedere la carta e ciò che sta sotto. Il guazzo, l\'acrilico e l\'olio '
          'possono coprire del tutto. Nella figura una riga nera passa sotto un acquerello (si vede) e sotto un guazzo (sparisce).', _demoTrasparenza),
      LessonStep.tavola('Acquerello e guazzo insieme', 'Dürer, nel 1502, dipinse la lepre con velature d\'acquerello e rifinì i peli chiari '
          'a guazzo bianco, coprente. È un buon esempio di come le tecniche si combinano.', 'durer_lepre'),
      LessonStep.tavola('L\'olio', 'L\'olio asciuga in giorni: si può sfumare a lungo e lavorare a strati spessi. Rembrandt costruiva le luci '
          'del volto con colore denso, quasi scolpito.', 'rembrandt'),
      LessonStep.tavola('La tempera', 'Prima dell\'olio si dipingeva a tempera: pigmento legato con tuorlo d\'uovo o colla. Asciuga subito, '
          'quindi si sfuma a tratteggi sottili. Botticelli dipinse così la Nascita di Venere.', 'botticelli_venere'),
      LessonStep.tavola('L\'affresco', 'Pigmenti stemperati in acqua e stesi sull\'intonaco ancora fresco: legante è la calce stessa, '
          'che asciugando li imprigiona. Si dipinge una «giornata» per volta, senza ripensamenti.', 'angelico_annunciazione'),
    ],
  ),
  Lesson(
    id: 'p_supporti',
    course: 'pittura',
    area: 'Materiali',
    title: 'I supporti',
    subtitle: 'Carta, tela, tavola',
    minutes: 12,
    brush: 'acrilico',
    paper: 'canvas',
    guideOverlay: false,
    intro: 'Il supporto è la superficie su cui si dipinge. Ogni tecnica ha i suoi: l\'acquerello vuole carta pesante di cotone '
        'o cellulosa, l\'olio e l\'acrilico tela o tavola preparate con gesso acrilico (gesso «gesso» o «primer»).',
    goals: ['Scegliere la carta giusta per l\'acquerello.', 'Sapere cosa vuol dire preparare una tela.'],
    materials: 'Campioni di carta da acquerello (grana fine, a torchio e ruvida), un cartone telato.',
    tips: [
      'Per l\'acquerello una carta sotto i 300 g/m² si imbarca con l\'acqua: fissarla al tavolo con nastro di carta gommata.',
      'Grana fine (pressata a caldo) per i dettagli, grana a torchio per uso generale, ruvida per effetti di granulazione.',
      'Per l\'olio su carta o cartone, stendere prima due mani di gesso acrilico: l\'olio non deve toccare la carta nuda.',
    ],
    mistakes: ['Dipingere a olio su tela non preparata: l\'olio la impregna e col tempo la rovina.'],
    exercises: ['Stendere la stessa pennellata su carta liscia e su carta ruvida e confrontare il bordo.'],
    steps: [
      LessonStep('Tre superfici', 'Da sinistra: carta per acquerello con la sua grana, tela con trama e ordito, tavola di legno ricoperta '
          'dalla preparazione bianca. La grana resta visibile anche sotto il colore.', _demoSupporti),
      LessonStep.tavola('La carta lavora con il colore', 'Negli acquerelli di Sargent si vede la carta bianca tra le pennellate: '
          'è la luce del quadro.', 'sargent_rio'),
      LessonStep.tavola('La tela si sente', 'Nella pittura a olio la trama della tela dà vibrazione al colore, soprattutto dove il colore è sottile.',
          'monet_estate'),
    ],
  ),
  Lesson(
    id: 'p_pennelli',
    course: 'pittura',
    area: 'Materiali',
    title: 'Pennelli e tavolozza',
    subtitle: 'Forme, segni e ordine dei colori',
    minutes: 15,
    brush: 'pennello_tondo',
    paper: 'canvas',
    guideOverlay: false,
    intro: 'Ogni forma di pennello lascia un segno diverso. Tondi per linee e dettagli, piatti per campiture e bordi netti, '
        'lingua di gatto (filbert) per pennellate morbide, ventaglio per sfumare e fare fogliame, spatola per il colore denso.',
    goals: ['Conoscere le forme dei pennelli.', 'Disporre la tavolozza in modo ordinato.'],
    materials: 'Un tondo n. 6, un piatto n. 12, una lingua di gatto n. 8; una tavolozza (anche un piatto bianco).',
    tips: [
      'Setole naturali o sintetiche dure per olio e acrilico; pelo morbido (martora o sintetico) per acquerello.',
      'Disporre i colori sul bordo della tavolozza sempre nello stesso ordine, dal bianco ai caldi ai freddi al nero: la mano impara dove trovarli.',
      'Lasciare il centro libero per le mescolanze.',
    ],
    mistakes: ['Lasciare asciugare l\'acrilico sul pennello: diventa duro e non si recupera.', 'Mescolare tutto al centro fino a ottenere un fango grigio.'],
    exercises: ['Riempire un foglio con i segni di ogni pennello: punto, linea, pennellata piatta, sfumatura.'],
    steps: [
      LessonStep('Le forme', 'Tondo, piatto, lingua di gatto, ventaglio e spatola. Sotto, il segno tipico di ciascuno.', _demoPennelli),
      LessonStep('La tavolozza ordinata', 'Sul bordo: bianco, giallo, ocra, rosso, cremisi, terra di Siena, oltremare, ceruleo, verde e nero.',
          (c, k) => _tavolozza(c, _tavolozzaBase)),
      LessonStep('Le mescolanze al centro', 'Si prende poco colore dal bordo e si mescola al centro. Per schiarire si aggiunge il colore '
          'scuro al chiaro, non il contrario: serve molto meno pigmento.', (c, k) => _tavolozza(c, _tavolozzaBase, mescole: true)),
    ],
  ),

  // ========================= TECNICA DEL COLORE =========================
  Lesson(
    id: 'p_cerchio',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'Il cerchio dei pittori',
    subtitle: 'Primari, secondari e terziari',
    minutes: 20,
    brush: 'tempera',
    paper: 'ivory',
    plate: 'harris_prismatico',
    intro: 'I pittori ragionano con tre primari, giallo, rosso e blu, perché con i pigmenti si mescola per sottrazione: '
        'ogni colore aggiunto toglie luce. Il cerchio ordina i colori in modo che i vicini si accordino e gli opposti si esaltino.',
    goals: ['Costruire un cerchio a 12 colori con tre primari.', 'Conoscere i cerchi storici di Harris, Goethe e Munsell.'],
    materials: 'Giallo limone o di cadmio chiaro, rosso (magenta o cremisi) e blu (ftalo o oltremare); un pennello tondo.',
    tips: [
      'Con i primari «puri» di stampa (giallo, magenta, ciano) si ottengono secondari più brillanti che con rosso e blu tradizionali.',
      'Non esiste un cerchio unico «vero»: Goethe, Chevreul e Munsell ne hanno proposti di diversi, utili a scopi diversi.',
    ],
    mistakes: ['Usare un rosso aranciato per fare il viola: si ottiene un marrone.'],
    exercises: ['Dipingere il cerchio a 12 settori con soli tre tubetti.', 'Ripeterlo con un secondo terzetto di primari e confrontare i viola.'],
    steps: [
      LessonStep('I tre primari', 'Giallo, rosso e blu ai vertici di un triangolo. Non si ottengono mescolando altri colori.',
          (c, k) => _cerchio(c, primari: true)),
      LessonStep('I secondari', 'Arancio, viola e verde: ciascuno nasce da due primari vicini.', (c, k) => _cerchio(c, primari: true, secondari: true)),
      LessonStep('I terziari', 'Tra un primario e un secondario: giallo-arancio, rosso-arancio, rosso-viola, blu-viola, blu-verde, giallo-verde.',
          (c, k) => _cerchio(c, primari: true, secondari: true, terziari: true)),
      LessonStep.tavola('Il cerchio di Harris', 'Moses Harris, incisore e naturalista inglese, pubblicò nel 1766 il primo cerchio dei '
          'colori stampato a colori. Al centro i tre primari, rosso, giallo e blu, sovrapposti in triangoli: dove si incrociano nasce '
          'il nero. Intorno diciotto spicchi, ciascuno diviso in venti gradi dal colore pieno al quasi bianco: è già un cerchio di '
          'tinte e di valori insieme.', 'harris_prismatico',
          tip: 'Harris lo chiamò «prismatico» perché pensava di riprodurre con i pigmenti i colori del prisma di Newton.'),
      LessonStep.tavola('Il cerchio di Goethe', 'Goethe nel 1809 dipinse ad acquerello questo cerchio a sei colori: per lui ogni colore '
          'aveva anche un effetto sull\'animo.', 'goethe_cerchio'),
      LessonStep.tavola('Il cerchio di Munsell', 'Munsell, all\'inizio del Novecento, divise il cerchio in cinque tinte principali '
          '(rosso, giallo, verde, blu, porpora) e misurò anche quanto ogni colore è chiaro e quanto è intenso.', 'munsell_tavola'),
    ],
  ),
  Lesson(
    id: 'p_valore',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'Tinta, valore, saturazione',
    subtitle: 'Le tre qualità di ogni colore',
    minutes: 25,
    brush: 'tempera',
    paper: 'ivory',
    plate: 'munsell_sfera',
    practicePlate: 'munsell_valori',
    intro: 'Ogni colore si descrive con tre qualità. La tinta è il nome del colore (rosso, blu…). Il valore è quanto è chiaro o scuro. '
        'La saturazione (Munsell la chiama «croma») è quanto è intenso rispetto a un grigio dello stesso valore. '
        'Un quadro funziona soprattutto se funzionano i valori.',
    goals: ['Distinguere valore e saturazione.', 'Dipingere una scala di nove valori.'],
    materials: 'Bianco e nero (o un solo colore scuro diluito), sette caselle disegnate a matita.',
    tips: [
      'Socchiudere gli occhi riduce il colore e mostra solo i valori.',
      'Il giallo puro ha un valore alto (è chiaro), il blu oltremare puro un valore basso: a parità di saturazione non pesano allo stesso modo.',
      'Fotografare il quadro in bianco e nero è il modo più rapido per controllare i valori.',
    ],
    mistakes: ['Schiarire un colore solo con il bianco: diventa anche più freddo e meno saturo.', 'Usare tutti colori saturi: il quadro diventa piatto e rumoroso.'],
    exercises: ['Scala di 9 valori dal bianco al nero, a caselle uguali.', 'Stessa scala per un rosso e per un blu.'],
    steps: [
      LessonStep.tavola('La sfera dei colori', 'Munsell immaginò i colori in una sfera: il bianco in alto, il nero in basso, '
          'le tinte attorno all\'equatore e i grigi lungo l\'asse.', 'munsell_sfera'),
      LessonStep('Il valore', 'Nove passi dal bianco al nero: ognuno deve sembrare a metà strada tra il precedente e il successivo.',
          (c, k) => _demoValori(c, k)),
      LessonStep('Il valore dei colori', 'Ogni tinta ha la sua scala di valori. Si schiarisce verso il bianco e si scurisce verso il nero, '
          'o meglio verso un colore più scuro della stessa famiglia.', (c, k) => _demoValori(c, k, colore: true)),
      LessonStep.tavola('Misurare il valore', 'Nella tavola di Munsell la colonna centrale è la scala dei grigi: si fa scorrere '
          'un colore dietro i fori finché si trova il grigio che ha la stessa luminosità.', 'munsell_valori'),
      LessonStep('La saturazione', 'Ogni riga va da un colore pieno a un grigio di uguale valore. Le versioni smorzate sono quelle '
          'che si usano di più: fanno risaltare i pochi colori saturi.', _demoSaturazione),
      LessonStep.tavola('Il croma di Munsell', 'Rami di lunghezza diversa: alcuni pigmenti, come il vermiglione, arrivano a un '
          'croma altissimo, altri molto meno. Per questo Munsell parlò di «albero dei colori».', 'munsell_croma'),
    ],
  ),
  Lesson(
    id: 'p_contrasto',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'Il contrasto simultaneo',
    subtitle: 'Un colore cambia con i vicini',
    level: 'Intermedio',
    minutes: 20,
    brush: 'tempera',
    paper: 'ivory',
    plate: 'chevreul_aloni',
    practicePlate: 'chevreul_cerchi',
    intro: 'Chevreul, direttore delle tinture della manifattura dei Gobelins, si accorse nel 1839 che i clienti si lamentavano '
        'di colori «spenti» che in realtà erano perfetti: il problema era l\'accostamento. Un colore spinge i vicini verso il suo '
        'complementare. Lo stesso grigio sembra azzurrino su un fondo arancio e rosato su un fondo verde.',
    goals: ['Vedere il contrasto simultaneo.', 'Usarlo per far risaltare (o calmare) un colore.'],
    materials: 'Carte colorate o guazzi; un grigio medio sempre uguale.',
    tips: [
      'Per far sembrare più intenso un colore, accostargli il suo complementare.',
      'Per rendere più calmo un accostamento, separare i colori con un bordo neutro (grigio, bianco o nero), come nelle vetrate.',
      'Valutare sempre un colore sul quadro, non sulla tavolozza: lì ha vicini diversi.',
    ],
    mistakes: ['Correggere un colore «sbagliato» che invece è giusto: è il vicino che lo altera.'],
    exercises: ['Ritagliare quattro quadratini dallo stesso grigio e posarli su quattro fondi colorati diversi.'],
    steps: [
      LessonStep('Lo stesso grigio', 'I quattro quadratini centrali sono identici. Sul fondo arancio sembra bluastro, sul blu sembra '
          'caldo, sul verde rosato, sul magenta verdastro.', _demoAccostamento),
      LessonStep.tavola('L\'alone complementare', 'Guardando a lungo il disco rosso, intorno compare un alone verde: l\'occhio '
          'produce da sé il complementare. Chevreul lo fece dipingere apposta.', 'chevreul_aloni'),
      LessonStep.tavola('Anche il nero', 'Attorno a un disco nero su fondo chiaro compare un alone arancio: il fondo viene '
          'spinto verso il contrario del colore vicino.', 'chevreul_aloni2'),
      LessonStep.tavola('Accostamenti', 'Lo stesso rosso appare diverso accanto al verde, all\'arancio, al nero o al giallo. '
          'Chevreul usava queste tavole per insegnare ai tessitori.', 'chevreul_contrasto'),
      LessonStep.tavola('Colori su colori', 'Gli stessi quadratini neri su fondi diversi: sul fondo arancio sembrano bluastri, '
          'sul verde rossastri.', 'chevreul_fondi'),
      LessonStep.tavola('Bordi e cerchi', 'Un anello di colore intorno a un disco cambia il disco: lo spegne o lo accende '
          'secondo il colore dell\'anello.', 'chevreul_cerchi'),
    ],
  ),
  Lesson(
    id: 'p_complementari',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'Complementari e grigi colorati',
    subtitle: 'Opposti che si esaltano o si spengono',
    level: 'Intermedio',
    minutes: 20,
    brush: 'olio',
    paper: 'canvas',
    plate: 'munsell_rosso',
    intro: 'Due colori opposti nel cerchio sono complementari: rosso e verde, blu e arancio, giallo e viola. Accostati si '
        'esaltano; mescolati si spengono e danno grigi e bruni ricchi, molto più vivi di un grigio fatto con bianco e nero.',
    goals: ['Mescolare grigi colorati.', 'Bilanciare due complementari con le quantità.'],
    materials: 'Tre coppie di complementari, bianco.',
    tips: [
      'Per smorzare un colore troppo acceso aggiungere un tocco del suo complementare, non il nero.',
      'Munsell suggeriva di dare più spazio al colore meno intenso: un piccolo rosso pieno bilancia una grande zona di verde smorzato.',
    ],
    mistakes: ['Mescolare complementari in parti uguali e sperare in un colore vivo: si ottiene quasi sempre un bruno.'],
    exercises: ['Sette passaggi dal rosso al verde, poi dal blu all\'arancio: annotare quali grigi sono più belli.'],
    steps: [
      LessonStep('Dalla tinta al grigio', 'In ogni riga si parte da un colore e si aggiunge poco per volta il complementare. '
          'Al centro nascono grigi e bruni caldi o freddi.', _demoComplementari),
      LessonStep.tavola('Il cerchio composto', 'Nella seconda tavola Harris mette al centro i tre secondari, arancio, verde e viola, '
          'e tutto intorno i colori che nascono mescolandoli: oliva, ardesia, bruno. Sono i colori «spenti» della natura, '
          'cortecce, pietre, foglie secche: si ottengono avvicinando colori opposti, senza bisogno del nero.', 'harris_composto'),
      LessonStep.tavola('Rosso e blu-verde', 'La tavola di Munsell taglia la sfera lungo una coppia di complementari: a destra il '
          'rosso, a sinistra il blu-verde, al centro i grigi. Ogni casella ha il suo valore e il suo croma.', 'munsell_rosso'),
      LessonStep.tavola('Bilanciare', 'Nella sezione orizzontale a valore medio i dieci raggi hanno lunghezze diverse: '
          'per bilanciare due opposti si usano aree inversamente proporzionali alla loro intensità.', 'munsell_stella'),
      LessonStep.tavola('Un punto di complementare', 'Nella nebbia blu-grigia di Monet basta un piccolo sole arancio, '
          'il complementare, per accendere tutto il quadro.', 'monet_impressione'),
    ],
  ),
  Lesson(
    id: 'p_ottica',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'La mescolanza ottica',
    subtitle: 'Mescolare nell\'occhio, non sulla tavolozza',
    level: 'Intermedio',
    minutes: 25,
    brush: 'acrilico',
    paper: 'canvas',
    plate: 'seurat_jatte',
    practicePlate: 'seurat_studio',
    intro: 'Due colori accostati in punti o tratti piccoli, visti da lontano, si fondono nell\'occhio. Chevreul lo osservò nei '
        'fili degli arazzi; Seurat ne fece un metodo, il puntinismo. La mescolanza ottica dà colori più luminosi di quelli mescolati sulla tavolozza.',
    goals: ['Capire la differenza tra mescolanza sulla tavolozza e mescolanza ottica.', 'Dipingere un\'area a tocchi accostati.'],
    materials: 'Due colori che insieme danno un terzo (blu e giallo, rosso e blu); pennello tondo piccolo.',
    tips: [
      'Più i tocchi sono piccoli, più bisogna allontanarsi per vederli fondere.',
      'Accostare tocchi di valore simile: se uno è molto più scuro, l\'effetto si rompe.',
    ],
    mistakes: ['Fare tocchi tutti uguali e regolari: il risultato sembra un tessuto, non luce.'],
    exercises: ['Dipingere due quadrati verdi: uno mescolato, l\'altro a puntini blu e gialli. Guardarli da tre metri.'],
    steps: [
      LessonStep('Due verdi', 'A sinistra verde mescolato sulla tavolozza. A destra solo punti blu e gialli: da lontano diventano '
          'un verde più vibrante.', _demoOttica),
      LessonStep.tavola('I fili di Chevreul', 'Fili di due colori intrecciati: da vicino si distinguono, da lontano danno un '
          'terzo colore. È così che si «mescolano» i colori negli arazzi.', 'chevreul_fili'),
      LessonStep.tavola('Punti su fondo nero', 'Le tavole dell\'atlante del 1839 mostrano come cambia ogni colore a contatto '
          'con il nero e con i colori vicini.', 'chevreul_punti'),
      LessonStep.tavola('Un mosaico di punti', 'Punti di molti colori dentro una cornice: da lontano ogni gruppo prende '
          'un tono unico, diverso da quello dei singoli punti.', 'chevreul_ovale'),
      LessonStep.tavola('Lo studio di Seurat', 'Nello studio a olio per la Grande Jatte i tocchi sono ancora larghi: verdi, '
          'arancioni e viola accostati invece che mescolati.', 'seurat_studio'),
      LessonStep.tavola('La Grande Jatte', 'Nel quadro finito i tocchi sono minuti e regolari. Da lontano l\'erba al sole e '
          'l\'ombra fresca vibrano come luce vera.', 'seurat_jatte'),
      LessonStep.tavola('Signac', 'Tocchi più grandi e regolari, come tessere di mosaico: arancio e azzurro accostati '
          'fanno brillare il tramonto sull\'acqua.', 'signac_porto'),
    ],
  ),
  Lesson(
    id: 'p_caldi_freddi',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'Caldi, freddi e colore della luce',
    subtitle: 'Luce calda, ombra fredda (e viceversa)',
    level: 'Intermedio',
    minutes: 20,
    brush: 'olio',
    paper: 'canvas',
    plate: 'monet_autunno',
    practicePlate: 'monet_estate',
    intro: 'I colori si dividono in caldi (gialli, arancio, rossi) e freddi (verdi-azzurri, blu, viola). La regola più utile '
        'per dipingere dal vero: se la luce è calda le ombre tendono al freddo, se la luce è fredda le ombre tendono al caldo. '
        'Monet dipinse gli stessi covoni a ore e stagioni diverse per inseguire questo cambiamento.',
    goals: ['Riconoscere la temperatura di un colore.', 'Dipingere luce e ombra con temperature opposte.'],
    materials: 'Un giallo, un rosso, un blu, bianco; un oggetto semplice vicino a una finestra o a una lampada.',
    tips: [
      'La temperatura è relativa: un rosso cremisi è freddo accanto a un rosso cadmio.',
      'Le ombre all\'aperto, in una giornata di sole, prendono l\'azzurro del cielo.',
    ],
    mistakes: ['Fare le ombre aggiungendo nero: diventano sporche e senza aria.'],
    exercises: ['Dipingere la stessa mela con luce di lampada calda e poi alla luce del giorno, confrontando le ombre.'],
    steps: [
      LessonStep('Due famiglie', 'La linea divide il cerchio in caldi e freddi. Sotto, la stessa sfera: con luce calda ha l\'ombra '
          'viola-blu; con luce fredda l\'ombra diventa bruna e calda.', _demoCaldiFreddi),
      LessonStep.tavola('Fine dell\'estate', 'Luce del pomeriggio: covoni rosati e gialli, ombre lunghe azzurre e lilla.', 'monet_estate'),
      LessonStep.tavola('Fine del giorno, autunno', 'Gli stessi covoni al tramonto: tutto si scalda, l\'ombra diventa rosso-viola '
          'e il cielo passa dall\'arancio al verde.', 'monet_autunno'),
      LessonStep.tavola('Turner', 'Il Rigi al tramonto: la montagna rosa è calda, il lago e la foschia sono freddi. La temperatura '
          'separa i piani meglio delle linee.', 'turner_rigi_rosso'),
      LessonStep.tavola('Luce artificiale', 'Van Gogh: la lampada scalda la terrazza di gialli e arancio, il cielo notturno è blu e viola. '
          'Caldo e freddo sono anche complementari.', 'vangogh_terrazza'),
    ],
  ),
  Lesson(
    id: 'p_nomi',
    course: 'pittura',
    area: 'Tecnica del colore',
    title: 'Osservare e nominare i colori',
    subtitle: 'Un vocabolario per gli occhi',
    minutes: 15,
    brush: 'tempera',
    paper: 'ivory',
    plate: 'werner',
    intro: 'Prima delle fotografie a colori, naturalisti e pittori usavano cataloghi di campioni con nomi presi dalla natura. '
        'Il più famoso è la «Nomenclature» di Werner (1814), che Darwin portò con sé sul Beagle: ogni campione ha un nome e un '
        'esempio animale, vegetale e minerale. Dare un nome preciso a un colore aiuta a vederlo davvero.',
    goals: ['Costruire un proprio catalogo di colori.', 'Descrivere un colore per tinta, valore e saturazione.'],
    materials: 'Un quaderno, i propri colori; la sezione Colori di Pictura per confrontare con RAL e Munsell.',
    tips: ['Annotare sotto ogni campione la ricetta: quali tubetti e in che proporzione.'],
    mistakes: ['Chiamare «verde» tutti i verdi: nel paesaggio ce ne sono decine, caldi e freddi.'],
    exercises: ['Raccogliere dieci foglie diverse e dipingere un campione per ciascuna, con il suo nome.'],
    steps: [
      LessonStep.tavola('Werner', 'Tre pagine della Nomenclatura: blu, verdi e rossi, ognuno con il suo nome e i suoi esempi '
          'in natura.', 'werner'),
      LessonStep.tavola('La scala delle tinte di Munsell', 'Dieci colonne di tinte e nove livelli di valore: ogni casella ha un '
          'nome in codice, come «5R 4/14» per il vermiglione.', 'munsell_tinte'),
      LessonStep('Il proprio catalogo', 'Partendo dai tubetti della tavolozza si mescolano e si annotano le ricette.',
          (c, k) => _tavolozza(c, _tavolozzaBase, mescole: true)),
    ],
  ),

  // ============================= LE TECNICHE =============================
  Lesson(
    id: 'p_acquerello',
    course: 'pittura',
    area: 'Le tecniche',
    title: 'Acquerello',
    subtitle: 'Acqua, trasparenza e carta bianca',
    minutes: 35,
    brush: 'acquerello',
    paper: 'watercolor',
    guideOverlay: false,
    plate: 'sargent_rio',
    practicePlate: 'turner_rigi_scuro',
    intro: 'Nell\'acquerello non c\'è bianco: la luce è la carta. Si procede dal chiaro allo scuro, per velature trasparenti, '
        'e si decide prima dove lasciare la carta intatta. Il segreto è controllare la quantità d\'acqua sul foglio e nel pennello.',
    goals: ['Stendere una campitura piatta e una sfumata.', 'Usare bagnato su bagnato e bagnato su asciutto.', 'Riservare i bianchi.'],
    materials: _matAcquerello,
    tips: [
      'Inclinare leggermente il foglio: la goccia di colore scende e la stesura resta uniforme.',
      'Un colore d\'acquerello asciutto è più chiaro di quando è bagnato: caricare un po\' di più.',
      'Quando la carta è umida ma non lucida è il momento peggiore per tornarci sopra: si formano le «fioriture».',
    ],
    mistakes: ['Ripassare tante volte la stessa zona: il colore diventa fangoso.', 'Partire dagli scuri: dopo non si torna indietro.'],
    exercises: ['Un cielo in una sola stesura sfumata, dal blu al bianco.', 'Copiare lo studio del Rigi di Turner in tre velature.'],
    steps: [
      LessonStep('Stesura piatta', 'Molto colore diluito, pennello carico, passate orizzontali che si sovrappongono raccogliendo la goccia in basso.',
          (c, k) => _demoAcquerelloStesure(c, k, 1)),
      LessonStep('Stesura sfumata', 'Come la piatta, ma a ogni passata si aggiunge acqua: il colore sfuma verso il bianco della carta.',
          (c, k) => _demoAcquerelloStesure(c, k, 2)),
      LessonStep('Bagnato su bagnato', 'Sulla carta ancora bagnata i colori si espandono e si fondono con bordi morbidi: cieli, nebbie, sfondi.',
          (c, k) => _demoAcquerelloStesure(c, k, 3)),
      LessonStep('Bagnato su asciutto', 'Sulla carta asciutta il bordo resta netto e la sovrapposizione è visibile: forme definite, dettagli.',
          (c, k) => _demoAcquerelloStesure(c, k, 4)),
      LessonStep('Riserve', 'Le luci si lasciano bianche dipingendo intorno, o si proteggono prima con la gomma liquida.',
          (c, k) => _demoAcquerelloStesure(c, k, 5)),
      LessonStep('Velature', 'Ogni strato, una volta asciutto, si somma al precedente come vetri colorati sovrapposti.',
          (c, k) => _demoAcquerelloStesure(c, k, 6)),
      LessonStep.tavola('Turner', 'Il Rigi scuro: poche velature larghe, il cielo bagnato su bagnato, le barche a bagnato su asciutto.',
          'turner_rigi_scuro'),
      LessonStep.tavola('Sargent', 'A Venezia: pennellate rapide, carta bianca lasciata per le luci sull\'acqua e sulla facciata.',
          'sargent_rio'),
    ],
  ),
  Lesson(
    id: 'p_guazzo',
    course: 'pittura',
    area: 'Le tecniche',
    title: 'Guazzo (gouache)',
    subtitle: 'Acquerello coprente',
    minutes: 25,
    brush: 'tempera',
    paper: 'ivory',
    guideOverlay: false,
    plate: 'durer_zolla',
    practicePlate: 'durer_zolla',
    intro: 'Il guazzo ha lo stesso legante dell\'acquerello ma molto più pigmento e un po\' di bianco: copre. Si può dipingere '
        'il chiaro sopra lo scuro e ottenere campiture piatte e opache. Asciugando schiarisce leggermente.',
    goals: ['Stendere campiture piatte e uniformi.', 'Dipingere il chiaro sopra lo scuro.'],
    materials: 'Guazzi (bianco, primari, terra), carta pesante o cartoncino, pennello piatto e tondo sintetici.',
    tips: [
      'La consistenza giusta è quella della panna: troppo diluito diventa acquerello, troppo denso si screpola.',
      'Preparare in anticipo abbastanza colore per tutta la campitura: rifarlo identico è difficile.',
    ],
    mistakes: ['Sovrapporre troppi strati spessi: il guazzo si riscioglie con l\'acqua e si crepa.'],
    exercises: ['Un manifesto con quattro campiture piatte e una forma chiara sopra il fondo scuro.'],
    steps: [
      LessonStep('Chiaro su scuro e campiture', 'Sopra, piccoli quadrati chiari su un fondo blu scuro: il guazzo copre. Sotto, '
          'quattro campiture piatte affiancate, come in un manifesto.', _demoGuazzo),
      LessonStep.tavola('La grande zolla', 'Dürer dipinse le erbe a velature d\'acquerello e rifinì i fili chiari a guazzo, '
          'sopra i fondi più scuri.', 'durer_zolla'),
    ],
  ),
  Lesson(
    id: 'p_acrilico',
    course: 'pittura',
    area: 'Le tecniche',
    title: 'Acrilico',
    subtitle: 'Asciuga in fretta, copre, si sovrappone',
    minutes: 30,
    brush: 'acrilico',
    paper: 'canvas',
    guideOverlay: false,
    practicePlate: 'cezanne_mele',
    intro: 'L\'acrilico è un colore all\'acqua che, una volta asciutto, diventa plastico e impermeabile. Si lavora per strati '
        'coprenti, dal fondo ai dettagli, e si può diluire fino a farlo trasparente come un acquerello. Il suo limite è la '
        'velocità: le sfumature vanno fatte subito.',
    goals: ['Tonalizzare il fondo.', 'Costruire il quadro per strati coprenti.', 'Sfumare finché il colore è fresco.'],
    materials: _matAcrilico,
    tips: [
      'Un fondo colorato medio (terra di Siena, grigio caldo) aiuta a giudicare chiari e scuri.',
      'Spruzzare acqua sulla tavolozza tiene il colore aperto più a lungo; esistono anche ritardanti.',
      'Lavare subito i pennelli: l\'acrilico secco non si scioglie più.',
    ],
    mistakes: ['Sfumare quando il colore sta già asciugando: si formano grumi e strisce.'],
    exercises: ['Una natura morta su fondo tonalizzato: prima masse scure, poi medie, infine le luci.'],
    steps: [
      LessonStep('Fondo tonalizzato e scuri', 'Su un fondo bruno-aranciato si stendono le masse scure.', (c, k) => _demoAcrilico(c, k, 1)),
      LessonStep('Strati coprenti', 'Una volta asciutto, il chiaro copre lo scuro senza mescolarsi.', (c, k) => _demoAcrilico(c, k, 2)),
      LessonStep('Sfumare in fretta', 'Per passare da un colore all\'altro si lavora bagnato su bagnato, o si costruisce la sfumatura '
          'a piccoli passi, come in basso.', (c, k) => _demoAcrilico(c, k, 3)),
    ],
  ),
  Lesson(
    id: 'p_olio',
    course: 'pittura',
    area: 'Le tecniche',
    title: 'Pittura a olio',
    subtitle: 'Grasso su magro, impasto e velature',
    level: 'Intermedio',
    minutes: 40,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'rembrandt',
    practicePlate: 'rembrandt',
    intro: 'L\'olio asciuga lentamente: si può sfumare, correggere e tornare sopra per giorni. La regola fondamentale è «grasso '
        'su magro»: gli strati sotto devono avere meno olio di quelli sopra, altrimenti col tempo il quadro si crepa.',
    goals: ['Fare un abbozzo magro.', 'Costruire luci e ombre a colore pieno.', 'Usare impasto e velatura.'],
    materials: _matOlio,
    tips: [
      'Abbozzo: colore diluito con sola essenza. Strati successivi: aggiungere via via un po\' d\'olio.',
      'Le ombre restano sottili e trasparenti, le luci dense: è il modo di Rembrandt.',
      'Pulire i pennelli con l\'essenza e poi con acqua e sapone.',
    ],
    mistakes: ['Mettere uno strato magro sopra uno grasso: col tempo si crepa.', 'Impastare anche le ombre: il quadro perde profondità.'],
    exercises: ['Una sfera in tre sedute: abbozzo monocromo, colore, luci in impasto.'],
    steps: [
      LessonStep('Grasso su magro', 'La sezione di un quadro: supporto, preparazione, abbozzo magro, strati di colore via via più '
          'grassi, velatura finale.', _demoGrassoMagro),
      LessonStep('Abbozzo', 'Con un solo colore terroso molto diluito si fissano le masse di luce e ombra.', (c, k) => _demoOlio(c, k, 1)),
      LessonStep('Colore pieno', 'Si stende il colore per masse: prima le ombre sottili, poi i mezzitoni, poi le luci.', (c, k) => _demoOlio(c, k, 2)),
      LessonStep('Impasto', 'Sulle luci il colore è denso e lascia il segno del pennello: cattura la luce reale.', (c, k) => _demoOlio(c, k, 3)),
      LessonStep('Velatura', 'Uno strato trasparente con più olio, a colore asciutto, scalda o raffredda una zona senza coprirla.',
          (c, k) => _demoOlio(c, k, 4)),
      LessonStep.tavola('Rembrandt', 'Ombre sottili e calde, luci del volto in impasto denso: la materia stessa diventa luce.', 'rembrandt'),
      LessonStep.tavola('Van Eyck', 'Il primo maestro dell\'olio: decine di velature trasparenti una sull\'altra danno al verde '
          'dell\'abito e al rosso del letto una profondità da smalto.', 'vaneyck_arnolfini'),
      LessonStep.tavola('Tiziano', 'L\'ultimo Tiziano dipingeva a strati sottili su un fondo scuro, sfumando con le dita: '
          'il volto emerge dal bruno quasi senza contorni.', 'tiziano'),
      LessonStep.tavola('Van Gogh', 'Pennellate dense e direzionali: il colore puro non viene sfumato ma accostato.', 'vangogh_grano'),
    ],
  ),

  // ============================= SOGGETTI =============================
  Lesson(
    id: 'p_cielo',
    course: 'pittura',
    area: 'Soggetti',
    title: 'Cielo e nuvole',
    subtitle: 'Sfumature, masse e luce',
    minutes: 25,
    brush: 'acquerello',
    paper: 'watercolor',
    guideOverlay: false,
    plate: 'constable_nuvole',
    practicePlate: 'constable_nuvole',
    intro: 'Il cielo non è uniforme: è più intenso in alto e più chiaro e caldo verso l\'orizzonte. Le nuvole sono volumi '
        'con un lato in luce e uno in ombra; più si allontanano, più diventano piccole, piatte e simili al colore del cielo.',
    goals: ['Dipingere un cielo sfumato.', 'Dare volume alle nuvole.'],
    materials: 'Acquerelli o guazzi: oltremare, ceruleo, terra di Siena bruciata, cremisi; carta per acquerello.',
    tips: [
      'Il grigio delle nuvole nasce da oltremare e terra di Siena: mai dal nero.',
      'Constable dipingeva nuvole dal vero e annotava sul retro l\'ora e il vento.',
    ],
    mistakes: ['Nuvole tutte uguali e allineate.', 'Contorni duri ovunque: le nuvole hanno bordi netti solo in qualche punto.'],
    exercises: ['Tre studi di cielo di dieci minuti a ore diverse, senza paesaggio.'],
    steps: [
      LessonStep('Il gradiente', 'Dal blu intenso in alto al chiaro caldo sull\'orizzonte.', (c, k) => _demoCielo(c, k, 1)),
      LessonStep('Le masse chiare', 'Le nuvole si riservano o si sollevano con una spugna mentre il colore è bagnato.', (c, k) => _demoCielo(c, k, 2)),
      LessonStep('Le ombre delle nuvole', 'Un grigio violaceo, bagnato su bagnato, sotto ogni massa: il volume nasce qui.', (c, k) => _demoCielo(c, k, 3)),
      LessonStep.tavola('Constable', 'Uno studio di nuvole: pochi minuti, carta lasciata bianca per la luce, grigi caldi e freddi.',
          'constable_nuvole'),
      LessonStep.tavola('Homer', 'La tempesta in arrivo: il cielo scuro bagnato su bagnato, il mare turchese a stesura piatta.', 'homer_tempesta'),
    ],
  ),
  Lesson(
    id: 'p_acqua',
    course: 'pittura',
    area: 'Soggetti',
    title: 'Acqua e riflessi',
    subtitle: 'Lo specchio che si muove',
    level: 'Intermedio',
    minutes: 30,
    brush: 'acquerello',
    paper: 'watercolor',
    guideOverlay: false,
    plate: 'sargent_venezia',
    practicePlate: 'sargent_rio',
    intro: 'L\'acqua ferma riflette ciò che sta sopra, capovolto e sulla verticale dell\'oggetto. Il riflesso è un po\' più '
        'scuro delle cose chiare e un po\' più chiaro delle scure. Le increspature lo spezzano in tratti orizzontali.',
    goals: ['Posizionare i riflessi.', 'Spezzarli con le increspature.'],
    materials: 'Acquerelli, carta per acquerello, pennello piatto per i tratti orizzontali.',
    tips: ['I riflessi sono sempre verticali, anche se l\'acqua scorre in diagonale.', 'Lasciare la carta bianca per i guizzi di luce.'],
    mistakes: ['Riflessi inclinati come l\'oggetto in prospettiva.', 'Riflessi nitidi quanto l\'oggetto: l\'acqua li ammorbidisce.'],
    exercises: ['Dipingere un palo sull\'acqua: con acqua ferma, poi increspata.'],
    steps: [
      LessonStep('Case sull\'acqua', 'Il riflesso è capovolto, più cupo e spezzato da tratti orizzontali chiari.', _demoRiflessi),
      LessonStep.tavola('Sargent', 'I riflessi delle facciate sono tratti larghi e mossi; tra un tratto e l\'altro resta la carta.',
          'sargent_venezia'),
      LessonStep.tavola('Rio dei Mendicanti', 'Lo stesso metodo con più colore: gondole scure, riflessi caldi, acqua verde-azzurra.', 'sargent_rio'),
      LessonStep.tavola('Il lago di Turner', 'Acqua ferma: riflessi lunghi e morbidi della montagna e della luce.', 'turner_rigi_rosso'),
      LessonStep.tavola('Il riflesso del sole', 'Monet: il riflesso del sole è una colonna di tratti orizzontali arancio, '
          'più lunga del sole stesso, spezzata dalle piccole onde.', 'monet_impressione'),
    ],
  ),
  Lesson(
    id: 'p_paesaggio',
    course: 'pittura',
    area: 'Soggetti',
    title: 'Paesaggio e luce',
    subtitle: 'Piani, atmosfera e pennellata',
    level: 'Intermedio',
    minutes: 35,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'vangogh_grano',
    practicePlate: 'monet_estate',
    intro: 'Nel paesaggio i piani si separano con il colore: in primo piano colori caldi, saturi e contrastati, in lontananza '
        'colori freddi, chiari e smorzati (prospettiva aerea). La luce del momento tinge tutto.',
    goals: ['Separare tre piani con il colore.', 'Scegliere la luce di un momento preciso.'],
    materials: _matOlio,
    tips: ['Dipingere dal vero non più di due ore: la luce cambia.', 'Cominciare dal cielo, che dà il tono a tutto il resto.'],
    mistakes: ['Usare lo stesso verde dal primo piano all\'orizzonte.'],
    exercises: ['Lo stesso paesaggio in tre versioni: mattino, mezzogiorno, tramonto (come i covoni di Monet).'],
    steps: [
      LessonStep.tavola('Monet', 'Primo piano caldo e materico, colline lontane azzurre e viola: la prospettiva aerea.', 'monet_estate'),
      LessonStep.tavola('Corot', 'Uno studio dal vero nei Colli Albani: primo piano bruno e scuro, pianura lontana chiara e azzurrina, '
          'il cielo grigio che dà il tono a tutto.', 'corot_marino'),
      LessonStep.tavola('Van Gogh', 'Il colore puro e la pennellata direzionale costruiscono lo spazio: il sentiero porta l\'occhio dentro il quadro.',
          'vangogh_grano'),
      LessonStep.tavola('Turner', 'La montagna e il lago sono quasi solo luce e atmosfera.', 'turner_rigi_rosso'),
    ],
  ),
  Lesson(
    id: 'p_natura_morta',
    course: 'pittura',
    area: 'Soggetti',
    title: 'Natura morta a colori',
    subtitle: 'Volumi, superfici e accordi',
    level: 'Intermedio',
    minutes: 40,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'cezanne_mele',
    practicePlate: 'cezanne_mele',
    intro: 'La natura morta è la palestra del pittore: gli oggetti stanno fermi e la luce si controlla. Cézanne costruiva le '
        'mele con piccoli piani di colore caldi e freddi; Chardin cercava la superficie di ogni cosa, dal pesce lucido al pelo del gatto.',
    goals: ['Costruire un volume con piani di colore.', 'Rendere superfici diverse.'],
    materials: _matOlio,
    tips: ['Una sola fonte di luce laterale.', 'Pochi oggetti con colori complementari (mele rosse su un panno verde) facilitano gli accordi.'],
    mistakes: ['Sfumare tutto fino a perdere la pennellata.', 'Ombre portate dello stesso colore dell\'oggetto, solo più scuro.'],
    exercises: ['Tre mele su un piatto: prima monocromo, poi a colori con luce calda e ombra fredda.'],
    steps: [
      LessonStep('La sfera colorata', 'Una mela è una sfera: luce calda, mezzotono del colore pieno, ombra fredda, riflesso del piano.',
          (c, k) => _demoOlio(c, k, 3)),
      LessonStep.tavola('Cézanne', 'Ogni mela è fatta di tocchi accostati: gialli e rossi sul lato in luce, verdi e blu sul lato in ombra. '
          'Il contorno è ripassato in blu.', 'cezanne_mele'),
      LessonStep.tavola('Chardin', 'Superfici diverse con pennellate diverse: lucida e liscia per il pesce, morbida per il gatto, '
          'opaca per il mortaio.', 'chardin_gatto'),
    ],
  ),
  Lesson(
    id: 'p_fiori',
    course: 'pittura',
    area: 'Soggetti',
    title: 'Fiori',
    subtitle: 'Colore puro e forme morbide',
    minutes: 30,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'vangogh_girasoli',
    practicePlate: 'vangogh_girasoli',
    intro: 'I fiori si dipingono per masse prima che per petali: la forma complessiva, la luce e il colore dominante. '
        'Van Gogh dipinse i girasoli quasi solo con gialli, ocre e verdi su un fondo azzurro pallido: una tavolozza limitata e intensa.',
    goals: ['Dipingere un fiore per masse.', 'Usare variazioni di un solo colore.'],
    materials: _matOlio,
    tips: ['Contare i toni di giallo nei girasoli: sono almeno sei.', 'Il fondo complementare (azzurro per il giallo) fa risaltare i fiori.'],
    mistakes: ['Dipingere ogni petalo con la stessa cura: il mazzo perde unità.'],
    exercises: ['Un fiore solo, in tre colori più il bianco.'],
    steps: [
      LessonStep.tavola('Van Gogh', 'Gialli caldi e freddi, pennellata densa che segue la forma dei petali, fondo complementare.', 'vangogh_girasoli'),
      LessonStep.tavola('Fantin-Latour', 'Rose su un fondo bruno neutro: ogni fiore è una massa chiara con poche pennellate che ne '
          'suggeriscono i petali. Il bianco non è mai bianco puro.', 'fantin_rose'),
      LessonStep.tavola('Rose e gigli', 'I gigli bianchi hanno ombre grigio-viola e lilla; le rose in basso sono la nota calda.', 'fantin_gigli'),
      LessonStep.tavola('Redouté', 'Il fiore botanico: acquerello preciso, petali costruiti per velature dal rosa chiaro al cremisi.', 'redoute_gallica'),
      LessonStep.tavola('Il bianco ad acquerello', 'Una rosa bianca dipinta quasi solo con le ombre: grigi azzurri e rosati, il bianco è la carta.', 'redoute_alba'),
      LessonStep.tavola('Dürer', 'All\'estremo opposto: ogni filo d\'erba osservato uno per uno, a velature trasparenti.', 'durer_zolla'),
    ],
  ),
  Lesson(
    id: 'p_luce_finestra',
    course: 'pittura',
    area: 'Soggetti',
    title: 'La luce da una finestra',
    subtitle: 'Interni, figura e oggetti',
    level: 'Avanzato',
    minutes: 40,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'vermeer_lattaia',
    practicePlate: 'vermeer_lattaia',
    intro: 'Una sola finestra laterale crea la luce più bella e più facile da leggere: forte vicino al vetro, più debole e '
        'fredda verso il fondo della stanza. Vermeer la studiò per tutta la vita: nella Lattaia ogni oggetto ha la sua parte di luce.',
    goals: ['Graduare la luce nello spazio.', 'Dipingere colori saturi in luce e smorzati in ombra.'],
    materials: _matOlio,
    tips: [
      'Il muro di fondo non è bianco: è un grigio caldo che si scurisce allontanandosi dalla finestra.',
      'I colori più saturi stanno nella zona di passaggio tra luce e ombra, non nella luce piena.',
    ],
    mistakes: ['Usare lo stesso bianco per il muro, la cuffia e la luce della finestra.'],
    exercises: ['Dipingere un oggetto vicino alla finestra e lo stesso oggetto a tre metri.'],
    steps: [
      LessonStep.tavola('Vermeer', 'La finestra a sinistra illumina la cuffia, le braccia e il pane; il muro si scalda verso destra. '
          'Il blu del grembiule e il giallo del corpetto sono complementari.', 'vermeer_lattaia'),
      LessonStep.tavola('Chardin', 'Luce laterale su un fondo scuro e caldo: gli oggetti escono dall\'ombra.', 'chardin_gatto'),
      LessonStep.tavola('Caravaggio', 'La luce entra da destra in un fascio diagonale: illumina i volti e le mani, il resto resta nell\'ombra. '
          'È il chiaroscuro portato all\'estremo.', 'caravaggio_matteo'),
    ],
  ),
  Lesson(
    id: 'p_incarnato',
    course: 'pittura',
    area: 'Soggetti',
    title: 'L\'incarnato',
    subtitle: 'Il colore della pelle',
    level: 'Avanzato',
    minutes: 40,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'rembrandt',
    practicePlate: 'rembrandt',
    intro: 'La pelle non ha un colore solo: è più gialla sulla fronte, più rossa su guance, naso e orecchie, più verde-azzurra '
        'sul mento e sulle tempie negli uomini. Una base di bianco, ocra e rosso, scaldata o raffreddata, basta per quasi tutto.',
    goals: ['Mescolare una gamma di incarnati.', 'Distinguere le zone calde e fredde del volto.'],
    materials: 'Bianco, ocra gialla, rosso cadmio o vermiglione, terra di Siena bruciata, un verde o un blu; tela o cartone.',
    tips: ['Le ombre della pelle sono calde vicino alla luce e più fredde e grigie lontano.', 'Il riflesso sotto il mento prende il colore dei vestiti.'],
    mistakes: ['Un solo «colore carne» schiarito e scurito: il volto diventa di plastica.'],
    exercises: ['Una scala di cinque toni di incarnato, poi un autoritratto con soli quei cinque.'],
    steps: [
      LessonStep('La gamma', 'Dalla luce all\'ombra: chiaro, base, zona rossa, mezzombra calda, ombra raffreddata con un poco di verde.',
          _demoIncarnato),
      LessonStep.tavola('Rembrandt', 'Luci dense e calde sulla fronte e sul naso, ombre sottili e trasparenti; il fondo scuro fa da cornice.',
          'rembrandt'),
      LessonStep.tavola('Due incarnati', 'Guido Reni: la pelle chiara e rosata dell\'angelo, con ombre fredde e perlacee, '
          'contro quella bruna e calda del demonio. Stessi colori di base, proporzioni diverse.', 'reni_michele'),
    ],
  ),

  // ============================= ESERCIZI =============================
  Lesson(
    id: 'p_es_valori',
    course: 'pittura',
    area: 'Esercizi',
    title: 'Scala di valori',
    subtitle: 'Il primo esercizio di ogni pittore',
    minutes: 20,
    brush: 'tempera',
    paper: 'ivory',
    guideOverlay: false,
    intro: 'Nove caselle dal bianco al nero, poi le stesse con un colore. Sembra banale, ma insegna a controllare le quantità '
        'e a vedere il valore indipendentemente dalla tinta.',
    goals: ['Dipingere passi di valore uguali.'],
    materials: 'Bianco e nero, poi un colore scuro (blu oltremare o terra d\'ombra).',
    tips: ['Fare prima i due estremi e il grigio di mezzo, poi riempire i passi intermedi.'],
    mistakes: ['Saltare in fretta dal grigio medio al nero: i passi scuri sono i più difficili.'],
    exercises: ['Ripetere con un rosso e con un giallo: quanti passi chiari ha il giallo?'],
    steps: [
      LessonStep('Nove grigi', 'Estremi, centro, poi i passi intermedi.', (c, k) => _demoValori(c, k)),
      LessonStep('Con il colore', 'Lo stesso esercizio con tre colori: il giallo ha pochi passi scuri, il blu pochi passi chiari.',
          (c, k) => _demoValori(c, k, colore: true)),
    ],
  ),
  Lesson(
    id: 'p_es_tavolozza',
    course: 'pittura',
    area: 'Esercizi',
    title: 'Tavolozza limitata',
    subtitle: 'Quattro colori, cento mescolanze',
    level: 'Intermedio',
    minutes: 30,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'zorn_danza',
    practicePlate: 'zorn_danza',
    intro: 'Con pochi colori il quadro resta armonioso da sé. La tavolozza attribuita ad Anders Zorn usa solo bianco, ocra '
        'gialla, rosso e nero: il nero con il bianco fa da «blu». È perfetta per ritratti e paesaggi invernali.',
    goals: ['Esplorare le mescolanze di quattro colori.', 'Dipingere un soggetto con una tavolozza limitata.'],
    materials: 'Bianco, ocra gialla, rosso di cadmio (o vermiglione), nero avorio.',
    tips: ['Preparare una tabella delle mescolanze prima di dipingere.', 'Accanto ai caldi, il grigio di nero e bianco sembra davvero azzurro.'],
    mistakes: ['Aggiungere «solo un tocco» di blu: l\'esercizio perde senso.'],
    exercises: ['Un autoritratto o una natura morta con soli quattro colori.'],
    steps: [
      LessonStep('Tabella delle mescolanze', 'In alto i quattro colori; sotto, le mescolanze a due a due. Gli ultimi due sono i «blu» della tavolozza.',
          _demoTavolozzaLimitata),
      LessonStep.tavola('Zorn', 'La danza di mezza estate: bianchi caldi, neri, rossi e ocre. Anche il verde del prato e il cielo '
          'nascono da quei pochi colori, accostati al nero e al bianco.', 'zorn_danza'),
      LessonStep.tavola('Pochi colori, molta luce', 'Anche Homer, nella tempesta, usa pochissime tinte: blu-grigi, un turchese e le terre.',
          'homer_tempesta'),
    ],
  ),
  Lesson(
    id: 'p_es_copia',
    course: 'pittura',
    area: 'Esercizi',
    title: 'Copia da un maestro',
    subtitle: 'Il metodo delle accademie',
    level: 'Intermedio',
    minutes: 60,
    brush: 'olio',
    paper: 'canvas',
    guideOverlay: false,
    plate: 'seurat_studio',
    practicePlate: 'seurat_studio',
    intro: 'Copiare un quadro è il modo più rapido per capire come è fatto. Non si copia dettaglio per dettaglio: si procede '
        'per masse, dalle grandi alle piccole, e si confronta continuamente con l\'originale. Nell\'esercizio l\'opera compare '
        'come riferimento con la griglia: le stesse caselle aiutano a mettere le cose al posto giusto.',
    goals: ['Copiare per masse.', 'Confrontare valori e colori con l\'originale.'],
    materials: 'Le tecniche già viste; l\'opera di riferimento con la griglia (si apre da sola con «Prova a dipingere»).',
    tips: ['Lavorare piccolo: un formato A4 basta.', 'Cambiare spesso l\'opacità del riferimento per controllare la copia.'],
    mistakes: ['Cominciare dagli occhi o dai fiori: prima le grandi zone.'],
    exercises: ['Copiare lo studio di Seurat, poi un acquerello di Sargent e un covone di Monet.'],
    steps: [
      LessonStep('Le grandi masse', 'Tre o quattro colori medi per cielo, acqua, prato in luce, prato in ombra.', (c, k) => _demoCopia(c, k, 1)),
      LessonStep('Le forme medie', 'Le figure e le ombre come sagome piatte.', (c, k) => _demoCopia(c, k, 2)),
      LessonStep('I tocchi', 'Infine i tocchi di colore puro che fanno vibrare le zone.', (c, k) => _demoCopia(c, k, 3)),
      LessonStep.tavola('L\'originale', 'Lo studio di Seurat: confrontare valori, colori e direzione dei tocchi.', 'seurat_studio'),
    ],
  ),
];
