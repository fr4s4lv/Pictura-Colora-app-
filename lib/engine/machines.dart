import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'util.dart';

/// Macchine da disegno (oltre allo Spirografo): armonografo, disegnatore a
/// dischi, tornio a rosetta, ellissografo e pantografo.
///
/// Le misure interne sono in millimetri; [DrawingMachine.unit] dice quanti
/// pixel del disegno vale un millimetro. Le figure si calcolano nel
/// riferimento del foglio: dove nella macchina vera gira il foglio, qui gira
/// il meccanismo attorno a esso.
enum MachineKind { armonografo, dischi, rosetta, ellissografo, pantografo }

extension MachineKindInfo on MachineKind {
  String get label => switch (this) {
        MachineKind.armonografo => 'Armonografo',
        MachineKind.dischi => 'Disegnatore a dischi',
        MachineKind.rosetta => 'Tornio a rosetta',
        MachineKind.ellissografo => 'Ellissografo',
        MachineKind.pantografo => 'Pantografo',
      };

  String get subtitle => switch (this) {
        MachineKind.armonografo => 'Pendoli che oscillano e si smorzano',
        MachineKind.dischi => 'Dischi dentati, bracci e piatto girevole',
        MachineKind.rosetta => 'Guilloché: rosette e passate',
        MachineKind.ellissografo => 'Ellissi perfette e rosoni',
        MachineKind.pantografo => 'Copia ingrandendo o riducendo',
      };

  String get docName => switch (this) {
        MachineKind.armonografo => 'Armonografia',
        MachineKind.dischi => 'Disegno a dischi',
        MachineKind.rosetta => 'Guilloché',
        MachineKind.ellissografo => 'Ellissi',
        MachineKind.pantografo => 'Pantografo',
      };

  /// Cosa fa il trascinamento con la macchina bloccata.
  String get gesture => switch (this) {
        MachineKind.armonografo => 'trascinando in cerchio scorre il tempo dei pendoli',
        MachineKind.dischi => 'trascinando in cerchio si gira la manovella',
        MachineKind.rosetta => 'trascinando in cerchio si gira il mandrino',
        MachineKind.ellissografo => 'trascinando in cerchio si gira l\'asta',
        MachineKind.pantografo => 'si ricalca con il cursore blu, la penna rossa copia in scala',
      };
}

String _num(double x, int decimals) {
  final s = x.toStringAsFixed(decimals);
  return s.replaceAll('.', ',');
}

/// Una regolazione della macchina (cursore o scelta fra valori).
class MachineParam {
  final String key;
  final String label;
  final String group;
  final double min, max;

  /// Passo del cursore (0 = continuo).
  final double step;
  final int decimals;
  final String unit;

  /// Valori ammessi (scelta da un elenco) con le relative etichette.
  final List<double>? options;
  final List<String>? optionLabels;

  /// Regolazione da mostrare solo con certe impostazioni.
  final bool Function(Map<String, double> v)? visible;

  const MachineParam(this.key, this.label, this.min, this.max,
      {required this.group,
      this.step = 0,
      this.decimals = 0,
      this.unit = '',
      this.options,
      this.optionLabels,
      this.visible});

  const MachineParam.choice(this.key, this.label, List<double> this.options, List<String> this.optionLabels,
      {required this.group, this.visible})
      : min = 0,
        max = 0,
        step = 0,
        decimals = 0,
        unit = '';

  bool get isChoice => options != null;

  double clampValue(double x) {
    final o = options;
    if (o != null) {
      var best = o.first;
      for (final e in o) {
        if ((e - x).abs() < (best - x).abs()) best = e;
      }
      return best;
    }
    var y = x.clamp(min, max).toDouble();
    if (step > 0) y = (min + ((y - min) / step).round() * step).clamp(min, max).toDouble();
    return y;
  }

  String format(double x) {
    final o = options, l = optionLabels;
    if (o != null && l != null) {
      var bi = 0;
      for (var i = 0; i < o.length; i++) {
        if ((o[i] - x).abs() < (o[bi] - x).abs()) bi = i;
      }
      return l[bi];
    }
    return unit.isEmpty ? _num(x, decimals) : '${_num(x, decimals)} $unit';
  }
}

class MachinePreset {
  final String name;
  final Map<String, double> v;
  final bool custom;
  const MachinePreset(this.name, this.v, {this.custom = false});

  Map<String, dynamic> toJson() => {'name': name, 'v': v};
  static MachinePreset? fromJson(dynamic j) {
    if (j is! Map) return null;
    final v = j['v'];
    if (v is! Map) return null;
    return MachinePreset(
      (j['name'] as String?) ?? 'Impostazione',
      {for (final e in v.entries) if (e.value is num) e.key.toString(): (e.value as num).toDouble()},
      custom: true,
    );
  }
}

DrawingMachine createMachine(MachineKind k) => switch (k) {
      MachineKind.armonografo => Armonografo(),
      MachineKind.dischi => DisegnatoreDischi(),
      MachineKind.rosetta => TornioRosetta(),
      MachineKind.ellissografo => Ellissografo(),
      MachineKind.pantografo => Pantografo(),
    };

abstract class DrawingMachine {
  MachineKind get kind;

  /// Punto di riferimento della macchina sul foglio (coordinate del disegno).
  Offset center = Offset.zero;

  /// Pixel del disegno per millimetro.
  double unit = 2;

  /// Rotazione dell'intera macchina sul foglio (radianti).
  double rotation = 0;

  /// Posizione del movimento (tempo, giri o passate, secondo la macchina).
  double t = 0;

  final Map<String, double> v = {};
  String presetName = '';

  List<MachineParam> get params;
  List<MachinePreset> get presets;

  double g(String k) => v[k] ?? 0;

  void apply(MachinePreset p) {
    v.clear();
    for (final q in params) {
      // senza indicazioni: zero (o il valore più vicino ammesso)
      v[q.key] = q.clampValue(q.isChoice ? q.options!.first : 0);
    }
    for (final e in p.v.entries) {
      final q = params.where((x) => x.key == e.key).firstOrNull;
      if (q != null) v[e.key] = q.clampValue(e.value);
    }
    presetName = p.name;
    t = 0;
    changed();
  }

  void set(String key, double value) {
    final q = params.firstWhere((x) => x.key == key);
    v[key] = q.clampValue(value);
    presetName = '';
    changed();
  }

  /// Chiamata quando cambiano le regolazioni.
  void changed() {}

  /// Posizione della penna nel riferimento della macchina, in millimetri.
  Offset local(double t);

  Offset map(Offset mm) {
    final c = math.cos(rotation), s = math.sin(rotation);
    return center + Offset((mm.dx * c - mm.dy * s) * unit, (mm.dx * s + mm.dy * c) * unit);
  }

  Offset penAt(double t) => map(local(t));

  /// Movimento necessario per la figura completa.
  double get total;

  /// Quanto avanza il movimento per un giro completo del dito attorno alla macchina.
  double get crankPerTurn;

  /// Tratto a cui appartiene la posizione [t]: cambiando tratto si alza la penna.
  int segment(double t) => 0;

  /// La macchina segue il dito (pantografo) invece di girare.
  bool get tracing => false;

  /// Cosa impedisce di disegnare (per esempio bracci troppo corti).
  String? get problem => null;

  String info();

  /// Passo del movimento per cui la penna si sposta di circa 2 pixel.
  double stepAt(double t) {
    final h = crankPerTurn * 1e-4;
    final sp = (penAt(t + h) - penAt(t)).distance / h;
    final dt = sp > 1e-9 ? 2.0 / sp : crankPerTurn / 200;
    return dt.clamp(crankPerTurn * 1e-6, crankPerTurn / 240).toDouble();
  }

  void paintGuide(Canvas c, double px, double viewScale);

  // ------------------------------------------------------------ disegno
  Offset rot(Offset p, double a) {
    final c = math.cos(a), s = math.sin(a);
    return Offset(p.dx * c - p.dy * s, p.dx * s + p.dy * c);
  }

  void gear(Canvas c, Offset centerMm, double radiusMm, int teeth, double angle, Color col, double px,
      {double alpha = 60, bool inside = false}) {
    final path = Path();
    final n = teeth * 6;
    for (var i = 0; i <= n; i++) {
      final a = angle + i / n * 2 * math.pi;
      final r = radiusMm + 0.32 * 2.5 / math.pi * 1.25 * math.cos(teeth * (a - angle));
      final p = map(centerMm + Offset(math.cos(a), math.sin(a)) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    if (!inside) c.drawPath(path, Paint()..color = col.withAlpha(alpha.round()));
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3 * px
          ..color = col.withAlpha(210));
  }

  void rod(Canvas c, Offset aMm, Offset bMm, double widthMm, Color col, double px, {double holeEvery = 0}) {
    final a = map(aMm), b = map(bMm);
    final w = math.max(widthMm * unit, 3 * px);
    c.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = col.withAlpha(120));
    c.drawLine(
        a,
        b,
        Paint()
          ..strokeWidth = 1.1 * px
          ..color = col.withAlpha(230));
    if (holeEvery > 0) {
      final len = (bMm - aMm).distance;
      if (len < 1e-6) return;
      final dir = (bMm - aMm) / len;
      final hr = math.max(0.9 * unit, 1.6 * px);
      for (var d = holeEvery; d < len - holeEvery * 0.5; d += holeEvery) {
        c.drawCircle(map(aMm + dir * d), hr, Paint()..color = const Color(0xCCFFFFFF));
      }
    }
  }

  void dot(Canvas c, Offset mm, double rPx, Color col, {double ring = 0, double px = 1}) {
    final p = map(mm);
    c.drawCircle(p, rPx, Paint()..color = col);
    if (ring > 0) {
      c.drawCircle(
          p,
          rPx + ring,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8 * px
            ..color = col);
    }
  }

  void label(Canvas c, String text, Offset mm, double sizePx, Color col) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(color: col, fontSize: sizePx, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, map(mm) - Offset(tp.width / 2, tp.height / 2));
  }

  void penMark(Canvas c, Offset mm, double px) {
    dot(c, mm, 3.2 * px, const Color(0xFFD50000), ring: 3 * px, px: px);
  }
}

const _plastica = Color(0xFF4F7BD9);
const _arancio = Color(0xFFF08A24);
const _ottone = Color(0xFFB8913A);
const _acciaio = Color(0xFF6F7C8C);
const _scuro = Color(0xFF2F4F9A);

// ===========================================================================
// Armonografo

class Armonografo extends DrawingMachine {
  Armonografo() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.armonografo;

  static List<MachineParam> _pendolo(String k, String g) => [
        MachineParam('${k}L', 'Lunghezza', 10, 150, group: g, step: 0.1, decimals: 1, unit: 'cm'),
        MachineParam('${k}A', 'Ampiezza del lancio', 0, 120, group: g, unit: 'mm'),
        MachineParam('${k}F', 'Fase', 0, 360, group: g, unit: '°'),
        MachineParam('${k}D', 'Attrito', 0, 1, group: g, step: 0.01, decimals: 2),
      ];

  static final List<MachineParam> _params = [
    ..._pendolo('x', 'Pendolo X (penna)'),
    ..._pendolo('y', 'Pendolo Y (penna)'),
    ..._pendolo('t', 'Pendolo della tavola (rotante)'),
    const MachineParam('tE', 'Rotondità del giro', 0.1, 1, group: 'Pendolo della tavola (rotante)', step: 0.01, decimals: 2),
    const MachineParam.choice('tV', 'Verso del giro', [1, -1], ['Antiorario', 'Orario'],
        group: 'Pendolo della tavola (rotante)'),
  ];

  @override
  List<MachineParam> get params => _params;

  static Map<String, double> _p(List<double> x, List<double> y, List<double> t, {double e = 1, double verso = 1}) => {
        'xL': x[0], 'xA': x[1], 'xF': x[2], 'xD': x[3], //
        'yL': y[0], 'yA': y[1], 'yF': y[2], 'yD': y[3],
        'tL': t[0], 'tA': t[1], 'tF': t[2], 'tD': t[3],
        'tE': e, 'tV': verso,
      };

  static final List<MachinePreset> _presets = [
    MachinePreset('Lissajous 2:3', _p([100, 80, 90, 0.55], [44.2, 80, 0, 0.55], [60, 0, 0, 0.5])),
    MachinePreset('Stella 3:4', _p([100, 75, 0, 0.6], [56.4, 75, 45, 0.6], [50, 0, 0, 0.5])),
    MachinePreset('Trifoglio', _p([100, 60, 0, 0.5], [99.6, 60, 90, 0.5], [24.9, 40, 0, 0.5], verso: -1)),
    MachinePreset('Farfalla', _p([100, 70, 0, 0.5], [60, 0, 0, 0.5], [24.93, 50, 0, 0.5])),
    MachinePreset('Ali', _p([100, 60, 0, 0.5], [56.28, 60, 0, 0.5], [99.6, 40, 0, 0.5], verso: -1)),
    MachinePreset('Spirale', _p([90, 60, 0, 0.45], [90, 60, 90, 0.45], [88.5, 50, 30, 0.45], e: 0.8)),
    MachinePreset('Coppa', _p([100, 70, 0, 0.5], [24.9, 70, 90, 0.5], [60, 0, 0, 0.5])),
    MachinePreset('Nastro', _p([100, 70, 0, 0.5], [60, 0, 0, 0.5], [99.0, 60, 0, 0.5], verso: -1)),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  static double omega(double lCm) => math.sqrt(9.81 / (math.max(lCm, 1) / 100));
  static double damping(double v) => 0.003 + 0.05 * v * v;

  double _osc(String k, double t, [double ph = 0]) {
    final a = g('${k}A');
    if (a <= 0) return 0;
    return a * math.exp(-damping(g('${k}D')) * t) * math.sin(omega(g('${k}L')) * t + g('${k}F') * math.pi / 180 + ph);
  }

  Offset _pen(double t) => Offset(_osc('x', t), _osc('y', t));
  Offset _table(double t) =>
      Offset(_osc('t', t), _osc('t', t, g('tV') * math.pi / 2) * g('tE'));

  @override
  Offset local(double t) => _pen(t) - _table(t);

  @override
  double get total {
    var dmin = double.infinity;
    for (final k in ['x', 'y', 't']) {
      if (g('${k}A') > 0.5) dmin = math.min(dmin, damping(g('${k}D')));
    }
    if (dmin == double.infinity) return 1;
    return math.min(900, math.log(20) / dmin);
  }

  @override
  double get crankPerTurn => 10;

  String _ratio() {
    final wx = omega(g('xL'));
    final parts = <String>['X 1'];
    if (g('yA') > 0.5) parts.add('Y ${_num(omega(g('yL')) / wx, 3)}');
    if (g('tA') > 0.5) parts.add('Tavola ${_num(omega(g('tL')) / wx, 3)}');
    return parts.join(' · ');
  }

  @override
  String info() => '${_ratio()} · ${t.clamp(0, total).toStringAsFixed(0)}/${total.toStringAsFixed(0)} s';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final r = math.max(40.0, g('xA') + g('yA') + g('tA') * 1.2);
    final tb = _table(t);
    // piano della tavola: è il foglio, fermo
    final plate = RRect.fromRectAndRadius(
        Rect.fromCenter(center: center, width: (r + 18) * 2 * unit, height: (r + 18) * 2 * unit), Radius.circular(10 * unit));
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(rotation);
    c.translate(-center.dx, -center.dy);
    c.drawRRect(plate, Paint()..color = const Color(0x18B8913A));
    c.drawRRect(
        plate,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * px
          ..color = _ottone.withAlpha(170));
    c.restore();
    // giro della tavola (rispetto al foglio la penna gira al contrario)
    if (g('tA') > 0.5) {
      final env = g('tA') * math.exp(-damping(g('tD')) * t);
      final path = Path();
      for (var i = 0; i <= 90; i++) {
        final a = i / 90 * 2 * math.pi;
        final p = map(Offset(env * math.cos(a), env * math.sin(a) * g('tE')));
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1 * px
            ..color = _ottone.withAlpha(140));
      dot(c, -tb, 2.5 * px, _ottone);
    }
    final pen = local(t);
    // pendoli della penna: le teste si muovono con la loro oscillazione
    final hx = Offset(-r - 46 + _osc('x', t) * 0.35, -r * 0.35) - tb;
    final hy = Offset(r * 0.35, r + 46 + _osc('y', t) * 0.35) - tb;
    rod(c, hx, pen, 3, _acciaio, px, holeEvery: 10);
    if (g('yA') > 0.5) rod(c, hy, pen, 3, _acciaio, px, holeEvery: 10);
    for (final (h, k, name) in [(hx, 'x', 'X'), if (g('yA') > 0.5) (hy, 'y', 'Y')]) {
      dot(c, h, 9 * unit, _ottone.withAlpha(90));
      dot(c, h, 4 * unit, _ottone);
      if (viewScale * unit * 4 >= 6) {
        label(c, '$name ${_num(g('${k}L'), 0)} cm', h + const Offset(0, 14), 4.2 * unit, const Color(0xFF7A5A12));
      }
    }
    penMark(c, pen, px);
  }
}

// ===========================================================================
// Disegnatore a dischi

class DisegnatoreDischi extends DrawingMachine {
  DisegnatoreDischi() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.dischi;

  static const kTavole = <double>[96, 105, 120, 144, 150];
  static const kDischi = <double>[24, 30, 32, 36, 40, 42, 45, 48, 50, 52, 56, 60, 63, 64, 72, 75, 80, 84];
  static const mmPerTooth = 2.5;
  static double radiusOf(double teeth) => teeth * mmPerTooth / (2 * math.pi);
  static int holesOf(double teeth) => math.max(1, ((radiusOf(teeth) - 6) / 2).floor() + 1);
  static double holeRadius(double teeth, double i) => 3 + 2 * (i.clamp(1, holesOf(teeth)).toDouble() - 1);

  static final List<MachineParam> _params = [
    MachineParam.choice('T', 'Piatto girevole', kTavole, [for (final t in kTavole) '${t.toInt()} denti'], group: 'Piatto'),
    MachineParam.choice('aT', 'Disco', kDischi, [for (final t in kDischi) '${t.toInt()} denti'], group: 'Disco sinistro'),
    const MachineParam('aH', 'Foro del perno', 1, 12, group: 'Disco sinistro', step: 1),
    const MachineParam('aF', 'Posizione di partenza', 0, 360, group: 'Disco sinistro', step: 5, unit: '°'),
    MachineParam.choice('bT', 'Disco', kDischi, [for (final t in kDischi) '${t.toInt()} denti'], group: 'Disco destro'),
    const MachineParam('bH', 'Foro del perno', 1, 12, group: 'Disco destro', step: 1),
    const MachineParam('bF', 'Posizione di partenza', 0, 360, group: 'Disco destro', step: 5, unit: '°'),
    const MachineParam('LA', 'Braccio sinistro', 60, 200, group: 'Bracci e penna', step: 5, unit: 'mm'),
    const MachineParam('LB', 'Braccio destro', 60, 200, group: 'Bracci e penna', step: 5, unit: 'mm'),
    const MachineParam('E', 'Prolunga della penna', 0, 60, group: 'Bracci e penna', step: 5, unit: 'mm'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Corona', {'T': 144, 'aT': 50, 'bT': 50, 'aH': 7, 'bH': 7, 'LA': 110, 'LB': 110}),
    const MachinePreset('Intreccio', {'T': 144, 'aT': 52, 'bT': 52, 'aH': 8, 'bH': 4, 'LA': 105, 'LB': 115, 'bF': 90}),
    const MachinePreset('Ghirlanda', {'T': 144, 'aT': 63, 'bT': 63, 'aH': 8, 'bH': 8, 'LA': 100, 'LB': 120, 'bF': 60}),
    const MachinePreset('Pizzo', {'T': 150, 'aT': 64, 'bT': 48, 'aH': 5, 'bH': 7, 'LA': 115, 'LB': 110, 'bF': 45}),
    const MachinePreset('Merletto', {'T': 150, 'aT': 52, 'bT': 40, 'aH': 6, 'bH': 5, 'LA': 110, 'LB': 110, 'bF': 180}),
    const MachinePreset('Stella', {'T': 144, 'aT': 48, 'bT': 60, 'aH': 6, 'bH': 8, 'LA': 110, 'LB': 110}),
    const MachinePreset('Prolunga', {'T': 144, 'aT': 56, 'bT': 42, 'aH': 6, 'bH': 4, 'LA': 115, 'LB': 100, 'E': 30}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  double get rT => radiusOf(g('T'));
  double get rA => radiusOf(g('aT'));
  double get rB => radiusOf(g('bT'));
  Offset get cA => Offset(-(rT + rA) * math.cos(math.pi / 6), -(rT + rA) * math.sin(math.pi / 6));
  Offset get cB => Offset((rT + rB) * math.cos(math.pi / 6), -(rT + rB) * math.sin(math.pi / 6));

  double angleA(double th) => -th * g('T') / g('aT') + g('aF') * math.pi / 180;
  double angleB(double th) => -th * g('T') / g('bT') + g('bF') * math.pi / 180;

  Offset pinA(double th) {
    final a = angleA(th);
    return cA + Offset(math.cos(a), math.sin(a)) * holeRadius(g('aT'), g('aH'));
  }

  Offset pinB(double th) {
    final a = angleB(th);
    return cB + Offset(math.cos(a), math.sin(a)) * holeRadius(g('bT'), g('bH'));
  }

  /// Snodo dei bracci (riferimento fisso della macchina) e penna.
  ({Offset joint, Offset pen, bool ok}) _linkage(double th) {
    final pa = pinA(th), pb = pinB(th);
    final d = pb - pa;
    final dd = d.distance;
    final la = g('LA'), lb = g('LB');
    final ok = dd <= la + lb && dd >= (la - lb).abs() && dd > 1e-6;
    final a = (la * la - lb * lb + dd * dd) / (2 * math.max(dd, 1e-6));
    final h = math.sqrt(math.max(la * la - a * a, 0));
    final u = dd > 1e-6 ? d / dd : const Offset(1, 0);
    final m = pa + u * a;
    final j = m + Offset(-u.dy, u.dx) * h;
    final arm = j - pa;
    final pen = j + (arm.distance > 1e-6 ? arm / arm.distance : u) * g('E');
    return (joint: j, pen: pen, ok: ok);
  }

  @override
  Offset local(double t) {
    final th = 2 * math.pi * t;
    return rot(_linkage(th).pen, -th);
  }

  int get _turns {
    final ta = g('aT').round(), tb = g('bT').round(), tt = g('T').round();
    final na = ta ~/ gcd(tt, ta), nb = tb ~/ gcd(tt, tb);
    return math.min(60, na * nb ~/ gcd(na, nb));
  }

  @override
  double get total => _turns.toDouble();

  @override
  double get crankPerTurn => 1;

  String? _problem;
  String _checked = '';

  @override
  String? get problem {
    final key = v.toString();
    if (key != _checked) {
      _checked = key;
      _problem = null;
      final n = (total * 720).round();
      for (var i = 0; i <= n; i++) {
        if (!_linkage(2 * math.pi * total * i / n).ok) {
          final pa = pinA(2 * math.pi * total * i / n), pb = pinB(2 * math.pi * total * i / n);
          _problem = (pb - pa).distance > g('LA') + g('LB')
              ? 'I bracci sono troppo corti: allungali o scegli fori più vicini al centro'
              : 'Un braccio è troppo lungo rispetto all\'altro';
          break;
        }
      }
    }
    return _problem;
  }

  @override
  String info() {
    final th = 2 * math.pi * t;
    final dente = ((th / (2 * math.pi) * g('T')).round() % g('T').round() + g('T').round()) % g('T').round();
    return 'Dente $dente/${g('T').toInt()} · giro ${(t.floor() + 1).clamp(1, _turns).toInt()}/$_turns';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final th = 2 * math.pi * t;
    // nel riferimento del foglio il meccanismo gira attorno al piatto
    Offset w(Offset p) => rot(p, -th);
    // piatto girevole (porta il foglio)
    gear(c, Offset.zero, rT, g('T').round(), 0, _plastica, px, alpha: 34);
    final tick = Paint()
      ..strokeWidth = 1 * px
      ..color = _plastica.withAlpha(190);
    for (var k = 0; k < g('T').round(); k += 4) {
      final a = k / g('T') * 2 * math.pi;
      final dir = Offset(math.cos(a), math.sin(a));
      c.drawLine(map(dir * (rT - 1.2)), map(dir * (rT - (k % 12 == 0 ? 4 : 2.4))), tick);
    }
    dot(c, Offset.zero, 2.5 * px, _plastica);
    // dischi
    for (final (cc, r, teeth, ang, holeKey, col) in [
      (cA, rA, g('aT'), angleA(th), 'aH', _arancio),
      (cB, rB, g('bT'), angleB(th), 'bH', const Color(0xFF43A047)),
    ]) {
      gear(c, w(cc), r, teeth.round(), ang - th, col, px);
      final dir = Offset(math.cos(ang - th), math.sin(ang - th));
      final nh = holesOf(teeth);
      for (var i = 1; i <= nh; i++) {
        final p = w(cc) + dir * holeRadius(teeth, i.toDouble());
        final sel = i == g(holeKey).round().clamp(1, nh).toInt();
        dot(c, p, math.max(0.9 * unit, 1.8 * px), sel ? const Color(0xFFD50000) : const Color(0xDDFFFFFF));
      }
      dot(c, w(cc), 2.2 * px, col);
      if (viewScale * unit * 5 >= 7) label(c, '${teeth.toInt()}', w(cc) - dir * r * 0.45, 5 * unit, col.withAlpha(230));
    }
    final lk = _linkage(th);
    final pa = w(pinA(th)), pb = w(pinB(th)), j = w(lk.joint), pen = w(lk.pen);
    rod(c, pa, g('E') > 0 ? pen : j, 4, _acciaio, px, holeEvery: 5);
    rod(c, pb, j, 4, _acciaio, px, holeEvery: 5);
    dot(c, pa, 1.6 * unit, _ottone);
    dot(c, pb, 1.6 * unit, _ottone);
    dot(c, j, 1.4 * unit, _ottone);
    penMark(c, pen, px);
  }
}

// ===========================================================================
// Tornio a rosetta (guilloché)

class TornioRosetta extends DrawingMachine {
  TornioRosetta() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.rosetta;

  static const _onde = ['Sinusoide', 'Grano d\'orzo', 'Triangolo', 'Onda quadra', 'Fiamma'];
  static bool _conc(Map<String, double> v) => (v['modo'] ?? 0) == 0;
  static bool _ecc(Map<String, double> v) => (v['modo'] ?? 0) == 1;
  static bool _raggi(Map<String, double> v) => (v['modo'] ?? 0) == 2;

  static final List<MachineParam> _params = [
    const MachineParam.choice('modo', 'Passate', [0, 1, 2], ['Concentriche', 'Eccentriche', 'Raggi'], group: 'Tornio'),
    const MachineParam.choice('onda', 'Profilo della rosetta', [0, 1, 2, 3, 4], _onde, group: 'Rosetta'),
    const MachineParam('n', 'Onde per giro', 1, 96, group: 'Rosetta', step: 1),
    const MachineParam('a', 'Profondità', 0, 20, group: 'Rosetta', step: 0.1, decimals: 1, unit: 'mm'),
    const MachineParam('a2', 'Seconda rosetta: profondità', 0, 10, group: 'Rosetta', step: 0.1, decimals: 1, unit: 'mm'),
    const MachineParam('n2', 'Seconda rosetta: onde', 1, 12, group: 'Rosetta', step: 1),
    const MachineParam('N', 'Numero di passate', 1, 150, group: 'Passate', step: 1),
    const MachineParam('R0', 'Raggio', 10, 150, group: 'Passate', unit: 'mm'),
    const MachineParam('passo', 'Avanzamento per passata', 0.5, 10,
        group: 'Passate', step: 0.1, decimals: 1, unit: 'mm', visible: _conc),
    const MachineParam('e', 'Eccentricità', 0, 100, group: 'Passate', unit: 'mm', visible: _ecc),
    const MachineParam('rin', 'Raggio interno', 0, 120, group: 'Passate', unit: 'mm', visible: _raggi),
    const MachineParam('lam', 'Lunghezza d\'onda', 4, 80, group: 'Passate', unit: 'mm', visible: _raggi),
    const MachineParam('sf', 'Sfasamento per passata', 0, 45, group: 'Passate', step: 0.5, decimals: 1, unit: '°'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Onde', {'modo': 0, 'onda': 0, 'n': 24, 'a': 5, 'N': 24, 'R0': 100, 'passo': 3, 'sf': 7.5, 'n2': 3}),
    const MachinePreset('Grano d\'orzo', {'modo': 0, 'onda': 1, 'n': 36, 'a': 4, 'N': 30, 'R0': 100, 'passo': 2.5, 'sf': 5}),
    const MachinePreset('Fiamme', {'modo': 0, 'onda': 4, 'n': 12, 'a': 8, 'N': 20, 'R0': 100, 'passo': 4, 'sf': 18, 'a2': 3, 'n2': 3}),
    const MachinePreset('Moiré', {'modo': 0, 'onda': 0, 'n': 60, 'a': 2, 'N': 40, 'R0': 100, 'passo': 2}),
    const MachinePreset('Rosone eccentrico', {'modo': 1, 'onda': 0, 'n': 12, 'a': 4, 'N': 48, 'R0': 55, 'e': 40}),
    const MachinePreset('Cerchi incrociati', {'modo': 1, 'a': 0, 'n': 1, 'N': 36, 'R0': 60, 'e': 35}),
    const MachinePreset('Raggi di sole', {'modo': 2, 'onda': 0, 'a': 3, 'N': 90, 'R0': 100, 'rin': 10, 'lam': 25, 'sf': 8}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get passes => g('N').round().clamp(1, 150).toInt();

  double wave(double x) {
    switch (g('onda').round()) {
      case 1:
        return 1 - 2 * math.sin(x / 2).abs();
      case 2:
        return 2 / math.pi * math.asin(math.sin(x));
      case 3:
        const k = 3.0;
        return _tanh(k * math.sin(x)) / _tanh(k);
      case 4:
        return math.sin(x + 0.6 * math.sin(x));
      default:
        return math.sin(x);
    }
  }

  static double _tanh(double x) {
    final e = math.exp(2 * x);
    return (e - 1) / (e + 1);
  }

  /// Raggio della rosetta all'angolo [th] (profilo del disco sagomato).
  double cam(double th) => g('a') * wave(g('n') * th) + g('a2') * math.sin(g('n2') * th);

  (int, double) _split(double t) {
    final k = t.floor().clamp(0, passes - 1).toInt();
    final u = (t - k).clamp(0.0, 1.0).toDouble();
    return (k, u);
  }

  @override
  int segment(double t) => _split(t).$1;

  @override
  Offset local(double t) {
    final (k, u) = _split(t);
    final th = 2 * math.pi * u;
    final sf = g('sf') * math.pi / 180 * k;
    final modo = g('modo').round();
    if (modo == 1) {
      final ang = 2 * math.pi * k / passes;
      final cc = Offset(math.cos(ang), math.sin(ang)) * g('e');
      final r = math.max(0.5, g('R0') + cam(th));
      return cc + Offset(math.cos(th + ang), math.sin(th + ang)) * r;
    }
    if (modo == 2) {
      final s = math.max(2.0, g('rin') + (g('R0') - g('rin')) * u);
      final al = 2 * math.pi * k / passes +
          (g('a') * wave(2 * math.pi * s / math.max(g('lam'), 1) + sf) + g('a2') * math.sin(g('n2') * u * 2 * math.pi)) / s;
      return Offset(math.cos(al), math.sin(al)) * s;
    }
    final r = math.max(0.5, g('R0') - k * g('passo') + g('a') * wave(g('n') * th + sf) + g('a2') * math.sin(g('n2') * th));
    return Offset(math.cos(th), math.sin(th)) * r;
  }

  @override
  double get total => passes.toDouble();

  @override
  double get crankPerTurn => 1;

  @override
  String info() => 'Passata ${_split(t).$1 + 1}/$passes · ${(_split(t).$2 * 360).round()}°';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final (k, u) = _split(t);
    final th = 2 * math.pi * u;
    final big = g('R0') + (g('modo') == 1 ? g('e') : 0) + g('a') + 14;
    // mandrino con le griffe
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3 * px
      ..color = _acciaio.withAlpha(190);
    c.drawCircle(map(Offset.zero), big * unit, Paint()..color = const Color(0x146F7C8C));
    c.drawCircle(map(Offset.zero), big * unit, ring);
    for (var j = 0; j < 3; j++) {
      final a = j * 2 * math.pi / 3 - math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      rod(c, dir * (big - 2), dir * (big - 12), 6, _acciaio, px);
    }
    // rosetta al centro (profilo sagomato)
    const rc = 14.0;
    final sc = g('a') + g('a2') > 0 ? 4 / (g('a') + g('a2')) : 0.0;
    final path = Path();
    for (var i = 0; i <= 720; i++) {
      final a = i / 720 * 2 * math.pi;
      final r = rc + cam(a) * sc;
      final p = map(Offset(math.cos(a), math.sin(a)) * r);
      if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
    }
    path.close();
    c.drawPath(path, Paint()..color = _ottone.withAlpha(90));
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2 * px
          ..color = _ottone);
    // tastatore sulla rosetta, slitta e bulino (penna)
    final pen = local(t);
    final feeler = Offset(math.cos(th), math.sin(th)) * (rc + cam(th) * sc + 2);
    dot(c, feeler, 1.8 * unit, _scuro);
    if (g('modo') == 1) {
      final ang = 2 * math.pi * k / passes;
      final cc = Offset(math.cos(ang), math.sin(ang)) * g('e');
      rod(c, Offset.zero, cc, 3, _plastica, px);
      dot(c, cc, 2.5 * px, _plastica);
      rod(c, cc, pen, 4, _acciaio, px, holeEvery: 10);
    } else {
      rod(c, feeler, pen, 4, _acciaio, px, holeEvery: 10);
    }
    if (viewScale * unit * 4 >= 6) {
      label(c, '${g('n').toInt()}', Offset.zero, 4.5 * unit, const Color(0xFF7A5A12));
    }
    penMark(c, pen, px);
  }
}

// ===========================================================================
// Ellissografo (compasso a cursori di Archimede)

class Ellissografo extends DrawingMachine {
  Ellissografo() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.ellissografo;

  static final List<MachineParam> _params = [
    const MachineParam('a', 'Semiasse orizzontale', 5, 160, group: 'Ellisse', unit: 'mm'),
    const MachineParam('b', 'Semiasse verticale', 5, 160, group: 'Ellisse', unit: 'mm'),
    const MachineParam('rot', 'Inclinazione', 0, 180, group: 'Ellisse', unit: '°'),
    const MachineParam('N', 'Numero di ellissi', 1, 72, group: 'Serie', step: 1),
    const MachineParam('da', 'Variazione orizzontale', -10, 10, group: 'Serie', step: 0.5, decimals: 1, unit: 'mm'),
    const MachineParam('db', 'Variazione verticale', -10, 10, group: 'Serie', step: 0.5, decimals: 1, unit: 'mm'),
    const MachineParam('drot', 'Rotazione per ellisse', -45, 45, group: 'Serie', step: 0.5, decimals: 1, unit: '°'),
    const MachineParam('dx', 'Spostamento orizzontale', -30, 30, group: 'Serie', step: 0.5, decimals: 1, unit: 'mm'),
    const MachineParam('dy', 'Spostamento verticale', -30, 30, group: 'Serie', step: 0.5, decimals: 1, unit: 'mm'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Rosone', {'a': 100, 'b': 40, 'N': 12, 'drot': 15}),
    const MachinePreset('Concentriche', {'a': 100, 'b': 60, 'N': 15, 'da': -5, 'db': -3}),
    const MachinePreset('Anelli ruotati', {'a': 100, 'b': 50, 'N': 10, 'da': -6, 'drot': 18}),
    const MachinePreset('Petali', {'a': 100, 'b': 20, 'N': 18, 'drot': 10}),
    const MachinePreset('Catena', {'a': 40, 'b': 25, 'N': 12, 'dx': 14}),
    const MachinePreset('Ellisse', {'a': 100, 'b': 60, 'N': 1}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get count => g('N').round().clamp(1, 72).toInt();

  (int, double) _split(double t) {
    final k = t.floor().clamp(0, count - 1).toInt();
    return (k, (t - k).clamp(0.0, 1.0).toDouble());
  }

  ({double a, double b, double r, Offset off}) shape(int k) {
    final m = k - (count - 1) / 2;
    return (
      a: math.max(1.0, g('a') + k * g('da')),
      b: math.max(1.0, g('b') + k * g('db')),
      r: (g('rot') + k * g('drot')) * math.pi / 180,
      off: Offset(g('dx'), g('dy')) * m,
    );
  }

  @override
  int segment(double t) => _split(t).$1;

  @override
  Offset local(double t) {
    final (k, u) = _split(t);
    final s = shape(k);
    final th = 2 * math.pi * u;
    return s.off + rot(Offset(s.a * math.cos(th), s.b * math.sin(th)), s.r);
  }

  @override
  double get total => count.toDouble();

  @override
  double get crankPerTurn => 1;

  @override
  String info() {
    final (k, u) = _split(t);
    final s = shape(k);
    return 'Ellisse ${k + 1}/$count · ${_num(s.a * 2, 0)}×${_num(s.b * 2, 0)} mm · ${(u * 360).round()}°';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final (k, u) = _split(t);
    final s = shape(k);
    final th = 2 * math.pi * u;
    Offset f(Offset p) => s.off + rot(p, s.r);
    final d = (s.a - s.b).abs();
    final lx = d + 16, ly = d + 16;
    // croce con le due scanalature
    for (final (p1, p2) in [(Offset(-lx, 0), Offset(lx, 0)), (Offset(0, -ly), Offset(0, ly))]) {
      rod(c, f(p1), f(p2), 12, _plastica, px);
      final a = map(f(p1 * 0.94)), b = map(f(p2 * 0.94));
      c.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = math.max(3 * unit, 2 * px)
            ..strokeCap = StrokeCap.round
            ..color = _scuro.withAlpha(120));
    }
    // cursori e asta
    final sa = Offset((s.a - s.b) * math.cos(th), 0);
    final sb = Offset(0, (s.b - s.a) * math.sin(th));
    final pen = Offset(s.a * math.cos(th), s.b * math.sin(th));
    final dir = pen - sb;
    final far = dir.distance > 1e-6 ? sb - dir / dir.distance * 12 : sb;
    rod(c, f(far), f(pen), 4, _arancio, px, holeEvery: 10);
    for (final p in [sa, sb]) {
      final q = map(f(p));
      c.drawRRect(
          RRect.fromRectAndRadius(Rect.fromCenter(center: q, width: 9 * unit, height: 9 * unit), Radius.circular(2 * unit)),
          Paint()..color = _ottone.withAlpha(200));
      c.drawCircle(q, 1.6 * unit, Paint()..color = const Color(0xFF5A4410));
    }
    if (viewScale * unit * 4 >= 6) {
      label(c, 'a ${_num(s.a, 0)}', f(Offset(lx + 9, 0)), 4.2 * unit, _scuro);
      label(c, 'b ${_num(s.b, 0)}', f(Offset(0, -ly - 7)), 4.2 * unit, _scuro);
    }
    penMark(c, f(pen), px);
  }
}

// ===========================================================================
// Pantografo

class Pantografo extends DrawingMachine {
  Pantografo() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.pantografo;

  static const kScale = <double>[0.1, 0.125, 1 / 6, 0.2, 0.25, 1 / 3, 0.4, 0.5, 2 / 3, 0.75, 1, 4 / 3, 1.5, 2, 2.5, 3, 4, 5, 6, 8, 10];
  static String scaleLabel(double s) {
    if ((s - 1).abs() < 1e-6) return '1:1';
    if (s > 1) return '×${_num(s, s == s.roundToDouble() ? 0 : 1)}';
    final inv = 1 / s;
    if ((inv - inv.round()).abs() < 1e-3) return '1/${inv.round()}';
    return '×${_num(s, 2)}';
  }

  static final List<MachineParam> _params = [
    MachineParam.choice('s', 'Scala', kScale, [for (final s in kScale) scaleLabel(s)], group: 'Scala'),
    const MachineParam.choice('inv', 'Copia', [0, 1], ['Diritta', 'Capovolta'], group: 'Scala'),
    const MachineParam('l', 'Lunghezza dei bracci', 100, 400, group: 'Bracci', step: 10, unit: 'mm'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Ingrandisci ×2', {'s': 2, 'l': 300}),
    const MachinePreset('Ingrandisci ×3', {'s': 3, 'l': 300}),
    const MachinePreset('Ingrandisci ×5', {'s': 5, 'l': 400}),
    const MachinePreset('Riduci a metà', {'s': 0.5, 'l': 300}),
    const MachinePreset('Riduci a un terzo', {'s': 1 / 3, 'l': 300}),
    const MachinePreset('Copia capovolta', {'s': 1, 'inv': 1, 'l': 250}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  /// Punta che ricalca (coordinate del disegno).
  Offset tracer = Offset.zero;
  bool _placed = false;

  double get scale => g('s');
  bool get inverted => g('inv') == 1;

  @override
  bool get tracing => true;

  @override
  void changed() {
    if (_placed) tracer = clampTracer(tracer);
  }

  /// Posizione della penna per la punta in [tr].
  Offset penFor(Offset tr) => center + (tr - center) * scale * (inverted ? -1 : 1);

  /// Tiene la punta dove i bracci ci arrivano.
  Offset clampTracer(Offset tr) {
    final reach = 2 * g('l') * unit * 0.97;
    final k = math.max(1.0, scale);
    final d = tr - center;
    final lim = reach / k;
    if (d.distance > lim && d.distance > 1e-9) return center + d / d.distance * lim;
    return tr;
  }

  void placeTracer(Offset tr) {
    _placed = true;
    tracer = clampTracer(tr);
  }

  void ensurePlaced() {
    if (_placed) return;
    _placed = true;
    tracer = clampTracer(center + Offset(60 * unit / math.max(1.0, scale), 40 * unit / math.max(1.0, scale)));
  }

  @override
  Offset local(double t) {
    final p = penFor(tracer) - center;
    return rot(Offset(p.dx, p.dy) / unit, -rotation);
  }

  @override
  double get total => 0;

  @override
  double get crankPerTurn => 1;

  @override
  String info() => 'Scala ${scaleLabel(scale)}${inverted ? ' capovolta' : ''} · bracci ${g('l').toInt()} mm';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    ensurePlaced();
    // si disegna direttamente in coordinate del disegno
    final p = center, tr = tracer, q = penFor(tracer);
    final l = g('l') * unit;
    final metal = _acciaio;
    void bar(Offset a, Offset b, {bool holes = false}) {
      c.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = math.max(5 * unit, 4 * px)
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFC9A26A).withAlpha(150));
      c.drawLine(
          a,
          b,
          Paint()
            ..strokeWidth = 1.1 * px
            ..color = const Color(0xFF7A5A2A));
      if (holes) {
        final len = (b - a).distance;
        if (len < 1) return;
        for (final s in kScale) {
          if (s <= 1) continue;
          final pos = a + (b - a) * ((len / s) / len).clamp(0.0, 1.0).toDouble();
          c.drawCircle(pos, math.max(1.1 * unit, 1.6 * px), Paint()..color = const Color(0xDDFFFFFF));
        }
      }
    }

    if (inverted) {
      // leva con il fulcro al centro: la copia è ruotata di mezzo giro
      bar(tr, q);
      final mid = (tr + q) / 2;
      final n = (q - tr).distance > 1e-6 ? Offset(-(q - tr).dy, (q - tr).dx) / (q - tr).distance : const Offset(0, 1);
      bar(tr + n * 18 * unit, q + n * 18 * unit);
      bar(tr, tr + n * 18 * unit);
      bar(q, q + n * 18 * unit);
      c.drawCircle(mid, 2.5 * px, Paint()..color = metal);
    } else {
      final outer = scale >= 1 ? q : tr;
      final inner = scale >= 1 ? tr : q;
      final d = (outer - p).distance;
      final kk = d > 1e-6 ? (inner - p).distance / d : 0.0;
      final h = math.sqrt(math.max(l * l - d * d / 4, 0));
      final u = d > 1e-6 ? (outer - p) / d : const Offset(1, 0);
      final apex = p + u * (d / 2) + Offset(-u.dy, u.dx) * h;
      final dd = p + (apex - p) * kk;
      final ff = apex + (inner - dd);
      bar(p, apex, holes: true);
      bar(apex, outer, holes: true);
      bar(dd, inner);
      bar(inner, ff);
      for (final j in [apex, dd, ff]) {
        c.drawCircle(j, math.max(1.6 * unit, 2.4 * px), Paint()..color = _ottone);
      }
    }
    // fulcro
    c.drawCircle(p, math.max(3 * unit, 4 * px), Paint()..color = metal.withAlpha(200));
    c.drawCircle(p, math.max(1.2 * unit, 1.6 * px), Paint()..color = const Color(0xFF2A2A2A));
    // punta che ricalca (blu) e penna (rossa)
    c.drawCircle(tr, 3.4 * px, Paint()..color = const Color(0xFF1E63D6));
    c.drawCircle(
        tr,
        6.5 * px,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * px
          ..color = const Color(0xFF1E63D6));
    c.drawCircle(q, 3.2 * px, Paint()..color = const Color(0xFFD50000));
    c.drawCircle(
        q,
        6.2 * px,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8 * px
          ..color = const Color(0xFFD50000));
    // portata massima
    final reach = 2 * g('l') * unit * 0.97 / math.max(1.0, scale);
    c.drawCircle(
        p,
        reach,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 * px
          ..color = const Color(0x551E63D6));
  }
}
