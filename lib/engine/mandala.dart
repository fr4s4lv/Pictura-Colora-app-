part of 'machines.dart';

// ===========================================================================
// Mandala: anelli concentrici, ognuno con il suo motivo ripetuto in giro.

/// Un pulsante che una macchina aggiunge alle sue regolazioni.
class MachineAction {
  /// 'aggiungi', 'dado', 'su', 'giu', 'elimina'.
  final String icon;
  final String label;
  final void Function() run;
  const MachineAction(this.icon, this.label, this.run);
}

class MandalaCreator extends _Motivo {
  MandalaCreator() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.mandala;

  static const int maxAnelli = 8;

  static const _motivi = [
    'Petali',
    'Petali doppi',
    'Foglie',
    'Archi',
    'Punte',
    'Rombi',
    'Gocce',
    'Puntini',
    'Cuori',
    'Onde',
    'Intrecci',
    'Raggi',
  ];

  static final List<MachineParam> _params = [
    const MachineParam('anelli', 'Anelli', 1, 8, group: 'Mandala', step: 1),
    const MachineParam('centro', 'Cerchio al centro', 0, 40, group: 'Mandala', unit: 'mm', step: 0.5, decimals: 1),
    const MachineParam.choice('cerchi', 'Cerchi fra gli anelli', [1, 0], ['Sì', 'No'], group: 'Mandala'),
    const MachineParam('seme', 'Variante', 1, 9999, group: 'Mandala', step: 1),
    for (var i = 0; i < maxAnelli; i++) ...[
      MachineParam.choice('m$i', 'Motivo', [for (var j = 0; j < _motivi.length; j++) j.toDouble()], _motivi,
          group: 'Anello ${i + 1}', visible: (v) => (v['anelli'] ?? 1) > i),
      MachineParam('k$i', 'Ripetizioni', 3, 64,
          group: 'Anello ${i + 1}', step: 1, visible: (v) => (v['anelli'] ?? 1) > i),
      MachineParam('s$i', 'Spessore', 3, 50,
          group: 'Anello ${i + 1}', unit: 'mm', step: 0.5, decimals: 1, visible: (v) => (v['anelli'] ?? 1) > i),
      MachineParam('r$i', 'Rotazione', 0, 1,
          group: 'Anello ${i + 1}', step: 0.05, decimals: 2, visible: (v) => (v['anelli'] ?? 1) > i),
      MachineParam('f$i', 'Forma', 0, 1,
          group: 'Anello ${i + 1}', step: 0.05, decimals: 2, visible: (v) => (v['anelli'] ?? 1) > i),
    ],
  ];

  @override
  List<MachineParam> get params => _params;

  static Map<String, double> _m(double centro, List<List<double>> anelli) => {
        'anelli': anelli.length.toDouble(),
        'centro': centro,
        'cerchi': 1,
        'seme': 1,
        for (var i = 0; i < anelli.length; i++) ...{
          'm$i': anelli[i][0],
          'k$i': anelli[i][1],
          's$i': anelli[i][2],
          'r$i': anelli[i].length > 3 ? anelli[i][3] : 0,
          'f$i': anelli[i].length > 4 ? anelli[i][4] : 0.5,
        },
      };

  // [motivo, ripetizioni, spessore, rotazione, forma]
  static final List<MachinePreset> _presets = [
    MachinePreset('Fiore', _m(6, [
      [0, 8, 16, 0, 0.6],
      [1, 16, 14, 0, 0.5],
      [7, 32, 6],
      [3, 32, 9, 0, 0.6],
      [2, 32, 14, 0.5, 0.5],
    ])),
    MachinePreset('Sole', _m(12, [
      [4, 12, 16, 0, 0.7],
      [11, 24, 8],
      [4, 24, 16, 0.5, 0.6],
      [7, 24, 6, 0.5],
      [3, 48, 7, 0, 0.6],
    ])),
    MachinePreset('Stella', _m(5, [
      [5, 8, 22, 0, 0.6],
      [4, 8, 16, 0.5, 0.8],
      [2, 16, 14, 0, 0.4],
      [3, 32, 7, 0, 0.6],
      [6, 32, 10, 0.5, 0.5],
    ])),
    MachinePreset('Rosone', _m(8, [
      [0, 12, 12, 0, 0.5],
      [10, 12, 10, 0, 0.5],
      [6, 24, 10, 0, 0.5],
      [8, 12, 13, 0.5, 0.5],
      [3, 48, 6, 0, 0.6],
    ])),
    MachinePreset('Ragnatela', _m(3, [
      [11, 12, 14],
      [3, 12, 10, 0, 0.4],
      [11, 24, 12],
      [3, 24, 10, 0, 0.4],
      [7, 24, 5, 0.5],
    ])),
    MachinePreset('Pizzo', _m(6, [
      [8, 8, 12, 0, 0.5],
      [9, 16, 8, 0, 0.5],
      [2, 24, 14, 0, 0.6],
      [3, 24, 8, 0, 0.6],
      [7, 48, 5],
    ])),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get anelli => g('anelli').round().clamp(1, maxAnelli).toInt();

  // --- pulsanti delle regolazioni -----------------------------------------

  static const _chiavi = ['m', 'k', 's', 'r', 'f'];

  void _copia(int da, int a) {
    for (final c in _chiavi) {
      v['$c$a'] = v['$c$da'] ?? 0;
    }
  }

  void _scambia(int i, int j) {
    for (final c in _chiavi) {
      final x = v['$c$i'];
      v['$c$i'] = v['$c$j'] ?? 0;
      v['$c$j'] = x ?? 0;
    }
    presetName = '';
    changed();
  }

  void aggiungiAnello() {
    final n = anelli;
    if (n >= maxAnelli) return;
    final last = n - 1;
    final m = g('m$last').round();
    v['m$n'] = ((m + 3) % _motivi.length).toDouble();
    // stessa grandezza dei motivi, quindi più ripetizioni man mano che il cerchio cresce
    final rIn = _raggioInterno(n);
    final kPrima = g('k$last');
    final rPrima = _raggioInterno(last) + g('s$last') / 2;
    v['k$n'] = (kPrima * (rIn + 5) / math.max(1.0, rPrima)).roundToDouble().clamp(3, 64);
    v['s$n'] = g('s$last').clamp(6, 14).toDouble();
    v['r$n'] = 0;
    v['f$n'] = 0.5;
    v['anelli'] = n + 1.0;
    presetName = '';
    changed();
  }

  void togliAnello(int i) {
    final n = anelli;
    if (n <= 1) return;
    for (var j = i; j < n - 1; j++) {
      _copia(j + 1, j);
    }
    v['anelli'] = n - 1.0;
    presetName = '';
    changed();
  }

  /// Un mandala nuovo, fatto a caso ma ben proporzionato.
  void generaACaso() {
    final seme = (g('seme').round() * 7919 + 104729) % 9999 + 1;
    final rnd = math.Random(seme);
    final n = 4 + rnd.nextInt(4);
    final base = const [6, 8, 8, 10, 12, 12, 16][rnd.nextInt(7)];
    final centro = 3.0 + rnd.nextInt(10);
    v['seme'] = seme.toDouble();
    v['anelli'] = n.toDouble();
    v['centro'] = centro;
    v['cerchi'] = rnd.nextDouble() < 0.85 ? 1 : 0;
    var r = centro;
    var prima = -1;
    for (var i = 0; i < n; i++) {
      int m;
      do {
        m = rnd.nextInt(_motivi.length);
      } while (m == prima || (i == 0 && (m == 9 || m == 10)));
      prima = m;
      final s = (m == 7 || m == 11 ? 5 + rnd.nextInt(5) : 8 + rnd.nextInt(11)).toDouble();
      // ripetizioni: multiple della base, in proporzione al raggio
      final mul = math.max(1, ((r + s / 2) / (centro + 12)).round());
      var k = base * mul;
      if (m == 7 || m == 3) k *= 2;
      v['m$i'] = m.toDouble();
      v['k$i'] = k.clamp(3, 64).toDouble();
      v['s$i'] = s;
      v['r$i'] = rnd.nextBool() ? 0 : 0.5;
      v['f$i'] = ((0.3 + rnd.nextDouble() * 0.5) * 20).roundToDouble() / 20;
      r += s;
    }
    presetName = '';
    changed();
  }

  @override
  List<MachineAction> get panelActions => [
        MachineAction('dado', 'Genera a caso', generaACaso),
        if (anelli < maxAnelli) MachineAction('aggiungi', 'Aggiungi un anello', aggiungiAnello),
      ];

  @override
  List<MachineAction> groupActions(String group) {
    if (!group.startsWith('Anello ')) return const [];
    final i = (int.tryParse(group.substring(7)) ?? 1) - 1;
    final n = anelli;
    return [
      if (i > 0) MachineAction('su', 'Più verso il centro', () => _scambia(i, i - 1)),
      if (i < n - 1) MachineAction('giu', 'Più verso l\'esterno', () => _scambia(i, i + 1)),
      if (n > 1) MachineAction('elimina', 'Togli l\'anello', () => togliAnello(i)),
    ];
  }

  // --- geometria -----------------------------------------------------------

  double _raggioInterno(int i) {
    var r = g('centro');
    for (var j = 0; j < i; j++) {
      r += g('s$j').clamp(3, 50);
    }
    return r;
  }

  static Offset _p(double a, double r) => Offset(math.cos(a), math.sin(a)) * r;

  /// Contorno chiuso dato in coordinate dell'unità: u ∈ [-1, 1] lungo il giro, s ∈ [0, 1] lungo il raggio.
  static List<Offset> _uv(List<(double, double)> pts, double phi, double w, double a, double h, {bool close = true}) {
    final out = [for (final (u, s) in pts) _p(phi + u * w / 2, a + s * h)];
    if (close && out.isNotEmpty) out.add(out.first);
    return out;
  }

  /// Figura in coordinate cartesiane locali (x lungo il raggio, y lungo il giro) centrata a raggio rc.
  static List<Offset> _xy(List<Offset> pts, double phi, double rc) {
    final er = Offset(math.cos(phi), math.sin(phi));
    final et = Offset(-math.sin(phi), math.cos(phi));
    final out = [for (final q in pts) er * (rc + q.dx) + et * q.dy];
    if (out.isNotEmpty) out.add(out.first);
    return out;
  }

  static List<Offset> _cerchio(Offset c, double r, [int n = 0]) {
    final m = n > 0 ? n : (r * 3).clamp(16, 160).round();
    return [for (var i = 0; i <= m; i++) c + _p(2 * math.pi * i / m, r)];
  }

  static List<(double, double)> _petalo(double larg, double punta, {double base = 0}) {
    const n = 22;
    double hw(double s) => math.min(1.0, larg * math.pow(1 - s, 0.55) * (1 + 1.1 * s));
    return [
      for (var j = 0; j <= n; j++) (-hw(j / n), base + (punta - base) * j / n),
      for (var j = n - 1; j >= 0; j--) (hw(j / n), base + (punta - base) * j / n),
    ];
  }

  List<List<Offset>> _anello(int i, double a) {
    final m = g('m$i').round().clamp(0, _motivi.length - 1).toInt();
    final k = g('k$i').round().clamp(3, 64).toInt();
    final h = g('s$i').clamp(3, 50).toDouble();
    final rot = g('r$i');
    final f = g('f$i').clamp(0, 1).toDouble();
    final w = 2 * math.pi / k;
    final out = <List<Offset>>[];
    final b = a + h;
    final rm = a + h / 2;
    for (var j = 0; j < k; j++) {
      final phi = (j + rot) * w;
      switch (m) {
        case 0: // petali con la nervatura interna
          out.add(_uv(_petalo(0.6 + 0.4 * f, 1), phi, w, a, h));
          out.add(_uv(_petalo(0.3 + 0.2 * f, 0.55), phi, w, a, h, close: false));
        case 1: // petali doppi: uno davanti, uno dietro sfalsato
          out.add(_uv(_petalo(0.55 + 0.35 * f, 1), phi, w, a, h));
          out.add(_uv(_petalo(0.55 + 0.35 * f, 0.72), phi + w / 2, w, a, h));
        case 2: // foglie a mandorla con la nervatura
          const n = 20;
          final lw = 0.35 + 0.55 * f;
          double hw(double s) => lw * math.pow(math.sin(math.pi * s), 0.85).toDouble();
          out.add(_uv([
            for (var t = 0; t <= n; t++) (-hw(0.04 + 0.92 * t / n), 0.04 + 0.92 * t / n),
            for (var t = n - 1; t >= 1; t--) (hw(0.04 + 0.92 * t / n), 0.04 + 0.92 * t / n),
          ], phi, w, a, h));
          out.add(_uv(const [(0, 0.04), (0, 0.96)], phi, w, a, h, close: false));
        case 3: // archi: una festonatura doppia
          const n = 24;
          final alto = 0.65 + 0.35 * f;
          out.add(_uv([
            for (var t = 0; t <= n; t++)
              () {
                final u = -1 + 2 * t / n;
                return (u, alto * math.sqrt(math.max(0, 1 - u * u)));
              }(),
          ], phi, w, a, h, close: false));
          out.add(_uv([
            for (var t = 0; t <= n; t++)
              () {
                final u = -0.62 + 1.24 * t / n;
                return (u, alto * 0.5 * math.sqrt(math.max(0, 1 - (u / 0.62) * (u / 0.62))));
              }(),
          ], phi, w, a, h, close: false));
        case 4: // punte
          final alto = 0.55 + 0.45 * f;
          out.add(_uv([(-1, 0), (0, alto), (1, 0)], phi, w, a, h, close: false));
          out.add(_uv([(-0.45, 0), (0, alto * 0.55), (0.45, 0)], phi, w, a, h, close: false));
        case 5: // rombi
          final lr = 0.5 + 0.45 * f;
          out.add(_uv([(0, 0.03), (lr, 0.5), (0, 0.97), (-lr, 0.5)], phi, w, a, h));
          out.add(_uv([(0, 0.28), (lr * 0.45, 0.5), (0, 0.72), (-lr * 0.45, 0.5)], phi, w, a, h));
        case 6: // gocce con la punta verso l'esterno
          final rr = math.min(h * 0.32, rm * w / 2 * (0.45 + 0.4 * f));
          const n = 40;
          final goccia = [
            for (var t = 0; t < n; t++)
              () {
                final th = 2 * math.pi * t / n;
                return Offset(rr * 1.35 * math.cos(th), rr * math.sin(th) * math.pow(math.sin(th / 2).abs(), 1.3));
              }(),
          ];
          out.add(_xy(goccia, phi, a + h * 0.5));
          out.add(_cerchio(_p(phi, a + h * 0.5 - rr * 0.45), rr * 0.32));
        case 7: // puntini
          final rr = math.min(h * 0.42, rm * w / 2 * 0.8) * (0.55 + 0.45 * f);
          out.add(_cerchio(_p(phi, rm), rr));
        case 8: // cuori con la punta verso il centro
          final sc = math.min(h / 31, rm * w / 34) * 0.95;
          const n = 48;
          final cuore = [
            for (var t = 0; t < n; t++)
              () {
                final th = 2 * math.pi * t / n;
                final x = 16 * math.pow(math.sin(th), 3).toDouble();
                final y = 13 * math.cos(th) - 5 * math.cos(2 * th) - 2 * math.cos(3 * th) - math.cos(4 * th);
                return Offset((y + 2.5) * sc, x * sc * (0.8 + 0.4 * f));
              }(),
          ];
          out.add(_xy(cuore, phi, rm));
        case 11: // raggi che dividono l'anello in caselle, con un tondo in ognuna
          out.add([_p(phi - w / 2, a), _p(phi - w / 2, b)]);
          if (f > 0.15) {
            final rr = math.min(h * 0.3, rm * w / 2 * 0.6) * f;
            out.add(_cerchio(_p(phi, rm), rr));
          }
      }
    }
    if (m == 9 || m == 10) {
      // onde (parallele) o intrecci (due onde opposte che si incrociano)
      final n = math.max(120, k * 24);
      final amp = 0.22 + 0.25 * f;
      List<Offset> onda(double centro, double ampiezza, double fase) => [
            for (var t = 0; t <= n; t++)
              _p(2 * math.pi * t / n, a + h * (centro + ampiezza * math.sin(k * 2 * math.pi * t / n + fase + rot * 2 * math.pi)))
          ];
      if (m == 9) {
        out.add(onda(0.32, amp * 0.6, 0));
        out.add(onda(0.68, amp * 0.6, 0));
      } else {
        out.add(onda(0.5, amp * 1.6, 0));
        out.add(onda(0.5, amp * 1.6, math.pi));
      }
    }
    return out;
  }

  @override
  List<List<Offset>> build() {
    final out = <List<Offset>>[];
    final cerchi = g('cerchi') > 0.5;
    final c0 = g('centro');
    if (c0 > 0.5) out.add(_cerchio(Offset.zero, c0));
    var a = c0;
    for (var i = 0; i < anelli; i++) {
      out.addAll(_anello(i, a));
      a += g('s$i').clamp(3, 50);
      if (cerchi || i == anelli - 1) out.add(_cerchio(Offset.zero, a));
    }
    // dall'interno verso l'esterno: chi disegna a mano segue un ordine naturale
    return [for (final s in _chain(out)) s.pts];
  }

  @override
  String info() {
    final n = anelli;
    final r = _raggioInterno(n);
    return '$n ${n == 1 ? 'anello' : 'anelli'} · ⌀ ${(2 * r).toStringAsFixed(0)} mm · $_avanzamento';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    paintPreview(c, px);
    penMark(c, local(t), px);
  }
}
