part of 'machines.dart';

// Tecniche pittoriche: marmorizzazione, pittura centrifuga, lavagna a manopole.

Color _argb(double v) => Color(v.round() & 0xFFFFFFFF);

/// Tavolozza salvata nelle impostazioni (chiavi pal0…pal5).
List<Color> _palette(DrawingMachine m) => [
      for (var i = 0; i < 6; i++)
        if (m.v['pal$i'] != null) _argb(m.v['pal$i']!),
    ];

Map<String, double> _pal(List<int> colors) => {for (var i = 0; i < colors.length; i++) 'pal$i': colors[i].toDouble()};

const _palMare = [0xFF0B3C5D, 0xFF328CC1, 0xFFD9B310, 0xFFF4F4F4, 0xFF1D2731];
const _palTerra = [0xFF8C2F1B, 0xFFD9A441, 0xFF2E4A62, 0xFFF2E8CF, 0xFF4C6A3F];
const _palPavone = [0xFF0E4D64, 0xFF137177, 0xFF188977, 0xFF1D9A6C, 0xFFE9C46A, 0xFF264653];
const _palRose = [0xFF9D174D, 0xFFF472B6, 0xFFFBCFE8, 0xFF4C1D95, 0xFFFDF2F8];
const _palFuoco = [0xFFD00000, 0xFFFFBA08, 0xFFE85D04, 0xFF370617, 0xFFFAA307];
const _palPrimari = [0xFFE63946, 0xFF1D3557, 0xFFFFD166, 0xFF06D6A0, 0xFF118AB2];

// ===========================================================================
// Marmorizzazione (carta marmorizzata, ebru)

class Marmorizzazione extends DrawingMachine {
  Marmorizzazione() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.marmorizzazione;

  static const _schemi = ['Libero', 'Pietra', 'Pettinato', 'Pavone', 'Onde', 'Vortici'];

  static final List<MachineParam> _params = [
    const MachineParam.choice('schema', 'Si parte da', [0, 1, 2, 3, 4, 5], _schemi, group: 'Vasca'),
    const MachineParam('seme', 'Variante', 1, 999, group: 'Vasca', step: 1),
    const MachineParam.choice('fondo', 'Fondo', [1, 0], ['Primo colore della tavolozza', 'Nessuno (carta)'], group: 'Vasca'),
    const MachineParam('raggio', 'Grandezza della goccia', 2, 60, group: 'Gocce', unit: 'mm'),
    const MachineParam('denti', 'Denti del pettine', 2, 40, group: 'Pettine', step: 1),
    const MachineParam('passo', 'Distanza fra i denti', 4, 40, group: 'Pettine', unit: 'mm'),
    const MachineParam('forza', 'Trascinamento', 5, 80, group: 'Pettine e stilo', unit: 'mm'),
    const MachineParam('morbido', 'Morbidezza', 2, 40, group: 'Pettine e stilo', unit: 'mm'),
    const MachineParam('giro', 'Giro del vortice', 30, 720, group: 'Vortice', step: 5, unit: '°'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    MachinePreset('Pavone', {'schema': 3, 'seme': 3, 'fondo': 1, 'raggio': 14, 'denti': 12, 'passo': 12, 'forza': 30, 'morbido': 8, 'giro': 180, ..._pal(_palPavone)}),
    MachinePreset('Pietra', {'schema': 1, 'seme': 5, 'fondo': 1, 'raggio': 16, 'denti': 12, 'passo': 12, 'forza': 30, 'morbido': 8, 'giro': 180, ..._pal(_palTerra)}),
    MachinePreset('Pettinato', {'schema': 2, 'seme': 2, 'fondo': 1, 'raggio': 12, 'denti': 14, 'passo': 10, 'forza': 25, 'morbido': 6, 'giro': 180, ..._pal(_palMare)}),
    MachinePreset('Onde', {'schema': 4, 'seme': 8, 'fondo': 1, 'raggio': 12, 'denti': 12, 'passo': 14, 'forza': 30, 'morbido': 8, 'giro': 180, ..._pal(_palRose)}),
    MachinePreset('Vortici', {'schema': 5, 'seme': 4, 'fondo': 1, 'raggio': 14, 'denti': 12, 'passo': 12, 'forza': 30, 'morbido': 10, 'giro': 270, ..._pal(_palFuoco)}),
    MachinePreset('Vasca vuota', {'schema': 0, 'seme': 1, 'fondo': 0, 'raggio': 14, 'denti': 12, 'passo': 12, 'forza': 30, 'morbido': 8, 'giro': 180, ..._pal(_palPrimari)}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  List<String> get touchModes => const ['Gocce', 'Pettine', 'Stilo', 'Vortice'];

  @override
  bool get crankless => true;

  @override
  bool get painter => true;

  @override
  bool get autoDraw => false;

  /// Gocce di colore (mm), dalla più vecchia alla più recente.
  final List<(Color, List<Offset>)> _drops = [];
  String _scriptKey = '';
  Offset? _start, _last;

  @override
  void changed() {
    final key = '${g('schema')}|${g('seme')}|${_palette(this).map((c) => c.toARGB32()).join(',')}|${g('fondo')}';
    if (key != _scriptKey) {
      _scriptKey = key;
      _runScript();
    }
  }

  @override
  void reset() {
    t = 0;
    _drops.clear();
    _scriptKey = '';
  }

  // --- trasformazioni del colore sull'acqua (con suddivisione dei lati stirati)
  void _xform(Offset Function(Offset) f) {
    const maxLen = 1.4;
    for (var i = 0; i < _drops.length; i++) {
      final (col, pts) = _drops[i];
      final n = pts.length;
      final out = <Offset>[];
      final fs = [for (final p in pts) f(p)];
      final can = n < 9000;
      for (var k = 0; k < n; k++) {
        final a = pts[k], b = pts[(k + 1) % n];
        final fa = fs[k], fb = fs[(k + 1) % n];
        out.add(fa);
        final d = (fb - fa).distance;
        if (can && d > maxLen) {
          final m = math.min(12, (d / maxLen).ceil());
          for (var j = 1; j < m; j++) {
            out.add(f(Offset.lerp(a, b, j / m)!));
          }
        }
      }
      _drops[i] = (col, out);
    }
  }

  void drop(Offset c, double r, Color col) {
    _xform((p) {
      final d = p - c;
      final l2 = d.distanceSquared;
      if (l2 < 1e-9) return p + Offset(r, 0);
      return c + d * math.sqrt(1 + r * r / l2);
    });
    _drops.add((col, [for (var k = 0; k < 160; k++) c + Offset(math.cos(k * math.pi / 80), math.sin(k * math.pi / 80)) * r]));
  }

  void tine(Offset a, Offset dirU, double z, double lambda) {
    final u = _dir(dirU);
    if (u == Offset.zero) return;
    final n = Offset(-u.dy, u.dx);
    _xform((p) {
      final d = _dotP(p - a, n).abs();
      return p + u * (z * math.pow(0.5, d / lambda).toDouble());
    });
  }

  void comb(Offset a, Offset dirU, int teeth, double spacing, double z, double lambda) {
    final u = _dir(dirU);
    final n = Offset(-u.dy, u.dx);
    for (var k = 0; k < teeth; k++) {
      tine(a + n * ((k - (teeth - 1) / 2) * spacing), u, z, lambda);
    }
  }

  void vortex(Offset c, double angle, double lambda) {
    _xform((p) {
      final d = (p - c).distance;
      return c + rot(p - c, angle * math.pow(0.5, d / lambda).toDouble());
    });
  }

  Rect get _tank {
    final r = pageLocal();
    return r.isEmpty ? Rect.fromCenter(center: Offset.zero, width: 240, height: 240) : r;
  }

  void _runScript() {
    _drops.clear();
    final pal = _palette(this);
    if (pal.isEmpty) return;
    final r = _tank;
    final seed = g('seme').round();
    final schema = g('schema').round();
    if (schema == 0) return;
    final rr = g('raggio');
    final lam = g('morbido');
    final step = rr * 1.6;
    // gocce a griglia (con un po' di disordine), colori a giro
    // il primo colore fa da fondo: le gocce usano gli altri
    final inks = g('fondo') >= 0.5 && pal.length > 1 ? pal.sublist(1) : pal;
    var k = 0, row = 0;
    for (var y = r.top + step / 2; y < r.bottom; y += step, row++) {
      var col = 0;
      for (var x = r.left + step / 2; x < r.right; x += step, col++) {
        final casuale = schema == 1 || schema == 5;
        final jx = (_hash01(k, 1, seed) - 0.5) * step * (casuale ? 1.2 : 0.25);
        final jy = (_hash01(k, 2, seed) - 0.5) * step * (casuale ? 1.2 : 0.25);
        final rad = casuale ? rr * (0.6 + 0.9 * _hash01(k, 3, seed)) : rr;
        final ci = casuale ? (_hash01(k, 4, seed) * inks.length).floor() : (schema == 4 ? col : row);
        drop(Offset(x + jx, y + jy), rad, inks[ci % inks.length]);
        k++;
        if (k > 900) break;
      }
    }
    final w = r.width, h = r.height;
    switch (schema) {
      case 2:
        comb(Offset(r.center.dx, r.top), const Offset(0, 1), (w / 12).ceil(), 12, g('forza'), lam);
        comb(Offset(r.left, r.center.dy), const Offset(1, 0), (h / 12).ceil(), 12, g('forza'), lam);
      case 3:
        final sp = g('passo') * 2;
        comb(Offset(r.center.dx, r.top), const Offset(0, 1), (w / sp).ceil(), sp, g('forza'), lam);
        comb(Offset(r.center.dx + sp / 2, r.top), const Offset(0, -1), (w / sp).ceil(), sp, g('forza'), lam);
        comb(Offset(r.left, r.center.dy), const Offset(1, 0), (h / (sp / 3)).ceil(), sp / 3, g('forza') * 0.8, lam * 0.7);
      case 4:
        final sp = g('passo') * 1.5;
        for (var i = 0; i < (h / sp).ceil(); i++) {
          final y = r.top + (i + 0.5) * sp;
          tine(Offset(r.left, y), Offset(i.isEven ? 1 : -1, 0), g('forza'), lam);
        }
        comb(Offset(r.center.dx, r.top), const Offset(0, 1), (w / (sp * 2)).ceil(), sp * 2, g('forza') * 0.6, lam);
      case 5:
        final sp = math.max(w, h) / 4;
        var j = 0;
        for (var y = r.top + sp / 2; y < r.bottom; y += sp) {
          for (var x = r.left + sp / 2; x < r.right; x += sp) {
            vortex(Offset(x, y), (j.isEven ? 1 : -1) * g('giro') * math.pi / 180, sp / 4);
            j++;
          }
        }
      default:
        break;
    }
  }

  // --- tocchi
  @override
  bool editBegin(Offset mm, double tol) {
    _start = mm;
    _last = mm;
    if (touchMode == 0) {
      drop(mm, g('raggio'), ink);
      presetName = '';
    }
    return true;
  }

  @override
  void editMove(Offset mm) {
    final l = _last;
    if (l == null) return;
    if (touchMode == 0) {
      // trascinando si lasciano altre gocce
      if ((mm - l).distance > g('raggio') * 1.2) {
        drop(mm, g('raggio') * 0.8, ink);
        _last = mm;
      }
      return;
    }
    _last = mm;
  }

  @override
  void editEnd() {
    final s = _start, e = _last;
    _start = null;
    _last = null;
    if (s == null || e == null || touchMode == 0) return;
    final d = e - s;
    if (d.distance < 2) return;
    final z = math.min(g('forza') * 2, d.distance * 0.6);
    switch (touchMode) {
      case 1:
        comb(s, d, g('denti').round(), g('passo'), z, g('morbido'));
      case 2:
        tine(s, d, z, g('morbido'));
      default:
        vortex(s, (d.dx >= 0 ? 1 : -1) * g('giro') * math.pi / 180 * math.min(1.0, d.distance / 60), g('morbido') * 3);
    }
    presetName = '';
  }

  @override
  Offset local(double t) => Offset.zero;

  @override
  double get total => 0;

  @override
  double get crankPerTurn => 1;

  @override
  String info() =>
      '${_drops.length} gocce · ${touchModes[touchMode]}${touchMode == 0 ? ' col colore scelto' : ': trascinare sull\'acqua'}';

  @override
  void paintResult(Canvas c) {
    final pal = _palette(this);
    c.save();
    c.clipRect(page.isEmpty ? Rect.fromCenter(center: center, width: 240 * unit, height: 240 * unit) : page);
    if (g('fondo') >= 0.5 && pal.isNotEmpty) {
      c.drawRect(page.isEmpty ? const Rect.fromLTWH(-1e5, -1e5, 2e5, 2e5) : page, Paint()..color = pal.first);
    }
    for (final (col, pts) in _drops) {
      if (pts.length < 3) continue;
      c.drawPath(Path()..addPolygon([for (final p in pts) map(p)], true), Paint()..color = col);
    }
    c.restore();
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintResult(c);
    final s = _start, e = _last;
    if (s != null && e != null && touchMode > 0) {
      final guide = Paint()
        ..strokeWidth = 1.6 * px
        ..color = const Color(0xCCFFFFFF);
      if (touchMode == 1) {
        final u = _dir(e - s);
        final n = Offset(-u.dy, u.dx);
        final teeth = g('denti').round();
        for (var k = 0; k < teeth; k++) {
          final o = n * ((k - (teeth - 1) / 2) * g('passo'));
          c.drawLine(map(s + o), map(e + o), guide);
        }
      } else {
        c.drawLine(map(s), map(e), guide);
      }
    }
  }
}

// ===========================================================================
// Pittura centrifuga

class PitturaCentrifuga extends DrawingMachine {
  PitturaCentrifuga() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.centrifuga;

  static final List<MachineParam> _params = [
    const MachineParam('R', 'Raggio del disco', 40, 140, group: 'Disco', unit: 'mm'),
    const MachineParam.choice('forma', 'Foglio', [0, 1], ['Rotondo', 'Quadrato'], group: 'Disco'),
    const MachineParam('vel', 'Velocità', 0, 1, group: 'Disco', step: 0.01, decimals: 2),
    const MachineParam('goccia', 'Grandezza delle gocce', 2, 20, group: 'Colore', unit: 'mm'),
    const MachineParam('fili', 'Schizzi per goccia', 3, 40, group: 'Colore', step: 1),
    const MachineParam('lungo', 'Lunghezza degli schizzi', 0.1, 1, group: 'Colore', step: 0.01, decimals: 2),
    const MachineParam('colpi', 'Gocce automatiche', 0, 40, group: 'Automatico', step: 1),
    const MachineParam('seme', 'Variante', 1, 999, group: 'Automatico', step: 1),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    MachinePreset('Esplosione', {'R': 120, 'forma': 0, 'vel': 0.6, 'goccia': 9, 'fili': 18, 'lungo': 0.8, 'colpi': 14, 'seme': 3, ..._pal(_palFuoco)}),
    MachinePreset('Girandola', {'R': 120, 'forma': 0, 'vel': 1, 'goccia': 7, 'fili': 24, 'lungo': 0.9, 'colpi': 10, 'seme': 8, ..._pal(_palPrimari)}),
    MachinePreset('Fiore', {'R': 110, 'forma': 0, 'vel': 0.3, 'goccia': 12, 'fili': 12, 'lungo': 0.6, 'colpi': 6, 'seme': 2, ..._pal(_palRose)}),
    MachinePreset('Mare in tempesta', {'R': 120, 'forma': 1, 'vel': 0.8, 'goccia': 8, 'fili': 30, 'lungo': 1, 'colpi': 18, 'seme': 6, ..._pal(_palMare)}),
    MachinePreset('Disco vuoto', {'R': 120, 'forma': 0, 'vel': 0.6, 'goccia': 9, 'fili': 18, 'lungo': 0.8, 'colpi': 0, 'seme': 1, ..._pal(_palPrimari)}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  List<String> get touchModes => const ['Gocce'];

  @override
  bool get crankless => true;

  @override
  bool get painter => true;

  @override
  bool get autoDraw => false;

  final List<(Offset, Color, double, int)> _drops = [];
  Offset? _last;
  int _count = 0;

  @override
  void reset() {
    t = 0;
    _drops.clear();
    if (!page.isEmpty && (v['colpi'] ?? 0) > 0 && _started) v['colpi'] = 0;
    _started = true;
  }

  bool _started = false;

  @override
  bool editBegin(Offset mm, double tol) {
    _add(mm);
    _last = mm;
    return true;
  }

  @override
  void editMove(Offset mm) {
    final l = _last;
    if (l != null && (mm - l).distance > g('goccia') * 1.2) {
      _add(mm);
      _last = mm;
    }
  }

  @override
  void editEnd() => _last = null;

  void _add(Offset mm) {
    _count++;
    _drops.add((mm, ink, g('goccia') * (0.8 + 0.4 * _hash01(_count, 3, 7)), _count * 31 + 7));
    presetName = '';
  }

  List<(Offset, Color, double, int)> get _all {
    final pal = _palette(this);
    final n = g('colpi').round();
    final seed = g('seme').round();
    final out = <(Offset, Color, double, int)>[];
    if (pal.isNotEmpty) {
      for (var k = 0; k < n; k++) {
        final rr = g('R') * 0.75 * math.sqrt(_hash01(k, 1, seed));
        final a = 2 * math.pi * _hash01(k, 2, seed);
        out.add((
          Offset(math.cos(a), math.sin(a)) * rr,
          pal[k % pal.length],
          g('goccia') * (0.6 + 0.8 * _hash01(k, 3, seed)),
          k * 131 + seed
        ));
      }
    }
    return [...out, ..._drops];
  }

  @override
  Offset local(double t) => Offset.zero;

  @override
  double get total => 0;

  @override
  double get crankPerTurn => 1;

  @override
  String info() => '${_all.length} gocce · velocità ${(g('vel') * 100).round()}%';

  Path _paper() {
    final r = g('R');
    if (g('forma').round() == 1) {
      final pts = [Offset(-r, -r), Offset(r, -r), Offset(r, r), Offset(-r, r)];
      return Path()..addPolygon([for (final p in pts) map(p)], true);
    }
    return Path()..addOval(Rect.fromCircle(center: map(Offset.zero), radius: r * unit));
  }

  @override
  void paintResult(Canvas c) {
    final r = g('R');
    c.save();
    c.clipPath(_paper());
    for (final (pos, col, s, seed) in _all) {
      final paint = Paint()..color = col;
      c.drawCircle(map(pos), s * unit, paint);
      final th0 = math.atan2(pos.dy, pos.dx);
      final fili = g('fili').round();
      for (var i = 0; i < fili; i++) {
        final h1 = _hash01(seed, i, 1), h2 = _hash01(i, seed, 2), h3 = _hash01(seed + i, 5, 3);
        // gli schizzi partono dal bordo della goccia, soprattutto verso l'esterno
        final alpha = th0 + (h1 - 0.5) * math.pi * 1.4;
        final start = pos + Offset(math.cos(alpha), math.sin(alpha)) * s * 0.8;
        final rs = start.distance;
        final rEnd = rs + (r * 1.42 - rs) * g('lungo') * (0.25 + 0.75 * h2);
        final w0 = s * (0.15 + 0.35 * h3);
        final spin = g('vel') * 2.2;
        final baseA = math.atan2(start.dy, start.dx);
        final left = <Offset>[], right = <Offset>[];
        const steps = 28;
        for (var k = 0; k <= steps; k++) {
          final f = k / steps;
          final rr = rs + (rEnd - rs) * f;
          final a = baseA - spin * (rr - rs) / r;
          final pt = Offset(math.cos(a), math.sin(a)) * rr;
          final ahead = Offset(math.cos(a - spin * 0.02), math.sin(a - spin * 0.02)) * (rr + 0.5);
          final tdir = _dir(ahead - pt);
          final nrm = Offset(-tdir.dy, tdir.dx);
          final w = w0 * math.pow(1 - f, 0.8).toDouble() + 0.15;
          left.add(map(pt + nrm * w));
          right.add(map(pt - nrm * w));
        }
        c.drawPath(Path()..addPolygon([...left, ...right.reversed], true), paint);
        if (h2 > 0.55) {
          final a = baseA - spin * (rEnd - rs) / r;
          c.drawCircle(map(Offset(math.cos(a), math.sin(a)) * (rEnd + w0)), w0 * 0.7 * unit, paint);
        }
      }
    }
    c.restore();
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final paper = _paper();
    c.drawPath(paper, Paint()..color = const Color(0x10000000));
    paintResult(c);
    c.drawPath(
        paper,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * px
          ..color = const Color(0xAA6F7C8C));
    dot(c, Offset.zero, 3 * px, _acciaio);
  }
}

// ===========================================================================
// Lavagna a due manopole

class LavagnaManopole extends DrawingMachine {
  LavagnaManopole() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.lavagna;

  static final List<MachineParam> _params = [
    const MachineParam('passo', 'Spostamento per giro di manopola', 5, 80, group: 'Manopole', unit: 'mm'),
    const MachineParam('grandezza', 'Grandezza delle manopole', 8, 30, group: 'Manopole', unit: 'mm'),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Normale', {'passo': 30, 'grandezza': 16}),
    const MachinePreset('Fine', {'passo': 10, 'grandezza': 16}),
    const MachinePreset('Veloce', {'passo': 60, 'grandezza': 18}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  bool get directInput => true;

  @override
  bool get autoDraw => false;

  Offset cursor = Offset.zero;
  double _angL = 0, _angR = 0;
  int _mode = 0; // 0 libero, 1 manopola sinistra, 2 manopola destra
  double? _lastA;
  Offset? _lastP;

  Rect get _board => pageLocal().deflate(2);
  double get _kr => g('grandezza');
  Offset get _knobL => Offset(_board.left + _kr * 1.6, _board.bottom - _kr * 1.6);
  Offset get _knobR => Offset(_board.right - _kr * 1.6, _board.bottom - _kr * 1.6);

  @override
  void reset() {
    t = 0;
    cursor = Offset.zero;
  }

  @override
  void inputBegin(Offset mm) {
    if ((mm - _knobL).distance < _kr * 1.5) {
      _mode = 1;
      _lastA = math.atan2(mm.dy - _knobL.dy, mm.dx - _knobL.dx);
    } else if ((mm - _knobR).distance < _kr * 1.5) {
      _mode = 2;
      _lastA = math.atan2(mm.dy - _knobR.dy, mm.dx - _knobR.dx);
    } else {
      _mode = 0;
      _lastP = mm;
    }
  }

  @override
  void inputMove(Offset mm) {
    final b = _board;
    if (_mode == 0) {
      final l = _lastP;
      if (l == null) return;
      cursor += mm - l;
      _lastP = mm;
    } else {
      final c = _mode == 1 ? _knobL : _knobR;
      final a = math.atan2(mm.dy - c.dy, mm.dx - c.dx);
      var da = a - (_lastA ?? a);
      while (da > math.pi) {
        da -= 2 * math.pi;
      }
      while (da < -math.pi) {
        da += 2 * math.pi;
      }
      _lastA = a;
      final d = da / (2 * math.pi) * g('passo');
      if (_mode == 1) {
        _angL += da;
        cursor += Offset(d, 0);
      } else {
        _angR += da;
        cursor += Offset(0, -d);
      }
    }
    cursor = Offset(cursor.dx.clamp(b.left, b.right).toDouble(), cursor.dy.clamp(b.top, b.bottom).toDouble());
  }

  @override
  Offset local(double t) => cursor;

  @override
  double get total => 0;

  @override
  double get crankPerTurn => 1;

  @override
  String info() => 'Manopola sinistra: destra e sinistra · manopola destra: su e giù';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    for (final (k, ang, name) in [(_knobL, _angL, '↔'), (_knobR, _angR, '↕')]) {
      dot(c, k, _kr * unit, const Color(0xEEF5F5F5));
      c.drawCircle(
          map(k),
          _kr * unit,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 * px
            ..color = const Color(0xFF8C96A3));
      for (var i = 0; i < 12; i++) {
        final a = ang + i * math.pi / 6;
        final d = Offset(math.cos(a), math.sin(a));
        c.drawLine(
            map(k + d * _kr * 0.78),
            map(k + d * _kr * 0.95),
            Paint()
              ..strokeWidth = 1.2 * px
              ..color = const Color(0xFF8C96A3));
      }
      if (viewScale * unit * _kr * 0.5 >= 6) label(c, name, k, _kr * 0.6 * unit, const Color(0xFF5A6470));
    }
    final p = map(cursor);
    final cross = Paint()
      ..strokeWidth = 1.2 * px
      ..color = const Color(0xAAD50000);
    c.drawLine(p - Offset(10 * px, 0), p + Offset(10 * px, 0), cross);
    c.drawLine(p - Offset(0, 10 * px), p + Offset(0, 10 * px), cross);
    penMark(c, cursor, px);
  }
}
