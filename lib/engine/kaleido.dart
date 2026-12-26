import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart' show Alignment, HSLColor, HSVColor, LinearGradient, RadialGradient;

/// Caleidoscopio: vetri colorati in una cella rotonda che cadono e si rimescolano
/// quando si gira il tubo; due specchi a V li moltiplicano in [spicchi] settori.

enum FormaVetri { vetri, perline, misti }

/// Come si vedono i vetri: vetro colorato, luce che si somma, nastri arcobaleno.
enum StileCaleido {
  vetri('Vetri'),
  luce('Luce'),
  arcobaleno('Arcobaleno');

  final String label;
  const StileCaleido(this.label);
}

enum FondoCaleido {
  controluce('Controluce', Color(0xFFFBF5E6), true),
  cielo('Cielo', Color(0xFFE6F0F7), true),
  notte('Notte', Color(0xFF0E0C12), false),
  inchiostro('Inchiostro', Color(0xFF14213D), false);

  final String label;
  final Color color;

  /// Fondo luminoso: la luce passa attraverso i vetri (come in un caleidoscopio vero).
  final bool luminoso;
  const FondoCaleido(this.label, this.color, this.luminoso);
}

class Vetro {
  Offset p, v;
  double a, w;
  final double r;
  final int shape; // 0 scheggia, 1 perlina, 2 goccia, 3 bastoncino
  final int colorIdx;
  final List<Offset> verts; // vertici unitari della scheggia
  Vetro(this.p, this.v, this.a, this.w, this.r, this.shape, this.colorIdx, this.verts);

  Vetro copy() => Vetro(p, v, a, w, r, shape, colorIdx, verts);
}

class TrattoCaleido {
  final List<Offset> pts; // coordinate della cella (raggio 1)
  final Color color;
  final double width; // frazione del raggio
  TrattoCaleido(this.pts, this.color, this.width);
}

class ScenaCaleido {
  List<Color> palette;
  int spicchi;
  FormaVetri forma;
  FondoCaleido fondo;
  int quanti;

  /// 2: due specchi a V (rosone); 3: tre specchi a triangolo (motivo su tutto il campo).
  int specchi;
  StileCaleido stile = StileCaleido.vetri;

  /// Quantità di dettagli fini (fili, scintille, trama) negli stili «Luce» e «Arcobaleno», da 0 a 1.
  double ricchezza = 0.6;
  double tubo = 0; // rotazione del tubo
  final List<Vetro> vetri = [];
  final List<TrattoCaleido> tratti = [];
  int seed;

  ScenaCaleido({
    required this.palette,
    this.spicchi = 12,
    this.forma = FormaVetri.misti,
    this.fondo = FondoCaleido.controluce,
    this.quanti = 60,
    this.seed = 1,
    this.specchi = 2,
  }) {
    nuoviVetri();
  }

  ScenaCaleido copia() {
    final s = ScenaCaleido(
        palette: palette, spicchi: spicchi, forma: forma, fondo: fondo, quanti: 0, seed: seed, specchi: specchi)
      ..tubo = tubo
      ..stile = stile
      ..ricchezza = ricchezza;
    s.vetri
      ..clear()
      ..addAll(vetri.map((v) => v.copy()));
    s.tratti.addAll(tratti);
    return s;
  }

  void nuoviVetri([int? newSeed]) {
    if (newSeed != null) seed = newSeed;
    final rnd = math.Random(seed);
    vetri.clear();
    for (var i = 0; i < quanti; i++) {
      final shape = switch (forma) {
        FormaVetri.vetri => rnd.nextDouble() < 0.85 ? 0 : 3,
        FormaVetri.perline => rnd.nextDouble() < 0.8 ? 1 : 2,
        FormaVetri.misti => [0, 0, 0, 1, 1, 2, 3][rnd.nextInt(7)],
      };
      // la cella è piena: i vetri si sostengono a vicenda e coprono tutto il cerchio
      final k = math.sqrt(60 / math.max(16, quanti));
      final r = k *
          switch (shape) {
            1 => 0.09 + rnd.nextDouble() * 0.06,
            3 => 0.17 + rnd.nextDouble() * 0.09,
            _ => 0.13 + rnd.nextDouble() * 0.12,
          };
      // scheggia di vetro rotto: lati irregolari, a volte lunga e sottile
      final n = 3 + rnd.nextInt(5);
      final stretch = rnd.nextDouble() < 0.35 ? 1.4 + rnd.nextDouble() * 0.9 : 1.0;
      final verts = <Offset>[];
      for (var k = 0; k < n; k++) {
        final a = k * 2 * math.pi / n + (rnd.nextDouble() - 0.5) * 1.5 * math.pi / n;
        final rr = 0.35 + rnd.nextDouble() * 0.65;
        verts.add(Offset(math.cos(a) * rr * stretch, math.sin(a) * rr / math.sqrt(stretch)));
      }
      final ang = rnd.nextDouble() * 2 * math.pi, dist = math.sqrt(rnd.nextDouble()) * (0.95 - r);
      vetri.add(Vetro(Offset(math.cos(ang) * dist, math.sin(ang) * dist), Offset.zero, rnd.nextDouble() * math.pi * 2,
          0, r, shape, rnd.nextInt(1 << 20), verts));
    }
  }

  /// Scuote i vetri.
  void agita([int? s]) {
    final rnd = math.Random(s ?? DateTime.now().microsecond);
    for (final v in vetri) {
      v.v += Offset(rnd.nextDouble() - 0.5, rnd.nextDouble() - 0.5) * 3.5;
      v.w += (rnd.nextDouble() - 0.5) * 8;
    }
  }

  /// Avanza la simulazione: la gravità, fissa nel mondo, gira nella cella insieme al tubo.
  /// [gravita]: direzione verso il basso sullo schermo (di solito in giù; con l'inclinazione la dà il sensore).
  void passo(double dt, {Offset gravita = const Offset(0, 1)}) {
    dt = dt.clamp(0.0, 0.05);
    final co = math.cos(-tubo), si = math.sin(-tubo);
    final g = Offset(gravita.dx * co - gravita.dy * si, gravita.dx * si + gravita.dy * co) * 1.4;
    final damp = math.pow(0.35, dt).toDouble();
    for (final v in vetri) {
      v.v = (v.v + g * dt) * damp;
      v.p += v.v * dt;
      v.a += v.w * dt;
      v.w *= damp;
      final lim = 1 - v.r * 0.75;
      final d = v.p.distance;
      if (d > lim) {
        final nrm = v.p / d;
        v.p = nrm * lim;
        final vn = v.v.dx * nrm.dx + v.v.dy * nrm.dy;
        if (vn > 0) {
          final tang = v.v - nrm * vn;
          v.v = tang * 0.9 - nrm * vn * 0.25;
          // rotola lungo la parete
          v.w += (tang.dx * -nrm.dy + tang.dy * nrm.dx) / math.max(0.05, v.r) * 0.2;
        }
      }
    }
    // spinte morbide tra i vetri (si possono sovrapporre un poco, come nella cella vera)
    for (var i = 0; i < vetri.length; i++) {
      final a = vetri[i];
      for (var j = i + 1; j < vetri.length; j++) {
        final b = vetri[j];
        final dv = b.p - a.p;
        final min = (a.r + b.r) * 0.68;
        final d2 = dv.distanceSquared;
        if (d2 >= min * min || d2 == 0) continue;
        final d = math.sqrt(d2);
        final n = dv / d;
        final push = (min - d) * 0.5;
        a.p -= n * push;
        b.p += n * push;
        final rel = (b.v - a.v).dx * n.dx + (b.v - a.v).dy * n.dy;
        if (rel < 0) {
          a.v += n * rel * 0.5;
          b.v -= n * rel * 0.5;
        }
      }
    }
  }

  Color colore(int idx) => palette.isEmpty ? const Color(0xFF888888) : palette[idx % palette.length];
}

// ---------------------------------------------------------------------------
// Disegno: vetri attraversati dalla luce

Path _formaVetro(Vetro v) {
  switch (v.shape) {
    case 1:
      return Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: v.r * 0.8));
    case 2:
      return Path()
        ..moveTo(0, -v.r)
        ..quadraticBezierTo(v.r * 0.95, v.r * 0.2, 0, v.r)
        ..quadraticBezierTo(-v.r * 0.95, v.r * 0.2, 0, -v.r)
        ..close();
    case 3:
      return Path()
        ..addRRect(RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: v.r * 2, height: v.r * 0.42), Radius.circular(v.r * 0.21)));
    default:
      return Path()..addPolygon([for (final q in v.verts) q * v.r], true);
  }
}

Color _schiarisci(Color c, double t) => Color.lerp(c, const Color(0xFFFFFFFF), t)!;
Color _scurisci(Color c, double t) {
  final h = HSLColor.fromColor(c);
  return h.withLightness((h.lightness * (1 - t)).clamp(0.0, 1.0)).withSaturation((h.saturation + t * 0.3).clamp(0.0, 1.0)).toColor();
}

/// Numero pseudocasuale stabile in [0, 1).
double _h01(int a, int b) {
  var h = (a * 73856093) ^ (b * 19349663) ^ 0x5bd1e995;
  h = (h ^ (h >> 13)) * 0x5bd1e995;
  h = h ^ (h >> 15);
  return (h & 0xFFFFFF) / 0x1000000;
}

/// Un vetro (già traslato e ruotato), attraversato dalla luce che arriva da dietro.
/// Il vetro colorato trasmette la luce: dove i vetri si sovrappongono i colori si
/// moltiplicano; lo spessore non è uniforme; i bordi piegano la luce (linea sottile
/// più scura) e qua e là brillano; dentro può esserci qualche bollicina.
void _vetro(Canvas c, Vetro v, Color col, double rotazioneLuce, {required bool luminoso}) {
  final path = _formaVetro(v);
  final r = v.r;
  final id = v.colorIdx;
  final blend = luminoso ? BlendMode.multiply : BlendMode.srcOver;
  final la = -2.35 - v.a - rotazioneLuce;
  final luce = Offset(math.cos(la), math.sin(la));
  switch (v.shape) {
    case 1: // perlina: una lente di vetro, chiara al centro e scura sul bordo
    case 2: // goccia
      final rr = v.shape == 1 ? r * 0.8 : r;
      final b = path.getBounds();
      c.drawPath(
          path,
          Paint()
            ..blendMode = blend
            ..shader = RadialGradient(
              center: Alignment(luce.dx * 0.15, luce.dy * 0.15),
              colors: [
                _schiarisci(col, luminoso ? 0.6 : 0.3).withValues(alpha: 0.75),
                col.withValues(alpha: 0.85),
                _scurisci(col, 0.2),
                _scurisci(col, 0.45)
              ],
              stops: const [0, 0.55, 0.88, 1],
            ).createShader(b));
      // la lente concentra la luce: punto chiaro dal lato opposto alla luce
      c.drawCircle(
          -luce * rr * 0.25,
          rr * 0.28,
          Paint()
            ..color = _schiarisci(col, 0.8).withValues(alpha: luminoso ? 0.6 : 0.4)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rr * 0.16));
      // riflesso della superficie
      c.drawOval(
          Rect.fromCenter(center: luce * rr * 0.5, width: rr * 0.3, height: rr * 0.16),
          Paint()
            ..color = const Color(0x99FFFFFF)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, rr * 0.06));
    case 3: // bastoncino di vetro: cilindro trasparente
      final rect = Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 0.42);
      c.drawPath(
          path,
          Paint()
            ..blendMode = blend
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_scurisci(col, 0.6), col, _schiarisci(col, luminoso ? 0.6 : 0.3), col, _scurisci(col, 0.6)],
              stops: const [0, 0.22, 0.5, 0.78, 1],
            ).createShader(rect));
      c.drawLine(Offset(-r * 0.75, -r * 0.06), Offset(r * 0.75, -r * 0.06),
          Paint()
            ..color = const Color(0x66FFFFFF)
            ..strokeWidth = r * 0.035
            ..strokeCap = StrokeCap.round
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.02));
    default: // scheggia di vetro
      final b = path.getBounds();
      // spessore variabile: il colore è più denso dove il vetro è più spesso
      final ga = _h01(id, 1) * 2 * math.pi;
      final dens = 0.45 + 0.35 * _h01(id, 2);
      c.drawPath(
          path,
          Paint()
            ..blendMode = blend
            ..shader = LinearGradient(
              begin: Alignment(math.cos(ga), math.sin(ga)),
              end: Alignment(-math.cos(ga), -math.sin(ga)),
              colors: [col.withValues(alpha: dens * 0.75), col.withValues(alpha: math.min(1.0, dens + 0.35))],
            ).createShader(b));
      // velatura un po' più chiara verso la luce
      c.drawPath(
          path,
          Paint()
            ..shader = RadialGradient(
              center: Alignment(luce.dx * 0.5, luce.dy * 0.5),
              radius: 0.9,
              colors: [Color.fromRGBO(255, 255, 255, luminoso ? 0.18 : 0.1), const Color(0x00FFFFFF)],
            ).createShader(b));
      // bordo: la luce si piega, linea sottile più scura e sfumata
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = r * 0.035
            ..strokeJoin = StrokeJoin.miter
            ..blendMode = blend
            ..color = _scurisci(col, 0.5).withValues(alpha: 0.55)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.012));
      // un lato che brilla
      final verts = [for (final q in v.verts) q * r];
      var best = -1.0;
      var bi = 0;
      for (var i = 0; i < verts.length; i++) {
        final e = verts[(i + 1) % verts.length] - verts[i];
        final n = Offset(-e.dy, e.dx) / math.max(1e-6, e.distance);
        final f = -(n.dx * luce.dx + n.dy * luce.dy);
        if (f > best) {
          best = f;
          bi = i;
        }
      }
      if (best > 0.3) {
        final p0 = verts[bi], p1 = verts[(bi + 1) % verts.length];
        c.drawLine(
            Offset.lerp(p0, p1, 0.2)!,
            Offset.lerp(p0, p1, 0.7)!,
            Paint()
              ..color = Color.fromRGBO(255, 255, 255, 0.35 * best)
              ..strokeWidth = r * 0.03
              ..strokeCap = StrokeCap.round
              ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.015));
      }
      // bollicine nel vetro
      if (_h01(id, 3) < 0.45) {
        final nb = 1 + (_h01(id, 4) * 3).floor();
        for (var k = 0; k < nb; k++) {
          final bp = Offset((_h01(id, 10 + k) - 0.5) * r, (_h01(id, 20 + k) - 0.5) * r) * 0.8;
          if (!path.contains(bp)) continue;
          final br = r * (0.025 + 0.03 * _h01(id, 30 + k));
          c.drawCircle(
              bp,
              br,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = br * 0.35
                ..color = _scurisci(col, 0.4).withValues(alpha: 0.5));
          c.drawCircle(bp - Offset(br, br) * 0.3, br * 0.3, Paint()..color = const Color(0x88FFFFFF));
        }
      }
  }
}

/// Vetro smerigliato dietro i vetri: luce diffusa con una grana leggera.
void _smerigliato(Canvas c, FondoCaleido f) {
  c.drawCircle(
      Offset.zero,
      1.2,
      Paint()
        ..shader = RadialGradient(
          colors: f.luminoso ? [_schiarisci(f.color, 0.65), f.color, _scurisci(f.color, 0.12)] : [_schiarisci(f.color, 0.08), f.color, f.color],
          stops: const [0, 0.65, 1],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.2)));
  final pts = <Offset>[];
  for (var i = 0; i < 1400; i++) {
    final a = _h01(i, 7) * 2 * math.pi, d = math.sqrt(_h01(i, 8)) * 1.1;
    pts.add(Offset(math.cos(a) * d, math.sin(a) * d));
  }
  c.drawRawPoints(
      PointMode.points,
      Float32List.fromList([for (final p in pts) ...[p.dx, p.dy]]),
      Paint()
        ..strokeWidth = 0.004
        ..strokeCap = StrokeCap.round
        ..color = f.luminoso ? const Color(0x14000000) : const Color(0x10FFFFFF));
}

/// Contenuto della cella (raggio 1), nel riferimento del tubo.
void _cella(Canvas c, ScenaCaleido s, {required bool contorni, double rotazione = 0}) {
  final ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.006
    ..strokeJoin = StrokeJoin.round
    ..color = const Color(0xFF111111);
  if (!contorni && s.stile == StileCaleido.luce) {
    _cellaLuce(c, s);
    return;
  }
  if (!contorni && s.stile == StileCaleido.arcobaleno) {
    _cellaArcobaleno(c, s);
    return;
  }
  if (!contorni) _smerigliato(c, s.fondo);
  final lum = s.fondo.luminoso;
  if (!contorni && !lum) {
    // al buio i vetri brillano: un alone sotto ciascuno
    for (final v in s.vetri) {
      c.drawCircle(
          v.p,
          v.r * 0.9,
          Paint()
            ..color = s.colore(v.colorIdx).withValues(alpha: 0.3)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, v.r * 0.5));
    }
  }
  for (final v in s.vetri) {
    c.save();
    c.translate(v.p.dx, v.p.dy);
    c.rotate(v.a);
    if (contorni) {
      c.drawPath(_formaVetro(v), ink);
    } else {
      _vetro(c, v, s.colore(v.colorIdx), rotazione, luminoso: lum);
    }
    c.restore();
  }
  for (final t in s.tratti) {
    if (t.pts.isEmpty) continue;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = contorni ? 0.008 : t.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = contorni ? const Color(0xFF111111) : t.color.withValues(alpha: 0.8)
      ..blendMode = (!contorni && lum) ? BlendMode.multiply : BlendMode.srcOver;
    if (t.pts.length == 1) {
      c.drawCircle(t.pts.first, (contorni ? 0.008 : t.width) / 2, p..style = PaintingStyle.fill);
      continue;
    }
    final path = Path()..moveTo(t.pts.first.dx, t.pts.first.dy);
    for (final q in t.pts.skip(1)) {
      path.lineTo(q.dx, q.dy);
    }
    c.drawPath(path, p);
  }
}

// --- stile «Luce»: forme luminose che si sommano dove si incrociano

Color _fondoScuro(ScenaCaleido s) => s.fondo.luminoso ? const Color(0xFF07040F) : _scurisci(s.fondo.color, 0.35);

void _cellaLuce(Canvas c, ScenaCaleido s) {
  final bg = _fondoScuro(s);
  c.drawCircle(
      Offset.zero,
      1.3,
      Paint()
        ..shader = RadialGradient(colors: [_schiarisci(bg, 0.06), bg]).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.3)));
  final ric = s.ricchezza.clamp(0.0, 1.0);
  final scint = <Offset>[];
  for (final v in s.vetri) {
    final col = s.colore(v.colorIdx);
    final chiaro = _schiarisci(col, 0.25);
    final r = v.r * 1.7;
    c.save();
    c.translate(v.p.dx, v.p.dy);
    c.rotate(v.a);
    Paint luce(Color k, double a, {double w = 0, double blur = 0, bool fill = false}) {
      final p = Paint()
        ..blendMode = BlendMode.plus
        ..color = k.withValues(alpha: a)
        ..style = fill ? PaintingStyle.fill : PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round;
      if (blur > 0) p.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
      return p;
    }

    final sel = (v.colorIdx >> 3) % 4;
    switch (v.shape == 1 ? 1 : (v.shape == 3 ? 2 : sel % 3)) {
      case 0: // petalo: velo pieno e bordo acceso
        final rect = Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 0.6);
        c.drawOval(rect, luce(col, 0.22, blur: r * 0.15, fill: true));
        c.drawOval(rect, luce(col, 0.45, w: 0.02, blur: 0.012));
        c.drawOval(rect, luce(chiaro, 0.9, w: 0.0045));
        scint.add(_app([math.cos(v.a), math.sin(v.a), -math.sin(v.a), math.cos(v.a), v.p.dx, v.p.dy], Offset(r * 1.1, 0)));
      case 1: // anello
        c.drawCircle(Offset.zero, r * 0.8, luce(col, 0.4, w: 0.025, blur: 0.015));
        c.drawCircle(Offset.zero, r * 0.8, luce(chiaro, 0.85, w: 0.004));
        if (ric > 0.4) c.drawCircle(Offset.zero, r * 0.55, luce(chiaro, 0.4, w: 0.0025));
      default: // ventaglio di fili sottili
        final n = 4 + (ric * 8).round();
        for (var k = 0; k < n; k++) {
          final a = (k - n / 2) * 0.09;
          final e = Offset(math.cos(a), math.sin(a)) * r * 1.6;
          c.drawLine(Offset.zero, e, luce(chiaro, 0.6, w: 0.0028));
        }
        c.drawLine(Offset.zero, Offset(r * 1.6, 0), luce(col, 0.3, w: 0.02, blur: 0.012));
    }
    c.restore();
    scint.add(v.p);
  }
  // scintille: piccoli punti bianchi con un alone
  final quante = (scint.length * (0.3 + ric)).round();
  for (var i = 0; i < quante && i < scint.length; i++) {
    final q = scint[(i * 7) % scint.length];
    c.drawCircle(q, 0.018, Paint()
      ..blendMode = BlendMode.plus
      ..color = const Color(0x40FFFFFF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.012));
    c.drawCircle(q, 0.005, Paint()
      ..blendMode = BlendMode.plus
      ..color = const Color(0xE6FFFFFF));
  }
}

// --- stile «Arcobaleno»: forme piene bordate da nastri di colori dello spettro

void _cellaArcobaleno(Canvas c, ScenaCaleido s) {
  c.drawCircle(Offset.zero, 1.3, Paint()..color = _fondoScuro(s));
  final ric = s.ricchezza.clamp(0.0, 1.0);
  const bande = 7;
  const banda = 0.011;
  for (final v in s.vetri) {
    final col = s.colore(v.colorIdx);
    c.save();
    c.translate(v.p.dx, v.p.dy);
    c.rotate(v.a);
    c.scale(1.5);
    final path = _formaVetro(v);
    // dal bordo esterno (viola) a quello interno (rosso), ogni banda un po' lucida
    for (var i = 0; i < bande; i++) {
      final h = 285.0 - i * 285 / (bande - 1);
      final w = banda * 2 * (bande - i) / 1.5;
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = w
            ..color = HSVColor.fromAHSV(1, h, 0.95, 0.95).toColor());
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = w * 0.35
            ..color = HSVColor.fromAHSV(0.35, h, 0.6, 1).toColor());
    }
    // dentro: il colore della tavolozza, più scuro verso il centro, con una trama fine
    final b = path.getBounds();
    c.drawPath(
        path,
        Paint()
          ..shader = RadialGradient(colors: [_scurisci(col, 0.45), col, _schiarisci(col, 0.15)], stops: const [0, 0.75, 1])
              .createShader(b));
    if (ric > 0.05) {
      c.save();
      c.clipPath(path);
      final pts = <double>[];
      final n = (40 * ric).round() + 6;
      for (var k = 0; k < n; k++) {
        pts
          ..add(b.left + _h01(v.colorIdx + k, 3) * b.width)
          ..add(b.top + _h01(v.colorIdx + k, 4) * b.height);
      }
      c.drawRawPoints(
          PointMode.points,
          Float32List.fromList(pts),
          Paint()
            ..strokeWidth = 0.012
            ..strokeCap = StrokeCap.round
            ..color = HSVColor.fromAHSV(0.8, (_h01(v.colorIdx, 5) * 360), 0.9, 1).toColor());
      c.restore();
    }
    c.restore();
  }
}

// --- tre specchi: triangolo equilatero con un vertice al centro
const _latoTri = 0.62;
final _triA = Offset.zero;
const _triB = Offset(_latoTri, 0);
final _triC = Offset(_latoTri / 2, _latoTri * math.sqrt(3) / 2);
Offset get _triCentro => (_triA + _triB + _triC) / 3;

/// La cella (raggio 1) vista attraverso il triangolo: la si rimpicciolisce attorno al suo centro.
double get _triScala => _latoTri / math.sqrt(3) * 1.15;

/// Riflessione rispetto alla retta per [a] e [b], come matrice affine (a, b, c, d, tx, ty).
List<double> _rifletti(Offset a, Offset b) {
  final d = b - a;
  final l2 = d.distanceSquared;
  final m00 = (d.dx * d.dx - d.dy * d.dy) / l2, m01 = 2 * d.dx * d.dy / l2;
  final m10 = m01, m11 = -m00;
  return [m00, m10, m01, m11, a.dx - (m00 * a.dx + m01 * a.dy), a.dy - (m10 * a.dx + m11 * a.dy)];
}

List<double> _mul(List<double> p, List<double> q) => [
      p[0] * q[0] + p[2] * q[1],
      p[1] * q[0] + p[3] * q[1],
      p[0] * q[2] + p[2] * q[3],
      p[1] * q[2] + p[3] * q[3],
      p[0] * q[4] + p[2] * q[5] + p[4],
      p[1] * q[4] + p[3] * q[5] + p[5],
    ];

Offset _app(List<double> m, Offset p) => Offset(m[0] * p.dx + m[2] * p.dy + m[4], m[1] * p.dx + m[3] * p.dy + m[5]);

/// Triangoli del campo con tre specchi: (trasformazione, numero di riflessioni).
List<(List<double>, int)> _tessereTriangolo() {
  final gens = [_rifletti(_triA, _triB), _rifletti(_triB, _triC), _rifletti(_triC, _triA)];
  const id = [1.0, 0.0, 0.0, 1.0, 0.0, 0.0];
  String k(List<double> m) {
    final p = _app(m, _triCentro);
    return '${(p.dx * 1000).round()},${(p.dy * 1000).round()}';
  }

  final out = <(List<double>, int)>[(id, 0)];
  final seen = {k(id)};
  var i = 0;
  while (i < out.length && out.length < 400) {
    final (m, depth) = out[i++];
    for (final g in gens) {
      final n = _mul(m, g);
      if (_app(n, _triCentro).distance > 1.25) continue;
      if (seen.add(k(n))) out.add((n, depth + 1));
    }
  }
  return out;
}

/// Disegna il caleidoscopio in un cerchio di centro [center] e raggio [radius].
/// La parte vista dagli specchi viene disegnata una volta in un'immagine (un po'
/// sfocata, come la cella vera) e poi ripetuta dalle riflessioni, che a ogni
/// rimbalzo perdono un po' di luce.
void paintCaleido(Canvas c, Offset center, double radius, ScenaCaleido s,
    {bool contorni = false, double rotazione = 0, double pixelRatio = 1}) {
  final tre = s.specchi == 3;
  final n = s.spicchi;
  final w = 2 * math.pi / n;
  // riquadro della parte di base (coordinate della cella)
  Rect box;
  if (tre) {
    box = Rect.fromPoints(_triA, _triB).expandToInclude(Rect.fromPoints(_triC, _triC)).inflate(0.02);
  } else {
    var minX = 0.0, maxX = 1.0, minY = 0.0, maxY = 0.0;
    for (var i = 0; i <= 12; i++) {
      final a = w * i / 12;
      minX = math.min(minX, math.cos(a));
      maxY = math.max(maxY, math.sin(a));
    }
    box = Rect.fromLTRB(minX - 0.02, minY - 0.02, maxX + 0.02, maxY + 0.02);
  }
  final scala = radius * pixelRatio;
  final wpx = math.max(1, (box.width * scala).ceil()), hpx = math.max(1, (box.height * scala).ceil());
  final rec = PictureRecorder();
  final pc = Canvas(rec);
  pc.scale(scala);
  pc.translate(-box.left, -box.top);
  if (tre) {
    pc.translate(_triCentro.dx, _triCentro.dy);
    pc.scale(_triScala);
  }
  _cella(pc, s, contorni: contorni, rotazione: rotazione);
  final pic = rec.endRecording();
  final img = pic.toImageSync(wpx, hpx);
  pic.dispose();

  c.save();
  c.translate(center.dx, center.dy);
  c.scale(radius);
  c.rotate(rotazione);
  if (contorni) {
    c.drawCircle(Offset.zero, 1, Paint()..color = const Color(0xFFFFFFFF));
  }
  final ip = Paint()..filterQuality = FilterQuality.medium;
  final src = Rect.fromLTWH(0, 0, wpx.toDouble(), hpx.toDouble());
  final giunture = <(Offset, Offset)>[];
  if (tre) {
    final tri = Path()..addPolygon([_triA, _triB, _triC], true);
    for (final (m, depth) in _tessereTriangolo()) {
      c.save();
      c.transform(Float64List.fromList([m[0], m[1], 0, 0, m[2], m[3], 0, 0, 0, 0, 1, 0, m[4], m[5], 0, 1]));
      c.clipPath(tri);
      c.drawImageRect(img, src, box, ip);
      if (!contorni && depth > 0 && s.stile == StileCaleido.vetri) {
        c.drawPath(tri, Paint()..color = Color.fromRGBO(0, 0, 0, math.min(0.35, 0.03 * depth)));
      }
      c.restore();
      giunture.add((_app(m, _triA), _app(m, _triB)));
      giunture.add((_app(m, _triB), _app(m, _triC)));
      giunture.add((_app(m, _triC), _app(m, _triA)));
    }
  } else {
    final wedge = Path()
      ..moveTo(0, 0)
      ..arcTo(Rect.fromCircle(center: Offset.zero, radius: 1.002), -0.002, w + 0.004, false)
      ..close();
    for (var k = 0; k < n; k++) {
      c.save();
      if (k.isEven) {
        c.rotate(k * w);
      } else {
        c.rotate((k + 1) * w);
        c.scale(1, -1);
      }
      c.clipPath(wedge);
      c.drawImageRect(img, src, box, ip);
      final ordine = math.min(k, n - k);
      if (!contorni && ordine > 0 && s.stile == StileCaleido.vetri) {
        c.drawPath(wedge, Paint()..color = Color.fromRGBO(0, 0, 0, math.min(0.3, 0.035 * ordine)));
      }
      c.restore();
      final a = k * w;
      giunture.add((Offset.zero, Offset(math.cos(a), math.sin(a))));
    }
  }
  if (!contorni && s.stile == StileCaleido.vetri) {
    // giunture degli specchi, appena visibili
    final g = Paint()
      ..strokeWidth = 0.004
      ..color = const Color(0x22000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.003);
    for (final (a, b) in giunture) {
      c.drawLine(a, b, g);
    }
  }
  if (contorni) {
    c.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.008
          ..color = const Color(0xFF111111));
  }
  c.restore();
  img.dispose();
}

/// Punto dello schermo riportato nella parte di base (coordinate della cella).
Offset piegaNelloSpicchio(Offset local, int spicchi, {int specchi = 2}) {
  if (specchi == 3) {
    // si riflette il punto dentro il triangolo, poi lo si riporta nella cella
    var p = local;
    final lati = [(_triA, _triB, _triC), (_triB, _triC, _triA), (_triC, _triA, _triB)];
    for (var it = 0; it < 64; it++) {
      var fuori = false;
      for (final (a, b, opp) in lati) {
        final d = b - a;
        final sp = d.dx * (p.dy - a.dy) - d.dy * (p.dx - a.dx);
        final so = d.dx * (opp.dy - a.dy) - d.dy * (opp.dx - a.dx);
        if (sp * so < 0) {
          p = _app(_rifletti(a, b), p);
          fuori = true;
        }
      }
      if (!fuori) break;
    }
    return (p - _triCentro) / _triScala;
  }
  final w = 2 * math.pi / spicchi;
  final d = local.distance;
  var a = math.atan2(local.dy, local.dx) % (2 * w);
  if (a < 0) a += 2 * w;
  if (a > w) a = 2 * w - a;
  return Offset(math.cos(a) * d, math.sin(a) * d);
}

// ---------------------------------------------------------------------------
// Tavolozze

class TavolozzaCaleido {
  final String nome;
  final List<Color> colori;
  const TavolozzaCaleido(this.nome, this.colori);
}

const kTavolozzeCaleido = <TavolozzaCaleido>[
  TavolozzaCaleido('Vetrata', [Color(0xFFB71C1C), Color(0xFF1565C0), Color(0xFFF9A825), Color(0xFF2E7D32), Color(0xFF6A1B9A), Color(0xFFEF6C00)]),
  TavolozzaCaleido('Pietre preziose', [Color(0xFF9B111E), Color(0xFF0F52BA), Color(0xFF50C878), Color(0xFF9966CC), Color(0xFFE0115F), Color(0xFFFFC87C)]),
  TavolozzaCaleido('Tramonto', [Color(0xFFFF6B35), Color(0xFFF7C59F), Color(0xFFEF476F), Color(0xFF9C2C77), Color(0xFFFFD166), Color(0xFF3D1E6D)]),
  TavolozzaCaleido('Mare', [Color(0xFF023E8A), Color(0xFF0096C7), Color(0xFF48CAE4), Color(0xFF90E0EF), Color(0xFF2A9D8F), Color(0xFFE9F5DB)]),
  TavolozzaCaleido('Pastelli', [Color(0xFFFFADAD), Color(0xFFFFD6A5), Color(0xFFFDFFB6), Color(0xFFCAFFBF), Color(0xFF9BF6FF), Color(0xFFBDB2FF)]),
  TavolozzaCaleido('Bosco', [Color(0xFF2D6A4F), Color(0xFF40916C), Color(0xFF95D5B2), Color(0xFF8B5E34), Color(0xFFDDA15E), Color(0xFF606C38)]),
  TavolozzaCaleido('Arcobaleno', [Color(0xFFE53935), Color(0xFFFB8C00), Color(0xFFFDD835), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFF8E24AA)]),
  TavolozzaCaleido('Autunno', [Color(0xFF9C2706), Color(0xFFD95D39), Color(0xFFF0A202), Color(0xFF7A4419), Color(0xFFC8553D), Color(0xFF588B8B)]),
  TavolozzaCaleido('Ghiaccio', [Color(0xFFE0FBFC), Color(0xFFC2DFE3), Color(0xFF9DB4C0), Color(0xFF5C6B73), Color(0xFF7FC8F8), Color(0xFFB8B8FF)]),
  TavolozzaCaleido('Fuoco', [Color(0xFFFFBA08), Color(0xFFFAA307), Color(0xFFF48C06), Color(0xFFE85D04), Color(0xFFD00000), Color(0xFF6A040F)]),
  TavolozzaCaleido('Lavanda', [Color(0xFF7B2CBF), Color(0xFF9D4EDD), Color(0xFFC77DFF), Color(0xFFE0AAFF), Color(0xFF5A189A), Color(0xFFFFC8DD)]),
  TavolozzaCaleido('Oro e blu', [Color(0xFF0B1D51), Color(0xFF1D3F8F), Color(0xFFD4AF37), Color(0xFFF5E6A8), Color(0xFF8C6D1F), Color(0xFF4A6FD3)]),
];

// ---------------------------------------------------------------------------
// Armonie di colore

enum Armonia {
  complementari('Complementari'),
  divise('Complementari divise'),
  triade('Triade'),
  tetrade('Tetrade'),
  analoghi('Analoghi'),
  monocromatica('Monocromatica');

  final String label;
  const Armonia(this.label);
}

List<Color> armonia(Color base, Armonia tipo) {
  final h = HSLColor.fromColor(base);
  Color hue(double dh, [double dl = 0, double ds = 0]) => h
      .withHue((h.hue + dh) % 360)
      .withLightness((h.lightness + dl).clamp(0.12, 0.9))
      .withSaturation((h.saturation + ds).clamp(0.15, 1.0))
      .toColor();
  return switch (tipo) {
    Armonia.complementari => [hue(0), hue(0, 0.2), hue(0, -0.18), hue(180), hue(180, 0.2), hue(180, -0.18)],
    Armonia.divise => [hue(0), hue(0, 0.2), hue(150), hue(150, 0.15), hue(210), hue(210, -0.15)],
    Armonia.triade => [hue(0), hue(120), hue(240), hue(0, 0.22), hue(120, -0.18), hue(240, 0.2)],
    Armonia.tetrade => [hue(0), hue(90), hue(180), hue(270), hue(0, 0.22), hue(180, -0.18)],
    Armonia.analoghi => [hue(-40), hue(-20), hue(0), hue(20), hue(40), hue(0, 0.25)],
    Armonia.monocromatica => [hue(0, -0.3), hue(0, -0.18), hue(0, -0.06), hue(0, 0.08), hue(0, 0.2, -0.1), hue(0, 0.32, -0.2)],
  };
}

/// Colori principali di un'immagine (k-medie sui pixel, dati RGBA).
List<Color> coloriDominanti(List<int> rgba, {int k = 6}) {
  final px = <List<double>>[];
  for (var i = 0; i + 3 < rgba.length; i += 4) {
    if (rgba[i + 3] < 128) continue;
    px.add([rgba[i].toDouble(), rgba[i + 1].toDouble(), rgba[i + 2].toDouble()]);
  }
  if (px.isEmpty) return const [];
  // centri iniziali: i pixel più lontani tra loro
  final centri = <List<double>>[px[px.length ~/ 2]];
  double dist(List<double> a, List<double> b) =>
      (a[0] - b[0]) * (a[0] - b[0]) + (a[1] - b[1]) * (a[1] - b[1]) + (a[2] - b[2]) * (a[2] - b[2]);
  while (centri.length < k) {
    var best = px.first;
    var bd = -1.0;
    for (var i = 0; i < px.length; i += 3) {
      final d = centri.map((c) => dist(c, px[i])).reduce(math.min);
      if (d > bd) {
        bd = d;
        best = px[i];
      }
    }
    centri.add(List.of(best));
  }
  final conta = List.filled(k, 0);
  for (var it = 0; it < 10; it++) {
    final somma = List.generate(k, (_) => [0.0, 0.0, 0.0]);
    conta.fillRange(0, k, 0);
    for (final p in px) {
      var bi = 0;
      var bd = double.infinity;
      for (var j = 0; j < k; j++) {
        final d = dist(p, centri[j]);
        if (d < bd) {
          bd = d;
          bi = j;
        }
      }
      somma[bi][0] += p[0];
      somma[bi][1] += p[1];
      somma[bi][2] += p[2];
      conta[bi]++;
    }
    for (var j = 0; j < k; j++) {
      if (conta[j] > 0) centri[j] = [somma[j][0] / conta[j], somma[j][1] / conta[j], somma[j][2] / conta[j]];
    }
  }
  final out = [
    for (var j = 0; j < k; j++)
      if (conta[j] > 0) Color.fromARGB(255, centri[j][0].round(), centri[j][1].round(), centri[j][2].round()),
  ];
  out.sort((a, b) => HSLColor.fromColor(a).hue.compareTo(HSLColor.fromColor(b).hue));
  return out;
}
