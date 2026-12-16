import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui';

import 'stroke.dart';
import 'textures.dart';

/// Regolazioni del colore di un livello (matrice di colore 5×4, come ColorFilter.matrix).
class Regolazioni {
  double luminosita = 0; // -1..1
  double contrasto = 0; // -1..1
  double saturazione = 0; // -1..1 (-1 = grigi)
  double tonalita = 0; // gradi -180..180
  double temperatura = 0; // -1 freddo .. 1 caldo
  bool biancoNero = false, seppia = false, inverti = false;

  bool get neutra =>
      luminosita == 0 && contrasto == 0 && saturazione == 0 && tonalita == 0 && temperatura == 0 && !biancoNero && !seppia && !inverti;

  void azzera() {
    luminosita = contrasto = saturazione = tonalita = temperatura = 0;
    biancoNero = seppia = inverti = false;
  }

  static List<double> _id() => [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];

  /// b dopo a (prima si applica a, poi b).
  static List<double> _mul(List<double> b, List<double> a) {
    final out = List<double>.filled(20, 0);
    for (var r = 0; r < 4; r++) {
      for (var c = 0; c < 5; c++) {
        var v = c == 4 ? b[r * 5 + 4] : 0.0;
        for (var k = 0; k < 4; k++) {
          v += b[r * 5 + k] * a[k * 5 + c];
        }
        out[r * 5 + c] = v;
      }
    }
    return out;
  }

  List<double> get matrice {
    var m = _id();
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    if (inverti) m = _mul([-1, 0, 0, 0, 255, 0, -1, 0, 0, 255, 0, 0, -1, 0, 255, 0, 0, 0, 1, 0], m);
    if (luminosita != 0) {
      final o = luminosita * 255 * 0.6;
      m = _mul([1, 0, 0, 0, o, 0, 1, 0, 0, o, 0, 0, 1, 0, o, 0, 0, 0, 1, 0], m);
    }
    if (contrasto != 0) {
      final c = contrasto >= 0 ? 1 + contrasto * 2 : 1 + contrasto;
      final o = 128 * (1 - c);
      m = _mul([c, 0, 0, 0, o, 0, c, 0, 0, o, 0, 0, c, 0, o, 0, 0, 0, 1, 0], m);
    }
    if (temperatura != 0) {
      final t = temperatura * 40;
      m = _mul([1, 0, 0, 0, t, 0, 1, 0, 0, t * 0.3, 0, 0, 1, 0, -t, 0, 0, 0, 1, 0], m);
    }
    final sat = biancoNero || seppia ? 0.0 : 1 + saturazione;
    if (sat != 1) {
      final s = sat;
      m = _mul([
        lr * (1 - s) + s, lg * (1 - s), lb * (1 - s), 0, 0, //
        lr * (1 - s), lg * (1 - s) + s, lb * (1 - s), 0, 0, //
        lr * (1 - s), lg * (1 - s), lb * (1 - s) + s, 0, 0, //
        0, 0, 0, 1, 0,
      ], m);
    }
    if (seppia) {
      m = _mul([1.07, 0, 0, 0, 12, 0, 0.96, 0, 0, 2, 0, 0, 0.78, 0, -6, 0, 0, 0, 1, 0], m);
    }
    if (tonalita != 0 && !biancoNero && !seppia) {
      final a = tonalita * math.pi / 180;
      final co = math.cos(a), si = math.sin(a);
      m = _mul([
        lr + co * (1 - lr) + si * (-lr), lg + co * (-lg) + si * (-lg), lb + co * (-lb) + si * (1 - lb), 0, 0, //
        lr + co * (-lr) + si * 0.143, lg + co * (1 - lg) + si * 0.140, lb + co * (-lb) + si * (-0.283), 0, 0, //
        lr + co * (-lr) + si * (-(1 - lr)), lg + co * (-lg) + si * lg, lb + co * (1 - lb) + si * lb, 0, 0, //
        0, 0, 0, 1, 0,
      ], m);
    }
    return m;
  }

  ColorFilter get filtro => ColorFilter.matrix(matrice);
}

/// Applica una matrice di colore all'immagine del livello (operazione annullabile).
class AdjustOp extends PaintOp {
  final ui.Image sorgente;
  final List<double> matrice;
  bool _disposed = false;
  AdjustOp(this.sorgente, this.matrice);

  @override
  Future<void> get ready => Future<void>.value();

  @override
  bool get isNoop => false;

  @override
  void paint(Canvas c, BrushTextures tex) {
    if (_disposed) return;
    c.drawPaint(Paint()..blendMode = BlendMode.clear);
    c.drawImage(sorgente, Offset.zero, Paint()..colorFilter = ColorFilter.matrix(matrice));
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    sorgente.dispose();
  }
}
