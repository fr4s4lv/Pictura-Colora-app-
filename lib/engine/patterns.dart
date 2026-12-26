import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show BlendMode, BlurStyle, Canvas, Color, MaskFilter, Offset, Paint, Path, PaintingStyle, Radius, Rect, StrokeCap;

import 'package:flutter/foundation.dart';

import 'util.dart';

part 'patterns_extra.dart';
part 'patterns_ricchi.dart';
part 'patterns_allegri.dart';

/// Motivi (pattern) per il secchiello e per i pennelli.
///
/// Ogni motivo è una mattonella in scala di grigi che si ripete senza giunture:
/// il bianco prende il colore scelto, il nero il «secondo colore». I motivi da foto
/// invece mantengono i propri colori.

const int kPatternTile = 256;

enum PatternFamily { allegri, colorati, natale, damascati, tessuti, tirolesi, frutta, geometrici, naturali, materiali, decorativi, personali }

extension PatternFamilyInfo on PatternFamily {
  String get label => switch (this) {
        PatternFamily.allegri => 'Allegri: animali, feste e forme',
        PatternFamily.colorati => 'Colorati e glitter',
        PatternFamily.natale => 'Natale',
        PatternFamily.damascati => 'Damascati e ornamenti',
        PatternFamily.tessuti => 'Scozzesi, tweed e tessuti',
        PatternFamily.tirolesi => 'Tirolesi e folk',
        PatternFamily.frutta => 'Frutta, foglie e animalier',
        PatternFamily.geometrici => 'Geometrici',
        PatternFamily.naturali => 'Naturali',
        PatternFamily.materiali => 'Tessuti e materiali',
        PatternFamily.decorativi => 'Decorativi',
        PatternFamily.personali => 'Da foto',
      };
}

/// Come scegliere il secondo colore.
enum PatternSecond { auto, chiaro, scuro, bianco, trasparente }

extension PatternSecondInfo on PatternSecond {
  String get label => switch (this) {
        PatternSecond.auto => 'Automatico',
        PatternSecond.chiaro => 'Più chiaro',
        PatternSecond.scuro => 'Più scuro',
        PatternSecond.bianco => 'Bianco',
        PatternSecond.trasparente => 'Trasparente',
      };
}

typedef _TileDraw = void Function(Canvas c, double t, Paint ink);

/// Motivo a più colori: [main] è il colore scelto, la mattonella è larga [w] e alta [h].
typedef _MultiDraw = void Function(Canvas c, double w, double h, Color main);

class PatternDef {
  final String id;
  final String name;
  final PatternFamily family;

  /// Lato della mattonella sul foglio, in pixel del disegno, a scala 1.
  final double size;

  /// Secondo colore usato in automatico.
  final PatternSecond second;
  final _TileDraw? _draw;

  /// Indice del generatore a pixel (motivi naturali), -1 se vettoriale.
  final int noise;

  /// Motivo da foto: file sul dispositivo (colori propri).
  final String? file;

  /// Motivo a più colori, generato per ogni colore scelto.
  final _MultiDraw? multi;

  /// Altezza della mattonella rispetto alla larghezza.
  final double aspect;

  /// Larghezza in pixel della mattonella (più grande per i motivi ricchi di dettagli).
  final int res;

  const PatternDef(this.id, this.name, this.family, this._draw,
      {this.size = 96,
      this.second = PatternSecond.chiaro,
      this.noise = -1,
      this.file,
      this.multi,
      this.aspect = 1,
      this.res = kPatternTile});

  bool get colored => file != null || multi != null;

  /// Senza scelta, i motivi a più colori e quelli da foto si mostrano con i colori originali.
  bool get originaleDiBase => colored;
}

/// Colori originali dei motivi a un colore: (colore del disegno, colore del fondo).
const Map<String, (int, int)> _originaliMono = {
  'righe': (0xFF2B4C7E, 0xFFFFFFFF), 'righe_sottili': (0xFFD1495B, 0xFFFFF4E6),
  'diagonali': (0xFF2E8B74, 0xFFE8F6F1), 'quadretti': (0xFF3D6FB6, 0xFFFFFFFF),
  'scacchi': (0xFF262626, 0xFFFFFFFF), 'pois': (0xFFE63946, 0xFFFFF1E6),
  'puntini': (0xFF264653, 0xFFF4F1DE), 'rombi': (0xFF7B4FA0, 0xFFF1E9F7),
  'zigzag': (0xFFF4A261, 0xFFFFFFFF), 'esagoni': (0xFFE0A526, 0xFFFFF3C4),
  'tratteggio': (0xFF555555, 0xFFFFFFFF), 'onde': (0xFF1D70A2, 0xFFCDE8F6),
  'legno': (0xFFD9A066, 0xFF8B5A2B), 'marmo': (0xFFF4F2EE, 0xFF8A8A8A),
  'pietra': (0xFFBDB6AA, 0xFF6F695F), 'sabbia': (0xFFF0DDB0, 0xFFC09A5F),
  'nuvole': (0xFFFFFFFF, 0xFF6FA8DC), 'acqua': (0xFF9FD8F0, 0xFF1F7FB5),
  'pelliccia': (0xFFD9B48C, 0xFF7A4E2B), 'foglie': (0xFF3E8E41, 0xFFDDF0D2),
  'erba': (0xFF9BD46A, 0xFF3C8D2F), 'squame': (0xFF2A9D8F, 0xFFBDEDE6),
  'mattoni': (0xFFB5523B, 0xFFD8D2C8), 'piastrelle': (0xFF4A90C2, 0xFFFFFFFF),
  'jeans': (0xFF7FA1C9, 0xFF2F4F7F), 'maglia': (0xFFB23A48, 0xFFE58C96),
  'tartan': (0xFF1F5E3B, 0xFFB8D8BE), 'juta': (0xFFD3BC8D, 0xFF8C6A3E),
  'kraft': (0xFFCDA678, 0xFF9C7246), 'stelle': (0xFFF2C14E, 0xFF2B2D6E),
  'cuori': (0xFFE63973, 0xFFFFE3EC), 'fiori': (0xFFE76F51, 0xFFFFF3E0),
  'stelle_semplici': (0xFFFFC94D, 0xFF5B3FA6), 'cuoricini': (0xFFFF6FA5, 0xFFFFFFFF),
  'fiorellini': (0xFF6FB043, 0xFFFFFDF2), 'maiolica': (0xFF1F5FA8, 0xFFF7F3E8),
  'spirali': (0xFF8E44AD, 0xFFF3E5F5), 'triangoli': (0xFF00897B, 0xFFE0F2F1),
};

/// Colore con cui i motivi a più colori mostrano il loro aspetto originale.
const Map<String, int> _originaliMulti = {
  'glitter': 0xFF8E5CD9, 'glitter_arcobaleno': 0xFF8E5CD9, 'coriandoli': 0xFFE84A7F,
  'cielo_stellato': 0xFF1A237E, 'prato': 0xFF7CC36A, 'cuori_colorati': 0xFFE84A7F,
  'pois_colorati': 0xFF4FC3F7, 'mosaico': 0xFF26A69A, 'sirena': 0xFF26C6DA,
  'stelle_colorate': 0xFF7E57C2, 'stelle_oro': 0xFF3949AB, 'stelline': 0xFF5C6BC0,
  'cuori_grandi': 0xFFEC407A, 'cuori_pastello': 0xFFF48FB1, 'margherite': 0xFF8BC34A,
  'rose': 0xFFE57373, 'ciliegio': 0xFFF48FB1, 'fiori_misti': 0xFFFFB74D,
  'fiocchi': 0xFF5C8FD6, 'abeti': 0xFFB71C1C, 'bastoncini': 0xFFE53935,
  'palline': 0xFF1B5E20, 'agrifoglio': 0xFFC62828, 'zenzero': 0xFFC62828,
  'regali': 0xFFC62828, 'stelle_natale': 0xFF1B5E20, 'damasco': 0xFF7B1E3A,
  'damasco_scuro': 0xFF1F3A5F, 'damasco_oro': 0xFF2A3F6B, 'broccato': 0xFF6A1B3A,
  'cachemire': 0xFF8E2C2C, 'azulejos': 0xFF1565C0, 'marocchino': 0xFF00796B,
  'art_deco': 0xFF1F4E5F, 'ikat': 0xFF8E3B46, 'patchwork': 0xFFC0392B,
  'terrazzo': 0xFFE57373, 'scozzese': 0xFF1F4E79, 'buffalo': 0xFFC62828,
  'vichy': 0xFFE53935, 'pied_de_poule': 0xFF333333, 'galles': 0xFF1F4E79,
  'tweed': 0xFF7B6B52, 'spina_pesce': 0xFF6B6B6B, 'harris': 0xFF6D4C41,
  'argyle_colorato': 0xFF3949AB, 'nordico': 0xFFB71C1C, 'stelle_alpine': 0xFF2E7D32,
  'cuori_tirolesi': 0xFFC62828, 'nastro_tirolese': 0xFF1F4E79, 'bavarese': 0xFF1E88E5,
  'punto_croce': 0xFFC62828, 'genziane': 0xFF3F51B5, 'limoni': 0xFF26A69A,
  'ciliegie': 0xFFE53935, 'fragole': 0xFFFFCA28, 'tropicale': 0xFF184D3B,
  'fogliame_barocco': 0xFF5D1F2E, 'damasco_perle': 0xFF9575CD, 'damasco_rete': 0xFF4DB6AC,
  'cuori_ricamati': 0xFFC62828, 'patchwork_tirolese': 0xFFC62828,
  'natale_acquerello': 0xFFC62828, 'renne': 0xFFC62828, 'bosco_natale': 0xFF1A3A5F,
};

/// Motivi a più colori che non dipendono dal colore scelto: «col mio colore» li tinge.
const Set<String> _fissi = {
  'arcobaleno', 'righe_arcobaleno', 'onde_arcobaleno', 'oro', 'argento', 'tartan_natale',
  'royal_stewart', 'black_watch', 'macleod', 'leopardo', 'zebra', 'stelle_losanghe',
};

// ---------------------------------------------------------------- disegno

/// Disegna [f] ripetuto ai bordi, così la mattonella si ripete senza giunture.
void _wrap(Canvas c, double t, void Function(double dx, double dy) f) {
  for (final dx in [-t, 0.0, t]) {
    for (final dy in [-t, 0.0, t]) {
      c.save();
      c.translate(dx, dy);
      f(dx, dy);
      c.restore();
    }
  }
}

Paint _stroke(Paint ink, double w) => Paint()
  ..color = ink.color
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..isAntiAlias = true;

Path _star(Offset o, double r1, double r2, int n, double rot) {
  final p = Path();
  for (var i = 0; i < n * 2; i++) {
    final r = i.isEven ? r1 : r2;
    final a = rot + i * math.pi / n;
    final q = o + Offset(math.cos(a), math.sin(a)) * r;
    i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
  }
  return p..close();
}

Path _heart(Offset o, double s) {
  return Path()
    ..moveTo(o.dx, o.dy + s * 0.35)
    ..cubicTo(o.dx - s * 0.9, o.dy - s * 0.25, o.dx - s * 0.45, o.dy - s * 0.95, o.dx, o.dy - s * 0.45)
    ..cubicTo(o.dx + s * 0.45, o.dy - s * 0.95, o.dx + s * 0.9, o.dy - s * 0.25, o.dx, o.dy + s * 0.35)
    ..close();
}

Path _leafPath(Offset a, Offset b, double w) {
  final m = Offset.lerp(a, b, 0.5)!;
  final d = b - a;
  final n = Offset(-d.dy, d.dx) / d.distance * w;
  return Path()
    ..moveTo(a.dx, a.dy)
    ..quadraticBezierTo(m.dx + n.dx, m.dy + n.dy, b.dx, b.dy)
    ..quadraticBezierTo(m.dx - n.dx, m.dy - n.dy, a.dx, a.dy)
    ..close();
}

final List<PatternDef> kBuiltInPatterns = [
  ...kColorPatterns,
  ...kMorePatterns,
  ...kExtraPatterns,
  ...kRichPatterns,
  ...kAllegriPatterns,
  // ------------------------------------------------------------ geometrici
  PatternDef('righe', 'Righe', PatternFamily.geometrici, (c, t, ink) {
    c.drawRect(Rect.fromLTWH(0, 0, t, t / 2), ink);
  }, size: 48),
  PatternDef('righe_sottili', 'Righine', PatternFamily.geometrici, (c, t, ink) {
    for (var i = 0; i < 4; i++) {
      c.drawRect(Rect.fromLTWH(0, i * t / 4, t, t / 16), ink);
    }
  }, size: 64),
  PatternDef('diagonali', 'Diagonali', PatternFamily.geometrici, (c, t, ink) {
    final p = _stroke(ink, t / 8);
    _wrap(c, t, (dx, dy) {
      c.drawLine(Offset(0, t), Offset(t, 0), p);
      c.drawLine(Offset(-t / 2, t / 2), Offset(t / 2, -t / 2), p);
      c.drawLine(Offset(t / 2, t * 1.5), Offset(t * 1.5, t / 2), p);
    });
  }, size: 48),
  PatternDef('quadretti', 'Quadretti', PatternFamily.geometrici, (c, t, ink) {
    final half = Paint()..color = ink.color.withAlpha(140);
    c.drawRect(Rect.fromLTWH(0, 0, t / 2, t), half);
    c.drawRect(Rect.fromLTWH(0, 0, t, t / 2), half);
    c.drawRect(Rect.fromLTWH(0, 0, t / 2, t / 2), ink);
  }, size: 56),
  PatternDef('scacchi', 'Scacchi', PatternFamily.geometrici, (c, t, ink) {
    c.drawRect(Rect.fromLTWH(0, 0, t / 2, t / 2), ink);
    c.drawRect(Rect.fromLTWH(t / 2, t / 2, t / 2, t / 2), ink);
  }, size: 64),
  PatternDef('pois', 'Pois', PatternFamily.geometrici, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      c.drawCircle(Offset(t / 4, t / 4), t / 7, ink);
      c.drawCircle(Offset(t * 3 / 4, t * 3 / 4), t / 7, ink);
    });
  }, size: 64),
  PatternDef('puntini', 'Puntini', PatternFamily.geometrici, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      for (var i = 0; i < 4; i++) {
        for (var j = 0; j < 4; j++) {
          c.drawCircle(Offset((i + 0.5) * t / 4 + (j.isOdd ? t / 8 : 0), (j + 0.5) * t / 4), t / 22, ink);
        }
      }
    });
  }, size: 64),
  PatternDef('rombi', 'Rombi', PatternFamily.geometrici, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      c.drawPath(
          Path()
            ..moveTo(t / 2, 0)
            ..lineTo(t, t / 2)
            ..lineTo(t / 2, t)
            ..lineTo(0, t / 2)
            ..close(),
          ink);
    });
    final l = _stroke(Paint()..color = const Color(0xFF000000), t / 40);
    c.drawLine(Offset.zero, Offset(t, t), l);
    c.drawLine(Offset(t, 0), Offset(0, t), l);
  }, size: 80),
  PatternDef('zigzag', 'Zig-zag', PatternFamily.geometrici, (c, t, ink) {
    final p = _stroke(ink, t / 7)..strokeJoin = ui.StrokeJoin.miter;
    for (final y in [t / 4, t * 3 / 4]) {
      _wrap(c, t, (dx, dy) {
        c.drawPath(
            Path()
              ..moveTo(-t / 2, y + t / 8)
              ..lineTo(0, y - t / 8)
              ..lineTo(t / 2, y + t / 8)
              ..lineTo(t, y - t / 8)
              ..lineTo(t * 1.5, y + t / 8),
            p);
      });
    }
  }, size: 64),
  PatternDef('esagoni', 'Nido d\'ape', PatternFamily.geometrici, (c, t, ink) {
    // Esagoni regolari: la mattonella è larga 3 raggi e alta √3 raggi.
    final r = t / 3, h = r * math.sqrt(3);
    final p = _stroke(ink, t / 26)..strokeJoin = ui.StrokeJoin.round;
    Path hex(Offset o) {
      final path = Path();
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        final q = o + Offset(math.cos(a), math.sin(a)) * r;
        i == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
      }
      return path..close();
    }

    for (final o in [Offset.zero, Offset(1.5 * r, h / 2), Offset(t, 0), Offset(0, h), Offset(t, h), Offset(1.5 * r, -h / 2), Offset(1.5 * r, h * 1.5)]) {
      c.drawPath(hex(o), p);
    }
  }, size: 72, aspect: 0.57735),
  PatternDef('tratteggio', 'Tratteggio', PatternFamily.geometrici, (c, t, ink) {
    final p = _stroke(ink, t / 18);
    _wrap(c, t, (dx, dy) {
      for (var i = -1; i <= 1; i++) {
        c.drawLine(Offset(i * t / 2, t), Offset(i * t / 2 + t, 0), p);
        c.drawLine(Offset(i * t / 2, 0), Offset(i * t / 2 + t, t), p);
      }
    });
  }, size: 40),
  PatternDef('onde', 'Onde', PatternFamily.geometrici, (c, t, ink) {
    final p = _stroke(ink, t / 10);
    for (final y in [t / 4, t * 3 / 4]) {
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= t; x += 2) {
        path.lineTo(x, y + math.sin(x / t * 2 * math.pi) * t / 10);
      }
      c.drawPath(path, p);
    }
  }, size: 64),

  // -------------------------------------------------------------- naturali
  PatternDef('legno', 'Legno', PatternFamily.naturali, null, noise: 0, size: 220, second: PatternSecond.scuro),
  PatternDef('marmo', 'Marmo', PatternFamily.naturali, null, noise: 1, size: 260, second: PatternSecond.scuro),
  PatternDef('pietra', 'Pietra', PatternFamily.naturali, null, noise: 2, size: 200, second: PatternSecond.scuro),
  PatternDef('sabbia', 'Sabbia', PatternFamily.naturali, null, noise: 3, size: 160, second: PatternSecond.chiaro),
  PatternDef('nuvole', 'Nuvole', PatternFamily.naturali, null, noise: 4, size: 320, second: PatternSecond.chiaro),
  PatternDef('acqua', 'Acqua', PatternFamily.naturali, null, noise: 5, size: 220, second: PatternSecond.chiaro),
  PatternDef('pelliccia', 'Pelliccia', PatternFamily.naturali, null, noise: 6, size: 140, second: PatternSecond.scuro),
  PatternDef('foglie', 'Foglie', PatternFamily.naturali, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      final r2 = math.Random(4);
      for (var i = 0; i < 9; i++) {
        final o = Offset(r2.nextDouble() * t, r2.nextDouble() * t);
        final a = r2.nextDouble() * math.pi * 2;
        final l = t * (0.16 + r2.nextDouble() * 0.08);
        final tip = o + Offset(math.cos(a), math.sin(a)) * l;
        c.drawPath(_leafPath(o, tip, l * 0.35), ink);
        c.drawLine(o, tip, _stroke(Paint()..color = const Color(0xFF000000), t / 120));
      }
    });
  }, size: 140, second: PatternSecond.scuro),
  PatternDef('erba', 'Erba', PatternFamily.naturali, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      final r2 = math.Random(8);
      for (var i = 0; i < 40; i++) {
        final x = r2.nextDouble() * t, y = r2.nextDouble() * t;
        final h = t * (0.12 + r2.nextDouble() * 0.12);
        final bend = (r2.nextDouble() - 0.5) * h * 0.6;
        c.drawPath(
            Path()
              ..moveTo(x - t / 90, y)
              ..quadraticBezierTo(x + bend * 0.5, y - h * 0.6, x + bend, y - h)
              ..quadraticBezierTo(x + bend * 0.5 + t / 90, y - h * 0.6, x + t / 90, y)
              ..close(),
            ink);
      }
    });
  }, size: 120, second: PatternSecond.scuro),
  PatternDef('squame', 'Squame', PatternFamily.naturali, (c, t, ink) {
    final p = _stroke(ink, t / 24);
    final r = t / 4;
    _wrap(c, t, (dx, dy) {
      for (var row = 0; row < 4; row++) {
        for (var col = 0; col < 3; col++) {
          final x = col * t / 2 + (row.isOdd ? t / 4 : 0);
          final y = row * t / 4;
          c.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), 0, math.pi, false, p);
        }
      }
    });
  }, size: 64, second: PatternSecond.chiaro),

  // ------------------------------------------------------------- materiali
  PatternDef('mattoni', 'Mattoni', PatternFamily.materiali, (c, t, ink) {
    c.drawRect(Rect.fromLTWH(0, 0, t, t), ink);
    final m = _stroke(Paint()..color = const Color(0xFF000000), t / 22)..strokeCap = StrokeCap.butt;
    for (final y in [0.0, t / 2, t]) {
      c.drawLine(Offset(0, y), Offset(t, y), m);
    }
    for (final x in [0.0, t]) {
      c.drawLine(Offset(x, 0), Offset(x, t / 2), m);
    }
    c.drawLine(Offset(t / 2, t / 2), Offset(t / 2, t), m);
  }, size: 90, second: PatternSecond.chiaro),
  PatternDef('piastrelle', 'Piastrelle', PatternFamily.materiali, (c, t, ink) {
    c.drawRect(Rect.fromLTWH(0, 0, t, t), ink);
    final m = _stroke(Paint()..color = const Color(0xFF000000), t / 18)..strokeCap = StrokeCap.butt;
    for (final v in [0.0, t / 2, t]) {
      c.drawLine(Offset(0, v), Offset(t, v), m);
      c.drawLine(Offset(v, 0), Offset(v, t), m);
    }
  }, size: 110, second: PatternSecond.bianco),
  PatternDef('jeans', 'Jeans', PatternFamily.materiali, null, noise: 7, size: 90, second: PatternSecond.chiaro),
  PatternDef('maglia', 'Maglia', PatternFamily.materiali, (c, t, ink) {
    for (var col = 0; col < 4; col++) {
      for (var row = 0; row < 4; row++) {
        final x = col * t / 4, y = row * t / 4;
        final w = t / 8;
        c.drawPath(_leafPath(Offset(x + w, y + t / 4), Offset(x + w * 0.2, y), w * 0.45), ink);
        c.drawPath(_leafPath(Offset(x + w, y + t / 4), Offset(x + w * 1.8, y), w * 0.45), ink);
      }
    }
  }, size: 64, second: PatternSecond.scuro),
  PatternDef('tartan', 'Tartan', PatternFamily.materiali, (c, t, ink) {
    Paint a(int al) => Paint()..color = ink.color.withAlpha(al);
    c.drawRect(Rect.fromLTWH(0, t * 0.1, t, t * 0.3), a(110));
    c.drawRect(Rect.fromLTWH(t * 0.1, 0, t * 0.3, t), a(110));
    c.drawRect(Rect.fromLTWH(0, t * 0.62, t, t * 0.06), a(200));
    c.drawRect(Rect.fromLTWH(t * 0.62, 0, t * 0.06, t), a(200));
    c.drawRect(Rect.fromLTWH(0, t * 0.82, t, t * 0.02), a(255));
    c.drawRect(Rect.fromLTWH(t * 0.82, 0, t * 0.02, t), a(255));
    // Trama diagonale del tessuto.
    final d = _stroke(Paint()..color = const Color(0x22FFFFFF), t / 120);
    for (var i = -16; i < 16; i++) {
      c.drawLine(Offset(i * t / 16, t), Offset(i * t / 16 + t, 0), d);
    }
  }, size: 140, second: PatternSecond.chiaro),
  PatternDef('juta', 'Tela di juta', PatternFamily.materiali, (c, t, ink) {
    final r = math.Random(3);
    for (var i = 0; i < 8; i++) {
      for (var j = 0; j < 8; j++) {
        final over = (i + j).isEven;
        final rect = Rect.fromLTWH(i * t / 8 + t / 64, j * t / 8 + t / 64, t / 8 - t / 32, t / 8 - t / 32);
        c.drawRRect(ui.RRect.fromRectAndRadius(rect, ui.Radius.circular(t / 40)), Paint()..color = ink.color.withAlpha(over ? 255 : 170 + r.nextInt(40)));
      }
    }
  }, size: 48, second: PatternSecond.scuro),
  PatternDef('kraft', 'Carta kraft', PatternFamily.materiali, null, noise: 8, size: 200, second: PatternSecond.scuro),

  // ------------------------------------------------------------ decorativi
  PatternDef('stelle', 'Stelle', PatternFamily.decorativi, (c, t, ink) {
    final rnd = math.Random(7);
    final items = [
      for (var i = 0; i < 16; i++)
        (Offset(rnd.nextDouble() * t, rnd.nextDouble() * t), t * (0.035 + rnd.nextDouble() * 0.07), rnd.nextDouble(), 140 + rnd.nextInt(116)),
    ];
    final dots = [for (var i = 0; i < 50; i++) (Offset(rnd.nextDouble() * t, rnd.nextDouble() * t), 1 + rnd.nextDouble() * 2.2)];
    _wrap(c, t, (dx, dy) {
      for (final (o, r, rot, a) in items) {
        c.drawPath(_star(o, r, r * 0.42, 5, -math.pi / 2 + rot), Paint()..color = ink.color.withAlpha(a));
      }
      for (final (o, r) in dots) {
        c.drawCircle(o, r, Paint()..color = ink.color.withAlpha(150));
      }
    });
  }, size: 120),
  PatternDef('cuori', 'Cuori', PatternFamily.decorativi, (c, t, ink) {
    final rnd = math.Random(12);
    final items = [
      // griglia mossa: tanti cuori, ben distribuiti, senza grandi vuoti
      for (var j = 0; j < 5; j++)
        for (var i = 0; i < 5; i++)
          (
            Offset((i + 0.5 + (j.isOdd ? 0.5 : 0) + (rnd.nextDouble() - 0.5) * 0.5) * t / 5,
                (j + 0.5 + (rnd.nextDouble() - 0.5) * 0.5) * t / 5),
            t * (0.045 + rnd.nextDouble() * 0.04),
            (rnd.nextDouble() - 0.5) * 0.9,
            150 + rnd.nextInt(106)
          ),
    ];
    _wrap(c, t, (dx, dy) {
      for (final (o, r, rot, a) in items) {
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(rot);
        c.drawPath(_heart(Offset.zero, r), Paint()..color = ink.color.withAlpha(a));
        c.restore();
      }
    });
  }, size: 120),
  PatternDef('fiori', 'Fiori', PatternFamily.decorativi, (c, t, ink) {
    final rnd = math.Random(5);
    void flower(Offset o, double r, double rot, int a) {
      for (var i = 0; i < 2; i++) {
        final l = Offset(math.cos(rot + 2.2 + i * 1.6), math.sin(rot + 2.2 + i * 1.6)) * r * 2.1;
        c.drawPath(_leafPath(o, o + l, r * 0.5), Paint()..color = ink.color.withAlpha(90));
      }
      for (var i = 0; i < 6; i++) {
        final a2 = rot + i * math.pi / 3;
        final tip = o + Offset(math.cos(a2), math.sin(a2)) * r * 1.4;
        c.drawPath(_leafPath(o, tip, r * 0.55), Paint()..color = ink.color.withAlpha(a));
      }
      c.drawCircle(o, r * 0.38, Paint()..color = ink.color.withAlpha(60));
      c.drawCircle(o, r * 0.22, Paint()..color = ink.color);
    }

    final items = [
      for (var i = 0; i < 9; i++)
        (Offset(rnd.nextDouble() * t, rnd.nextDouble() * t), t * (0.05 + rnd.nextDouble() * 0.05), rnd.nextDouble() * 6, 170 + rnd.nextInt(86)),
    ];
    _wrap(c, t, (dx, dy) {
      for (final (o, r, rot, a) in items) {
        flower(o, r, rot, a);
      }
    });
  }, size: 130),
  // Versioni della prima serie, con fondo bianco.
  PatternDef('stelle_semplici', 'Stelle semplici', PatternFamily.decorativi, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      for (final (p, k) in _griglia3(t)) {
        c.drawPath(_star(p, t / (k ? 9.5 : 12.5), t / (k ? 22 : 29), 5, -math.pi / 2 + (k ? 0 : 0.3)), ink);
      }
    });
  }, size: 80, second: PatternSecond.bianco),
  PatternDef('cuoricini', 'Cuoricini', PatternFamily.decorativi, (c, t, ink) {
    _wrap(c, t, (dx, dy) {
      for (final (p, k) in _griglia3(t)) {
        c.drawPath(_heart(p, t / (k ? 9 : 12)), ink);
      }
    });
  }, size: 80, second: PatternSecond.bianco),
  PatternDef('fiorellini', 'Fiorellini', PatternFamily.decorativi, (c, t, ink) {
    void flower(Offset o, double r) {
      for (var i = 0; i < 5; i++) {
        final a = i * 2 * math.pi / 5;
        c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * r, r * 0.62, ink);
      }
      c.drawCircle(o, r * 0.45, Paint()..color = const Color(0xFF000000));
    }

    _wrap(c, t, (dx, dy) {
      for (final (p, k) in _griglia3(t)) {
        flower(p, t / (k ? 17 : 21));
      }
    });
  }, size: 90, second: PatternSecond.bianco),
  PatternDef('maiolica', 'Maiolica', PatternFamily.decorativi, (c, t, ink) {
    final p = _stroke(ink, t / 30);
    c.drawRect(Rect.fromLTWH(0, 0, t, t), p);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final tip = Offset(t / 2, t / 2) + Offset(math.cos(a), math.sin(a)) * t * 0.36;
      c.drawPath(_leafPath(Offset(t / 2, t / 2), tip, t * 0.11), ink);
      final cor = Offset(i < 2 ? 0 : t, i.isEven ? 0 : t);
      c.drawCircle(cor, t * 0.12, ink);
    }
    c.drawCircle(Offset(t / 2, t / 2), t * 0.06, Paint()..color = const Color(0xFF000000));
  }, size: 120),
  PatternDef('spirali', 'Spirali', PatternFamily.decorativi, (c, t, ink) {
    final p = _stroke(ink, t / 40);
    _wrap(c, t, (dx, dy) {
      for (final o in [Offset(t / 4, t / 4), Offset(t * 3 / 4, t * 3 / 4)]) {
        final path = Path()..moveTo(o.dx, o.dy);
        for (var a = 0.0; a < math.pi * 5; a += 0.15) {
          final r = a / (math.pi * 5) * t / 5;
          path.lineTo(o.dx + math.cos(a) * r, o.dy + math.sin(a) * r);
        }
        c.drawPath(path, p);
      }
    });
  }, size: 80),
  PatternDef('triangoli', 'Triangoli', PatternFamily.decorativi, (c, t, ink) {
    for (var row = 0; row < 2; row++) {
      final y = row * t / 2;
      for (var i = -1; i < 3; i++) {
        final x = i * t / 2 + (row.isOdd ? t / 4 : 0);
        c.drawPath(
            Path()
              ..moveTo(x, y + t / 2)
              ..lineTo(x + t / 4, y)
              ..lineTo(x + t / 2, y + t / 2)
              ..close(),
            ink);
      }
    }
  }, size: 64),
];


// ------------------------------------------------------- motivi a pixel

double _hash(int x, int y, int seed) {
  var h = x * 374761393 + y * 668265263 + seed * 2246822519;
  h = (h ^ (h >> 13)) * 1274126177;
  h = h ^ (h >> 16);
  return (h & 0xffffff) / 0xffffff;
}

/// Rumore liscio che si ripete con periodo [p] (in celle) su una mattonella.
double _vnoise(double x, double y, int p, int seed) {
  final xi = x.floor(), yi = y.floor();
  final fx = x - xi, fy = y - yi;
  double v(int a, int b) => _hash(a % p, b % p, seed);
  final sx = fx * fx * (3 - 2 * fx), sy = fy * fy * (3 - 2 * fy);
  final a = v(xi, yi) + (v(xi + 1, yi) - v(xi, yi)) * sx;
  final b = v(xi, yi + 1) + (v(xi + 1, yi + 1) - v(xi, yi + 1)) * sx;
  return a + (b - a) * sy;
}

/// Rumore frattale ripetibile: [u],[v] in 0..1 sulla mattonella.
double _fbm(double u, double v, int base, int oct, int seed, {int px = 1, int py = 1}) {
  var sum = 0.0, amp = 0.5, norm = 0.0;
  var p = base;
  for (var o = 0; o < oct; o++) {
    sum += amp * _vnoise(u * p * px, v * p * py, p, seed + o * 17);
    norm += amp;
    amp *= 0.5;
    p *= 2;
  }
  return sum / norm;
}

Uint8List _noiseTile(int kind) {
  const t = kPatternTile;
  final out = Uint8List(t * t * 4);
  for (var y = 0; y < t; y++) {
    for (var x = 0; x < t; x++) {
      final u = x / t, v = y / t;
      double l;
      switch (kind) {
        case 0: // legno: venature lunghe e fibre
          final bend = 0.35 * math.sin(u * math.pi * 2 + _fbm(u, v, 2, 3, 3) * 4) + _fbm(u, v, 1, 3, 4) * 0.8;
          final ring = (v * 6 + bend) % 1.0;
          final band = math.pow(ring, 2.5).toDouble();
          final fibre = _hash(x ~/ 28, y, 5) * 0.5 + _hash(x ~/ 9, y, 6) * 0.5;
          l = 0.82 - band * 0.55 - (fibre - 0.5) * 0.22;
          break;
        case 1: // marmo: venature sottili su fondo chiaro
          var turb = 0.0, amp = 0.5;
          for (var o = 0, p = 2; o < 5; o++, p *= 2) {
            turb += amp * (_vnoise(u * p, v * p, p, 11 + o) - 0.5).abs() * 2;
            amp *= 0.5;
          }
          final sv = math.sin((u + v * 2) * math.pi * 2 + turb * 7);
          final vein = math.pow(1 - sv.abs(), 14).toDouble();
          l = 0.95 - vein * 0.8 - (_fbm(u, v, 2, 4, 12) - 0.5) * 0.22;
          break;
        case 2: // pietra
          final n = _fbm(u, v, 4, 5, 21);
          l = (0.35 + (n - 0.5) * 1.6 + _hash(x, y, 7) * 0.18).clamp(0.0, 1.0);
          break;
        case 3: // sabbia
          l = 0.55 + (_fbm(u, v, 4, 3, 31) - 0.5) * 0.5 + (_hash(x, y, 13) - 0.5) * 0.6;
          break;
        case 4: // nuvole
          l = ((_fbm(u, v, 2, 6, 41) - 0.35) * 2.2).clamp(0.0, 1.0);
          break;
        case 5: // acqua: increspature
          final n = _fbm(u, v, 2, 4, 51);
          final s = math.sin((v * 10 + n * 3) * math.pi);
          l = 0.45 + 0.55 * math.pow(s.abs(), 3).toDouble();
          break;
        case 6: // pelliccia: fibre allungate
          final n = _fbm(u, v, 16, 3, 61, py: 1) * 0.6 + _fbm(u, v, 2, 3, 62) * 0.4;
          l = (0.2 + n * 1.0 + (_hash(x, y ~/ 5, 63) - 0.5) * 0.35).clamp(0.0, 1.0);
          break;
        case 7: // jeans: saia diagonale
          final tw = math.sin(((x + y) / t * 48) * math.pi * 2);
          l = 0.6 + tw * 0.18 + (_hash(x, y, 71) - 0.5) * 0.35 + (_fbm(u, v, 4, 3, 72) - 0.5) * 0.4;
          break;
        default: // carta kraft
          l = 0.6 + (_fbm(u, v, 4, 5, 81) - 0.5) * 0.5 + (_hash(x, y ~/ 3, 82) - 0.5) * 0.18;
      }
      final b = (l.clamp(0.0, 1.0) * 255).round();
      final o = (y * t + x) * 4;
      out[o] = b;
      out[o + 1] = b;
      out[o + 2] = b;
      out[o + 3] = 255;
    }
  }
  return out;
}

Map<int, Uint8List> _allNoise(int _) => {for (var k = 0; k <= 8; k++) k: _noiseTile(k)};

// --------------------------------------------------------------- libreria

/// Scelta corrente di motivo.
class PatternSpec {
  final String id;
  final double scale;
  final double angle;
  final PatternSecond second;
  /// null: come scelto per quel motivo nella libreria.
  final bool? originale;
  const PatternSpec(this.id, {this.scale = 1, this.angle = 0, this.second = PatternSecond.auto, this.originale});
}

class PatternLibrary {
  PatternLibrary._();
  static final PatternLibrary instance = PatternLibrary._();

  final Map<String, ui.Image> _tiles = {};
  final List<PatternDef> custom = [];
  Directory? _dir;

  List<PatternDef> get all => [...kBuiltInPatterns, ...custom];

  /// Tutti i motivi con i colori originali (true) o con il colore scelto (false).
  bool originali = true;

  bool originale(String id) => originali;

  /// Mattonelle già colorate (il colore è «cotto» nell'immagine: niente filtri sul pennello,
  /// che su iPad lasciavano sottili righe bianche fra una mattonella e l'altra).
  final Map<String, ui.Image> _cotte = {};

  ui.Image _cuoci(String key, ui.Image img, ui.ColorFilter filtro) {
    final hit = _cotte.remove(key);
    if (hit != null) return _cotte[key] = hit;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()));
    c.drawImage(img, Offset.zero, Paint()..colorFilter = filtro);
    final pic = rec.endRecording();
    final out = pic.toImageSync(img.width, img.height);
    pic.dispose();
    _cotte[key] = out;
    while (_cotte.length > 64) {
      _cotte.remove(_cotte.keys.first);
    }
    return out;
  }

  Color _mainOriginale(PatternDef d) => Color(_originaliMulti[d.id] ??
      _originaliAllegri[d.id] ??
      switch (d.family) {
        PatternFamily.natale || PatternFamily.tirolesi => 0xFFC62828,
        PatternFamily.damascati => 0xFF7B1E3A,
        PatternFamily.tessuti => 0xFF1F4E79,
        PatternFamily.frutta => 0xFF8BC34A,
        _ => 0xFFE84A7F,
      });

  /// Tinge un motivo a più colori con le sfumature di [main] (chiari e scuri restano).
  static ui.ColorFilter _tinta(Color main) {
    final hsl = _hsl(main);
    final scuro = _fromHsl(hsl[0], hsl[1], (hsl[2] - 0.36).clamp(0.05, 0.6), 1);
    final chiaro = _fromHsl(hsl[0], hsl[1], (hsl[2] + 0.36).clamp(0.45, 0.97), 1);
    double ch(double v) => v * 255;
    const wr = 0.2126, wg = 0.7152, wb = 0.0722;
    List<double> riga(double a, double b) {
      final k = b - a;
      return [k * wr, k * wg, k * wb, 0, ch(a)];
    }
    return ui.ColorFilter.matrix([
      ...riga(scuro.r, chiaro.r),
      ...riga(scuro.g, chiaro.g),
      ...riga(scuro.b, chiaro.b),
      0, 0, 0, 1, 0,
    ]);
  }

  PatternDef? def(String id) {
    for (final d in all) {
      if (d.id == id) return d;
    }
    return null;
  }

  ui.Image? tile(String id) => _tiles[id] ?? _lazy(id);

  /// Mattonella di un motivo vettoriale, disegnata la prima volta che serve.
  ui.Image? _lazy(String id) {
    final d = def(id);
    final draw = d?._draw;
    if (d == null || draw == null) return null;
    final th = (kPatternTile * d.aspect).round();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, kPatternTile * 1.0, th * 1.0));
    c.drawRect(Rect.fromLTWH(0, 0, kPatternTile * 1.0, th * 1.0), Paint()..color = const Color(0xFF000000));
    draw(c, kPatternTile.toDouble(), Paint()..color = const Color(0xFFFFFFFF));
    final pic = rec.endRecording();
    final img = pic.toImageSync(kPatternTile, th);
    pic.dispose();
    return _tiles[id] = img;
  }

  bool _avviata = false;

  Future<void> init({Directory? dataDir}) async {
    if (_avviata) return;
    _avviata = true;
    // i motivi naturali (a pixel) si calcolano in sottofondo; quelli vettoriali quando servono
    unawaited(compute(_allNoise, 0).then((raw) async {
      for (final d in kBuiltInPatterns.where((d) => d.noise >= 0)) {
        _tiles[d.id] = await imageFromRgba(raw[d.noise]!, kPatternTile, kPatternTile);
      }
    }));
    if (dataDir != null) {
      _dir = Directory('${dataDir.path}/motivi');
      if (await _dir!.exists()) {
        final files = _dir!.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList()
          ..sort((a, b) => a.path.compareTo(b.path));
        try {
          final nf = File('${_dir!.path}/nomi.json');
          if (await nf.exists()) {
            final j = jsonDecode(await nf.readAsString());
            if (j is Map) _nomi.addAll({for (final e in j.entries) e.key.toString(): e.value.toString()});
          }
        } catch (_) {}
        for (final f in files) {
          try {
            final img = await decodeImageBytes(await f.readAsBytes());
            final id = 'foto_${f.uri.pathSegments.last.replaceAll('.png', '')}';
            custom.add(PatternDef(id, _nomi[id] ?? 'Motivo ${custom.length + 1}', PatternFamily.personali, null,
                size: img.width >= 600 ? 600 : 300, file: f.path));
            _tiles[id] = img;
          } catch (_) {}
        }
        try {
          final of = File('${_dir!.path}/ordine.json');
          if (await of.exists()) {
            final ord = (jsonDecode(await of.readAsString()) as List).map((e) => e.toString()).toList();
            int pos(PatternDef d) {
              final i = ord.indexOf(d.id);
              return i < 0 ? ord.length : i;
            }

            final orig = [...custom];
            custom.sort((a, b) {
              final c = pos(a).compareTo(pos(b));
              return c != 0 ? c : orig.indexOf(a).compareTo(orig.indexOf(b));
            });
          }
        } catch (_) {}
      }
    }
  }

  /// Sposta un motivo da foto di [dir] posti (-1 = prima, +1 = dopo) e salva l'ordine.
  Future<void> sposta(String id, int dir) async {
    final i = custom.indexWhere((e) => e.id == id);
    final j = i + dir;
    if (i < 0 || j < 0 || j >= custom.length) return;
    final d = custom.removeAt(i);
    custom.insert(j, d);
    await _scriviOrdine();
  }

  /// Crea un motivo da una foto: un quadrato centrale ripetuto a specchio
  /// (così si ripete senza giunture).
  Future<PatternDef?> addFromImage(ui.Image src, {bool mirror = true}) async {
    final dir = _dir;
    if (dir == null) return null;
    if (!await dir.exists()) await dir.create(recursive: true);
    final side = math.min(src.width, src.height).toDouble();
    final srcRect = Rect.fromCenter(center: Offset(src.width / 2, src.height / 2), width: side, height: side);
    const half = 256.0;
    final ui.Image img;
    if (!mirror) {
      // La foto è già una mattonella che si ripete: la si tiene intera, solo ridimensionata.
      final k = math.min(1.0, 1024 / math.max(src.width, src.height));
      final tw = (src.width * k).round(), th = (src.height * k).round();
      img = await renderImage(tw, th, (c) {
        c.drawImageRect(src, Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
            Rect.fromLTWH(0, 0, tw.toDouble(), th.toDouble()), Paint()..filterQuality = ui.FilterQuality.high);
      });
    } else {
      img = await renderImage(512, 512, (c) {
      final p = Paint()..filterQuality = ui.FilterQuality.medium;
      for (final fx in [false, true]) {
        for (final fy in [false, true]) {
          c.save();
          c.translate(fx ? half * 2 : 0, fy ? half * 2 : 0);
          c.scale(fx ? -1 : 1, fy ? -1 : 1);
          c.drawImageRect(src, srcRect, const Rect.fromLTWH(0, 0, half, half), p);
          c.restore();
        }
      }
    });
    }
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    if (png == null) return null;
    final name = DateTime.now().millisecondsSinceEpoch.toString();
    final f = File('${dir.path}/$name.png');
    await f.writeAsBytes(png.buffer.asUint8List(), flush: true);
    final d = PatternDef('foto_$name', 'Motivo ${custom.length + 1}', PatternFamily.personali, null,
        size: mirror ? 300 : 600, file: f.path);
    custom.add(d);
    _tiles[d.id] = img;
    final sh = _condivisa;
    if (sh != null) {
      try {
        if (!await sh.exists()) await sh.create(recursive: true);
        await f.copy('${sh.path}/$name.png');
        await _scriviOrdine();
      } catch (_) {}
    }
    return d;
  }

  // --- motivi da foto condivisi nella cartella dei disegni (sottocartella «Motivi»)

  Directory? _condivisa;
  bool _sincronizzando = false;

  String _nomeFile(String id) => '${id.replaceFirst('foto_', '')}.png';

  Future<Map<String, String>> _leggiMappa(File f) async {
    try {
      if (await f.exists()) {
        final j = jsonDecode(await f.readAsString());
        if (j is Map) return {for (final e in j.entries) e.key.toString(): e.value.toString()};
      }
    } catch (_) {}
    return {};
  }

  Future<List<String>> _leggiLista(File f) async {
    try {
      if (await f.exists()) return (jsonDecode(await f.readAsString()) as List).map((e) => e.toString()).toList();
    } catch (_) {}
    return [];
  }

  Future<void> _scriviOrdine() async {
    final j = jsonEncode([for (final e in custom) e.id]);
    for (final d in [_dir, _condivisa]) {
      if (d == null) continue;
      try {
        if (await d.exists()) await File('${d.path}/ordine.json').writeAsString(j, flush: true);
      } catch (_) {}
    }
  }

  Future<void> _scriviNomi() async {
    for (final d in [_dir, _condivisa]) {
      if (d == null) continue;
      try {
        if (await d.exists()) await File('${d.path}/nomi.json').writeAsString(jsonEncode(_nomi), flush: true);
      } catch (_) {}
    }
  }

  /// Mette in comune i motivi da foto con la cartella dei disegni [radice]:
  /// quelli che mancano là vi si copiano, quelli che mancano qui si prendono;
  /// nomi, ordine ed eliminazioni fatti su un dispositivo valgono anche sugli altri.
  /// Restituisce true se è cambiato qualcosa nei motivi di questo dispositivo.
  Future<bool> sincronizza(Directory radice) async {
    final locale = _dir;
    if (locale == null || _sincronizzando) return false;
    _sincronizzando = true;
    var cambiato = false;
    try {
      final sh = Directory('${radice.path}${Platform.pathSeparator}Motivi');
      _condivisa = sh;
      if (!await sh.exists()) await sh.create(recursive: true);
      if (!await locale.exists()) await locale.create(recursive: true);
      final eliminati = (await _leggiLista(File('${sh.path}/eliminati.json'))).toSet();
      // eliminati altrove: via anche qui
      for (final d in [...custom]) {
        if (eliminati.contains(d.id)) {
          custom.removeWhere((e) => e.id == d.id);
          _tiles.remove(d.id)?.dispose();
          try {
            await File(d.file!).delete();
          } catch (_) {}
          cambiato = true;
        }
      }
      // da qui alla cartella
      for (final d in custom) {
        final dest = File('${sh.path}/${_nomeFile(d.id)}');
        if (!await dest.exists() && d.file != null) {
          try {
            await File(d.file!).copy(dest.path);
          } catch (_) {}
        }
      }
      // dalla cartella a qui
      final nomiLa = await _leggiMappa(File('${sh.path}/nomi.json'));
      final files = sh.listSync().whereType<File>().where((f) => f.path.endsWith('.png')).toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      for (final f in files) {
        final base = f.uri.pathSegments.last.replaceAll('.png', '');
        final id = 'foto_$base';
        if (eliminati.contains(id) || custom.any((e) => e.id == id)) continue;
        try {
          final bytes = await f.readAsBytes();
          final img = await decodeImageBytes(bytes);
          final mio = File('${locale.path}/$base.png');
          await mio.writeAsBytes(bytes, flush: true);
          custom.add(PatternDef(id, nomiLa[id] ?? _nomi[id] ?? 'Motivo ${custom.length + 1}', PatternFamily.personali,
              null,
              size: img.width >= 600 ? 600 : 300, file: mio.path));
          _tiles[id] = img;
          cambiato = true;
        } catch (_) {
          // non ancora scaricato: si riproverà
        }
      }
      // nomi: quelli della cartella sono i più recenti
      for (final e in nomiLa.entries) {
        if (_nomi[e.key] != e.value) {
          _nomi[e.key] = e.value;
          final i = custom.indexWhere((d) => d.id == e.key);
          if (i >= 0) {
            final d = custom[i];
            custom[i] = PatternDef(d.id, e.value, d.family, null, size: d.size, file: d.file);
            cambiato = true;
          }
        }
      }
      // ordine: quello della cartella, con in fondo i motivi che non conosce
      final ord = await _leggiLista(File('${sh.path}/ordine.json'));
      if (ord.isNotEmpty) {
        final prima = [for (final d in custom) d.id].join(',');
        final orig = [...custom];
        int pos(PatternDef d) {
          final i = ord.indexOf(d.id);
          return i < 0 ? ord.length + orig.indexOf(d) : i;
        }

        custom.sort((a, b) => pos(a).compareTo(pos(b)));
        if ([for (final d in custom) d.id].join(',') != prima) cambiato = true;
      }
      // si riscrive solo se serve, per non far ripartire ogni volta la sincronizzazione della cartella
      final nomiCambiati = _nomi.length != nomiLa.length || _nomi.entries.any((e) => nomiLa[e.key] != e.value);
      if (nomiCambiati) await _scriviNomi();
      if ([for (final d in custom) d.id].join(',') != ord.join(',')) await _scriviOrdine();
    } catch (_) {
    } finally {
      _sincronizzando = false;
    }
    return cambiato;
  }

  /// La cartella dei disegni non è più collegata: i motivi restano solo su questo dispositivo.
  void scollega() => _condivisa = null;

  /// Nomi dati ai motivi da foto (id → nome), salvati in motivi/nomi.json.
  final Map<String, String> _nomi = {};

  Future<void> rename(String id, String nome) async {
    final i = custom.indexWhere((e) => e.id == id);
    if (i < 0 || nome.trim().isEmpty) return;
    final d = custom[i];
    custom[i] = PatternDef(d.id, nome.trim(), d.family, null, size: d.size, file: d.file);
    _nomi[id] = nome.trim();
    await _scriviNomi();
  }

  Future<void> remove(String id) async {
    final d = def(id);
    if (d?.file == null) return;
    custom.removeWhere((e) => e.id == id);
    _tiles.remove(id)?.dispose();
    try {
      await File(d!.file!).delete();
    } catch (_) {}
    final sh = _condivisa;
    if (sh != null) {
      try {
        final f = File('${sh.path}/${_nomeFile(id)}');
        if (await f.exists()) await f.delete();
        final el = File('${sh.path}/eliminati.json');
        final lista = await _leggiLista(el);
        if (!lista.contains(id)) await el.writeAsString(jsonEncode([...lista, id]), flush: true);
      } catch (_) {}
    }
    await _scriviOrdine();
  }

  Color secondColor(PatternDef d, PatternSecond s, Color main) {
    final mode = s == PatternSecond.auto ? d.second : s;
    final hsl = _hsl(main);
    return switch (mode) {
      PatternSecond.chiaro => _fromHsl(hsl[0], hsl[1], (hsl[2] + 0.3).clamp(0.0, 0.97), main.a),
      PatternSecond.scuro => _fromHsl(hsl[0], hsl[1], (hsl[2] - 0.25).clamp(0.03, 1.0), main.a),
      PatternSecond.trasparente => const Color(0x00000000),
      _ => const Color(0xFFFFFFFF),
    };
  }

  /// Pennello per disegnare il motivo nel colore [main], ancorato all'origine del foglio.
  final Map<String, ui.Image> _multi = {};

  /// Mattonella di un motivo a più colori per il colore [main] (con cache).
  ui.Image? _multiTile(PatternDef d, Color main) {
    final key = '${d.id}_${main.toARGB32()}';
    final hit = _multi.remove(key);
    if (hit != null) return _multi[key] = hit;
    final w = d.res.toDouble(), h = (d.res * d.aspect).roundToDouble();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, w, h));
    d.multi!(c, w, h, main);
    final pic = rec.endRecording();
    final img = pic.toImageSync(w.toInt(), h.toInt());
    pic.dispose();
    _multi[key] = img;
    while (_multi.length > 48) {
      final first = _multi.keys.first;
      _multi.remove(first);
    }
    return img;
  }

  Paint? paint(PatternSpec spec, Color main) {
    final d = def(spec.id);
    if (d == null) return null;
    final orig = spec.originale ?? originale(spec.id);
    final fisso = d.file != null || _fissi.contains(d.id);
    var img = d.multi != null ? _multiTile(d, orig || fisso ? _mainOriginale(d) : main) : tile(spec.id);
    if (img == null) return null;
    if (d.colored) {
      if (!orig && fisso) img = _cuoci('${d.id}|t|${main.toARGB32()}', img, _tinta(main));
    } else {
      final o = _originaliMono[d.id];
      final ink = orig ? Color(o?.$1 ?? 0xFF3A6EA5) : main;
      final b = orig ? Color(o?.$2 ?? 0xFFFFFFFF) : secondColor(d, spec.second, main);
      double ch(double v) => v * 255;
      final k = [
        (ch(ink.r) - ch(b.r)) / 255, (ch(ink.g) - ch(b.g)) / 255,
        (ch(ink.b) - ch(b.b)) / 255, (ch(ink.a) - ch(b.a)) / 255,
      ];
      final filtro = ui.ColorFilter.matrix([
        k[0], 0, 0, 0, ch(b.r), //
        k[1], 0, 0, 0, ch(b.g),
        k[2], 0, 0, 0, ch(b.b),
        k[3], 0, 0, 0, ch(b.a),
      ]);
      img = _cuoci('${d.id}|m|${ink.toARGB32()}|${b.toARGB32()}', img, filtro);
    }
    final s = spec.scale * d.size / img.width;
    final a = spec.angle * math.pi / 180;
    final ca = math.cos(a) * s, sa = math.sin(a) * s;
    final m = Float64List.fromList([ca, sa, 0, 0, -sa, ca, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]);
    final p = Paint()
      ..shader = ui.ImageShader(img, ui.TileMode.repeated, ui.TileMode.repeated, m, filterQuality: ui.FilterQuality.medium);
    return p;
  }
}

List<double> _hsl(Color c) {
  final r = c.r, g = c.g, b = c.b;
  final mx = math.max(r, math.max(g, b)), mn = math.min(r, math.min(g, b));
  final l = (mx + mn) / 2;
  if (mx == mn) return [0, 0, l];
  final d = mx - mn;
  final s = l > 0.5 ? d / (2 - mx - mn) : d / (mx + mn);
  double h;
  if (mx == r) {
    h = ((g - b) / d + (g < b ? 6 : 0));
  } else if (mx == g) {
    h = (b - r) / d + 2;
  } else {
    h = (r - g) / d + 4;
  }
  return [h * 60, s, l];
}

Color _fromHsl(double h, double s, double l, double a) {
  final c = (1 - (2 * l - 1).abs()) * s;
  final x = c * (1 - ((h / 60) % 2 - 1).abs());
  final m = l - c / 2;
  final (r, g, b) = switch ((h / 60).floor() % 6) {
    0 => (c, x, 0.0),
    1 => (x, c, 0.0),
    2 => (0.0, c, x),
    3 => (0.0, x, c),
    4 => (x, 0.0, c),
    _ => (c, 0.0, x),
  };
  return Color.from(alpha: a, red: r + m, green: g + m, blue: b + m);
}

// ------------------------------------------------------- motivi colorati

Color _hue(double h, {double s = 0.85, double l = 0.58}) => _fromHsl(h % 360, s, l, 1);

List<Color> _rainbow({double s = 0.85, double l = 0.58}) => [for (var i = 0; i <= 6; i++) _hue(i * 60.0, s: s, l: l)];

/// Ripete [f] alle posizioni spostate di una mattonella (w × h), per non avere tagli ai bordi.
void _wrap2(Canvas c, double w, double h, void Function() f) {
  for (final dx in [-w, 0.0, w]) {
    for (final dy in [-h, 0.0, h]) {
      c.save();
      c.translate(dx, dy);
      f();
      c.restore();
    }
  }
}

void _sparkle(Canvas c, Offset o, double r, Color col) {
  c.drawCircle(o, r * 0.9, Paint()
    ..color = col.withAlpha(90)
    ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.6));
  c.drawPath(_star(o, r, r * 0.16, 4, 0), Paint()..color = col);
  c.drawCircle(o, r * 0.18, Paint()..color = const Color(0xFFFFFFFF));
}

void _glitter(Canvas c, double w, double h, Color bg, List<Color> cols, int seed) {
  c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = bg);
  final rnd = math.Random(seed);
  for (var i = 0; i < 2600; i++) {
    final o = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h);
    final col = cols[rnd.nextInt(cols.length)];
    final r = 0.8 + rnd.nextDouble() * 2.2;
    if (rnd.nextBool()) {
      c.drawCircle(o, r, Paint()..color = col);
    } else {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(rnd.nextDouble() * math.pi);
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r * 1.4), Paint()..color = col);
      c.restore();
    }
  }
  final stars = [
    for (var i = 0; i < 14; i++) (Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 4 + rnd.nextDouble() * 8),
  ];
  _wrap2(c, w, h, () {
    for (final (o, r) in stars) {
      _sparkle(c, o, r, const Color(0xFFFFFFFF));
    }
  });
}

final List<PatternDef> kColorPatterns = [
  PatternDef('arcobaleno', 'Arcobaleno', PatternFamily.colorati, null, size: 260, multi: (c, w, h, main) {
    c.drawRect(
        Rect.fromLTWH(0, 0, w, h),
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(0, h), _rainbow(), [for (var i = 0; i <= 6; i++) i / 6]));
  }),
  PatternDef('righe_arcobaleno', 'Righe arcobaleno', PatternFamily.colorati, null, size: 140, multi: (c, w, h, main) {
    final cols = _rainbow(s: 0.8, l: 0.6).sublist(0, 6);
    for (var i = 0; i < 6; i++) {
      c.drawRect(Rect.fromLTWH(0, i * h / 6, w, h / 6 + 0.5), Paint()..color = cols[i]);
    }
    for (var i = 0; i < 6; i++) {
      c.drawRect(Rect.fromLTWH(0, i * h / 6, w, h / 30), Paint()..color = const Color(0x33FFFFFF));
    }
  }),
  PatternDef('onde_arcobaleno', 'Onde arcobaleno', PatternFamily.colorati, null, size: 160, multi: (c, w, h, main) {
    final cols = _rainbow(s: 0.8, l: 0.6).sublist(0, 6);
    double wave(double x, int i) => i * h / 6 + math.sin(x / w * 2 * math.pi) * h / 14;
    for (var k = -1; k <= 6; k++) {
      final i = (k + 6) % 6;
      final path = Path()..moveTo(0, wave(0, k));
      for (var x = 0.0; x <= w; x += 4) {
        path.lineTo(x, wave(x, k));
      }
      for (var x = w; x >= 0; x -= 4) {
        path.lineTo(x, wave(x, k + 1) + 0.5);
      }
      c.drawPath(path..close(), Paint()..color = cols[i]);
    }
  }),
  PatternDef('glitter', 'Glitter', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    _glitter(c, w, h, _fromHsl(hsl[0], hsl[1], (hsl[2] * 0.75).clamp(0.08, 0.9), 1), [
      for (final l in [0.25, 0.4, 0.55, 0.7, 0.85]) _fromHsl(hsl[0], (hsl[1] * 1.1).clamp(0.0, 1.0), l, 1),
      const Color(0xFFFFFFFF),
    ], 3);
  }),
  PatternDef('glitter_arcobaleno', 'Glitter arcobaleno', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    _glitter(c, w, h, _fromHsl(hsl[0], hsl[1] * 0.6, 0.18, 1), [
      for (var i = 0; i < 12; i++) _hue(i * 30.0, s: 0.9, l: 0.62),
      const Color(0xFFFFFFFF),
    ], 4);
  }),
  PatternDef('oro', 'Glitter oro', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    _glitter(c, w, h, const Color(0xFF8A6A1C), const [
      Color(0xFFFFE08A), Color(0xFFF5C542), Color(0xFFD4A017), Color(0xFFB8860B), Color(0xFFFFF4C9), Color(0xFFFFFFFF),
    ], 5);
  }),
  PatternDef('argento', 'Glitter argento', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    _glitter(c, w, h, const Color(0xFF8E939B), const [
      Color(0xFFE8EBEF), Color(0xFFC9CED6), Color(0xFFA9AFB8), Color(0xFF6E737B), Color(0xFFFFFFFF),
    ], 6);
  }),
  PatternDef('coriandoli', 'Coriandoli', PatternFamily.colorati, null, size: 160, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _fromHsl(hsl[0], hsl[1] * 0.5, 0.93, 1));
    final rnd = math.Random(9);
    final items = [
      for (var i = 0; i < 70; i++)
        (Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), _hue(rnd.nextDouble() * 360, s: 0.85, l: 0.58),
            rnd.nextDouble() * math.pi, rnd.nextInt(3), 4 + rnd.nextDouble() * 6),
    ];
    _wrap2(c, w, h, () {
      for (final (o, col, rot, kind, r) in items) {
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(rot);
        final p = Paint()..color = col;
        switch (kind) {
          case 0:
            c.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 2.4, height: r), p);
          case 1:
            c.drawCircle(Offset.zero, r * 0.7, p);
          default:
            c.drawPath(
                Path()
                  ..moveTo(-r * 1.4, 0)
                  ..quadraticBezierTo(-r * 0.7, -r, 0, 0)
                  ..quadraticBezierTo(r * 0.7, r, r * 1.4, 0),
                _stroke(p, r * 0.5));
        }
        c.restore();
      }
    });
  }),
  PatternDef('cielo_stellato', 'Cielo stellato', PatternFamily.colorati, null, size: 220, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _fromHsl(hsl[0], hsl[1] * 0.7, 0.13, 1));
    final rnd = math.Random(21);
    for (var i = 0; i < 260; i++) {
      c.drawCircle(Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 0.5 + rnd.nextDouble() * 1.1,
          Paint()..color = Color.fromARGB(120 + rnd.nextInt(135), 255, 250, 230));
    }
    final stars = [
      for (var i = 0; i < 9; i++)
        (Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 5 + rnd.nextDouble() * 9,
            [const Color(0xFFFFF3B0), const Color(0xFFFFFFFF), const Color(0xFFBFE3FF)][i % 3]),
    ];
    _wrap2(c, w, h, () {
      for (final (o, r, col) in stars) {
        c.drawCircle(o, r * 1.6, Paint()
          ..color = col.withAlpha(60)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r));
        c.drawPath(_star(o, r, r * 0.42, 5, -math.pi / 2), Paint()..color = col);
      }
    });
  }),
  PatternDef('prato', 'Prato fiorito', PatternFamily.colorati, null, size: 170, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    final dark = _fromHsl(hsl[0], hsl[1], (hsl[2] - 0.15).clamp(0.05, 1.0), 1);
    final rnd = math.Random(31);
    const petals = [Color(0xFFFF8FB1), Color(0xFFFFFFFF), Color(0xFFFFD54F), Color(0xFFB39DDB), Color(0xFFFF8A65), Color(0xFF81D4FA)];
    final items = [
      for (var i = 0; i < 16; i++)
        (Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 7 + rnd.nextDouble() * 9, petals[rnd.nextInt(petals.length)], rnd.nextDouble() * 6),
    ];
    final leaves = [for (var i = 0; i < 30; i++) (Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), rnd.nextDouble() * 6)];
    _wrap2(c, w, h, () {
      for (final (o, a) in leaves) {
        c.drawPath(_leafPath(o, o + Offset(math.cos(a), math.sin(a)) * 16, 5), Paint()..color = dark);
      }
      for (final (o, r, col, rot) in items) {
        for (var i = 0; i < 5; i++) {
          final a = rot + i * 2 * math.pi / 5;
          c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * r * 0.75, r * 0.55, Paint()..color = col);
        }
        c.drawCircle(o, r * 0.38, Paint()..color = const Color(0xFFFFB300));
        c.drawCircle(o + Offset(-r * 0.1, -r * 0.1), r * 0.14, Paint()..color = const Color(0x88FFFFFF));
      }
    });
  }),
  PatternDef('cuori_colorati', 'Cuori colorati', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _fromHsl(hsl[0], hsl[1] * 0.6, 0.92, 1));
    final rnd = math.Random(41);
    const cols = [Color(0xFFE91E63), Color(0xFFFF5252), Color(0xFFAB47BC), Color(0xFFFF80AB), Color(0xFFFF7043), Color(0xFFF06292)];
    final items = [
      for (var j = 0; j < 4; j++)
        for (var i = 0; i < 4; i++)
          (
            Offset((i + 0.5 + (j.isOdd ? 0.5 : 0) + (rnd.nextDouble() - 0.5) * 0.5) * w / 4,
                (j + 0.5 + (rnd.nextDouble() - 0.5) * 0.5) * h / 4),
            13 + rnd.nextDouble() * 12,
            cols[rnd.nextInt(cols.length)],
            (rnd.nextDouble() - 0.5) * 0.8
          ),
    ];
    _wrap2(c, w, h, () {
      for (final (o, r, col, rot) in items) {
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(rot);
        c.drawPath(_heart(Offset.zero, r), Paint()..color = col);
        c.drawCircle(Offset(-r * 0.35, -r * 0.45), r * 0.15, Paint()..color = const Color(0x99FFFFFF));
        c.restore();
      }
    });
  }),
  PatternDef('pois_colorati', 'Pois colorati', PatternFamily.colorati, null, size: 110, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _fromHsl(hsl[0], hsl[1] * 0.5, 0.94, 1));
    final cols = _rainbow(s: 0.75, l: 0.62).sublist(0, 6);
    var k = 0;
    _wrap2(c, w, h, () {
      k = 0;
      for (var j = 0; j < 4; j++) {
        for (var i = 0; i < 4; i++) {
          final o = Offset((i + 0.5 + (j.isOdd ? 0.5 : 0)) * w / 4, (j + 0.5) * h / 4);
          final col = cols[(k++ + j * 2) % cols.length];
          c.drawCircle(o, w / 11, Paint()..color = col);
          c.drawCircle(o + Offset(-w / 40, -w / 40), w / 40, Paint()..color = const Color(0x88FFFFFF));
        }
      }
    });
  }),
  PatternDef('mosaico', 'Mosaico', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFEDE8E0));
    final rnd = math.Random(51);
    const n = 8;
    final g = w / n;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final hue = hsl[0] + (rnd.nextDouble() - 0.5) * 70;
        final col = _fromHsl(hue % 360, (hsl[1] * 0.9 + 0.1).clamp(0.0, 1.0), 0.35 + rnd.nextDouble() * 0.35, 1);
        final r = Rect.fromLTWH(i * g + g * 0.06, j * g + g * 0.06, g * 0.88, g * 0.88);
        c.drawRRect(ui.RRect.fromRectAndRadius(r, Radius.circular(g * 0.12)), Paint()..color = col);
        c.drawRRect(ui.RRect.fromRectAndRadius(Rect.fromLTWH(r.left + g * 0.1, r.top + g * 0.08, g * 0.4, g * 0.14), Radius.circular(g * 0.07)),
            Paint()..color = const Color(0x44FFFFFF));
      }
    }
  }),
  PatternDef('sirena', 'Squame di sirena', PatternFamily.colorati, null, size: 110, multi: (c, w, h, main) {
    final hsl = _hsl(main);
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _fromHsl(hsl[0], 0.6, 0.25, 1));
    final r = w / 4;
    for (var row = 5; row >= -1; row--) {
      for (var col = -1; col <= 4; col++) {
        final x = col * w / 2 + (row.isOdd ? w / 4 : 0) + w / 4;
        final y = row * h / 4;
        final hue = hsl[0] + (row % 4) * 22 + (col % 2).abs() * 12;
        final o = Offset(x, y);
        final path = Path()..addArc(Rect.fromCircle(center: o, radius: r), 0, math.pi);
        path.close();
        c.drawPath(
            path,
            Paint()
              ..shader = ui.Gradient.radial(o + Offset(0, r * 0.2), r * 1.1,
                  [_hue(hue + 40, s: 0.7, l: 0.8), _hue(hue, s: 0.8, l: 0.55), _hue(hue - 30, s: 0.8, l: 0.35)], [0, 0.6, 1]));
        c.drawArc(Rect.fromCircle(center: o, radius: r), 0, math.pi, false,
            _stroke(Paint()..color = const Color(0x66FFFFFF), 1.5));
      }
    }
  }),
];


// --------------------------------------------- stelle, cuori, fiori, Natale

Color _tint(Color main, double l, {double sat = 0.6}) {
  final h = _hsl(main);
  return _fromHsl(h[0], (h[1] * sat).clamp(0.0, 1.0), l, 1);
}

Color _shade(Color main, double dl) {
  final h = _hsl(main);
  return _fromHsl(h[0], h[1], (h[2] + dl).clamp(0.04, 0.96), 1);
}

/// Oggetti sparsi a caso (sempre gli stessi per lo stesso seme) che si ripetono senza tagli.
/// Nove posti per mattonella, sfalsati in diagonale (la mattonella si ripete senza giunture);
/// il secondo valore alterna elementi grandi e piccoli.
List<(Offset, bool)> _griglia3(double t) => [
      for (var j = 0; j < 3; j++)
        for (var i = 0; i < 3; i++)
          (Offset(((i + j / 3 + 0.5) / 3 % 1) * t, (j + 0.5) / 3 * t), (i + j).isEven),
    ];

void _scatter(Canvas c, double w, double h, int seed, int n, void Function(Offset o, double u, math.Random r) draw) {
  // griglia invisibile, sfalsata, con ogni elemento un po' spostato dal suo posto:
  // l'aspetto resta «sparso a mano», ma senza grumi, buchi o sovrapposizioni
  final rnd = math.Random(seed);
  final nx = math.max(1, math.sqrt(n * w / h).round());
  final ny = math.max(1, (n / nx).ceil());
  final ny2 = ny.isOdd && ny > 1 ? ny + 1 : ny;
  final items = [
    for (var j = 0; j < ny2; j++)
      for (var i = 0; i < nx; i++)
        (
          Offset((i + 0.5 + (j.isOdd ? 0.5 : 0) + (rnd.nextDouble() - 0.5) * 0.55) * w / nx,
              (j + 0.5 + (rnd.nextDouble() - 0.5) * 0.55) * h / ny2),
          rnd.nextDouble(),
          rnd.nextInt(1 << 30)
        ),
  ];
  _wrap2(c, w, h, () {
    for (final (o, u, sd) in items) {
      draw(o, u, math.Random(sd));
    }
  });
}

void _snowflake(Canvas c, Offset o, double r, Color col) {
  final p = _stroke(Paint()..color = col, math.max(1.2, r / 9));
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3;
    final d = Offset(math.cos(a), math.sin(a));
    final n = Offset(-d.dy, d.dx);
    c.drawLine(o, o + d * r, p);
    for (final t in [0.45, 0.72]) {
      final b = o + d * r * t;
      final l = r * (t == 0.45 ? 0.32 : 0.22);
      c.drawLine(b, b + (d + n) * (l * 0.7), p);
      c.drawLine(b, b + (d - n) * (l * 0.7), p);
    }
  }
  c.drawCircle(o, r / 7, Paint()..color = col);
}

Path _hollyLeaf(Offset base, double len, double ang) {
  // Foglia di agrifoglio: punte sui bordi unite da archi rientranti.
  final d = Offset(math.cos(ang), math.sin(ang));
  final n = Offset(-d.dy, d.dx);
  Offset at(double t, double side) => base + d * (len * t) + n * (side * math.sin(t * math.pi) * len * 0.34);
  final ts = [0.0, 0.25, 0.5, 0.75, 1.0];
  final p = Path()..moveTo(base.dx, base.dy);
  for (final side in [1.0, -1.0]) {
    final seq = side > 0 ? ts : ts.reversed.toList();
    for (var i = 1; i < seq.length; i++) {
      final cur = at(seq[i], side);
      final mid = (seq[i] + seq[i - 1]) / 2;
      final ctrl = base + d * (len * mid) + n * (side * math.sin(mid * math.pi) * len * 0.12);
      p.quadraticBezierTo(ctrl.dx, ctrl.dy, cur.dx, cur.dy);
    }
  }
  return p..close();
}

final List<PatternDef> kMorePatterns = [
  // ------------------------------------------------------------- stelle
  PatternDef('stelle_colorate', 'Stelle colorate', PatternFamily.colorati, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.93));
    _scatter(c, w, h, 61, 22, (p, u, r) {
      final rad = 11 + u * 15;
      final col = _hue(r.nextDouble() * 360, s: 0.8, l: 0.6);
      c.drawPath(_star(p, rad, rad * 0.45, 5, -math.pi / 2 + (r.nextDouble() - 0.5) * 0.6), Paint()..color = col);
      c.drawCircle(p + Offset(-rad * 0.2, -rad * 0.25), rad * 0.12, Paint()..color = const Color(0x99FFFFFF));
    });
    _scatter(c, w, h, 62, 60, (p, u, r) => c.drawCircle(p, 1.2 + u * 1.8, Paint()..color = _hue(r.nextDouble() * 360, s: 0.7, l: 0.65)));
  }),
  PatternDef('stelle_oro', 'Stelle dorate', PatternFamily.colorati, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _shade(main, -0.12));
    _scatter(c, w, h, 63, 10, (p, u, r) {
      final rad = 14 + u * 18;
      c.drawPath(
          _star(p, rad, rad * 0.42, 5, -math.pi / 2),
          Paint()
            ..shader = ui.Gradient.linear(p - Offset(rad, rad), p + Offset(rad, rad),
                const [Color(0xFFFFF4C2), Color(0xFFF5C542), Color(0xFFB8860B)], [0, 0.5, 1]));
    });
    _scatter(c, w, h, 64, 10, (p, u, r) => _sparkle(c, p, 3 + u * 4, const Color(0xFFFFF4C2)));
  }),
  PatternDef('stelline', 'Stelline e pois', PatternFamily.colorati, null, size: 120, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    final light = _tint(main, 0.94, sat: 0.4);
    for (var j = 0; j < 6; j++) {
      for (var i = 0; i < 6; i++) {
        final p = Offset((i + 0.5 + (j.isOdd ? 0.5 : 0)) * w / 6, (j + 0.5) * h / 6);
        _wrap2(c, w, h, () {
          if ((i + j).isEven) {
            c.drawPath(_star(p, w / 17, w / 40, 5, -math.pi / 2), Paint()..color = light);
          } else {
            c.drawCircle(p, w / 48, Paint()..color = light);
          }
        });
      }
    }
  }),
  // -------------------------------------------------------------- cuori
  PatternDef('cuori_grandi', 'Cuori grandi', PatternFamily.colorati, null, size: 150, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.94));
    final cols = [main, _shade(main, -0.15), _shade(main, 0.15)];
    for (var j = 0; j < 3; j++) {
      for (var i = 0; i < 3; i++) {
        final p = Offset((i + 0.5 + (j.isOdd ? 0.5 : 0)) * w / 3, (j + 0.55) * h / 3);
        _wrap2(c, w, h, () {
          c.drawPath(_heart(p, w / 7.5), Paint()..color = cols[(i + j) % 3]);
          c.drawCircle(p + Offset(-w / 30, -w / 22), w / 70, Paint()..color = const Color(0x88FFFFFF));
        });
      }
    }
  }),
  PatternDef('cuori_pastello', 'Cuori pastello', PatternFamily.colorati, null, size: 196, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.95, sat: 0.3));
    const pastels = [Color(0xFFF8BBD0), Color(0xFFE1BEE7), Color(0xFFB3E5FC), Color(0xFFC8E6C9), Color(0xFFFFF9C4), Color(0xFFFFCCBC)];
    _scatter(c, w, h, 71, 16, (p, u, r) {
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate((r.nextDouble() - 0.5) * 0.7);
      c.drawPath(_heart(Offset.zero, 18 + u * 16), Paint()..color = pastels[r.nextInt(pastels.length)]);
      c.restore();
    });
    _scatter(c, w, h, 72, 48, (p, u, r) => c.drawCircle(p, 1.5 + u * 1.5, Paint()..color = pastels[r.nextInt(pastels.length)]));
  }),
  // -------------------------------------------------------------- fiori
  PatternDef('margherite', 'Margherite', PatternFamily.colorati, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    _scatter(c, w, h, 81, 9, (p, u, r) {
      final rad = 14 + u * 14;
      final rot = r.nextDouble() * math.pi;
      for (var i = 0; i < 12; i++) {
        final a = rot + i * math.pi / 6;
        c.drawPath(_leafPath(p, p + Offset(math.cos(a), math.sin(a)) * rad, rad * 0.2), Paint()..color = const Color(0xFFFFFFFF));
      }
      c.drawCircle(p, rad * 0.28, Paint()..color = const Color(0xFFFFC107));
      c.drawCircle(p + Offset(rad * 0.06, rad * 0.06), rad * 0.16, Paint()..color = const Color(0x55E65100));
    });
  }),
  PatternDef('rose', 'Rose', PatternFamily.colorati, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.94, sat: 0.4));
    const roses = [Color(0xFFE53950), Color(0xFFF06292), Color(0xFFFF8A80), Color(0xFFC2185B)];
    _scatter(c, w, h, 91, 6, (p, u, r) {
      final rad = 18 + u * 10;
      final col = roses[r.nextInt(roses.length)];
      for (var i = 0; i < 2; i++) {
        final a = r.nextDouble() * 6;
        c.drawPath(_leafPath(p, p + Offset(math.cos(a), math.sin(a)) * rad * 2, rad * 0.45), Paint()..color = const Color(0xFF4E8F3A));
      }
      c.drawCircle(p, rad, Paint()..color = col);
      final dark = _stroke(Paint()..color = _shade(col, -0.2), rad / 7);
      for (var k = 0; k < 3; k++) {
        final rr = rad * (0.82 - k * 0.25);
        c.drawArc(Rect.fromCircle(center: p, radius: rr), k * 1.7, 3.6, false, dark);
      }
      c.drawCircle(p + Offset(-rad * 0.35, -rad * 0.4), rad * 0.14, Paint()..color = const Color(0x66FFFFFF));
    });
  }),
  PatternDef('ciliegio', 'Fiori di ciliegio', PatternFamily.colorati, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.92, sat: 0.5));
    _scatter(c, w, h, 101, 8, (p, u, r) {
      final rad = 18 + u * 12;
      final rot = r.nextDouble() * math.pi;
      for (var i = 0; i < 5; i++) {
        final a = rot + i * 2 * math.pi / 5;
        final tip = p + Offset(math.cos(a), math.sin(a)) * rad;
        c.drawPath(
            _leafPath(p, tip, rad * 0.42),
            Paint()
              ..shader = ui.Gradient.linear(p, tip, const [Color(0xFFF48FB1), Color(0xFFFCE4EC)]));
        c.drawCircle(tip, rad * 0.1, Paint()..color = _tint(main, 0.92, sat: 0.5));
      }
      c.drawCircle(p, rad * 0.16, Paint()..color = const Color(0xFFD81B60));
    });
    _scatter(c, w, h, 102, 10, (p, u, r) =>
        c.drawPath(_leafPath(p, p + Offset(6 + u * 4, 3), 3), Paint()..color = const Color(0xFFF8BBD0)));
  }),
  PatternDef('fiori_misti', 'Fiori misti', PatternFamily.colorati, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.95, sat: 0.3));
    const cols = [Color(0xFFFF7043), Color(0xFFAB47BC), Color(0xFF42A5F5), Color(0xFFFFCA28), Color(0xFFEC407A), Color(0xFF26A69A)];
    _scatter(c, w, h, 111, 9, (p, u, r) {
      final rad = 16 + u * 12;
      final col = cols[r.nextInt(cols.length)];
      final petals = 5 + r.nextInt(3);
      final rot = r.nextDouble() * math.pi;
      for (var i = 0; i < petals; i++) {
        final a = rot + i * 2 * math.pi / petals;
        c.drawCircle(p + Offset(math.cos(a), math.sin(a)) * rad * 0.7, rad * 0.45, Paint()..color = col);
      }
      c.drawCircle(p, rad * 0.35, Paint()..color = _shade(col, 0.25));
    });
    _scatter(c, w, h, 112, 14, (p, u, r) {
      final a = r.nextDouble() * 6;
      c.drawPath(_leafPath(p, p + Offset(math.cos(a), math.sin(a)) * 14, 4), Paint()..color = const Color(0xFF66BB6A));
    });
  }),
  // ------------------------------------------------------------- Natale
  PatternDef('fiocchi', 'Fiocchi di neve', PatternFamily.natale, null, size: 251, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    _scatter(c, w, h, 121, 9, (p, u, r) => _snowflake(c, p, 14 + u * 18, const Color(0xEEFFFFFF)));
    _scatter(c, w, h, 122, 60, (p, u, r) => c.drawCircle(p, 1 + u * 2, Paint()..color = const Color(0xBBFFFFFF)));
  }),
  PatternDef('abeti', 'Alberi di Natale', PatternFamily.natale, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    const balls = [Color(0xFFE53935), Color(0xFFFFD54F), Color(0xFF42A5F5), Color(0xFFFFFFFF)];
    void tree(Offset p, double s, math.Random r) {
      c.drawRect(Rect.fromCenter(center: p + Offset(0, s * 1.05), width: s * 0.22, height: s * 0.3), Paint()..color = const Color(0xFF6D4C41));
      for (var k = 0; k < 3; k++) {
        final top = p.dy - s * 0.9 + k * s * 0.5, wd = s * (0.5 + k * 0.25);
        c.drawPath(
            Path()
              ..moveTo(p.dx, top)
              ..lineTo(p.dx + wd, top + s * 0.75)
              ..lineTo(p.dx - wd, top + s * 0.75)
              ..close(),
            Paint()..color = k.isEven ? const Color(0xFF2E7D32) : const Color(0xFF388E3C));
      }
      for (var i = 0; i < 6; i++) {
        final y = p.dy - s * 0.3 + r.nextDouble() * s * 1.1;
        final half = (y - (p.dy - s * 0.9)) / (s * 1.75) * s * 0.95;
        c.drawCircle(Offset(p.dx + (r.nextDouble() - 0.5) * half * 1.5, y), s * 0.07, Paint()..color = balls[r.nextInt(balls.length)]);
      }
      c.drawPath(_star(Offset(p.dx, p.dy - s * 0.95), s * 0.2, s * 0.09, 5, -math.pi / 2), Paint()..color = const Color(0xFFFFD54F));
    }

    final rnd = math.Random(131);
    final items = [for (var i = 0; i < 5; i++) (Offset(rnd.nextDouble() * w, rnd.nextDouble() * h), 28 + rnd.nextDouble() * 12, rnd.nextInt(1 << 20))];
    _wrap2(c, w, h, () {
      for (final (p, s2, sd) in items) {
        tree(p, s2, math.Random(sd));
      }
    });
    _scatter(c, w, h, 132, 40, (p, u, r) => c.drawCircle(p, 1 + u * 1.6, Paint()..color = const Color(0xCCFFFFFF)));
  }),
  PatternDef('bastoncini', 'Bastoncini di zucchero', PatternFamily.natale, null, size: 210, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.93, sat: 0.4));
    _scatter(c, w, h, 141, 7, (p, u, r) {
      final s = 26 + u * 14;
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate((r.nextDouble() - 0.5) * 1.2);
      final cane = Path()
        ..moveTo(0, s)
        ..lineTo(0, -s * 0.35)
        ..arcTo(Rect.fromCircle(center: Offset(s * 0.3, -s * 0.35), radius: s * 0.3), math.pi, math.pi, false)
        ..lineTo(s * 0.6, -s * 0.15);
      final bounds = Rect.fromLTWH(-s * 0.3, -s, s * 1.3, s * 2.2);
      c.saveLayer(bounds, Paint());
      c.drawPath(cane, _stroke(Paint()..color = const Color(0xFFFFFFFF), s * 0.22));
      final stripes = Paint()
        ..color = const Color(0xFFE53935)
        ..blendMode = BlendMode.srcATop;
      for (var k = -6; k < 8; k++) {
        c.drawPath(
            Path()
              ..moveTo(-s * 0.4, k * s * 0.3)
              ..lineTo(s, k * s * 0.3 - s * 0.5)
              ..lineTo(s, k * s * 0.3 - s * 0.38)
              ..lineTo(-s * 0.4, k * s * 0.3 + s * 0.12)
              ..close(),
            stripes);
      }
      c.restore();
      c.restore();
    });
  }),
  PatternDef('palline', 'Palline di Natale', PatternFamily.natale, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    const cols = [Color(0xFFE53935), Color(0xFFFFC107), Color(0xFF1E88E5), Color(0xFF43A047), Color(0xFFB0BEC5), Color(0xFF8E24AA)];
    _scatter(c, w, h, 151, 9, (p, u, r) {
      final rad = 12 + u * 10;
      final col = cols[r.nextInt(cols.length)];
      c.drawLine(p - Offset(0, rad * 2.6), p - Offset(0, rad), _stroke(Paint()..color = const Color(0x99FFFFFF), 1.2));
      c.drawRect(Rect.fromCenter(center: p - Offset(0, rad * 1.05), width: rad * 0.5, height: rad * 0.32), Paint()..color = const Color(0xFFBDBDBD));
      c.drawCircle(
          p,
          rad,
          Paint()
            ..shader = ui.Gradient.radial(p - Offset(rad * 0.35, rad * 0.35), rad * 1.4, [_shade(col, 0.3), col, _shade(col, -0.25)], [0, 0.45, 1]));
      c.drawCircle(p - Offset(rad * 0.38, rad * 0.4), rad * 0.18, Paint()..color = const Color(0xCCFFFFFF));
    });
    _scatter(c, w, h, 152, 18, (p, u, r) => _sparkle(c, p, 2 + u * 3, const Color(0xFFFFF4C2)));
  }),
  PatternDef('agrifoglio', 'Agrifoglio', PatternFamily.natale, null, size: 224, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.94, sat: 0.3));
    _scatter(c, w, h, 161, 6, (p, u, r) {
      final len = 30 + u * 12;
      final a = r.nextDouble() * math.pi * 2;
      for (final da in [-0.55, 0.55]) {
        c.drawPath(_hollyLeaf(p, len, a + da), Paint()..color = const Color(0xFF2E7D32));
        c.drawLine(p, p + Offset(math.cos(a + da), math.sin(a + da)) * len * 0.9,
            _stroke(Paint()..color = const Color(0xFF66BB6A), 1.2));
      }
      for (var k = 0; k < 3; k++) {
        final b = p + Offset(math.cos(a + math.pi + k * 0.9 - 0.9), math.sin(a + math.pi + k * 0.9 - 0.9)) * 5;
        c.drawCircle(b, 4.5, Paint()..color = const Color(0xFFD32F2F));
        c.drawCircle(b + const Offset(-1.3, -1.3), 1.3, Paint()..color = const Color(0xAAFFFFFF));
      }
    });
  }),
  PatternDef('zenzero', 'Omini di pan di zenzero', PatternFamily.natale, null, size: 224, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    const ginger = Color(0xFFB5652B);
    final icing = _stroke(Paint()..color = const Color(0xFFFFFFFF), 1.6);
    _scatter(c, w, h, 171, 5, (p, u, r) {
      final s = 20 + u * 8;
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate((r.nextDouble() - 0.5) * 0.8);
      final body = Paint()..color = ginger;
      c.drawCircle(Offset(0, -s * 1.1), s * 0.55, body);
      c.drawRRect(ui.RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 1.1, height: s * 1.4), Radius.circular(s * 0.4)), body);
      for (final sx in [-1.0, 1.0]) {
        c.drawLine(Offset(sx * s * 0.4, -s * 0.35), Offset(sx * s * 1.15, -s * 0.05), _stroke(body, s * 0.5));
        c.drawLine(Offset(sx * s * 0.3, s * 0.5), Offset(sx * s * 0.6, s * 1.35), _stroke(body, s * 0.55));
        c.drawCircle(Offset(sx * s * 0.2, -s * 1.2), s * 0.07, Paint()..color = const Color(0xFF3E2723));
      }
      c.drawArc(Rect.fromCircle(center: Offset(0, -s * 1.05), radius: s * 0.25), 0.4, 2.3, false, icing);
      for (var k = 0; k < 3; k++) {
        c.drawCircle(Offset(0, -s * 0.3 + k * s * 0.35), s * 0.09, Paint()..color = const Color(0xFFE53935));
      }
      for (final sx in [-1.0, 1.0]) {
        c.drawLine(Offset(sx * s * 0.95, -s * 0.2), Offset(sx * s * 0.95, s * 0.05), icing);
      }
      c.restore();
    });
  }),
  PatternDef('regali', 'Pacchi regalo', PatternFamily.natale, null, size: 224, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = _tint(main, 0.93, sat: 0.4));
    const boxes = [Color(0xFFE53935), Color(0xFF43A047), Color(0xFF1E88E5), Color(0xFFFFB300), Color(0xFF8E24AA)];
    const ribbons = [Color(0xFFFFD54F), Color(0xFFFFFFFF), Color(0xFFE53935)];
    _scatter(c, w, h, 181, 6, (p, u, r) {
      final s = 19 + u * 9;
      final box = boxes[r.nextInt(boxes.length)];
      final rib = ribbons[r.nextInt(ribbons.length)];
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate((r.nextDouble() - 0.5) * 0.5);
      c.drawRRect(ui.RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: s * 2, height: s * 1.7), Radius.circular(s * 0.12)), Paint()..color = box);
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: s * 0.36, height: s * 1.7), Paint()..color = rib);
      c.drawRect(Rect.fromCenter(center: Offset.zero, width: s * 2, height: s * 0.36), Paint()..color = rib);
      for (final sx in [-1.0, 1.0]) {
        c.drawOval(Rect.fromCenter(center: Offset(sx * s * 0.35, -s * 1.0), width: s * 0.75, height: s * 0.45), Paint()..color = rib);
      }
      c.drawCircle(Offset(0, -s * 0.95), s * 0.16, Paint()..color = _shade(rib, -0.15));
      c.restore();
    });
  }),
  PatternDef('tartan_natale', 'Tartan natalizio', PatternFamily.natale, null, size: 150, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFB71C1C));
    Paint a(Color col, int al) => Paint()..color = col.withAlpha(al);
    const g = Color(0xFF1B5E20);
    c.drawRect(Rect.fromLTWH(0, h * 0.1, w, h * 0.3), a(g, 200));
    c.drawRect(Rect.fromLTWH(w * 0.1, 0, w * 0.3, h), a(g, 200));
    c.drawRect(Rect.fromLTWH(0, h * 0.24, w, h * 0.02), a(const Color(0xFF000000), 120));
    c.drawRect(Rect.fromLTWH(w * 0.24, 0, w * 0.02, h), a(const Color(0xFF000000), 120));
    c.drawRect(Rect.fromLTWH(0, h * 0.68, w, h * 0.03), a(const Color(0xFFFFFFFF), 220));
    c.drawRect(Rect.fromLTWH(w * 0.68, 0, w * 0.03, h), a(const Color(0xFFFFFFFF), 220));
    c.drawRect(Rect.fromLTWH(0, h * 0.82, w, h * 0.015), a(const Color(0xFFFFD54F), 220));
    c.drawRect(Rect.fromLTWH(w * 0.82, 0, w * 0.015, h), a(const Color(0xFFFFD54F), 220));
    final d = _stroke(Paint()..color = const Color(0x22000000), 1);
    for (var i = -32; i < 32; i++) {
      c.drawLine(Offset(i * w / 32, h), Offset(i * w / 32 + w, 0), d);
    }
  }),
  PatternDef('stelle_natale', 'Stelle di Natale', PatternFamily.natale, null, size: 237, multi: (c, w, h, main) {
    c.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = main);
    _scatter(c, w, h, 191, 5, (p, u, r) {
      final rad = 24 + u * 12;
      final rot = r.nextDouble();
      for (var i = 0; i < 6; i++) {
        final a = rot + i * math.pi / 3;
        c.drawPath(_leafPath(p, p + Offset(math.cos(a + 0.5), math.sin(a + 0.5)) * rad * 1.15, rad * 0.25), Paint()..color = const Color(0xFF2E7D32));
      }
      for (var i = 0; i < 6; i++) {
        final a = rot + i * math.pi / 3;
        c.drawPath(_leafPath(p, p + Offset(math.cos(a), math.sin(a)) * rad, rad * 0.28), Paint()..color = const Color(0xFFD32F2F));
        c.drawLine(p, p + Offset(math.cos(a), math.sin(a)) * rad * 0.8, _stroke(Paint()..color = const Color(0x55000000), 1));
      }
      for (var i = 0; i < 5; i++) {
        c.drawCircle(p + Offset(math.cos(i * 1.26), math.sin(i * 1.26)) * rad * 0.12, rad * 0.07, Paint()..color = const Color(0xFFFFD54F));
      }
    });
  }),
];
