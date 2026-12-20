import 'dart:math' as math;

import 'dart:typed_data';

import 'package:flutter/painting.dart';

import 'util.dart';

part 'motivi.dart';
part 'frattali.dart';
part 'tecniche.dart';
part 'mandala.dart';

/// Macchine da disegno (oltre allo Spirografo): armonografo, disegnatore a
/// dischi, tornio a rosetta, ellissografo e pantografo.
///
/// Le misure interne sono in millimetri; [DrawingMachine.unit] dice quanti
/// pixel del disegno vale un millimetro. Le figure si calcolano nel
/// riferimento del foglio: dove nella macchina vera gira il foglio, qui gira
/// il meccanismo attorno a esso.
enum MachineKind {
  armonografo,
  dischi,
  rosetta,
  ellissografo,
  pantografo,
  oscilloscopio,
  rose,
  spirali,
  filo,
  mandala,
  tassellature,
  arabeschi,
  nodi,
  truchet,
  alberi,
  curveFrattali,
  fiocchi,
  marmorizzazione,
  centrifuga,
  lavagna,
}

/// Sezione dell'app in cui compare lo strumento.
enum MachineFamily { macchine, curve, motivi, frattali, tecniche }

extension MachineFamilyInfo on MachineFamily {
  String get label => switch (this) {
        MachineFamily.macchine => 'Macchine da disegno',
        MachineFamily.curve => 'Curve matematiche',
        MachineFamily.motivi => 'Motivi e tassellature',
        MachineFamily.frattali => 'Frattali',
        MachineFamily.tecniche => 'Tecniche pittoriche',
      };
}

extension MachineKindInfo on MachineKind {
  MachineFamily get family => switch (this) {
        MachineKind.oscilloscopio || MachineKind.rose || MachineKind.spirali || MachineKind.filo => MachineFamily.curve,
        MachineKind.mandala ||
        MachineKind.tassellature ||
        MachineKind.arabeschi ||
        MachineKind.nodi ||
        MachineKind.truchet =>
          MachineFamily.motivi,
        MachineKind.alberi || MachineKind.curveFrattali || MachineKind.fiocchi => MachineFamily.frattali,
        MachineKind.marmorizzazione || MachineKind.centrifuga || MachineKind.lavagna => MachineFamily.tecniche,
        _ => MachineFamily.macchine,
      };

  String get label => switch (this) {
        MachineKind.oscilloscopio => 'Oscilloscopio',
        MachineKind.rose => 'Rose matematiche',
        MachineKind.spirali => 'Spirali',
        MachineKind.filo => 'Filo e chiodi',
        MachineKind.mandala => 'Mandala',
        MachineKind.tassellature => 'Tassellature',
        MachineKind.arabeschi => 'Arabeschi',
        MachineKind.nodi => 'Nodi e intrecci',
        MachineKind.truchet => 'Tessere di Truchet',
        MachineKind.alberi => 'Alberi e piante',
        MachineKind.curveFrattali => 'Curve frattali',
        MachineKind.fiocchi => 'Fiocchi di neve',
        MachineKind.marmorizzazione => 'Marmorizzazione',
        MachineKind.centrifuga => 'Pittura centrifuga',
        MachineKind.lavagna => 'Lavagna a manopole',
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
        MachineKind.oscilloscopio => 'Figure di Lissajous',
        MachineKind.rose => 'Rose classiche e di Maurer',
        MachineKind.spirali => 'Archimede, aurea, Fibonacci, girasole',
        MachineKind.filo => 'String art: cardioidi, stelle, parabole',
        MachineKind.mandala => 'Anelli di petali, archi, punte e cuori',
        MachineKind.tassellature => 'Tessere a incastro alla Escher',
        MachineKind.arabeschi => 'Stelle e intrecci geometrici',
        MachineKind.nodi => 'Nastri intrecciati sopra e sotto',
        MachineKind.truchet => 'Archi e linee: labirinti e onde',
        MachineKind.alberi => 'Rami che si ripetono: alberi, felci, erba',
        MachineKind.curveFrattali => 'Koch, Sierpiński, drago, Hilbert',
        MachineKind.fiocchi => 'Cristalli a sei punte, sempre diversi',
        MachineKind.marmorizzazione => 'Gocce di colore sull\'acqua, pettine e stilo',
        MachineKind.centrifuga => 'Colore su un disco che gira',
        MachineKind.lavagna => 'Due manopole: orizzontale e verticale',
      };

  String get docName => switch (this) {
        MachineKind.armonografo => 'Armonografia',
        MachineKind.dischi => 'Disegno a dischi',
        MachineKind.rosetta => 'Guilloché',
        MachineKind.ellissografo => 'Ellissi',
        MachineKind.pantografo => 'Pantografo',
        MachineKind.oscilloscopio => 'Lissajous',
        MachineKind.rose => 'Rosa matematica',
        MachineKind.spirali => 'Spirale',
        MachineKind.filo => 'Filo e chiodi',
        MachineKind.mandala => 'Mandala',
        MachineKind.tassellature => 'Tassellatura',
        MachineKind.arabeschi => 'Arabesco',
        MachineKind.nodi => 'Nodo',
        MachineKind.truchet => 'Truchet',
        MachineKind.alberi => 'Albero frattale',
        MachineKind.curveFrattali => 'Curva frattale',
        MachineKind.fiocchi => 'Fiocco di neve',
        MachineKind.marmorizzazione => 'Carta marmorizzata',
        MachineKind.centrifuga => 'Pittura centrifuga',
        MachineKind.lavagna => 'Lavagna a manopole',
      };

  /// Cosa fa il trascinamento con la macchina bloccata.
  String get gesture => switch (this) {
        MachineKind.armonografo => 'tirando un peso si lancia il pendolo; toccando il pennino verde si parte',
        MachineKind.dischi => 'afferrando il pomello si gira la manovella',
        MachineKind.rosetta => 'afferrando il pomello si gira il mandrino',
        MachineKind.ellissografo => 'afferrando il pomello si gira l\'asta',
        MachineKind.pantografo => 'si ricalca con il cursore blu, la penna rossa copia in scala',
        MachineKind.oscilloscopio => 'trascinando in cerchio scorre il tempo del segnale',
        MachineKind.rose => 'trascinando in cerchio avanza l\'angolo',
        MachineKind.spirali => 'trascinando in cerchio la spirale si svolge',
        MachineKind.filo => 'trascinando in cerchio si tende il filo da un chiodo all\'altro',
        MachineKind.mandala => 'trascinando in cerchio si tracciano gli anelli',
        MachineKind.tassellature => 'trascinando in cerchio si tracciano i contorni delle tessere',
        MachineKind.arabeschi => 'trascinando in cerchio si tracciano le linee',
        MachineKind.nodi => 'trascinando in cerchio si traccia il nastro',
        MachineKind.truchet => 'trascinando in cerchio si tracciano le linee delle tessere',
        MachineKind.alberi => 'trascinando in cerchio crescono i rami',
        MachineKind.curveFrattali => 'trascinando in cerchio si traccia la curva',
        MachineKind.fiocchi => 'trascinando in cerchio si tracciano i rami del cristallo',
        MachineKind.marmorizzazione => 'si lavora il colore sull\'acqua',
        MachineKind.centrifuga => 'toccando si fa cadere il colore sul disco',
        MachineKind.lavagna => 'si girano le manopole, o si trascina sul foglio',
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
      MachineKind.oscilloscopio => Oscilloscopio(),
      MachineKind.rose => RoseMatematiche(),
      MachineKind.spirali => Spirali(),
      MachineKind.filo => FiloChiodi(),
      MachineKind.mandala => MandalaCreator(),
      MachineKind.tassellature => Tassellature(),
      MachineKind.arabeschi => Arabeschi(),
      MachineKind.nodi => NodiIntrecci(),
      MachineKind.truchet => TessereTruchet(),
      MachineKind.alberi => AlberiPiante(),
      MachineKind.curveFrattali => CurveFrattali(),
      MachineKind.fiocchi => FiocchiNeve(),
      MachineKind.marmorizzazione => Marmorizzazione(),
      MachineKind.centrifuga => PitturaCentrifuga(),
      MachineKind.lavagna => LavagnaManopole(),
    };

/// Parte della macchina che si afferra e si sposta col dito o con la penna.
class MachineHandle {
  final String id;

  /// Posizione nel riferimento della macchina (mm).
  final Offset mm;

  /// Valore mostrato accanto mentre la si sposta.
  final String label;

  /// Si tocca e basta (il pennino che parte o si ferma).
  final bool tap;
  const MachineHandle(this.id, this.mm, this.label, {this.tap = false});
}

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

  /// Foglio intero, in coordinate del disegno (per i motivi che lo riempiono).
  Rect page = Rect.zero;

  /// Pulsanti in cima alle regolazioni.
  List<MachineAction> get panelActions => const [];

  /// Pulsanti accanto al titolo di un gruppo di regolazioni.
  List<MachineAction> groupActions(String group) => const [];

  // ------------------------------------------------------------ manovella e maniglie

  /// Il dito che gira attorno alla manovella fa avanzare il movimento.
  bool get turnsByCrank => true;

  /// Si disegna una manovella vera da afferrare.
  bool get showCrank => false;

  /// Perno della manovella nel riferimento della macchina (mm).
  Offset get crankCenter => Offset.zero;

  /// Lunghezza del braccio della manovella (mm).
  double get crankRadius => 30;

  /// Angolo del pomello per la posizione [t]: il pomello segue esattamente il dito.
  double crankAngle(double t) => 2 * math.pi * t / crankPerTurn;

  /// +1 se il pomello gira nello stesso verso in cui avanza [t], -1 al contrario.
  double get crankSign => 1;

  /// Parti da spostare con il dito.
  List<MachineHandle> get handles => const [];

  /// Sposta la maniglia [id] verso [mm] (riferimento della macchina).
  void dragHandle(String id, Offset mm) {}

  /// Inizio dello spostamento di una maniglia (per ricordare da dove si parte).
  void handleBegin(String id) {}

  /// Disegna manovella e maniglie sopra la macchina.
  void paintControls(Canvas c, double px, String? active, bool locked) {
    if (!locked) {
      // macchina libera: al centro il simbolo per spostarla
      final p = center;
      c.drawCircle(p, 22 * px, Paint()..color = const Color(0xCCF08A24));
      final fr = Paint()
        ..strokeWidth = 2.2 * px
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFFFFFFF);
      for (var i = 0; i < 4; i++) {
        final d = Offset(math.cos(i * math.pi / 2), math.sin(i * math.pi / 2));
        final n = Offset(-d.dy, d.dx);
        final tip = p + d * 14 * px;
        c.drawLine(p + d * 4 * px, tip, fr);
        c.drawLine(tip, tip - d * 4 * px + n * 4 * px, fr);
        c.drawLine(tip, tip - d * 4 * px - n * 4 * px, fr);
      }
      return;
    }
    if (showCrank) _paintCrank(c, px);
    for (final h in handles) {
      final on = h.id == active;
      final p = map(h.mm);
      final r = (on ? 9.0 : 7.0) * px;
      if (h.tap) {
        // pennino: un bottone con il simbolo di avvio
        c.drawCircle(p, 11 * px, Paint()..color = const Color(0x332E7D32));
        c.drawCircle(
            p,
            11 * px,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6 * px
              ..color = const Color(0xFF2E7D32));
        final tri = Path()
          ..moveTo(p.dx + 5 * px, p.dy)
          ..lineTo(p.dx - 3 * px, p.dy - 5 * px)
          ..lineTo(p.dx - 3 * px, p.dy + 5 * px)
          ..close();
        if (h.label == 'stop') {
          c.drawRect(Rect.fromCenter(center: p, width: 8 * px, height: 8 * px), Paint()..color = const Color(0xFF2E7D32));
        } else {
          c.drawPath(tri.shift(Offset(14 * px, -14 * px)), Paint()..color = const Color(0xFF2E7D32));
        }
        continue;
      }
      c.drawCircle(p, r + 3 * px, Paint()..color = const Color(0x40F08A24));
      c.drawCircle(p, r, Paint()..color = const Color(0xFFFFF4E6));
      c.drawCircle(
          p,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (on ? 2.4 : 1.8) * px
            ..color = const Color(0xFFF08A24));
      c.drawCircle(p, 2.2 * px, Paint()..color = const Color(0xFFB85C00));
      if (on && h.label.isNotEmpty) _bubble(c, h.label, p + Offset(0, -24 * px), px);
    }
  }

  void _bubble(Canvas c, String text, Offset at, double px) {
    final tp = TextPainter(
      text: TextSpan(
          text: text, style: TextStyle(color: const Color(0xFFFFFFFF), fontSize: 13 * px, fontWeight: FontWeight.w700)),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = Rect.fromCenter(center: at, width: tp.width + 16 * px, height: tp.height + 8 * px);
    c.drawRRect(RRect.fromRectAndRadius(box.shift(Offset(0, 1.5 * px)), Radius.circular(8 * px)),
        Paint()..color = const Color(0x55000000));
    c.drawRRect(RRect.fromRectAndRadius(box, Radius.circular(8 * px)), Paint()..color = const Color(0xE6222222));
    tp.paint(c, box.center - Offset(tp.width / 2, tp.height / 2));
  }

  void _paintCrank(Canvas c, double px) {
    final cc = crankCenter;
    final a = crankAngle(t);
    final knob = cc + Offset(math.cos(a), math.sin(a)) * crankRadius;
    if (cc != Offset.zero) {
      // volantino di lato, collegato al mandrino da una cinghia
      final belt = Paint()
        ..strokeWidth = math.max(1.4 * unit, 2 * px)
        ..color = const Color(0x667A5A2A);
      final d = cc.distance > 1e-6 ? cc / cc.distance : const Offset(1, 0);
      final n = Offset(-d.dy, d.dx);
      c.drawLine(map(n * 6), map(cc + n * (crankRadius + 3)), belt);
      c.drawLine(map(-n * 6), map(cc - n * (crankRadius + 3)), belt);
      c.drawCircle(map(cc), (crankRadius + 4) * unit, Paint()..color = const Color(0x40B8913A));
      c.drawCircle(
          map(cc),
          (crankRadius + 4) * unit,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.6 * unit, 2 * px)
            ..color = const Color(0xFF8A6A2A));
      for (var i = 0; i < 4; i++) {
        final sa = a + i * math.pi / 2 + math.pi / 4;
        c.drawLine(map(cc), map(cc + Offset(math.cos(sa), math.sin(sa)) * (crankRadius + 3)), belt);
      }
    }
    // cerchio percorso dal pomello
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1 * px
      ..color = const Color(0x55B8913A);
    const n = 48;
    for (var i = 0; i < n; i += 2) {
      final a0 = i / n * 2 * math.pi, a1 = (i + 1) / n * 2 * math.pi;
      c.drawLine(map(cc + Offset(math.cos(a0), math.sin(a0)) * crankRadius),
          map(cc + Offset(math.cos(a1), math.sin(a1)) * crankRadius), track);
    }
    // braccio della manovella
    final pa = map(cc), pk = map(knob);
    c.drawLine(
        pa,
        pk,
        Paint()
          ..strokeWidth = math.max(4 * unit, 6 * px)
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF8A6A2A));
    c.drawLine(
        pa,
        pk,
        Paint()
          ..strokeWidth = math.max(1.2 * unit, 1.6 * px)
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x88FFFFFF));
    c.drawCircle(pa, math.max(3 * unit, 5 * px), Paint()..color = const Color(0xFF5A4410));
    // pomello: legno tornito, con luce e ombra
    final kr = math.max(5 * unit, 12 * px);
    c.drawCircle(pk + Offset(0, 2 * px), kr, Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * px));
    c.drawCircle(
        pk,
        kr,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.35, -0.4),
            colors: const [Color(0xFFF3C97A), Color(0xFFB8762A), Color(0xFF6B3E12)],
            stops: const [0, 0.6, 1],
          ).createShader(Rect.fromCircle(center: pk, radius: kr)));
    c.drawCircle(pk - Offset(kr * 0.3, kr * 0.35), kr * 0.22, Paint()..color = const Color(0x88FFFFFF));
  }

  /// Modi del tocco con la macchina bloccata (il primo è sempre «traccia»).
  List<String> get touchModes => const [];
  int touchMode = 0;

  /// Nel modo attuale il dito disegna a mano libera e il tratto si ripete.
  bool get repeatMode => false;

  /// Trasformazioni (matrici 4×4 del disegno) per ripetere il tratto a mano libera.
  List<Float64List> repeatTransforms() => const [];

  /// Modifica toccando (punti da trascinare, incroci, tessere): [mm] nel
  /// riferimento della macchina, [tol] tolleranza in millimetri.
  bool editBegin(Offset mm, double tol) => false;
  void editMove(Offset mm) {}
  void editEnd() {}

  /// Linee già pronte (motivi): usate per le anteprime.
  List<List<Offset>>? get directLines => null;

  /// Pressione della penna nella posizione [t] (rami che si assottigliano).
  double pressureAt(double t) => 1;

  /// Colore scelto nell'editor (per le tecniche che usano il colore).
  Color ink = const Color(0xFF1E88E5);

  /// Nessuna manovella: ogni tocco è una modifica (tecniche pittoriche).
  bool get crankless => false;

  /// Il risultato si applica al foglio come pittura, non come tratti.
  bool get painter => false;

  /// Disegna il risultato sul foglio (coordinate del disegno).
  void paintResult(Canvas c) {}

  /// La penna segue direttamente il tocco (manopole).
  bool get directInput => false;
  void inputBegin(Offset mm) {}
  void inputMove(Offset mm) {}

  /// Esiste una figura completa da disegnare da sola.
  bool get autoDraw => true;

  /// Il movimento sta andando da solo (animazione o volano).
  bool inMoto = false;

  /// Torna all'inizio (o svuota, per le tecniche).
  void reset() => t = 0;

  Offset toLocal(Offset doc) {
    final d = (doc - center) / unit;
    final c = math.cos(-rotation), s = math.sin(-rotation);
    return Offset(d.dx * c - d.dy * s, d.dx * s + d.dy * c);
  }

  /// Rettangolo del foglio nel riferimento della macchina (mm), allargato di [margin].
  Rect pageLocal([double margin = 0]) {
    if (page.isEmpty) return Rect.fromCenter(center: Offset.zero, width: 240, height: 240).inflate(margin);
    final pts = [page.topLeft, page.topRight, page.bottomLeft, page.bottomRight].map(toLocal).toList();
    var r = Rect.fromPoints(pts[0], pts[1]);
    for (final p in pts.skip(2)) {
      r = r.expandToInclude(Rect.fromPoints(p, p));
    }
    return r.inflate(margin);
  }

  /// Valore libero (punti delle tessere, interruzioni…), salvato con le impostazioni.
  void setRaw(String key, double value) {
    v[key] = value;
    presetName = '';
    changed();
  }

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
      v[e.key] = q != null ? q.clampValue(e.value) : e.value;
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
    final hx = _testa('x');
    final hy = _testa('y');
    rod(c, hx, pen, 3, _acciaio, px, holeEvery: 10);
    rod(c, hy, pen, 3, _acciaio, px, holeEvery: 10);
    // pendolo della tavola: il suo peso, spostato quanto la tavola
    final tt = _testa('t');
    rod(c, _riposo('t'), tt, 2, _ottone, px);
    for (final (h, k, name) in [(hx, 'x', 'X'), (hy, 'y', 'Y'), (tt, 't', 'Tavola')]) {
      // asta graduata con il peso che ne regola la lunghezza
      final (a0, a1) = _asta(k);
      rod(c, a0, a1, 2.2, _acciaio, px, holeEvery: 7);
      dot(c, h, 9 * unit, _ottone.withAlpha(g('${k}A') > 0.5 ? 110 : 45));
      dot(c, h, 4 * unit, g('${k}A') > 0.5 ? _ottone : _ottone.withAlpha(110));
      if (viewScale * unit * 4 >= 6) {
        label(c, name, h + const Offset(0, -13), 4.2 * unit, const Color(0xFF7A5A12));
      }
    }
    penMark(c, pen, px);
  }

  // --- pendoli da tirare, pesi sulle aste e pennino da abbassare
  static const _R = 72.0;
  static const _k = 0.35;

  Offset _riposo(String k) => switch (k) {
        'x' => const Offset(-_R - 40, -_R * 0.35),
        'y' => const Offset(_R * 0.35, _R + 40),
        _ => const Offset(_R + 30, -_R - 10),
      };

  /// Testa del pendolo: ferma a riposo, spostata quanto oscilla.
  Offset _testa(String k) {
    final tb = _table(t);
    return switch (k) {
      'x' => _riposo('x') + Offset(_osc('x', t) * _k, 0) - tb,
      'y' => _riposo('y') + Offset(0, _osc('y', t) * _k) - tb,
      _ => _riposo('t') - tb * 0.6,
    };
  }

  /// Asta graduata accanto a ogni pendolo (dall'alto in basso: da 10 a 150 cm).
  (Offset, Offset) _asta(String k) {
    final r = _riposo(k);
    return switch (k) {
      'y' => (r + const Offset(22, -28), r + const Offset(22, 28)),
      _ => (r + const Offset(-22, -28), r + const Offset(-22, 28)),
    };
  }

  Offset _peso(String k) {
    final (a0, a1) = _asta(k);
    return a0 + (a1 - a0) * ((g('${k}L') - 10) / 140).clamp(0.0, 1.0);
  }

  static const _rapporti = [
    (1, 1), (2, 1), (3, 2), (4, 3), (5, 4), (5, 3), (3, 1), //
    (1, 2), (2, 3), (3, 4), (4, 5), (3, 5), (1, 3),
  ];

  String _rapporto(String k) {
    if (k == 'x') return '';
    final r = math.sqrt(g('xL') / math.max(1, g('${k}L')));
    for (final (p, q) in _rapporti) {
      if ((r - p / q).abs() < 0.004) return ' · $p:$q';
    }
    return '';
  }

  @override
  bool get turnsByCrank => false;

  @override
  List<MachineHandle> get handles => [
        MachineHandle('x', _testa('x'), 'Pendolo X: lancio ${g('xA').round()} mm'),
        MachineHandle('y', _testa('y'), 'Pendolo Y: lancio ${g('yA').round()} mm'),
        MachineHandle('t', _testa('t'), 'Tavola: lancio ${g('tA').round()} mm'),
        for (final (k, n) in [('x', 'X'), ('y', 'Y'), ('t', 'Tavola')])
          MachineHandle('${k}L', _peso(k), '$n ${_num(g('${k}L'), 1)} cm${_rapporto(k)}'),
        MachineHandle('penna', local(t), inMoto ? 'stop' : 'via', tap: true),
      ];

  @override
  void dragHandle(String id, Offset mm) {
    switch (id) {
      case 'x':
        final dx = (mm.dx - _riposo('x').dx) / _k;
        v['xA'] = dx.abs().clamp(0, 120).roundToDouble();
        v['xF'] = dx >= 0 ? 90 : 270;
        t = 0;
      case 'y':
        final dy = (mm.dy - _riposo('y').dy) / _k;
        v['yA'] = dy.abs().clamp(0, 120).roundToDouble();
        v['yF'] = dy >= 0 ? 90 : 270;
        t = 0;
      case 't':
        // la tavola si sposta al contrario del peso disegnato
        final d = -(mm - _riposo('t')) / 0.6;
        final ve = g('tV') * math.max(0.1, g('tE'));
        final ax = d.dx, ay = d.dy / ve;
        v['tA'] = math.sqrt(ax * ax + ay * ay).clamp(0, 120).roundToDouble();
        v['tF'] = ((math.atan2(ax, ay) * 180 / math.pi) % 360).roundToDouble();
        t = 0;
      case 'xL':
      case 'yL':
      case 'tL':
        final k = id[0];
        final (a0, a1) = _asta(k);
        final ab = a1 - a0;
        final u = (((mm - a0).dx * ab.dx + (mm - a0).dy * ab.dy) / (ab.dx * ab.dx + ab.dy * ab.dy)).clamp(0.0, 1.0);
        var l = 10 + 140 * u;
        l = l.roundToDouble();
        if (k != 'x') {
          // si aggancia ai rapporti armonici con il pendolo X
          for (final (p, q) in _rapporti) {
            final cand = g('xL') * (q / p) * (q / p);
            if (cand >= 10 && cand <= 150 && (cand - l).abs() < 2.5) {
              l = (cand * 10).round() / 10;
              break;
            }
          }
        }
        v[id] = l.clamp(10, 150).toDouble();
    }
    presetName = '';
    changed();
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

  // --- manovella e maniglie: tutto il meccanismo gira attorno al piatto
  @override
  bool get showCrank => true;
  @override
  double get crankSign => -1;
  @override
  double get crankRadius => rT + 16;
  @override
  double crankAngle(double t) => math.pi / 2 - 2 * math.pi * t;

  Offset _w(Offset p) => rot(p, -2 * math.pi * t);
  Offset _back(Offset p) => rot(p, 2 * math.pi * t);
  Offset _dirBraccio(({Offset joint, Offset pen, bool ok}) lk, Offset pa) {
    final arm = lk.joint - pa;
    return arm.distance > 1e-6 ? arm / arm.distance : const Offset(1, 0);
  }

  @override
  List<MachineHandle> get handles {
    final th = 2 * math.pi * t;
    final lk = _linkage(th);
    final pa = pinA(th);
    final dir = _dirBraccio(lk, pa);
    return [
      MachineHandle('aH', _w(pinA(th)), 'Disco sinistro: foro ${g('aH').round()}'),
      MachineHandle('bH', _w(pinB(th)), 'Disco destro: foro ${g('bH').round()}'),
      MachineHandle('snodo', _w(lk.joint), 'Bracci ${g('LA').round()} e ${g('LB').round()} mm'),
      MachineHandle('E', _w(lk.joint + dir * (g('E') + 9)), 'Prolunga ${g('E').round()} mm'),
    ];
  }

  @override
  void dragHandle(String id, Offset mm) {
    final th = 2 * math.pi * t;
    final q = _back(mm);
    switch (id) {
      case 'aH':
      case 'bH':
        final teeth = id == 'aH' ? g('aT') : g('bT');
        final cc = id == 'aH' ? cA : cB;
        final r = (q - cc).distance;
        final i = ((r - 3) / 2).round() + 1;
        v[id] = i.clamp(1, holesOf(teeth)).toDouble();
      case 'snodo':
        v['LA'] = (((q - pinA(th)).distance / 5).round() * 5).clamp(60, 200).toDouble();
        v['LB'] = (((q - pinB(th)).distance / 5).round() * 5).clamp(60, 200).toDouble();
      case 'E':
        final lk = _linkage(th);
        final dir = _dirBraccio(lk, pinA(th));
        final e = (q - lk.joint).dx * dir.dx + (q - lk.joint).dy * dir.dy - 9;
        v['E'] = ((e / 5).round() * 5).clamp(0, 60).toDouble();
    }
    presetName = '';
    changed();
  }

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

  double get _mandrino => g('R0') + (g('modo') == 1 ? g('e') : 0) + g('a') + 14;

  // --- manovella sul bordo del mandrino, maniglie per raggio, profondità ed eccentricità
  // il volantino è di lato, come sul tornio vero: un giro = una passata
  @override
  bool get showCrank => true;
  @override
  Offset get crankCenter => Offset(_mandrino + 26, _mandrino * 0.55);
  @override
  double get crankRadius => 16;
  @override
  double crankAngle(double t) => 2 * math.pi * (t - t.floor());

  @override
  List<MachineHandle> get handles {
    final modo = g('modo').round();
    return [
      if (modo == 0) MachineHandle('R0', Offset(g('R0'), 0), 'Raggio di partenza ${g('R0').round()} mm'),
      if (modo == 1) ...[
        MachineHandle('R0', Offset(g('e') + g('R0'), 0), 'Raggio ${g('R0').round()} mm'),
        MachineHandle('e', Offset(0, -g('e')), 'Eccentricità ${g('e').round()} mm'),
      ],
      if (modo == 2) ...[
        MachineHandle('R0', Offset(g('R0'), 0), 'Raggio esterno ${g('R0').round()} mm'),
        MachineHandle('rin', Offset(math.max(g('rin'), 4), 0), 'Raggio interno ${g('rin').round()} mm'),
      ],
      MachineHandle('a', Offset(-(14 + 6 + g('a') * 1.5), 0), 'Profondità ${_num(g('a'), 1)} mm'),
    ];
  }

  @override
  void dragHandle(String id, Offset mm) {
    switch (id) {
      case 'R0':
        final base = g('modo') == 1 ? g('e') : 0.0;
        v['R0'] = (mm.dx - base).round().clamp(10, 150).toDouble();
      case 'e':
        v['e'] = (-mm.dy).round().clamp(0, 100).toDouble();
      case 'rin':
        v['rin'] = mm.dx.round().clamp(0, math.min(120, g('R0') - 5).toInt()).toDouble();
      case 'a':
        v['a'] = (((-mm.dx - 20) / 1.5) * 2).round().clamp(0, 40) / 2;
    }
    presetName = '';
    changed();
  }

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

  // --- manovella sull'asta, maniglie sui due semiassi
  @override
  bool get showCrank => true;
  @override
  Offset get crankCenter => shape(_split(t).$1).off;
  @override
  double get crankRadius {
    final sh = shape(_split(t).$1);
    return math.max(sh.a, sh.b) + 16;
  }

  @override
  double crankAngle(double t) {
    final (k, u) = _split(t);
    // l'angolo della manovella è quello che muove i cursori: il pomello segue il dito
    return shape(k).r + 2 * math.pi * u;
  }

  @override
  List<MachineHandle> get handles {
    final k = _split(t).$1;
    final sh = shape(k);
    Offset f(Offset p) => sh.off + rot(p, sh.r);
    return [
      MachineHandle('a', f(Offset(-sh.a, 0)), 'Semiasse orizzontale ${_num(sh.a, 0)} mm'),
      MachineHandle('b', f(Offset(0, sh.b)), 'Semiasse verticale ${_num(sh.b, 0)} mm'),
    ];
  }

  @override
  void dragHandle(String id, Offset mm) {
    final k = _split(t).$1;
    final sh = shape(k);
    final q = rot(mm - sh.off, -sh.r);
    if (id == 'a') v['a'] = (q.dx.abs().round() - k * g('da')).clamp(5, 160).roundToDouble();
    if (id == 'b') v['b'] = (q.dy.abs().round() - k * g('db')).clamp(5, 160).roundToDouble();
    presetName = '';
    changed();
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
  bool get turnsByCrank => false;

  /// Snodi dei bracci (coordinate del disegno), con la copia diritta.
  ({Offset apex, Offset dd, Offset outer, Offset inner})? _snodi() {
    if (inverted) return null;
    final p = center, q = penFor(tracer);
    final l = g('l') * unit;
    final outer = scale >= 1 ? q : tracer;
    final inner = scale >= 1 ? tracer : q;
    final d = (outer - p).distance;
    final kk = d > 1e-6 ? (inner - p).distance / d : 0.0;
    final h = math.sqrt(math.max(l * l - d * d / 4, 0));
    final u = d > 1e-6 ? (outer - p) / d : const Offset(1, 0);
    final apex = p + u * (d / 2) + Offset(-u.dy, u.dx) * h;
    return (apex: apex, dd: p + (apex - p) * kk, outer: outer, inner: inner);
  }

  @override
  List<MachineHandle> get handles {
    ensurePlaced();
    final sn = _snodi();
    if (sn == null) return const [];
    return [
      MachineHandle('scala', toLocal(sn.dd), 'Scala ${scaleLabel(scale)}'),
      MachineHandle('l', toLocal(sn.apex), 'Bracci ${g('l').toInt()} mm'),
    ];
  }

  @override
  void dragHandle(String id, Offset mm) {
    final sn = _snodi();
    if (sn == null) return;
    final doc = map(mm);
    if (id == 'scala') {
      final bar = sn.apex - center;
      final len2 = bar.dx * bar.dx + bar.dy * bar.dy;
      if (len2 < 1e-6) return;
      final u = (((doc - center).dx * bar.dx + (doc - center).dy * bar.dy) / len2).clamp(0.05, 1.0);
      final grande = scale >= 1;
      var best = scale;
      var err = double.infinity;
      for (final s in kScale) {
        if (grande ? s < 1 : s > 1) continue;
        final pos = grande ? 1 / s : s;
        if ((pos - u).abs() < err) {
          err = (pos - u).abs();
          best = s;
        }
      }
      v['s'] = best;
    } else if (id == 'l') {
      v['l'] = (((doc - center).distance / unit / 10).round() * 10).clamp(100, 400).toDouble();
    }
    presetName = '';
    changed();
  }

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

// ===========================================================================
// Curve matematiche: aiuti comuni

/// Curva fatta di più tratti: la parte intera di t è il tratto, la frazione
/// la posizione lungo il tratto.
mixin _Tratti on DrawingMachine {
  int get tratti;

  (int, double) split(double t) {
    final k = t.floor().clamp(0, math.max(0, tratti - 1)).toInt();
    return (k, (t - k).clamp(0.0, 1.0).toDouble());
  }

  @override
  int segment(double t) => split(t).$1;

  @override
  double get total => tratti.toDouble();
}

void _polarGrid(DrawingMachine m, Canvas c, double rMm, double px, double viewScale, {double? highlight}) {
  final line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1 * px
    ..color = const Color(0x554F7BD9);
  final axis = Paint()
    ..strokeWidth = 1.2 * px
    ..color = const Color(0x884F7BD9);
  for (var i = 1; i <= 4; i++) {
    c.drawCircle(m.map(Offset.zero), rMm * i / 4 * m.unit, line);
  }
  for (var d = 0; d < 360; d += 15) {
    final a = d * math.pi / 180;
    final dir = Offset(math.cos(a), math.sin(a));
    c.drawLine(m.map(d % 90 == 0 ? Offset.zero : dir * rMm * 0.25), m.map(dir * rMm * (d % 30 == 0 ? 1.06 : 1.0)),
        d % 90 == 0 ? axis : line);
    if (d % 30 == 0 && viewScale * m.unit * 4 >= 6) {
      m.label(c, '$d°', dir * rMm * 1.13, 3.6 * m.unit, const Color(0xFF4F7BD9));
    }
  }
  final h = highlight;
  if (h != null) {
    final dir = Offset(math.cos(h), math.sin(h));
    c.drawLine(
        m.map(Offset.zero),
        m.map(dir * rMm * 1.06),
        Paint()
          ..strokeWidth = 1.6 * px
          ..color = const Color(0xCCF08A24));
  }
}

// ===========================================================================
// Oscilloscopio (figure di Lissajous)

class Oscilloscopio extends DrawingMachine {
  Oscilloscopio() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.oscilloscopio;

  static final List<MachineParam> _params = [
    const MachineParam('fx', 'Frequenza X', 1, 16, group: 'Segnali', step: 1),
    const MachineParam('fy', 'Frequenza Y', 1, 16, group: 'Segnali', step: 1),
    const MachineParam('ph', 'Fase di Y', 0, 360, group: 'Segnali', step: 1, unit: '°'),
    const MachineParam('ax', 'Ampiezza X', 10, 150, group: 'Schermo', unit: 'mm'),
    const MachineParam('ay', 'Ampiezza Y', 10, 150, group: 'Schermo', unit: 'mm'),
    const MachineParam('rep', 'Ripetizioni', 1, 60, group: 'Eco', step: 1),
    const MachineParam('dr', 'Deriva di fase per ripetizione', 0, 45, group: 'Eco', step: 0.5, decimals: 1, unit: '°'),
    const MachineParam('dm', 'Smorzamento', 0, 1, group: 'Eco', step: 0.01, decimals: 2),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Otto 1:2', {'fx': 1, 'fy': 2, 'ph': 0, 'ax': 100, 'ay': 90, 'rep': 1}),
    const MachinePreset('Pesce 3:2', {'fx': 3, 'fy': 2, 'ph': 90, 'ax': 100, 'ay': 100, 'rep': 1}),
    const MachinePreset('Rete 5:4', {'fx': 5, 'fy': 4, 'ph': 45, 'ax': 100, 'ay': 100, 'rep': 1}),
    const MachinePreset('Nastro 3:4 in deriva', {'fx': 3, 'fy': 4, 'ph': 0, 'ax': 100, 'ay': 100, 'rep': 6, 'dr': 15}),
    const MachinePreset('Trama 1:1', {'fx': 1, 'fy': 1, 'ph': 0, 'ax': 100, 'ay': 100, 'rep': 12, 'dr': 15}),
    const MachinePreset('Vortice 2:3', {'fx': 2, 'fy': 3, 'ph': 90, 'ax': 100, 'ay': 100, 'rep': 12, 'dr': 15, 'dm': 0.7}),
    const MachinePreset('Pizzo 7:6', {'fx': 7, 'fy': 6, 'ph': 30, 'ax': 100, 'ay': 100, 'rep': 1}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get _gcd => gcd(g('fx').round(), g('fy').round());
  int get _rep => g('rep').round().clamp(1, 60).toInt();

  /// Durata di una figura chiusa.
  double get loop => 1.0 / math.max(1, _gcd);

  @override
  Offset local(double t) {
    final keep = 1 - 0.85 * g('dm');
    final env = g('dm') > 0 ? math.pow(keep, t / (loop * _rep)).toDouble() : 1.0;
    final drift = g('dr') * math.pi / 180 * t / loop;
    final w = 2 * math.pi * t;
    return Offset(
        g('ax') * env * math.sin(g('fx') * w + drift), g('ay') * env * math.sin(g('fy') * w + g('ph') * math.pi / 180));
  }

  @override
  double get total => loop * _rep;

  @override
  double get crankPerTurn => loop / 2;

  @override
  String info() {
    final r = (t / loop).floor() + 1;
    return 'X:Y = ${g('fx').toInt()}:${g('fy').toInt()} · fase ${g('ph').toInt()}°'
        '${_rep > 1 ? ' · ripetizione ${r.clamp(1, _rep).toInt()}/$_rep' : ''}';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final w = g('ax') + 14, h = g('ay') + 14;
    c.save();
    c.translate(center.dx, center.dy);
    c.rotate(rotation);
    final rect = Rect.fromCenter(center: Offset.zero, width: w * 2 * unit, height: h * 2 * unit);
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(8 * unit));
    c.drawRRect(rr, Paint()..color = const Color(0x1A2EA043));
    c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6 * px
          ..color = const Color(0xAA2E7D32));
    final grid = Paint()
      ..strokeWidth = 1 * px
      ..color = const Color(0x552E7D32);
    final axis = Paint()
      ..strokeWidth = 1.3 * px
      ..color = const Color(0x882E7D32);
    for (var i = -5; i <= 5; i++) {
      final x = i / 5 * w * unit;
      c.drawLine(Offset(x, -h * unit), Offset(x, h * unit), i == 0 ? axis : grid);
    }
    for (var i = -4; i <= 4; i++) {
      final y = i / 4 * h * unit;
      c.drawLine(Offset(-w * unit, y), Offset(w * unit, y), i == 0 ? axis : grid);
    }
    c.restore();
    // manopole delle due frequenze
    for (final (pos, txt, f) in [
      (Offset(-w * 0.45, h + 16), 'X', g('fx')),
      (Offset(w * 0.45, h + 16), 'Y', g('fy')),
    ]) {
      dot(c, pos, 8 * unit, const Color(0xFF3B4A3D));
      final a = 2 * math.pi * t * f - math.pi / 2;
      rod(c, pos, pos + Offset(math.cos(a), math.sin(a)) * 6.5, 1.4, const Color(0xFFB9F6CA), px);
      if (viewScale * unit * 4 >= 6) {
        label(c, '$txt ${f.toInt()}', pos + const Offset(0, 13), 4.2 * unit, const Color(0xFF2E7D32));
      }
    }
    penMark(c, local(t), px);
  }
}

// ===========================================================================
// Rose matematiche (rodonee) e rose di Maurer

class RoseMatematiche extends DrawingMachine with _Tratti {
  RoseMatematiche() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.rose;

  static bool _maurer(Map<String, double> v) => (v['modo'] ?? 0) >= 1;

  static final List<MachineParam> _params = [
    const MachineParam.choice('modo', 'Disegno', [0, 1, 2], ['Rosa', 'Rosa di Maurer', 'Maurer e rosa'], group: 'Rosa'),
    const MachineParam('n', 'Petali: numeratore', 1, 12, group: 'Rosa', step: 1),
    const MachineParam('d', 'Petali: denominatore', 1, 12, group: 'Rosa', step: 1),
    const MachineParam('R', 'Raggio', 20, 150, group: 'Rosa', unit: 'mm'),
    const MachineParam('passo', 'Passo di Maurer', 1, 359, group: 'Maurer', step: 1, unit: '°', visible: _maurer),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Rosa a 4 petali', {'modo': 0, 'n': 2, 'd': 1, 'R': 110}),
    const MachinePreset('Rosa a 5 petali', {'modo': 0, 'n': 5, 'd': 1, 'R': 110}),
    const MachinePreset('Rosa intrecciata 5/7', {'modo': 0, 'n': 5, 'd': 7, 'R': 110}),
    const MachinePreset('Rosa 7/4', {'modo': 0, 'n': 7, 'd': 4, 'R': 110}),
    const MachinePreset('Maurer 6 · 71°', {'modo': 2, 'n': 6, 'd': 1, 'R': 110, 'passo': 71}),
    const MachinePreset('Maurer 2 · 39°', {'modo': 1, 'n': 2, 'd': 1, 'R': 110, 'passo': 39}),
    const MachinePreset('Maurer 7 · 19°', {'modo': 1, 'n': 7, 'd': 1, 'R': 110, 'passo': 19}),
    const MachinePreset('Maurer 5 · 97°', {'modo': 2, 'n': 5, 'd': 1, 'R': 110, 'passo': 97}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get _g => gcd(g('n').round(), g('d').round());
  int get _n => g('n').round() ~/ math.max(1, _g);
  int get _d => g('d').round() ~/ math.max(1, _g);

  /// Angolo totale (radianti) per chiudere la rosa.
  double get _theta => (_n.isOdd && _d.isOdd ? math.pi : 2 * math.pi) * _d;

  Offset _rose(double th) {
    final r = g('R') * math.cos(_n / _d * th);
    return Offset(math.cos(th), math.sin(th)) * r;
  }

  int get _modo => g('modo').round();

  @override
  int get tratti => _modo == 2 ? 2 : 1;

  bool _isMaurer(int k) => _modo == 1 || (_modo == 2 && k == 0);

  /// Vertici della rosa di Maurer.
  int get _maurerPoints => 360 * _d;

  Offset _maurerVertex(int j) => _rose(j * g('passo') * math.pi / 180);

  Offset _maurerAt(double u) {
    final m = _maurerPoints;
    final x = u * m;
    final i = x.floor().clamp(0, m - 1).toInt();
    return Offset.lerp(_maurerVertex(i), _maurerVertex(i + 1), x - i)!;
  }

  @override
  Offset local(double t) {
    final (k, u) = split(t);
    return _isMaurer(k) ? _maurerAt(u) : _rose(u * _theta);
  }

  @override
  double get crankPerTurn => 1 / 8;

  @override
  String info() {
    final (k, u) = split(t);
    final petali = _d == 1 ? (_n.isOdd ? _n : 2 * _n) : null;
    final dove = _isMaurer(k)
        ? 'Maurer: vertice ${(u * _maurerPoints).floor()}/$_maurerPoints'
        : 'Rosa: ${(u * _theta * 180 / math.pi).round()}°';
    return '$dove · k = $_n/$_d${petali != null ? ' · $petali petali' : ''}';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final (k, u) = split(t);
    final th = _isMaurer(k) ? (u * _maurerPoints).floor() * g('passo') * math.pi / 180 : u * _theta;
    _polarGrid(this, c, g('R'), px, viewScale, highlight: th);
    penMark(c, local(t), px);
  }
}

// ===========================================================================
// Spirali

class Spirali extends DrawingMachine with _Tratti {
  Spirali() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.spirali;

  static const _tipi = ['Archimede', 'Logaritmica', 'Aurea', 'Fibonacci', 'Fermat', 'Girasole (fillotassi)'];
  static bool _bracci(Map<String, double> v) => const [0, 1, 2, 4].contains((v['tipo'] ?? 0).round());
  static bool _log(Map<String, double> v) => (v['tipo'] ?? 0).round() == 1;
  static bool _fib(Map<String, double> v) => (v['tipo'] ?? 0).round() == 3;
  static bool _semi(Map<String, double> v) => (v['tipo'] ?? 0).round() == 5;

  static final List<MachineParam> _params = [
    const MachineParam.choice('tipo', 'Spirale', [0, 1, 2, 3, 4, 5], _tipi, group: 'Spirale'),
    const MachineParam('R', 'Raggio esterno', 20, 150, group: 'Spirale', unit: 'mm'),
    const MachineParam('giri', 'Giri', 1, 20, group: 'Spirale', step: 0.25, decimals: 2, visible: _bracci),
    const MachineParam('b', 'Apertura', 0.05, 0.5, group: 'Spirale', step: 0.01, decimals: 2, visible: _log),
    const MachineParam('bracci', 'Bracci', 1, 12, group: 'Spirale', step: 1, visible: _bracci),
    const MachineParam.choice('verso', 'Verso', [1, -1], ['Orario', 'Antiorario'], group: 'Spirale'),
    const MachineParam('quadrati', 'Quadrati', 3, 14, group: 'Fibonacci', step: 1, visible: _fib),
    const MachineParam.choice('mostra', 'Disegna anche i quadrati', [1, 0], ['Sì', 'No'], group: 'Fibonacci', visible: _fib),
    const MachineParam('semi', 'Semi', 30, 1500, group: 'Girasole', step: 10, visible: _semi),
    const MachineParam('alfa', 'Angolo tra i semi', 130, 145,
        group: 'Girasole', step: 0.01, decimals: 2, unit: '°', visible: _semi),
    const MachineParam('seme', 'Grandezza dei semi', 0.5, 6,
        group: 'Girasole', step: 0.1, decimals: 1, unit: 'mm', visible: _semi),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Archimede', {'tipo': 0, 'R': 110, 'giri': 8, 'bracci': 1, 'verso': 1}),
    const MachinePreset('Aurea', {'tipo': 2, 'R': 120, 'giri': 4, 'bracci': 1, 'verso': 1}),
    const MachinePreset('Fibonacci', {'tipo': 3, 'R': 120, 'quadrati': 10, 'mostra': 1, 'verso': 1}),
    const MachinePreset('Girasole', {'tipo': 5, 'R': 110, 'semi': 600, 'alfa': 137.51, 'seme': 2.2, 'verso': 1}),
    const MachinePreset('Galassia', {'tipo': 1, 'R': 120, 'giri': 2.5, 'b': 0.18, 'bracci': 4, 'verso': 1}),
    const MachinePreset('Fermat', {'tipo': 4, 'R': 110, 'giri': 6, 'bracci': 2, 'verso': 1}),
    const MachinePreset('Vortice a sei bracci', {'tipo': 0, 'R': 110, 'giri': 1.5, 'bracci': 6, 'verso': -1}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get _tipo => g('tipo').round();
  int get _arms => g('bracci').round().clamp(1, 12).toInt();
  double get _dir => g('verso') < 0 ? -1 : 1;

  // --- Fibonacci: quadrati e archi (in quadratini), poi in scala
  List<(Offset, double)> _sq = [];
  List<(Offset, Offset, Offset)> _arcs = [];
  double _fk = 1;
  Offset _fc = Offset.zero;
  String _fkey = '';

  void _fibo() {
    final key = '${g('quadrati')}|${g('R')}';
    if (key == _fkey) return;
    _fkey = key;
    final n = g('quadrati').round().clamp(3, 14).toInt();
    final f = <double>[1, 1];
    while (f.length < n) {
      f.add(f[f.length - 1] + f[f.length - 2]);
    }
    _sq = [(Offset.zero, 1.0)];
    _arcs = [(const Offset(1, 1), const Offset(0, 1), const Offset(1, 0))];
    var x0 = 0.0, y0 = 0.0, x1 = 1.0, y1 = 1.0;
    for (var i = 1; i < n; i++) {
      final s = f[i];
      final double x, y;
      final Offset cc, a, b;
      switch ((i - 1) % 4) {
        case 0:
          x = x1;
          y = y0;
          cc = Offset(x, y + s);
          a = Offset(x, y);
          b = Offset(x + s, y + s);
        case 1:
          x = x0;
          y = y1;
          cc = Offset(x, y);
          a = Offset(x + s, y);
          b = Offset(x, y + s);
        case 2:
          x = x0 - s;
          y = y0;
          cc = Offset(x + s, y);
          a = Offset(x + s, y + s);
          b = Offset(x, y);
        default:
          x = x0;
          y = y0 - s;
          cc = Offset(x + s, y + s);
          a = Offset(x, y + s);
          b = Offset(x + s, y);
      }
      _sq.add((Offset(x, y), s));
      _arcs.add((cc, a, b));
      x0 = math.min(x0, x);
      y0 = math.min(y0, y);
      x1 = math.max(x1, x + s);
      y1 = math.max(y1, y + s);
    }
    _fk = 2 * g('R') / math.max(x1 - x0, y1 - y0);
    _fc = Offset((x0 + x1) / 2, (y0 + y1) / 2);
  }

  Offset _fp(Offset p) {
    final q = (p - _fc) * _fk;
    return Offset(q.dx * _dir, q.dy);
  }

  bool get _mostraQuadrati => g('mostra') >= 0.5;

  @override
  int get tratti {
    switch (_tipo) {
      case 3:
        _fibo();
        return (_mostraQuadrati ? _sq.length : 0) + 1;
      case 5:
        return g('semi').round().clamp(1, 1500).toInt();
      default:
        return _arms;
    }
  }

  Offset _onArm(int k, double u) {
    final turns = g('giri');
    final th = u * turns * 2 * math.pi;
    final double r;
    switch (_tipo) {
      case 1:
      case 2:
        final b = _tipo == 2 ? math.log((1 + math.sqrt(5)) / 2) / (math.pi / 2) : g('b');
        r = g('R') * math.exp(b * (th - turns * 2 * math.pi));
      case 4:
        r = g('R') * math.sqrt(u);
      default:
        r = g('R') * u;
    }
    final a = _dir * th + 2 * math.pi * k / _arms;
    return Offset(math.cos(a), math.sin(a)) * r;
  }

  Offset _fiboAt(int k, double u) {
    final nq = _mostraQuadrati ? _sq.length : 0;
    if (k < nq) {
      final (o, s) = _sq[k];
      final e = u * 4;
      final side = e.floor().clamp(0, 3).toInt();
      final corners = [o, o + Offset(s, 0), o + Offset(s, s), o + Offset(0, s), o];
      return _fp(Offset.lerp(corners[side], corners[side + 1], e - side)!);
    }
    // archi uniti, dal più piccolo al più grande
    final x = u * _arcs.length;
    final i = x.floor().clamp(0, _arcs.length - 1).toInt();
    final (cc, a, b) = _arcs[i];
    final r = (a - cc).distance;
    final t0 = math.atan2(a.dy - cc.dy, a.dx - cc.dx);
    final t1 = math.atan2(b.dy - cc.dy, b.dx - cc.dx);
    var d = t1 - t0;
    while (d > math.pi) {
      d -= 2 * math.pi;
    }
    while (d < -math.pi) {
      d += 2 * math.pi;
    }
    final ang = t0 + d * (x - i);
    return _fp(cc + Offset(math.cos(ang), math.sin(ang)) * r);
  }

  Offset _seedAt(int k, double u) {
    final cScale = g('R') / math.sqrt(tratti);
    final a = _dir * k * g('alfa') * math.pi / 180;
    final p = Offset(math.cos(a), math.sin(a)) * (cScale * math.sqrt(k + 0.5));
    final w = u * 2 * math.pi;
    return p + Offset(math.cos(w), math.sin(w)) * (g('seme') / 2);
  }

  @override
  Offset local(double t) {
    final (k, u) = split(t);
    switch (_tipo) {
      case 3:
        _fibo();
        return _fiboAt(k, u);
      case 5:
        return _seedAt(k, u);
      default:
        return _onArm(k, u);
    }
  }

  @override
  double get crankPerTurn => switch (_tipo) {
        5 => 12.0,
        3 => 0.5,
        _ => 1 / math.max(1.0, g('giri')),
      };

  @override
  String info() {
    final (k, u) = split(t);
    switch (_tipo) {
      case 3:
        final nq = _mostraQuadrati ? _sq.length : 0;
        return k < nq ? 'Fibonacci: quadrato ${k + 1}/$nq' : 'Fibonacci: spirale ${(u * 100).round()}%';
      case 5:
        return 'Girasole: seme ${k + 1}/$tratti · ${_num(g('alfa'), 2)}°';
      default:
        return '${_tipi[_tipo]}: braccio ${k + 1}/$_arms · giro ${_num(u * g('giri'), 1)}/${_num(g('giri'), 2)}';
    }
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    if (_tipo == 3) {
      _fibo();
      final line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 * px
        ..color = const Color(0x664F7BD9);
      for (final (o, s) in _sq) {
        final pts = [o, o + Offset(s, 0), o + Offset(s, s), o + Offset(0, s)].map((p) => map(_fp(p))).toList();
        c.drawPath(Path()..addPolygon(pts, true), line);
        if (viewScale * unit * s * _fk * 0.25 >= 7) {
          label(c, _num(s, 0), _fp(o + Offset(s / 2, s / 2)), math.min(10.0, s * _fk * 0.25) * unit,
              const Color(0xFF4F7BD9));
        }
      }
    } else {
      final (k, u) = split(t);
      double? h;
      if (_tipo != 5) {
        final p = _onArm(k, u);
        h = math.atan2(p.dy, p.dx);
      }
      _polarGrid(this, c, g('R'), px, viewScale, highlight: h);
    }
    penMark(c, local(t), px);
  }
}

// ===========================================================================
// Filo e chiodi (string art)

class FiloChiodi extends DrawingMachine with _Tratti {
  FiloChiodi() {
    apply(presets.first);
  }

  @override
  MachineKind get kind => MachineKind.filo;

  static bool _cerchio(Map<String, double> v) => (v['forma'] ?? 0).round() <= 1;
  static bool _poligono(Map<String, double> v) => (v['forma'] ?? 0).round() == 1;
  static bool _rette(Map<String, double> v) => (v['forma'] ?? 0).round() == 2;
  static bool _molt(Map<String, double> v) => _cerchio(v) && (v['regola'] ?? 0).round() == 0;
  static bool _salto(Map<String, double> v) => _cerchio(v) && (v['regola'] ?? 0).round() == 1;

  static final List<MachineParam> _params = [
    const MachineParam.choice('forma', 'Chiodi su', [0, 1, 2], ['Cerchio', 'Poligono', 'Due rette (stella)'],
        group: 'Chiodi'),
    const MachineParam('N', 'Numero di chiodi', 6, 360, group: 'Chiodi', step: 1),
    const MachineParam('R', 'Raggio', 20, 150, group: 'Chiodi', unit: 'mm'),
    const MachineParam('lati', 'Lati del poligono', 3, 12, group: 'Chiodi', step: 1, visible: _poligono),
    const MachineParam('ang', 'Angolo tra le rette', 20, 170, group: 'Chiodi', step: 1, unit: '°', visible: _rette),
    const MachineParam('punte', 'Punte della stella', 1, 12, group: 'Chiodi', step: 1, visible: _rette),
    const MachineParam.choice('regola', 'Regola del filo', [0, 1], ['Moltiplicatore', 'Salto fisso'],
        group: 'Filo', visible: _cerchio),
    const MachineParam('k', 'Moltiplicatore', 2, 40, group: 'Filo', step: 1, visible: _molt),
    const MachineParam('salto', 'Salto', 1, 180, group: 'Filo', step: 1, visible: _salto),
    const MachineParam('sf', 'Sfasamento tra gli strati', 0, 180, group: 'Filo', step: 1, visible: _cerchio),
    const MachineParam('strati', 'Strati', 1, 6, group: 'Filo', step: 1, visible: _cerchio),
  ];

  @override
  List<MachineParam> get params => _params;

  static final List<MachinePreset> _presets = [
    const MachinePreset('Cardioide', {'forma': 0, 'N': 200, 'R': 110, 'regola': 0, 'k': 2, 'strati': 1}),
    const MachinePreset('Nefroide', {'forma': 0, 'N': 200, 'R': 110, 'regola': 0, 'k': 3, 'strati': 1}),
    const MachinePreset('Cardioide e nefroide', {'forma': 0, 'N': 180, 'R': 110, 'regola': 0, 'k': 2, 'strati': 2}),
    const MachinePreset('Fiore a 8 petali', {'forma': 0, 'N': 240, 'R': 110, 'regola': 0, 'k': 9, 'strati': 1}),
    const MachinePreset('Stella a salti', {'forma': 0, 'N': 72, 'R': 110, 'regola': 1, 'salto': 29, 'strati': 1}),
    const MachinePreset('Anello', {'forma': 0, 'N': 120, 'R': 110, 'regola': 1, 'salto': 40, 'strati': 3, 'sf': 1}),
    const MachinePreset('Esagono', {'forma': 1, 'N': 180, 'R': 110, 'lati': 6, 'regola': 0, 'k': 2, 'strati': 1}),
    const MachinePreset('Stella di parabole', {'forma': 2, 'N': 24, 'R': 110, 'ang': 60, 'punte': 6}),
    const MachinePreset('Parabola', {'forma': 2, 'N': 30, 'R': 130, 'ang': 90, 'punte': 1}),
  ];

  @override
  List<MachinePreset> get presets => _presets;

  int get _forma => g('forma').round();
  int get _n => g('N').round().clamp(6, 360).toInt();
  int get _punte => g('punte').round().clamp(1, 12).toInt();
  int get _perRetta => math.max(2, _n ~/ 2);

  /// Posizione del chiodo [i] (su cerchio o poligono).
  Offset nail(int i) {
    final n = _n;
    final j = ((i % n) + n) % n;
    if (_forma == 1) {
      final l = g('lati').round().clamp(3, 12).toInt();
      final pos = j / n * l;
      final side = pos.floor();
      Offset vertice(int q) {
        final a = -math.pi / 2 + q * 2 * math.pi / l;
        return Offset(math.cos(a), math.sin(a)) * g('R');
      }

      return Offset.lerp(vertice(side), vertice(side + 1), pos - side)!;
    }
    final a = -math.pi / 2 + j * 2 * math.pi / n;
    return Offset(math.cos(a), math.sin(a)) * g('R');
  }

  /// I due chiodi uniti dal filo [i] nella punta [p] della stella.
  (Offset, Offset) _rettaChord(int p, int i) {
    final base = -math.pi / 2 + p * 2 * math.pi / _punte;
    final half = g('ang') * math.pi / 360;
    final n = _perRetta;
    Offset onLine(double ang, int j) => Offset(math.cos(ang), math.sin(ang)) * (g('R') * (j + 1) / n);
    return (onLine(base - half, i), onLine(base + half, n - 1 - i));
  }

  List<(Offset, Offset)> _cache = [];
  String _key = '';

  List<(Offset, Offset)> get chords {
    final key = v.toString();
    if (key == _key) return _cache;
    _key = key;
    final out = <(Offset, Offset)>[];
    if (_forma == 2) {
      for (var p = 0; p < _punte; p++) {
        for (var i = 0; i < _perRetta; i++) {
          out.add(_rettaChord(p, i));
        }
      }
    } else {
      final n = _n;
      final strati = g('strati').round().clamp(1, 6).toInt();
      final sf = g('sf').round();
      for (var s = 0; s < strati; s++) {
        for (var i = 0; i < n; i++) {
          final j = g('regola').round() == 0 ? ((g('k') + s) * i).round() + sf * s : i + g('salto').round() + sf * s;
          if (((j - i) % n + n) % n == 0) continue;
          out.add((nail(i), nail(j)));
        }
      }
    }
    _cache = out;
    return out;
  }

  @override
  int get tratti => math.max(1, chords.length);

  @override
  Offset local(double t) {
    final cs = chords;
    if (cs.isEmpty) return Offset.zero;
    final (k, u) = split(t);
    final (a, b) = cs[k];
    return Offset.lerp(a, b, u)!;
  }

  @override
  double get crankPerTurn => 8;

  @override
  String info() {
    final (k, _) = split(t);
    final regola = _forma == 2
        ? '$_punte punte'
        : (g('regola').round() == 0 ? '×${g('k').toInt()}' : 'salto ${g('salto').toInt()}');
    return 'Filo ${k + 1}/${chords.length} · $_n chiodi · $regola';
  }

  @override
  void paintGuide(Canvas c, double px, double viewScale) {
    final nailPaint = Paint()..color = const Color(0xFF8C6A3A);
    final r = math.max(0.9 * unit, 1.6 * px);
    if (_forma == 2) {
      for (var p = 0; p < _punte; p++) {
        for (var i = 0; i < _perRetta; i++) {
          final (a, b) = _rettaChord(p, i);
          c.drawCircle(map(a), r, nailPaint);
          c.drawCircle(map(b), r, nailPaint);
        }
      }
      c.drawCircle(map(Offset.zero), r * 1.4, nailPaint);
    } else {
      for (var i = 0; i < _n; i++) {
        c.drawCircle(map(nail(i)), r, nailPaint);
      }
      if (viewScale * unit * 3.6 >= 6) {
        final step = math.max(1, _n ~/ 12);
        for (var i = 0; i < _n; i += step) {
          label(c, '$i', nail(i) * (1 + 9 / math.max(g('R'), 1)), 3.4 * unit, const Color(0xFF8C6A3A));
        }
      }
    }
    final cs = chords;
    if (cs.isNotEmpty) {
      final (k, _) = split(t);
      final (a, b) = cs[k];
      c.drawLine(
          map(a),
          map(b),
          Paint()
            ..strokeWidth = 1 * px
            ..color = const Color(0x661E63D6));
      c.drawCircle(map(a), r * 2.2, Paint()..color = const Color(0xFF1E63D6));
      c.drawCircle(map(b), r * 2.2, Paint()..color = const Color(0xFF43A047));
    }
    penMark(c, local(t), px);
  }
}
