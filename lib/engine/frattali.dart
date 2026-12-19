part of 'machines.dart';

// Frattali: alberi e piante, curve frattali, fiocchi di neve.

// ===========================================================================
// Sistemi di Lindenmayer (riscrittura + tartaruga)

class _LSys {
  final String axiom;
  final Map<String, String> rules;
  final double angle;
  final String draw;

  /// Direzione iniziale (gradi): -90 = verso l'alto.
  final double heading;
  const _LSys(this.axiom, this.rules, this.angle, {this.draw = 'F', this.heading = 0});

  String expand(int n, {int limit = 400000}) {
    var s = axiom;
    for (var i = 0; i < n; i++) {
      final b = StringBuffer();
      for (final ch in s.split('')) {
        b.write(rules[ch] ?? ch);
      }
      final next = b.toString();
      if (next.length > limit) break;
      s = next;
    }
    return s;
  }
}

/// Linee della tartaruga, con la profondità dei rami per ogni linea.
({List<List<Offset>> lines, List<int> depth}) _turtle(String prog, _LSys sys,
    {double angleDeg = 0, double jitter = 0, int seed = 1, double shrink = 1}) {
  final turn = (angleDeg > 0 ? angleDeg : sys.angle) * math.pi / 180;
  var pos = Offset.zero;
  var dir = sys.heading * math.pi / 180;
  var len = 1.0;
  var depth = 0;
  final stack = <(Offset, double, double, int)>[];
  final lines = <List<Offset>>[];
  final depths = <int>[];
  var cur = <Offset>[pos];
  void end() {
    if (cur.length > 1) {
      lines.add(cur);
      depths.add(depth);
    }
    cur = <Offset>[pos];
  }

  for (var i = 0; i < prog.length; i++) {
    final ch = prog[i];
    if (sys.draw.contains(ch)) {
      final r = jitter > 0 ? (_hash01(i, depth, seed) - 0.5) * jitter : 0.0;
      final a = dir + r * 0.6;
      pos = pos + Offset(math.cos(a), math.sin(a)) * (len * (1 + r * 0.5));
      cur.add(pos);
    } else if (ch == 'f') {
      end();
      pos = pos + Offset(math.cos(dir), math.sin(dir)) * len;
      cur = <Offset>[pos];
    } else if (ch == '+') {
      dir += turn * (jitter > 0 ? 1 + (_hash01(depth, i, seed) - 0.5) * jitter : 1);
    } else if (ch == '-') {
      dir -= turn * (jitter > 0 ? 1 + (_hash01(i, i, seed) - 0.5) * jitter : 1);
    } else if (ch == '|') {
      dir += math.pi;
    } else if (ch == '[') {
      end();
      stack.add((pos, dir, len, depth));
      depth++;
      len *= shrink;
    } else if (ch == ']') {
      end();
      if (stack.isNotEmpty) {
        final st = stack.removeLast();
        pos = st.$1;
        dir = st.$2;
        len = st.$3;
        depth = st.$4;
      }
      cur = <Offset>[pos];
    }
  }
  end();
  return (lines: lines, depth: depths);
}

/// Porta le linee dentro un quadrato di lato [size] centrato nell'origine.
List<List<Offset>> _fit(List<List<Offset>> lines, double size) {
  var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
  for (final l in lines) {
    for (final p in l) {
      minX = math.min(minX, p.dx);
      maxX = math.max(maxX, p.dx);
      minY = math.min(minY, p.dy);
      maxY = math.max(maxY, p.dy);
    }
  }
  if (minX == double.infinity) return lines;
  final k = size / math.max(1e-9, math.max(maxX - minX, maxY - minY));
  final c = Offset((minX + maxX) / 2, (minY + maxY) / 2);
  return [
    for (final l in lines) [for (final p in l) (p - c) * k]
  ];
}

// ===========================================================================
// Alberi e piante

class AlberiPiante extends _Motivo {
  AlberiPiante() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.alberi;

  static const _sistemi = [
    _LSys('X', {'X': 'F[+X][-X]FX', 'F': 'FF'}, 25.7, heading: -90),
    _LSys('X', {'X': 'F+[[X]-X]-F[-FX]+X', 'F': 'FF'}, 25, heading: -90),
    _LSys('F', {'F': 'FF+[+F-F-F]-[-F+F+F]'}, 22.5, heading: -90),
    _LSys('X', {'X': 'F-[[X]+X]+F[+FX]-X', 'F': 'FF'}, 22.5, heading: -90),
    _LSys('F', {'F': 'F[+F]F[-F]F'}, 25.7, heading: -90),
    _LSys('F', {'F': 'F[+F]F[-F][F]'}, 20, heading: -90),
    _LSys('X', {'X': 'F[+X]F[-X]+X', 'F': 'FF'}, 20, heading: -90),
  ];
  static const _nomi = ['Albero', 'Pianta', 'Cespuglio', 'Felce', 'Erba', 'Alga', 'Ramo fiorito'];

  static final List<MachineParam> _params = [
    const MachineParam.choice('tipo', 'Pianta', [0, 1, 2, 3, 4, 5, 6], _nomi, group: 'Pianta'),
    const MachineParam('livello', 'Ramificazioni', 1, 8, group: 'Pianta', step: 1),
    const MachineParam('angolo', 'Angolo dei rami', 5, 60, group: 'Pianta', step: 0.5, decimals: 1, unit: '°'),
    const MachineParam('altezza', 'Grandezza', 30, 260, group: 'Pianta', unit: 'mm'),
    const MachineParam('caso', 'Naturalezza', 0, 1, group: 'Forma', step: 0.01, decimals: 2),
    const MachineParam('seme', 'Variante', 1, 999, group: 'Forma', step: 1),
    const MachineParam.choice('sottili', 'Rami sempre più sottili', [1, 0], ['Sì', 'No'], group: 'Forma'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Albero', {'tipo': 0, 'livello': 6, 'angolo': 25.7, 'altezza': 200, 'caso': 0.35, 'seme': 3, 'sottili': 1}),
    const MachinePreset('Pianta', {'tipo': 1, 'livello': 6, 'angolo': 25, 'altezza': 220, 'caso': 0.2, 'seme': 1, 'sottili': 1}),
    const MachinePreset('Cespuglio', {'tipo': 2, 'livello': 4, 'angolo': 22.5, 'altezza': 200, 'caso': 0.25, 'seme': 5, 'sottili': 1}),
    const MachinePreset('Felce', {'tipo': 3, 'livello': 6, 'angolo': 22.5, 'altezza': 230, 'caso': 0, 'seme': 1, 'sottili': 1}),
    const MachinePreset('Erba', {'tipo': 4, 'livello': 5, 'angolo': 25.7, 'altezza': 200, 'caso': 0.4, 'seme': 9, 'sottili': 1}),
    const MachinePreset('Alga', {'tipo': 5, 'livello': 5, 'angolo': 20, 'altezza': 210, 'caso': 0.3, 'seme': 4, 'sottili': 1}),
    const MachinePreset('Ramo fiorito', {'tipo': 6, 'livello': 6, 'angolo': 20, 'altezza': 210, 'caso': 0.3, 'seme': 2, 'sottili': 1}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  List<List<Offset>> build() {
    final sys = _sistemi[g('tipo').round().clamp(0, _sistemi.length - 1).toInt()];
    final prog = sys.expand(g('livello').round().clamp(1, 8).toInt(), limit: 120000);
    final r = _turtle(prog, sys, angleDeg: g('angolo'), jitter: g('caso'), seed: g('seme').round());
    final maxD = r.depth.fold<int>(0, math.max);
    if (g('sottili') >= 0.5) {
      pressures = [for (final d in r.depth) maxD == 0 ? 1.0 : math.max(0.22, 1 - 0.78 * d / maxD)];
    }
    return _fit(r.lines, g('altezza'));
  }

  @override
  String info() => '${_nomi[g('tipo').round().clamp(0, 6).toInt()]} · ${g('livello').toInt()} livelli · $_avanzamento';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    penMark(c, local(t), px);
  }
}

// ===========================================================================
// Curve frattali

class CurveFrattali extends _Motivo {
  CurveFrattali() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.curveFrattali;

  static const _sistemi = [
    _LSys('F--F--F', {'F': 'F+F--F+F'}, 60),
    _LSys('F++F++F', {'F': 'F+F--F+F'}, 60),
    _LSys('F', {'F': 'F+F-F-F+F'}, 90),
    _LSys('A', {'A': 'B-A-B', 'B': 'A+B+A'}, 60, draw: 'AB'),
    _LSys('FX', {'X': 'X+YF+', 'Y': '-FX-Y'}, 90),
    _LSys('A', {'A': '+BF-AFA-FB+', 'B': '-AF+BFB-FA+'}, 90),
    _LSys('A', {'A': 'A-B--B+A++AA+B-', 'B': '+A-BB--B-A++A+B'}, 60, draw: 'AB'),
    _LSys('F', {'F': '+F--F+'}, 45),
    _LSys('F-F-F-F', {'F': 'F+FF-FF-F-F+F+FF-F-F+F+FF+FF-F'}, 90),
    _LSys('F+F+F+F', {'F': 'F+F-F-FF+F+F-F'}, 90),
  ];
  static const _nomi = [
    'Fiocco di Koch',
    'Stella di Koch',
    'Koch quadrata',
    'Triangolo di Sierpiński',
    'Curva del drago',
    'Curva di Hilbert',
    'Curva di Gosper',
    'Curva di Lévy',
    'Isola di Koch',
    'Croce di Koch',
  ];
  static const _massimi = [6, 6, 5, 8, 14, 7, 5, 14, 3, 4];

  static final List<MachineParam> _params = [
    const MachineParam.choice('tipo', 'Curva', [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], _nomi, group: 'Curva'),
    const MachineParam('livello', 'Livello di dettaglio', 1, 14, group: 'Curva', step: 1),
    const MachineParam('grandezza', 'Grandezza', 30, 260, group: 'Curva', unit: 'mm'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Fiocco di Koch', {'tipo': 0, 'livello': 4, 'grandezza': 200}),
    const MachinePreset('Triangolo di Sierpiński', {'tipo': 3, 'livello': 6, 'grandezza': 210}),
    const MachinePreset('Curva del drago', {'tipo': 4, 'livello': 11, 'grandezza': 200}),
    const MachinePreset('Curva di Hilbert', {'tipo': 5, 'livello': 5, 'grandezza': 200}),
    const MachinePreset('Curva di Gosper', {'tipo': 6, 'livello': 4, 'grandezza': 200}),
    const MachinePreset('Curva di Lévy', {'tipo': 7, 'livello': 11, 'grandezza': 200}),
    const MachinePreset('Isola di Koch', {'tipo': 8, 'livello': 2, 'grandezza': 200}),
    const MachinePreset('Stella di Koch', {'tipo': 1, 'livello': 4, 'grandezza': 200}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get _tipo => g('tipo').round().clamp(0, _sistemi.length - 1).toInt();
  int get _livello => g('livello').round().clamp(1, _massimi[_tipo]).toInt();

  @override
  List<List<Offset>> build() {
    final sys = _sistemi[_tipo];
    final r = _turtle(sys.expand(_livello), sys);
    // la curva è una sola linea: si uniscono i pezzi che si toccano
    final joined = _chain(r.lines);
    return _fit([for (final s in joined) s.pts], g('grandezza'));
  }

  @override
  double get crankPerTurn => lines.length <= 2 ? 0.08 : 3;

  @override
  String info() => '${_nomi[_tipo]} · livello $_livello${_livello < g('livello').round() ? ' (massimo)' : ''} · $_avanzamento';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    penMark(c, local(t), px);
  }
}

// ===========================================================================
// Fiocchi di neve

class FiocchiNeve extends _Motivo {
  FiocchiNeve() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.fiocchi;

  static bool _nastro(Map<String, double> v) => (v['stile'] ?? 0).round() == 1;

  static final List<MachineParam> _params = [
    const MachineParam('raggio', 'Raggio', 20, 140, group: 'Cristallo', unit: 'mm'),
    const MachineParam.choice('bracci', 'Bracci', [6, 12, 8], ['6', '12', '8 (fantasia)'], group: 'Cristallo'),
    const MachineParam('livelli', 'Livelli di rami', 1, 4, group: 'Rami', step: 1),
    const MachineParam('rami', 'Rami per braccio', 1, 8, group: 'Rami', step: 1),
    const MachineParam('lunghezza', 'Lunghezza dei rami', 0.15, 0.8, group: 'Rami', step: 0.01, decimals: 2),
    const MachineParam('angolo', 'Angolo dei rami', 30, 85, group: 'Rami', step: 1, unit: '°'),
    const MachineParam('piastra', 'Piastra centrale', 0, 0.5, group: 'Cristallo', step: 0.01, decimals: 2),
    const MachineParam('seme', 'Variante', 1, 999, group: 'Rami', step: 1),
    const MachineParam.choice('stile', 'Disegno', [0, 1], ['Linee', 'Contorno'], group: 'Disegno'),
    const MachineParam('larghezza', 'Spessore del contorno', 1, 10,
        group: 'Disegno', step: 0.1, decimals: 1, unit: 'mm', visible: _nastro),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Stella di ghiaccio',
        {'raggio': 110, 'bracci': 6, 'livelli': 2, 'rami': 4, 'lunghezza': 0.45, 'angolo': 60, 'piastra': 0.12, 'seme': 4}),
    const MachinePreset('Felce di ghiaccio',
        {'raggio': 110, 'bracci': 6, 'livelli': 3, 'rami': 5, 'lunghezza': 0.4, 'angolo': 60, 'piastra': 0, 'seme': 11}),
    const MachinePreset('Piastra esagonale',
        {'raggio': 100, 'bracci': 6, 'livelli': 1, 'rami': 3, 'lunghezza': 0.3, 'angolo': 60, 'piastra': 0.35, 'seme': 2}),
    const MachinePreset('Fiocco a contorno',
        {'raggio': 110, 'bracci': 6, 'livelli': 2, 'rami': 3, 'lunghezza': 0.5, 'angolo': 60, 'piastra': 0.1, 'seme': 7, 'stile': 1, 'larghezza': 6}),
    const MachinePreset('Stella a dodici punte',
        {'raggio': 110, 'bracci': 12, 'livelli': 2, 'rami': 3, 'lunghezza': 0.35, 'angolo': 50, 'piastra': 0.08, 'seme': 5}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  /// Rami di un braccio (verso destra), simmetrici rispetto all'asse.
  void _branch(List<List<Offset>> out, Offset p, double dir, double len, int level, int id) {
    final end = p + Offset(math.cos(dir), math.sin(dir)) * len;
    out.add([p, end]);
    if (level <= 0) return;
    final n = g('rami').round().clamp(1, 8).toInt();
    final seed = g('seme').round();
    final ang = g('angolo') * math.pi / 180;
    for (var k = 0; k < n; k++) {
      final f = 0.18 + 0.75 * (k + 0.3 + 0.4 * _hash01(id, k, seed)) / n;
      final base = p + Offset(math.cos(dir), math.sin(dir)) * (len * f);
      final l = len * g('lunghezza') * (1 - f * 0.65) * (0.65 + 0.7 * _hash01(k, id + 7, seed));
      _branch(out, base, dir + ang, l, level - 1, id * 9 + k + 1);
      _branch(out, base, dir - ang, l, level - 1, id * 9 + k + 1);
    }
  }

  @override
  List<List<Offset>> build() {
    final arm = <List<Offset>>[];
    final r = g('raggio');
    final pl = g('piastra') * r;
    _branch(arm, Offset(pl, 0), 0, r - pl, g('livelli').round().clamp(1, 4).toInt(), 1);
    final n = g('bracci').round();
    final out = <List<Offset>>[];
    if (pl > 0.5) {
      // piastra esagonale (o poligonale) al centro, con un anello interno
      for (final rr in [pl, pl * 0.6]) {
        final poly = _regular(Offset.zero, rr / math.cos(math.pi / n), n, math.pi / n);
        out.add([...poly, poly.first]);
      }
    }
    for (var k = 0; k < n; k++) {
      final a = 2 * math.pi * k / n - math.pi / 2;
      for (final l in arm) {
        out.add([for (final p in l) rot(p, a)]);
      }
    }
    if (g('stile').round() == 1) {
      final s = _chain(out);
      return _ribbons(s, _arcLengths(s), g('larghezza'));
    }
    return [for (final s in _chain(out)) s.pts];
  }

  @override
  String info() => '${g('bracci').toInt()} bracci · ${g('livelli').toInt()} livelli · $_avanzamento';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    penMark(c, local(t), px);
  }
}
