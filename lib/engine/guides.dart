import 'dart:math' as math;
import 'dart:ui';

/// Guide sul foglio: griglia, isometrica, prospettiva a 1, 2 o 3 punti di fuga.
enum TipoGuida {
  nessuna('Nessuna'),
  griglia('Griglia'),
  isometrica('Isometrica'),
  uno('Prospettiva a 1 punto'),
  due('Prospettiva a 2 punti'),
  tre('Prospettiva a 3 punti');

  final String label;
  const TipoGuida(this.label);
  bool get prospettiva => this == uno || this == due || this == tre;
}

class Guide {
  TipoGuida tipo = TipoGuida.nessuna;
  double passo = 120; // griglia, in pixel del foglio
  int raggi = 24; // linee per punto di fuga
  bool aggancio = true;
  double opacita = 0.55;
  List<Offset> punti = []; // punti di fuga (coordinate del foglio)

  void imposta(TipoGuida t, Size foglio) {
    tipo = t;
    final w = foglio.width, h = foglio.height;
    final oriz = h * 0.42;
    punti = switch (t) {
      TipoGuida.uno => [Offset(w / 2, oriz)],
      TipoGuida.due => [Offset(w * 0.04, oriz), Offset(w * 0.96, oriz)],
      TipoGuida.tre => [Offset(w * 0.04, oriz), Offset(w * 0.96, oriz), Offset(w / 2, h * 1.35)],
      _ => [],
    };
  }

  Map<String, dynamic> toJson() => {
        'tipo': tipo.name,
        'passo': passo,
        'raggi': raggi,
        'aggancio': aggancio,
        'opacita': opacita,
        'punti': [for (final p in punti) [p.dx, p.dy]],
      };

  static Guide fromJson(Map<String, dynamic>? j) {
    final g = Guide();
    if (j == null) return g;
    g.tipo = TipoGuida.values.firstWhere((t) => t.name == j['tipo'], orElse: () => TipoGuida.nessuna);
    g.passo = (j['passo'] as num?)?.toDouble() ?? 120;
    g.raggi = (j['raggi'] as num?)?.toInt() ?? 24;
    g.aggancio = (j['aggancio'] as bool?) ?? true;
    g.opacita = (j['opacita'] as num?)?.toDouble() ?? 0.55;
    g.punti = [
      for (final p in (j['punti'] as List?) ?? const [])
        Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ];
    return g;
  }

  /// Direzioni possibili per un tratto che parte da [a] (vettori unitari).
  List<Offset> direzioni(Offset a) {
    Offset u(double ang) => Offset(math.cos(ang), math.sin(ang));
    switch (tipo) {
      case TipoGuida.nessuna:
        return const [];
      case TipoGuida.griglia:
        return [u(0), u(math.pi / 2)];
      case TipoGuida.isometrica:
        return [u(math.pi / 6), u(5 * math.pi / 6), u(math.pi / 2)];
      case TipoGuida.uno:
      case TipoGuida.due:
      case TipoGuida.tre:
        final out = <Offset>[];
        for (final p in punti) {
          final v = p - a;
          if (v.distance > 1) out.add(v / v.distance);
        }
        // linee verticali (1 e 2 punti) e orizzontali (1 punto)
        if (tipo != TipoGuida.tre) out.add(u(math.pi / 2));
        if (tipo == TipoGuida.uno) out.add(u(0));
        return out;
    }
  }

  /// Direzione più vicina al movimento [mov] (si confronta anche il verso opposto).
  Offset? migliore(Offset a, Offset mov) {
    final dirs = direzioni(a);
    if (dirs.isEmpty || mov.distance < 1e-6) return null;
    final m = mov / mov.distance;
    Offset? best;
    var bd = -1.0;
    for (final d in dirs) {
      final c = (d.dx * m.dx + d.dy * m.dy).abs();
      if (c > bd) {
        bd = c;
        best = d;
      }
    }
    return best;
  }

  /// Disegna le guide (nel riferimento del foglio).
  void disegna(Canvas c, Rect foglio, double scala, Color colore) {
    if (tipo == TipoGuida.nessuna) return;
    final p = Paint()
      ..strokeWidth = 1.2 / scala
      ..color = colore.withValues(alpha: opacita);
    final forte = Paint()
      ..strokeWidth = 2 / scala
      ..color = colore.withValues(alpha: math.min(1, opacita + 0.2));
    c.save();
    c.clipRect(foglio);
    switch (tipo) {
      case TipoGuida.griglia:
        for (var x = foglio.left; x <= foglio.right; x += passo) {
          c.drawLine(Offset(x, foglio.top), Offset(x, foglio.bottom), p);
        }
        for (var y = foglio.top; y <= foglio.bottom; y += passo) {
          c.drawLine(Offset(foglio.left, y), Offset(foglio.right, y), p);
        }
      case TipoGuida.isometrica:
        final t = math.tan(math.pi / 6);
        final span = foglio.width * t;
        for (var y = foglio.top - span; y <= foglio.bottom + span; y += passo) {
          c.drawLine(Offset(foglio.left, y), Offset(foglio.right, y + span), p);
          c.drawLine(Offset(foglio.left, y + span), Offset(foglio.right, y), p);
        }
        for (var x = foglio.left; x <= foglio.right; x += passo / t / 2) {
          c.drawLine(Offset(x, foglio.top), Offset(x, foglio.bottom), p);
        }
      default:
        final big = foglio.longestSide * 4;
        for (final v in punti) {
          for (var i = 0; i < raggi; i++) {
            final a = i * 2 * math.pi / raggi;
            c.drawLine(v, v + Offset(math.cos(a), math.sin(a)) * big, p);
          }
        }
        if (punti.length >= 2) {
          // orizzonte per i primi due punti
          final a = punti[0], b = punti[1];
          final d = (b - a) / math.max(1, (b - a).distance);
          c.drawLine(a - d * big, a + d * big, forte);
        } else if (punti.length == 1) {
          c.drawLine(Offset(foglio.left - big, punti[0].dy), Offset(foglio.right + big, punti[0].dy), forte);
        }
        if (tipo != TipoGuida.tre) {
          for (var x = foglio.left; x <= foglio.right; x += passo) {
            c.drawLine(Offset(x, foglio.top), Offset(x, foglio.bottom), p..color = colore.withValues(alpha: opacita * 0.5));
          }
        }
    }
    c.restore();
  }
}
