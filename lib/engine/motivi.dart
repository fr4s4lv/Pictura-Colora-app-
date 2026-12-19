part of 'machines.dart';

// Motivi e tassellature: Tassellature, Arabeschi, Nodi e intrecci, Tessere di Truchet.

// ===========================================================================
// Trasformazioni affini del piano

class _Aff {
  final double a, b, c, d, tx, ty;
  const _Aff(this.a, this.b, this.c, this.d, this.tx, this.ty);

  static const id = _Aff(1, 0, 0, 1, 0, 0);

  factory _Aff.translate(Offset t) => _Aff(1, 0, 0, 1, t.dx, t.dy);

  /// Rotazione di [ang] attorno a [c].
  factory _Aff.rotate(double ang, [Offset c = Offset.zero]) {
    final co = math.cos(ang), si = math.sin(ang);
    return _Aff(co, si, -si, co, c.dx - (co * c.dx - si * c.dy), c.dy - (si * c.dx + co * c.dy));
  }

  factory _Aff.scale(double s) => _Aff(s, 0, 0, s, 0, 0);

  Offset apply(Offset p) => Offset(a * p.dx + c * p.dy + tx, b * p.dx + d * p.dy + ty);

  /// Prima [o], poi questa.
  _Aff mul(_Aff o) => _Aff(a * o.a + c * o.b, b * o.a + d * o.b, a * o.c + c * o.d, b * o.c + d * o.d,
      a * o.tx + c * o.ty + tx, b * o.tx + d * o.ty + ty);

  _Aff inverse() {
    final det = a * d - b * c;
    final ia = d / det, ib = -b / det, ic = -c / det, idd = a / det;
    return _Aff(ia, ib, ic, idd, -(ia * tx + ic * ty), -(ib * tx + idd * ty));
  }

  Float64List toMatrix4() => Float64List.fromList([a, b, 0, 0, c, d, 0, 0, 0, 0, 1, 0, tx, ty, 0, 1]);
}

_Aff _mapAff(DrawingMachine m) =>
    _Aff.translate(m.center).mul(_Aff.rotate(m.rotation)).mul(_Aff.scale(m.unit));

// ===========================================================================
// Linee: catene, incroci, sopra e sotto, nastri

String _key(Offset p, [double q = 1000]) => '${(p.dx * q).round()},${(p.dy * q).round()}';
Offset _dir(Offset v) {
  final l = v.distance;
  return l > 1e-12 ? v / l : Offset.zero;
}

double _crossP(Offset a, Offset b) => a.dx * b.dy - a.dy * b.dx;
double _dotP(Offset a, Offset b) => a.dx * b.dx + a.dy * b.dy;

class _Strand {
  final List<Offset> pts;
  final bool closed;
  _Strand(this.pts, this.closed);
}

/// Unisce le linee che si toccano agli estremi, proseguendo il più dritto possibile.
List<_Strand> _chain(List<List<Offset>> polys) {
  final ends = <String, List<(int, Offset)>>{};
  for (var i = 0; i < polys.length; i++) {
    final pl = polys[i];
    if (pl.length < 2) continue;
    ends.putIfAbsent(_key(pl.first), () => []).add((i * 2, _dir(pl[1] - pl[0])));
    ends.putIfAbsent(_key(pl.last), () => []).add((i * 2 + 1, _dir(pl[pl.length - 2] - pl.last)));
  }
  final link = <int, int>{};
  for (final l0 in ends.values) {
    final lst = List.of(l0);
    while (lst.length >= 2) {
      double? best;
      var ba = -1, bb = -1;
      for (var a = 0; a < lst.length; a++) {
        for (var b = a + 1; b < lst.length; b++) {
          final s = _dotP(lst[a].$2, lst[b].$2);
          if (best == null || s < best) {
            best = s;
            ba = a;
            bb = b;
          }
        }
      }
      link[lst[ba].$1] = lst[bb].$1;
      link[lst[bb].$1] = lst[ba].$1;
      lst.removeAt(bb);
      lst.removeAt(ba);
    }
  }
  final used = List<bool>.filled(polys.length, false);
  final out = <_Strand>[];
  for (var i = 0; i < polys.length; i++) {
    if (used[i] || polys[i].length < 2) continue;
    // all'indietro fino all'inizio (o al giro completo)
    var p = i, e = 0;
    var closed = false;
    for (var guard = 0; guard <= polys.length; guard++) {
      final partner = link[p * 2 + e];
      if (partner == null) break;
      final q = partner ~/ 2, qe = 1 - partner % 2;
      if (q == i && qe == 0) {
        closed = true;
        break;
      }
      if (used[q]) break;
      p = q;
      e = qe;
    }
    if (closed) {
      p = i;
      e = 0;
    }
    final sp = p, se = e;
    final pts = <Offset>[];
    for (var guard = 0; guard <= polys.length; guard++) {
      used[p] = true;
      final pl = e == 0 ? polys[p] : polys[p].reversed.toList();
      if (pts.isEmpty) {
        pts.addAll(pl);
      } else {
        pts.addAll(pl.skip(1));
      }
      final partner = link[p * 2 + (1 - e)];
      if (partner == null) break;
      final q = partner ~/ 2, qe = partner % 2;
      if (q == sp && qe == se) break;
      if (used[q]) break;
      p = q;
      e = qe;
    }
    out.add(_Strand(pts, closed && pts.length > 2 && (pts.first - pts.last).distance < 1e-6));
  }
  return out;
}

class _Cross {
  final int sa, sb;
  final double la, lb;
  _Cross(this.sa, this.la, this.sb, this.lb);
}

List<List<double>> _arcLengths(List<_Strand> s) => [
      for (final st in s)
        () {
          final a = <double>[0];
          for (var i = 1; i < st.pts.length; i++) {
            a.add(a.last + (st.pts[i] - st.pts[i - 1]).distance);
          }
          return a;
        }()
    ];

/// Incroci fra i trefoli: nei vertici comuni (con direzioni diverse) e dentro i segmenti.
List<_Cross> _crossings(List<_Strand> s, List<List<double>> acc) {
  final out = <_Cross>[];
  // vertici condivisi
  final vk = <String, List<(int, int)>>{};
  for (var si = 0; si < s.length; si++) {
    final p = s[si].pts;
    for (var j = 0; j < p.length; j++) {
      final interior = s[si].closed ? j < p.length - 1 : (j > 0 && j < p.length - 1);
      if (interior) vk.putIfAbsent(_key(p[j]), () => []).add((si, j));
    }
  }
  Offset tang(int si, int j) {
    final p = s[si].pts;
    final n = p.length;
    final a = j > 0 ? p[j - 1] : p[n - 2];
    final b = j < n - 1 ? p[j + 1] : p[1];
    return _dir(b - a);
  }

  for (final l in vk.values) {
    if (l.length != 2) continue;
    final ta = tang(l[0].$1, l[0].$2), tb = tang(l[1].$1, l[1].$2);
    if (_crossP(ta, tb).abs() > 0.3) {
      out.add(_Cross(l[0].$1, acc[l[0].$1][l[0].$2], l[1].$1, acc[l[1].$1][l[1].$2]));
    }
  }
  // segmenti che si tagliano (griglia di ricerca)
  final segs = <(int, int)>[];
  var tot = 0.0;
  for (var si = 0; si < s.length; si++) {
    for (var j = 0; j + 1 < s[si].pts.length; j++) {
      segs.add((si, j));
      tot += (s[si].pts[j + 1] - s[si].pts[j]).distance;
    }
  }
  if (segs.isEmpty) return out;
  final cell = math.max(0.5, tot / segs.length * 3);
  final grid = <int, List<int>>{};
  int ck(int x, int y) => (x + 100000) * 200003 + (y + 100000);
  for (var k = 0; k < segs.length; k++) {
    final (si, j) = segs[k];
    final a = s[si].pts[j], b = s[si].pts[j + 1];
    final x0 = (math.min(a.dx, b.dx) / cell).floor(), x1 = (math.max(a.dx, b.dx) / cell).floor();
    final y0 = (math.min(a.dy, b.dy) / cell).floor(), y1 = (math.max(a.dy, b.dy) / cell).floor();
    for (var x = x0; x <= x1; x++) {
      for (var y = y0; y <= y1; y++) {
        grid.putIfAbsent(ck(x, y), () => []).add(k);
      }
    }
  }
  final done = <int>{};
  for (final list in grid.values) {
    for (var u = 0; u < list.length; u++) {
      for (var w = u + 1; w < list.length; w++) {
        final i = list[u], k = list[w];
        final code = i < k ? i * segs.length + k : k * segs.length + i;
        if (!done.add(code)) continue;
        final (sa, ja) = segs[i];
        final (sb, jb) = segs[k];
        if (sa == sb && (ja - jb).abs() <= 1) continue;
        final a = s[sa].pts[ja], b = s[sa].pts[ja + 1], c = s[sb].pts[jb], d = s[sb].pts[jb + 1];
        final r = b - a, q = d - c;
        final den = _crossP(r, q);
        if (den.abs() < 1e-12) continue;
        final t = _crossP(c - a, q) / den, v = _crossP(c - a, r) / den;
        if (t > 1e-6 && t < 1 - 1e-6 && v > 1e-6 && v < 1 - 1e-6) {
          out.add(_Cross(sa, acc[sa][ja] + t * r.distance, sb, acc[sb][jb] + v * q.distance));
        }
      }
    }
  }
  return out;
}

/// Sopra o sotto per ogni incrocio, alternando lungo ogni trefolo.
List<bool> _overUnder(List<_Strand> s, List<_Cross> x) {
  final n = x.length * 2;
  final adj = List.generate(n, (_) => <int>[]);
  final per = List.generate(s.length, (_) => <(double, int)>[]);
  for (var ci = 0; ci < x.length; ci++) {
    adj[ci * 2].add(ci * 2 + 1);
    adj[ci * 2 + 1].add(ci * 2);
    per[x[ci].sa].add((x[ci].la, ci * 2));
    per[x[ci].sb].add((x[ci].lb, ci * 2 + 1));
  }
  for (final l in per) {
    l.sort((p, q) => p.$1.compareTo(q.$1));
    for (var i = 0; i + 1 < l.length; i++) {
      adj[l[i].$2].add(l[i + 1].$2);
      adj[l[i + 1].$2].add(l[i].$2);
    }
  }
  final over = List<bool?>.filled(n, null);
  for (var s0 = 0; s0 < n; s0++) {
    if (over[s0] != null) continue;
    over[s0] = true;
    final st = [s0];
    while (st.isNotEmpty) {
      final k = st.removeLast();
      for (final m in adj[k]) {
        if (over[m] == null) {
          over[m] = !over[k]!;
          st.add(m);
        }
      }
    }
  }
  return [for (final o in over) o ?? true];
}

/// Linea parallela a distanza [h] (spigoli acuti smussati solo sul lato esterno).
List<List<Offset>> _offsetPoly(_Strand st, double h) {
  final p = st.pts;
  final n = p.length;
  final out = <List<Offset>>[];
  for (var i = 0; i < n; i++) {
    Offset? a, b;
    if (st.closed) {
      a = i > 0 ? p[i - 1] : p[n - 2];
      b = i < n - 1 ? p[i + 1] : p[1];
    } else {
      a = i > 0 ? p[i - 1] : null;
      b = i < n - 1 ? p[i + 1] : null;
    }
    final d = a != null ? _dir(p[i] - a) : null;
    final e = b != null ? _dir(b - p[i]) : null;
    var np = d != null ? Offset(-d.dy, d.dx) : null;
    var nn = e != null ? Offset(-e.dy, e.dx) : null;
    np ??= nn ?? const Offset(0, 1);
    nn ??= np;
    final dot = _dotP(np, nn);
    final turn = d != null && e != null ? _crossP(d, e) : 0.0;
    final outer = (turn > 0 && h < 0) || (turn < 0 && h > 0);
    if (dot < -0.4 && outer) {
      out.add([p[i] + np * h, p[i] + nn * h]);
    } else {
      var m = (np + nn) / (1 + math.max(dot, -0.9));
      if (m.distance > 4) m = m / m.distance * 4;
      out.add([p[i] + m * h]);
    }
  }
  return out;
}

/// Nastri a doppia linea; con [x] e [over] i nastri che passano sotto si interrompono.
List<List<Offset>> _ribbons(List<_Strand> s, List<List<double>> acc, double w,
    {List<_Cross> x = const [], List<bool> over = const []}) {
  final gaps = List.generate(s.length, (_) => <double>[]);
  for (var ci = 0; ci < x.length; ci++) {
    if (!over[ci * 2]) gaps[x[ci].sa].add(x[ci].la);
    if (!over[ci * 2 + 1]) gaps[x[ci].sb].add(x[ci].lb);
  }
  final g = w * 0.9;
  final out = <List<Offset>>[];
  for (var si = 0; si < s.length; si++) {
    final st = s[si];
    final a = acc[si];
    final gp = gaps[si]..sort();
    bool cut(double l) {
      for (final c in gp) {
        if ((l - c).abs() < g) return true;
        if (st.closed && (l - c + a.last).abs() < g) return true;
        if (st.closed && (l - c - a.last).abs() < g) return true;
      }
      return false;
    }

    for (final sgn in [1.0, -1.0]) {
      final off = _offsetPoly(st, sgn * w / 2);
      var cur = <Offset>[];
      void flush() {
        if (cur.length > 1) out.add(cur);
        cur = <Offset>[];
      }

      for (var i = 0; i + 1 < st.pts.length; i++) {
        final pa = off[i].last, pb = off[i + 1].first;
        final len = a[i + 1] - a[i];
        final steps = math.max(1, (len / (w / 4)).ceil());
        for (var k = 0; k < steps; k++) {
          final f = k / steps;
          final l = a[i] + f * len;
          if (cut(l)) {
            flush();
          } else {
            if (k == 0 && off[i].length > 1 && i > 0) cur.add(off[i].first);
            cur.add(Offset.lerp(pa, pb, f)!);
          }
        }
      }
      final lastL = a.last;
      if (!cut(lastL)) cur.add(off.last.first);
      flush();
    }
  }
  return out;
}

List<Offset> _catmull(List<Offset> pts, bool closed, int k) {
  final p = closed && pts.length > 1 && (pts.first - pts.last).distance < 1e-9 ? pts.sublist(0, pts.length - 1) : pts;
  final m = p.length;
  if (m < 3) return List.of(pts);
  final out = <Offset>[];
  final spans = closed ? m : m - 1;
  for (var i = 0; i < spans; i++) {
    final p0 = closed ? p[(i - 1 + m) % m] : p[math.max(i - 1, 0)];
    final p1 = p[i];
    final p2 = p[(i + 1) % m];
    final p3 = closed ? p[(i + 2) % m] : p[math.min(i + 2, m - 1)];
    for (var s = 0; s < k; s++) {
      final t = s / k, t2 = t * t, t3 = t2 * t;
      out.add((p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5);
    }
  }
  out.add(closed ? p[0] : p[m - 1]);
  return out;
}

List<Offset> _regular(Offset c, double r, int n, double rot) =>
    [for (var k = 0; k < n; k++) c + Offset(math.cos(rot + 2 * math.pi * k / n), math.sin(rot + 2 * math.pi * k / n)) * r];

/// Numero pseudocasuale stabile in [0, 1).
double _hash01(int a, int b, int seed) {
  var h = (a * 73856093) ^ (b * 19349663) ^ (seed * 83492791) ^ 0x5bd1e995;
  h = (h ^ (h >> 13)) * 0x5bd1e995;
  h = h ^ (h >> 15);
  return (h & 0xFFFFFF) / 0x1000000;
}

// ===========================================================================
// Base dei motivi: linee calcolate una volta e percorse in ordine

abstract class _Motivo extends DrawingMachine with _Tratti {
  List<List<Offset>> _lines = const [];
  List<List<double>> _acc = const [];
  String _lkey = '';

  /// Linee del motivo (mm, riferimento della macchina).
  List<List<Offset>> build();

  String get _cacheKey {
    final r = pageLocal();
    String q(double x) => (x / 8).round().toString();
    return '$v|${q(r.left)},${q(r.top)},${q(r.right)},${q(r.bottom)}';
  }

  /// Pressione per ogni linea restituita da [build] (facoltativa).
  List<double>? pressures;
  List<double> _press = const [];

  @override
  double pressureAt(double t) => _press.isEmpty ? 1 : _press[split(t).$1.clamp(0, _press.length - 1).toInt()];

  List<List<Offset>> get lines {
    final k = _cacheKey;
    if (k != _lkey) {
      _lkey = k;
      pressures = null;
      final raw = build();
      final pr = pressures;
      _lines = [];
      _press = [];
      for (var i = 0; i < raw.length; i++) {
        if (raw[i].length < 2) continue;
        _lines.add(raw[i]);
        _press.add(pr != null && i < pr.length ? pr[i] : 1);
      }
      _acc = [
        for (final l in _lines)
          () {
            final a = <double>[0];
            for (var i = 1; i < l.length; i++) {
              a.add(a.last + (l[i] - l[i - 1]).distance);
            }
            return a;
          }()
      ];
    }
    return _lines;
  }

  @override
  List<List<Offset>>? get directLines => lines;

  @override
  int get tratti => math.max(1, lines.length);

  @override
  Offset local(double t) {
    final ls = lines;
    if (ls.isEmpty) return Offset.zero;
    final (k, u) = split(t);
    final l = ls[k];
    final a = _acc[k];
    final target = u * a.last;
    var lo = 0, hi = a.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (a[mid] <= target) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final seg = a[hi] - a[lo];
    return Offset.lerp(l[lo], l[hi], seg > 1e-12 ? (target - a[lo]) / seg : 0)!;
  }

  @override
  double get crankPerTurn => 3;

  String get _avanzamento {
    final (k, _) = split(t);
    return 'linea ${k + 1}/${lines.length}';
  }

  /// Tutto il motivo, leggero, sotto la macchina.
  void paintPreview(Canvas c, double px, {Color color = const Color(0x554F7BD9)}) {
    final path = Path();
    for (final l in lines) {
      final p0 = map(l.first);
      path.moveTo(p0.dx, p0.dy);
      for (final p in l.skip(1)) {
        final q = map(p);
        path.lineTo(q.dx, q.dy);
      }
    }
    c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1 * px
          ..color = color);
  }
}

// ===========================================================================
// Tassellature (alla Escher)

class Tassellature extends _Motivo {
  Tassellature() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.tassellature;

  static const _gruppi = [
    'Quadrati: traslazione',
    'Quadrati: rotazione di 90°',
    'Esagoni: traslazione',
    'Esagoni: rotazione di 120°',
    'Triangoli: rotazione di 180°',
    'Quadrati: glissoriflessione',
  ];

  static final List<MachineParam> _params = [
    const MachineParam.choice('gruppo', 'Ripetizione', [0, 1, 2, 3, 4, 5], _gruppi, group: 'Tessera'),
    const MachineParam('lato', 'Lato della tessera', 15, 90, group: 'Tessera', unit: 'mm'),
    const MachineParam('punti', 'Punti per lato', 1, 4, group: 'Tessera', step: 1),
    const MachineParam.choice('curva', 'Lati', [1, 0], ['Curvi', 'Spezzati'], group: 'Tessera'),
  ];

  @override
  List<MachineParam> get params => _params;

  static Map<String, double> _o(Map<String, double> base, List<(int, int, double, double)> off) =>
      {...base, for (final (e, j, x, y) in off) ...{'o${e}_${j}x': x, 'o${e}_${j}y': y}};

  static final List<MachinePreset> _presets = [
    MachinePreset('Onde a incastro',
        _o({'gruppo': 0, 'lato': 35, 'punti': 2, 'curva': 1}, [(0, 1, 0, -0.18), (0, 2, 0, 0.18), (1, 1, 0, 0.18), (1, 2, 0, -0.18)])),
    MachinePreset('Girandola', _o({'gruppo': 1, 'lato': 40, 'punti': 1, 'curva': 1}, [(0, 1, 0.1, -0.22), (1, 1, -0.1, -0.22)])),
    MachinePreset('Alveare ondulato',
        _o({'gruppo': 2, 'lato': 22, 'punti': 1, 'curva': 1}, [(0, 1, 0, 0.18), (1, 1, 0, -0.18), (2, 1, 0, 0.18)])),
    MachinePreset('Elica a tre pale',
        _o({'gruppo': 3, 'lato': 24, 'punti': 2, 'curva': 1},
            [(0, 1, 0.05, 0.22), (0, 2, 0, -0.1), (1, 1, 0.05, 0.22), (1, 2, 0, -0.1), (2, 1, 0.05, 0.22), (2, 2, 0, -0.1)])),
    MachinePreset('Triangoli a esse',
        _o({'gruppo': 4, 'lato': 45, 'punti': 1, 'curva': 1}, [(0, 1, 0, 0.25), (1, 1, 0, 0.25), (2, 1, 0, 0.25)])),
    MachinePreset('Uccelli in volo',
        _o({'gruppo': 5, 'lato': 38, 'punti': 2, 'curva': 1}, [(0, 1, 0, 0.2), (0, 2, 0, -0.12), (1, 1, 0, -0.25), (1, 2, 0, 0.1)])),
    const MachinePreset('Quadrati semplici', {'gruppo': 0, 'lato': 30, 'punti': 1, 'curva': 0}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  List<String> get touchModes => const ['Traccia i contorni', 'Modifica la tessera', 'Disegna ripetuto'];

  @override
  bool get repeatMode => touchMode == 2;

  int get _gi => g('gruppo').round().clamp(0, 5).toInt();
  double get _l => g('lato');
  int get _k => g('punti').round().clamp(1, 4).toInt();

  /// Vertici della tessera e lati liberi, ognuno con la trasformazione che lo
  /// porta sul lato gemello.
  ({List<Offset> verts, List<(Offset, Offset, _Aff)> edges}) _geo() {
    final l = _l, h = l / 2;
    Offset vtx(double r, double deg) => Offset(math.cos(deg * math.pi / 180), math.sin(deg * math.pi / 180)) * r;
    _Aff rotTo(Offset c, Offset from, Offset to) =>
        _Aff.rotate(math.atan2(to.dy - c.dy, to.dx - c.dx) - math.atan2(from.dy - c.dy, from.dx - c.dx), c);
    switch (_gi) {
      case 1:
        final v = [Offset(-h, -h), Offset(h, -h), Offset(h, h), Offset(-h, h)];
        return (verts: v, edges: [(v[0], v[1], _Aff.rotate(math.pi / 2, v[0])), (v[1], v[2], _Aff.rotate(-math.pi / 2, v[2]))]);
      case 2:
        final v = [for (var k = 0; k < 6; k++) vtx(l, k * 60.0)];
        return (
          verts: v,
          edges: [
            for (var k = 0; k < 3; k++) (v[k], v[k + 1], _Aff.translate(-(v[k] + v[k + 1]))),
          ]
        );
      case 3:
        final v = [for (var k = 0; k < 6; k++) vtx(l, k * 60.0)];
        return (
          verts: v,
          edges: [
            (v[0], v[1], rotTo(v[0], v[1], v[5])),
            (v[2], v[3], rotTo(v[2], v[3], v[1])),
            (v[4], v[5], rotTo(v[4], v[5], v[3])),
          ]
        );
      case 4:
        final r = l / math.sqrt(3);
        final v = [vtx(r, -90), vtx(r, 30), vtx(r, 150)];
        return (
          verts: v,
          edges: [
            for (var k = 0; k < 3; k++)
              () {
                final m = (v[k] + v[(k + 1) % 3]) / 2;
                return (v[k], m, _Aff.rotate(math.pi, m));
              }(),
          ]
        );
      case 5:
        final v = [Offset(-h, -h), Offset(h, -h), Offset(h, h), Offset(-h, h)];
        return (verts: v, edges: [(v[0], v[3], _Aff.translate(Offset(l, 0))), (v[0], v[1], _Aff(-1, 0, 0, 1, 0, l))]);
      default:
        final v = [Offset(-h, -h), Offset(h, -h), Offset(h, h), Offset(-h, h)];
        return (
          verts: v,
          edges: [(v[0], v[1], _Aff.translate(Offset(0, l))), (v[0], v[3], _Aff.translate(Offset(l, 0)))]
        );
    }
  }

  /// Punti di controllo del lato libero [e] (estremi compresi).
  List<Offset> _ctrl(int e, Offset a, Offset b) {
    final k = _k;
    final t = _dir(b - a), n = Offset(-t.dy, t.dx);
    return [
      a,
      for (var j = 1; j <= k; j++)
        a + (b - a) * (j / (k + 1)) + (t * (v['o${e}_${j}x'] ?? 0) + n * (v['o${e}_${j}y'] ?? 0)) * _l,
      b,
    ];
  }

  List<Offset> _edgeCurve(int e, Offset a, Offset b) {
    final c = _ctrl(e, a, b);
    return g('curva') >= 0.5 ? _catmull(c, false, 10) : c;
  }

  List<_Aff> _tilesCache = const [];
  String _tkey = '';

  List<_Aff> get tiles {
    final k = _cacheKey;
    if (k == _tkey) return _tilesCache;
    _tkey = k;
    final geo = _geo();
    final region = pageLocal(_l * 1.5);
    var c0 = Offset.zero;
    for (final p in geo.verts) {
      c0 += p;
    }
    c0 = c0 / geo.verts.length.toDouble();
    String tk(_Aff t) => '${_key(t.apply(c0), 20)}|${_key(t.apply(c0 + const Offset(1, 0.37)), 20)}';
    final gens = [for (final e in geo.edges) e.$3, for (final e in geo.edges) e.$3.inverse()];
    final seen = <String>{tk(_Aff.id)};
    final out = <_Aff>[_Aff.id];
    final queue = <_Aff>[_Aff.id];
    while (queue.isNotEmpty && out.length < 5000) {
      final t = queue.removeLast();
      for (final gg in gens) {
        final nt = t.mul(gg);
        final c = nt.apply(c0);
        if (!region.contains(c)) continue;
        if (!seen.add(tk(nt))) continue;
        out.add(nt);
        queue.add(nt);
      }
    }
    _tilesCache = out;
    return out;
  }

  /// Lati della tessera di base: liberi e gemelli.
  List<List<Offset>> _outline() {
    final geo = _geo();
    final out = <List<Offset>>[];
    for (var e = 0; e < geo.edges.length; e++) {
      final (a, b, gg) = geo.edges[e];
      final c = _edgeCurve(e, a, b);
      out.add(c);
      out.add([for (final p in c) gg.apply(p)]);
    }
    return out;
  }

  @override
  List<List<Offset>> build() {
    final base = _outline();
    final seen = <String>{};
    final out = <List<Offset>>[];
    for (final t in tiles) {
      for (final edge in base) {
        final pl = [for (final p in edge) t.apply(p)];
        final mid = pl[pl.length ~/ 2];
        if (!seen.add(_key(mid, 20))) continue;
        out.add(pl);
      }
    }
    // in ordine di distanza dal centro: il disegno cresce dalla tessera di base
    out.sort((a, b) => a[a.length ~/ 2].distanceSquared.compareTo(b[b.length ~/ 2].distanceSquared));
    return out;
  }

  @override
  List<Float64List> repeatTransforms() {
    final m = _mapAff(this);
    final mi = m.inverse();
    return [for (final t in tiles) m.mul(t).mul(mi).toMatrix4()];
  }

  // --- modifica della tessera
  (int, int)? _drag;

  List<(int, int, Offset)> _handles() {
    final geo = _geo();
    return [
      for (var e = 0; e < geo.edges.length; e++)
        for (var j = 1; j <= _k; j++) (e, j, _ctrl(e, geo.edges[e].$1, geo.edges[e].$2)[j]),
    ];
  }

  @override
  bool editBegin(Offset mm, double tol) {
    if (touchMode != 1) return false;
    (int, int)? best;
    var bd = tol;
    for (final (e, j, p) in _handles()) {
      final d = (p - mm).distance;
      if (d < bd) {
        bd = d;
        best = (e, j);
      }
    }
    _drag = best;
    return best != null;
  }

  @override
  void editMove(Offset mm) {
    final d = _drag;
    if (d == null) return;
    final (e, j) = d;
    final geo = _geo();
    final (a, b, _) = geo.edges[e];
    final t = _dir(b - a), n = Offset(-t.dy, t.dx);
    final base = a + (b - a) * (j / (_k + 1));
    final off = (mm - base) / _l;
    v['o${e}_${j}x'] = _dotP(off, t).clamp(-0.45, 0.45).toDouble();
    v['o${e}_${j}y'] = _dotP(off, n).clamp(-0.45, 0.45).toDouble();
    presetName = '';
    changed();
  }

  @override
  void editEnd() => _drag = null;

  @override
  String info() => '${_gruppi[_gi]} · ${tiles.length} tessere · $_avanzamento';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    final geo = _geo();
    for (var e = 0; e < geo.edges.length; e++) {
      final (a, b, gg) = geo.edges[e];
      final cur = _edgeCurve(e, a, b);
      for (final (pts, col) in [(cur, _arancio), ([for (final p in cur) gg.apply(p)], _plastica)]) {
        final path = Path();
        final p0 = map(pts.first);
        path.moveTo(p0.dx, p0.dy);
        for (final p in pts.skip(1)) {
          final q = map(p);
          path.lineTo(q.dx, q.dy);
        }
        c.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2 * px
              ..color = col.withAlpha(220));
      }
    }
    if (touchMode == 1) {
      for (final (e, j, p) in _handles()) {
        final sel = _drag != null && _drag!.$1 == e && _drag!.$2 == j;
        dot(c, p, 7 * px, const Color(0xFFFFFFFF));
        dot(c, p, 5 * px, sel ? const Color(0xFFD50000) : _arancio);
      }
    } else if (touchMode == 0) {
      penMark(c, local(t), px);
    }
  }
}

// ===========================================================================
// Arabeschi: stelle e intrecci (poligoni a contatto)

class Arabeschi extends _Motivo {
  Arabeschi() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.arabeschi;

  static const _griglie = ['Quadrati', 'Esagoni', 'Ottagoni e quadrati', 'Esagoni e triangoli', 'Rosone'];
  static bool _rosone(Map<String, double> v) => (v['griglia'] ?? 0).round() == 4;
  static bool _noRosone(Map<String, double> v) => !_rosone(v);
  static bool _nastro(Map<String, double> v) => (v['stile'] ?? 0).round() > 0;

  static final List<MachineParam> _params = [
    const MachineParam.choice('griglia', 'Griglia', [0, 1, 2, 3, 4], _griglie, group: 'Griglia'),
    const MachineParam('lato', 'Grandezza', 6, 60, group: 'Griglia', unit: 'mm', visible: _noRosone),
    const MachineParam('punte', 'Punte del rosone', 5, 24, group: 'Griglia', step: 1, visible: _rosone),
    const MachineParam('anelli', 'Anelli', 1, 5, group: 'Griglia', step: 1, visible: _rosone),
    const MachineParam('crescita', 'Distanza fra gli anelli', 1.3, 2.2,
        group: 'Griglia', step: 0.01, decimals: 2, visible: _rosone),
    const MachineParam('raggio', 'Raggio del rosone', 30, 150, group: 'Griglia', unit: 'mm', visible: _rosone),
    const MachineParam('angolo', 'Angolo delle linee', 30, 85, group: 'Stelle', step: 0.5, decimals: 1, unit: '°'),
    const MachineParam('apertura', 'Apertura', 0, 0.6, group: 'Stelle', step: 0.01, decimals: 2),
    const MachineParam.choice('stile', 'Disegno', [0, 1, 2], ['Linee', 'Nastro intrecciato', 'Nastro'], group: 'Linee'),
    const MachineParam('larghezza', 'Larghezza del nastro', 0.5, 8,
        group: 'Linee', step: 0.1, decimals: 1, unit: 'mm', visible: _nastro),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Stelle a otto punte', {'griglia': 2, 'lato': 20, 'angolo': 67.5, 'stile': 1, 'larghezza': 2.6}),
    const MachinePreset('Stelle a sei punte', {'griglia': 1, 'lato': 20, 'angolo': 60, 'stile': 1, 'larghezza': 2.6}),
    const MachinePreset('Stelle e croci', {'griglia': 0, 'lato': 26, 'angolo': 67.5, 'stile': 1, 'larghezza': 2.8}),
    const MachinePreset('Stelle e esagoni', {'griglia': 3, 'lato': 14, 'angolo': 75, 'stile': 0}),
    const MachinePreset('Rosone a sedici punte',
        {'griglia': 4, 'punte': 16, 'anelli': 2, 'crescita': 1.5, 'raggio': 120, 'angolo': 65, 'stile': 0}),
    const MachinePreset('Rosone a dieci punte',
        {'griglia': 4, 'punte': 10, 'anelli': 3, 'crescita': 1.5, 'raggio': 120, 'angolo': 70, 'stile': 1, 'larghezza': 2}),
    const MachinePreset('Rosone a dodici punte',
        {'griglia': 4, 'punte': 12, 'anelli': 2, 'crescita': 1.6, 'raggio': 120, 'angolo': 60, 'stile': 0}),
    const MachinePreset('Stelle aperte', {'griglia': 2, 'lato': 20, 'angolo': 67.5, 'apertura': 0.3, 'stile': 2, 'larghezza': 1.8}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get _gr => g('griglia').round().clamp(0, 4).toInt();

  List<List<Offset>> _polygons() {
    final a = g('lato');
    final out = <List<Offset>>[];
    final s3 = math.sqrt(3);
    if (_gr == 4) {
      final n = g('punte').round().clamp(5, 24).toInt();
      final rings = g('anelli').round().clamp(1, 5).toInt();
      final q = g('crescita');
      final r0 = g('raggio') / math.pow(q, rings);
      var inner = _regular(Offset.zero, r0, n, 0);
      out.add(inner);
      for (var k = 1; k <= rings; k++) {
        final outer = _regular(Offset.zero, r0 * math.pow(q, k), n, 0);
        for (var i = 0; i < n; i++) {
          out.add([inner[i], inner[(i + 1) % n], outer[(i + 1) % n], outer[i]]);
        }
        inner = outer;
      }
      return out;
    }
    final r = pageLocal(a * 2);
    bool inside(List<Offset> p) {
      var c = Offset.zero;
      for (final q in p) {
        c += q;
      }
      return r.contains(c / p.length.toDouble());
    }

    void add(List<Offset> p) {
      if (inside(p)) out.add(p);
    }

    switch (_gr) {
      case 1:
        for (var i = (r.left / (1.5 * a)).floor() - 1; i <= (r.right / (1.5 * a)).ceil() + 1; i++) {
          final j0 = (r.top / (s3 * a) - i / 2).floor() - 1, j1 = (r.bottom / (s3 * a) - i / 2).ceil() + 1;
          for (var j = j0; j <= j1; j++) {
            add(_regular(Offset(1.5 * a * i, s3 * a * (j + i / 2)), a, 6, 0));
          }
        }
      case 2:
        final w = a * (1 + math.sqrt(2));
        final ro = a / (2 * math.sin(math.pi / 8));
        for (var i = (r.left / w).floor() - 1; i <= (r.right / w).ceil() + 1; i++) {
          for (var j = (r.top / w).floor() - 1; j <= (r.bottom / w).ceil() + 1; j++) {
            add(_regular(Offset(i * w, j * w), ro, 8, math.pi / 8));
            add(_regular(Offset((i + 0.5) * w, (j + 0.5) * w), a / math.sqrt(2), 4, 0));
          }
        }
      case 3:
        for (var j = (r.top / (s3 * a)).floor() - 1; j <= (r.bottom / (s3 * a)).ceil() + 1; j++) {
          for (var i = ((r.left - a * j) / (2 * a)).floor() - 1; i <= ((r.right - a * j) / (2 * a)).ceil() + 1; i++) {
            final c = Offset(2 * a * i + a * j, s3 * a * j);
            add(_regular(c, a, 6, 0));
            add(_regular(c + Offset(a, a / s3), a / s3, 3, -math.pi / 2));
            add(_regular(c + Offset(a, -a / s3), a / s3, 3, math.pi / 2));
          }
        }
      default:
        for (var i = (r.left / a).floor() - 1; i <= (r.right / a).ceil() + 1; i++) {
          for (var j = (r.top / a).floor() - 1; j <= (r.bottom / a).ceil() + 1; j++) {
            add(_regular(Offset(i * a, j * a), a / math.sqrt(2), 4, math.pi / 4));
          }
        }
    }
    return out;
  }

  /// Linee a contatto (metodo di Hankin): da ogni lato partono due raggi.
  List<List<Offset>> _hankin(List<List<Offset>> polys) {
    final th = g('angolo') * math.pi / 180;
    final delta = g('apertura');
    final out = <List<Offset>>[];
    for (var poly in polys) {
      var area = 0.0;
      for (var i = 0; i < poly.length; i++) {
        area += _crossP(poly[i], poly[(i + 1) % poly.length]);
      }
      if (area < 0) poly = poly.reversed.toList();
      final n = poly.length;
      final info = <(Offset, Offset, Offset, double)>[];
      for (var i = 0; i < n; i++) {
        final a = poly[i], b = poly[(i + 1) % n];
        final e = _dir(b - a);
        info.add(((a + b) / 2, e, Offset(-e.dy, e.dx), delta * (b - a).distance / 2));
      }
      for (var i = 0; i < n; i++) {
        final (m1, e1, n1, d1) = info[i];
        final (m2, e2, n2, d2) = info[(i + 1) % n];
        final p = m1 + e1 * d1;
        final dp = e1 * math.cos(th) + n1 * math.sin(th);
        final q = m2 - e2 * d2;
        final dq = e2 * -math.cos(th) + n2 * math.sin(th);
        final den = _crossP(dp, dq);
        Offset? x;
        if (den.abs() < 1e-9) {
          if (_crossP(q - p, dp).abs() < 1e-6) x = (p + q) / 2;
        } else {
          final t = _crossP(q - p, dq) / den;
          final u = _crossP(q - p, dp) / den;
          if (t > 0 && u > 0) x = p + dp * t;
        }
        if (x != null) out.add([p, x, q]);
      }
    }
    return out;
  }

  @override
  List<List<Offset>> build() {
    final strands = _chain(_hankin(_polygons()));
    final stile = g('stile').round();
    if (stile == 0) {
      return [for (final s in strands) s.pts];
    }
    final acc = _arcLengths(strands);
    final w = g('larghezza');
    if (stile == 2) return _ribbons(strands, acc, w);
    final x = _crossings(strands, acc);
    return _ribbons(strands, acc, w, x: x, over: _overUnder(strands, x));
  }

  @override
  String info() => '${_griglie[_gr]} · ${_num(g('angolo'), 1)}° · $_avanzamento';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    penMark(c, local(t), px);
  }
}

// ===========================================================================
// Nodi e intrecci (nastri su griglia, con interruzioni)

class NodiIntrecci extends _Motivo {
  NodiIntrecci() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.nodi;

  static bool _cornice(Map<String, double> v) => (v['forma'] ?? 0).round() == 1;
  static bool _anello(Map<String, double> v) => (v['forma'] ?? 0).round() == 2;
  static bool _nastro(Map<String, double> v) => (v['stile'] ?? 0).round() == 0;

  static final List<MachineParam> _params = [
    const MachineParam.choice('forma', 'Forma', [0, 1, 2], ['Rettangolo', 'Cornice', 'Anello'], group: 'Griglia'),
    const MachineParam('colonne', 'Colonne', 2, 20, group: 'Griglia', step: 1),
    const MachineParam('righe', 'Righe', 2, 14, group: 'Griglia', step: 1),
    const MachineParam('cella', 'Grandezza delle celle', 6, 40, group: 'Griglia', unit: 'mm'),
    const MachineParam('spessore', 'Spessore della cornice', 1, 4, group: 'Griglia', step: 1, visible: _cornice),
    const MachineParam('foro', 'Raggio interno', 10, 120, group: 'Griglia', unit: 'mm', visible: _anello),
    const MachineParam('casuali', 'Interruzioni casuali', 0, 0.6, group: 'Interruzioni', step: 0.01, decimals: 2),
    const MachineParam('seme', 'Variante', 1, 999, group: 'Interruzioni', step: 1),
    const MachineParam.choice('simm', 'Simmetria', [0, 1, 2], ['Nessuna', 'Specchio', 'Quattro quarti'],
        group: 'Interruzioni'),
    const MachineParam.choice('stile', 'Disegno', [0, 1], ['Nastro intrecciato', 'Linea'], group: 'Nastro'),
    const MachineParam('larghezza', 'Larghezza del nastro', 1, 10,
        group: 'Nastro', step: 0.1, decimals: 1, unit: 'mm', visible: _nastro),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Treccia', {'forma': 0, 'colonne': 8, 'righe': 3, 'cella': 22, 'casuali': 0, 'larghezza': 4.5}),
    const MachinePreset('Nodo quadrato',
        {'forma': 0, 'colonne': 6, 'righe': 6, 'cella': 24, 'casuali': 0.25, 'seme': 7, 'simm': 2, 'larghezza': 4.5}),
    const MachinePreset('Fregio',
        {'forma': 0, 'colonne': 14, 'righe': 3, 'cella': 16, 'casuali': 0.3, 'seme': 21, 'simm': 1, 'larghezza': 3.5}),
    const MachinePreset('Cornice intrecciata',
        {'forma': 1, 'colonne': 10, 'righe': 8, 'cella': 18, 'spessore': 1, 'casuali': 0, 'larghezza': 3.6}),
    const MachinePreset('Anello', {'forma': 2, 'colonne': 12, 'righe': 3, 'cella': 18, 'foro': 50, 'casuali': 0, 'larghezza': 3.6}),
    const MachinePreset('Anello con nodi',
        {'forma': 2, 'colonne': 16, 'righe': 4, 'cella': 15, 'foro': 45, 'casuali': 0.25, 'seme': 5, 'larghezza': 3.2}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  List<String> get touchModes => const ['Traccia il nastro', 'Interrompi gli incroci'];

  int get _w => g('colonne').round().clamp(2, 20).toInt();
  int get _h => g('righe').round().clamp(2, 14).toInt();
  int get _forma => g('forma').round();
  int get _f {
    final f = g('spessore').round().clamp(1, 4).toInt();
    return math.max(1, math.min(f, math.min(_w, _h) ~/ 2 - 1));
  }

  double get _s => g('cella') / 2;

  bool _inHole(int i, int j) {
    if (_forma != 1) return false;
    final f = _f;
    return i > 2 * f && i < 2 * _w - 2 * f && j > 2 * f && j < 2 * _h - 2 * f;
  }

  /// Muro (rimbalzo) nel punto: (orizzontale x, verticale y).
  (bool, bool) _walls(int i, int j) {
    final w = _w, h = _h;
    var fx = false, fy = false;
    if (_forma != 2) fx = i <= 0 || i >= 2 * w;
    fy = j <= 0 || j >= 2 * h;
    if (_forma == 1) {
      final f = _f;
      final inI = i >= 2 * f && i <= 2 * w - 2 * f, inJ = j >= 2 * f && j <= 2 * h - 2 * f;
      if ((i == 2 * f || i == 2 * w - 2 * f) && inJ) fx = true;
      if ((j == 2 * f || j == 2 * h - 2 * f) && inI) fy = true;
    }
    if (!fx && !fy) {
      final b = breakAt(i, j);
      if (b == 1) fy = true;
      if (b == 2) fx = true;
    }
    return (fx, fy);
  }

  bool _isCrossing(int i, int j) {
    if ((i + j).isEven) return false;
    if (_forma != 2 && (i <= 0 || i >= 2 * _w)) return false;
    if (j <= 0 || j >= 2 * _h) return false;
    if (_inHole(i, j)) return false;
    if (_forma == 1) {
      final f = _f;
      final onI = (i == 2 * f || i == 2 * _w - 2 * f) && j >= 2 * f && j <= 2 * _h - 2 * f;
      final onJ = (j == 2 * f || j == 2 * _h - 2 * f) && i >= 2 * f && i <= 2 * _w - 2 * f;
      if (onI || onJ) return false;
    }
    return true;
  }

  /// Interruzione nel punto: 0 nessuna, 1 orizzontale, 2 verticale.
  int breakAt(int i, int j) {
    final raw = v['b_${i}_$j'];
    if (raw != null) return raw.round();
    final dens = g('casuali');
    if (dens <= 0) return 0;
    var ci = i, cj = j;
    final simm = g('simm').round();
    if (simm >= 1 && _forma != 2) ci = math.min(i, 2 * _w - i);
    if (simm >= 2) cj = math.min(j, 2 * _h - j);
    final seed = g('seme').round();
    if (_hash01(ci, cj, seed) >= dens) return 0;
    return _hash01(cj, ci, seed + 17) < 0.5 ? 1 : 2;
  }

  Offset _toMm(double i, double j) {
    if (_forma == 2) {
      final ang = 2 * math.pi * i / (2 * _w) - math.pi / 2;
      final r = g('foro') + j * _s;
      return Offset(math.cos(ang), math.sin(ang)) * r;
    }
    return Offset((i - _w) * _s, (j - _h) * _s);
  }

  List<_Strand> _strands() {
    final w = _w, h = _h;
    const dirs = [(1, 1), (1, -1), (-1, 1), (-1, -1)];
    int di(int dx, int dy) => dirs.indexWhere((d) => d.$1 == dx && d.$2 == dy);
    int norm(int i) => _forma == 2 ? ((i % (2 * w)) + 2 * w) % (2 * w) : i;
    int code(int i, int j, int d) => ((norm(i) * 64) + j) * 4 + d;
    final visited = <int>{};
    final out = <_Strand>[];
    for (var i0 = 0; i0 <= 2 * w; i0++) {
      for (var j0 = 0; j0 <= 2 * h; j0++) {
        if (!_isCrossing(i0, j0)) continue;
        for (var d0 = 0; d0 < 4; d0++) {
          if (visited.contains(code(i0, j0, d0))) continue;
          var i = i0, j = j0, dx = dirs[d0].$1, dy = dirs[d0].$2;
          final pts = <Offset>[];
          var closed = false;
          for (var guard = 0; guard < 20000; guard++) {
            visited.add(code(i, j, di(dx, dy)));
            visited.add(code(i, j, di(-dx, -dy)));
            if (pts.isEmpty) pts.add(_toMm(i.toDouble(), j.toDouble()));
            final qi = i + dx, qj = j + dy;
            final (fx, fy) = _walls(norm(qi), qj);
            final nx = fx ? -dx : dx, ny = fy ? -dy : dy;
            if (fx || fy) {
              // il nastro rimbalza un po' prima del muro
              final pull = Offset(fx ? dx.toDouble() : 0, fy ? dy.toDouble() : 0) * 0.42;
              pts.add(_toMm(qi - pull.dx, qj - pull.dy));
            } else {
              pts.add(_toMm(qi.toDouble(), qj.toDouble()));
            }
            i = norm(qi);
            j = qj;
            dx = nx;
            dy = ny;
            if (i == norm(i0) && j == j0 && di(dx, dy) == d0) {
              closed = true;
              break;
            }
          }
          if (closed && pts.length > 2) {
            pts[pts.length - 1] = pts.first;
            out.add(_Strand(_catmull(pts, true, 8), true));
          }
        }
      }
    }
    return out;
  }

  @override
  List<List<Offset>> build() {
    final s = _strands();
    if (g('stile').round() == 1) return [for (final st in s) st.pts];
    final acc = _arcLengths(s);
    final x = _crossings(s, acc);
    return _ribbons(s, acc, g('larghezza'), x: x, over: _overUnder(s, x));
  }

  @override
  bool editBegin(Offset mm, double tol) {
    if (touchMode != 1) return false;
    (int, int)? best;
    var bd = math.max(tol, _s * 0.6);
    for (var i = 0; i <= 2 * _w; i++) {
      for (var j = 0; j <= 2 * _h; j++) {
        if (!_isCrossing(i, j)) continue;
        final d = (_toMm(i.toDouble(), j.toDouble()) - mm).distance;
        if (d < bd) {
          bd = d;
          best = (i, j);
        }
      }
    }
    if (best == null) return false;
    final (i, j) = best;
    setRaw('b_${i}_$j', ((breakAt(i, j) + 1) % 3).toDouble());
    return true;
  }

  @override
  String info() => '$_w×$_h celle · $_avanzamento';

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    if (touchMode == 1) {
      for (var i = 0; i <= 2 * _w; i++) {
        for (var j = 0; j <= 2 * _h; j++) {
          if (!_isCrossing(i, j)) continue;
          final b = breakAt(i, j);
          final p = _toMm(i.toDouble(), j.toDouble());
          if (b == 0) {
            dot(c, p, 3.5 * px, _plastica.withAlpha(170));
          } else {
            final along = b == 1
                ? _toMm(i + 0.45, j.toDouble()) - _toMm(i - 0.45, j.toDouble())
                : _toMm(i.toDouble(), j + 0.45) - _toMm(i.toDouble(), j - 0.45);
            rod(c, p - along / 2, p + along / 2, 1.6, const Color(0xFFD50000), px);
          }
        }
      }
    } else {
      penMark(c, local(t), px);
    }
  }
}

// ===========================================================================
// Tessere di Truchet

class TessereTruchet extends _Motivo {
  TessereTruchet() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.truchet;

  static const _tipi = ['Archi', 'Spezzate', 'Diagonali'];

  static final List<MachineParam> _params = [
    const MachineParam.choice('tipo', 'Tessere', [0, 1, 2], _tipi, group: 'Tessere'),
    const MachineParam('lato', 'Lato', 4, 60, group: 'Tessere', unit: 'mm'),
    const MachineParam('prob', 'Tessere girate', 0, 1, group: 'Disposizione', step: 0.01, decimals: 2),
    const MachineParam('seme', 'Variante', 1, 9999, group: 'Disposizione', step: 1),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Onde di archi', {'tipo': 0, 'lato': 14, 'prob': 0.5, 'seme': 1}),
    const MachinePreset('Labirinto', {'tipo': 2, 'lato': 10, 'prob': 0.5, 'seme': 10}),
    const MachinePreset('Archi grandi', {'tipo': 0, 'lato': 30, 'prob': 0.5, 'seme': 3}),
    const MachinePreset('Spezzate', {'tipo': 1, 'lato': 16, 'prob': 0.5, 'seme': 7}),
    const MachinePreset('Cerchi ordinati', {'tipo': 0, 'lato': 18, 'prob': 1, 'seme': 1}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  @override
  List<String> get touchModes => const ['Traccia le linee', 'Gira le tessere'];

  double get _l => g('lato');

  ({int i0, int i1, int j0, int j1}) _range() {
    final r = pageLocal(_l);
    var i0 = (r.left / _l).floor(), i1 = (r.right / _l).ceil();
    var j0 = (r.top / _l).floor(), j1 = (r.bottom / _l).ceil();
    // al massimo circa 8000 tessere
    while ((i1 - i0) * (j1 - j0) > 8000) {
      i0++;
      i1--;
      j0++;
      j1--;
    }
    return (i0: i0, i1: i1, j0: j0, j1: j1);
  }

  int orientation(int i, int j) {
    final raw = v['r_${i}_$j'];
    if (raw != null) return raw.round() & 1;
    final p = g('prob');
    if (p >= 1) return (i + j).isEven ? 1 : 0;
    return _hash01(i, j, g('seme').round()) < p ? 1 : 0;
  }

  List<Offset> _arc(Offset c, double r, double a0, double a1) =>
      [for (var k = 0; k <= 8; k++) c + Offset(math.cos(a0 + (a1 - a0) * k / 8), math.sin(a0 + (a1 - a0) * k / 8)) * r];

  @override
  List<List<Offset>> build() {
    final rg = _range();
    final l = _l, h = l / 2;
    final tipo = g('tipo').round();
    final polys = <List<Offset>>[];
    for (var i = rg.i0; i < rg.i1; i++) {
      for (var j = rg.j0; j < rg.j1; j++) {
        final o = orientation(i, j);
        final x = i * l, y = j * l;
        final tl = Offset(x, y), tr = Offset(x + l, y), bl = Offset(x, y + l), br = Offset(x + l, y + l);
        final top = Offset(x + h, y), left = Offset(x, y + h), right = Offset(x + l, y + h), bottom = Offset(x + h, y + l);
        switch (tipo) {
          case 2:
            polys.add(o == 0 ? [tl, br] : [tr, bl]);
          case 1:
            if (o == 0) {
              polys.add([top, left]);
              polys.add([right, bottom]);
            } else {
              polys.add([top, right]);
              polys.add([left, bottom]);
            }
          default:
            if (o == 0) {
              polys.add(_arc(tl, h, 0, math.pi / 2));
              polys.add(_arc(br, h, math.pi, 3 * math.pi / 2));
            } else {
              polys.add(_arc(tr, h, math.pi, math.pi / 2));
              polys.add(_arc(bl, h, 0, -math.pi / 2));
            }
        }
      }
    }
    return [for (final s in _chain(polys)) s.pts];
  }

  @override
  bool editBegin(Offset mm, double tol) {
    if (touchMode != 1) return false;
    final i = (mm.dx / _l).floor(), j = (mm.dy / _l).floor();
    setRaw('r_${i}_$j', (1 - orientation(i, j)).toDouble());
    return true;
  }

  @override
  String info() {
    final rg = _range();
    return '${_tipi[g('tipo').round().clamp(0, 2).toInt()]} · ${(rg.i1 - rg.i0) * (rg.j1 - rg.j0)} tessere · $_avanzamento';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    if (touchMode == 1) {
      final rg = _range();
      final grid = Paint()
        ..strokeWidth = 1 * px
        ..color = const Color(0x334F7BD9);
      for (var i = rg.i0; i <= rg.i1; i++) {
        c.drawLine(map(Offset(i * _l, rg.j0 * _l)), map(Offset(i * _l, rg.j1 * _l)), grid);
      }
      for (var j = rg.j0; j <= rg.j1; j++) {
        c.drawLine(map(Offset(rg.i0 * _l, j * _l)), map(Offset(rg.i1 * _l, j * _l)), grid);
      }
    } else {
      penMark(c, local(t), px);
    }
  }
}
