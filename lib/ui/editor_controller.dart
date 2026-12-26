import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_services.dart';
import '../engine/adjust.dart';
import '../engine/brushes.dart';
import '../engine/guides.dart';
import '../engine/document.dart';
import '../engine/lessons.dart';
import '../engine/machines.dart';
import '../engine/settings.dart';
import '../engine/spiro.dart';
import '../engine/stroke.dart';
import '../engine/selection.dart';
import '../engine/shapes.dart';
import '../engine/stamps.dart';
import '../engine/symmetry.dart';
import '../engine/timelapse.dart';
import '../engine/textures.dart';
import '../engine/patterns.dart';
import '../engine/ricetta.dart';
import 'reference.dart';

enum EditorTool { brush, fill, picker, spiro, select, machine }

class RepaintSignal extends ChangeNotifier {
  bool _dead = false;

  void ping() {
    if (!_dead) notifyListeners();
  }

  @override
  void dispose() {
    _dead = true;
    super.dispose();
  }
}

/// Stato dell'editor: strumento, colore, vista, input, spirografo.
class EditorController extends ChangeNotifier {
  final AppServices app;
  final CanvasDocument doc;
  final RepaintSignal repaint = RepaintSignal();

  EditorTool tool = EditorTool.brush;
  BrushPreset brush = brushById('matita_colorata');
  final Map<BrushCategory, BrushPreset> lastOfCategory = {};
  Color color = const Color(0xFF1E88E5);
  final List<Color> recent = [];
  final Map<String, double> _sizes = {};
  final Map<String, double> _opacities = {};
  bool guided = false;
  FillStyle fillStyle = FillStyle.solid;
  bool busy = false;

  // Vista (coordinate schermo = disegno × scale + offset)
  double scale = 1;
  Offset offset = Offset.zero;
  Size viewSize = Size.zero;
  bool _viewReady = false;

  /// Spazio occupato dai pannelli: "Adatta" centra il foglio nell'area libera.
  EdgeInsets viewInsets = EdgeInsets.zero;
  Offset? hover;

  Stroke? current;
  bool stylusSeen = false;

  /// Vero mentre si disegna sul foglio: i pannelli si dissolvono.
  final ValueNotifier<bool> interacting = ValueNotifier<bool>(false);
  final math.Random _rnd = math.Random();

  // Spirografo
  final SpiroRig spiro = SpiroRig();
  /// Bloccato: trascinando si disegna. Sbloccato: si spostano ruota e anello.
  bool spiroLocked = true;
  bool spiroGuideVisible = true;
  double? _spiroLastAngle;
  Timer? _spiroTimer;
  Offset? _spiroDragStart;
  Offset? _spiroCenterStart;
  bool _spiroWheelDrag = false;
  int _spiroHoleCandidate = -1;

  // Macchine da disegno (armonografo, dischi, tornio a rosetta, ellissografo, pantografo)
  MachineKind machineKind = MachineKind.armonografo;
  final Map<MachineKind, DrawingMachine> _machines = {};
  /// Bloccata: trascinando si disegna. Sbloccata: si sposta la macchina.
  bool machineLocked = true;
  bool machineGuideVisible = true;
  bool machinePanelOpen = false;
  double? _mLastAngle;
  Timer? _mTimer;

  /// Maniglia afferrata (id) e se il tocco è rimasto fermo (per i tocchi sul pennino).
  String? machineHandleActive;
  bool _mHandleTap = false;
  bool _mWasRunning = false;
  Offset _mHandleDown = Offset.zero;

  /// Perno della manovella sul foglio, durante il gesto.
  Offset _mPivot = Offset.zero;

  /// Ultimi passi del dito (tempo in ms, angolo) per il volano.
  final List<(int, double)> _mGiri = [];
  Offset? _mDragStart;
  Offset? _mCenterStart;
  int _mSegment = 0;

  /// Tratti disegnati in questa sessione: il pantografo li può ricopiare in scala.
  final List<List<Offset>> tracciati = [];
  int _puntiTracciati = 0;

  Timer? _saveTimer;
  Timer? _settingsTimer;

  // Esercizio del corso di disegno
  final Lesson? lesson;
  int lessonStep = 0;
  bool lessonGuide = true;
  double lessonOpacity = 0.7;
  bool _disposed = false;

  /// Foto modello da copiare (ritratto da foto).
  final ReferenceState ref;

  EditorController(this.app, this.doc,
      {EditorTool? initialTool, MachineKind? initialMachine, this.lesson, ReferenceState? reference})
      : ref = reference ?? ReferenceState() {
    color = Color(app.settings.lastColor);
    for (final c in BrushCategory.values) {
      lastOfCategory[c] = brushesOf(c).first;
    }
    lastOfCategory[BrushCategory.pencils] = brush;
    if (doc.lines != null) guided = true;
    final minSide = math.min(doc.width, doc.height).toDouble();
    spiro.center = Offset(doc.width / 2, doc.height / 2);
    spiro.pitch = minSide * 0.44 / (150 / (2 * math.pi) + 2.5);
    spiro.pieces = spiroPieces(customRings, customWheels);
    if (initialTool != null) tool = initialTool;
    if (initialMachine != null) machineKind = initialMachine;
    if (tool == EditorTool.spiro || tool == EditorTool.machine) {
      brush = brushById('gel');
      lastOfCategory[BrushCategory.pens] = brush;
    }
    if (lesson != null) {
      brush = brushById(lesson!.brush ?? 'matita_hb');
      lastOfCategory[brush.category] = brush;
      if (lesson!.course != 'pittura') color = const Color(0xFF3A3632);
      if (!lesson!.guideOverlay) lessonGuide = false;
      // Nel ritratto da foto o dal vivo si copia il proprio modello: la guida resta spenta.
      if (lesson!.id == 'ritratto_foto' || lesson!.id == 'ritratto_vivo') lessonGuide = false;
    }
    if (guided) _warmUpRegions();
    ref.addListener(_refChanged);
  }

  void _refChanged() {
    if (_disposed) return;
    notifyListeners();
    repaint.ping();
  }

  void setLessonStep(int i) {
    final l = lesson;
    if (l == null) return;
    lessonStep = i.clamp(0, l.steps.length - 1);
    notifyListeners();
    repaint.ping();
  }

  void toggleLessonGuide() {
    lessonGuide = !lessonGuide;
    notifyListeners();
    repaint.ping();
  }

  void setLessonOpacity(double v) {
    lessonOpacity = v;
    notifyListeners();
    repaint.ping();
  }

  bool get spiroAnimating => _spiroTimer != null;

  // -------------------------------------------------------------------------
  // Strumenti e colori

  Map<String, dynamic> _tw(String id) => app.settings.brushTweaks[id] ?? const {};

  double sizeOf(BrushPreset b) => _sizes[b.id] ?? (_tw(b.id)['size'] as num?)?.toDouble() ?? b.size;
  double opacityOf(BrushPreset b) => _opacities[b.id] ?? (_tw(b.id)['opacity'] as num?)?.toDouble() ?? b.opacity;

  double get size => sizeOf(brush);
  set size(double v) {
    _sizes[brush.id] = v;
    setTweak('size', v, quiet: true);
    notifyListeners();
    repaint.ping();
  }

  double get opacity => opacityOf(brush);
  set opacity(double v) {
    _opacities[brush.id] = v;
    setTweak('opacity', v, quiet: true);
    notifyListeners();
  }

  /// Strumento con le regolazioni personali applicate.
  BrushPreset effective(BrushPreset b) {
    final t = _tw(b.id);
    if (t.isEmpty) return b;
    final tex = t['texture'] as String?;
    final mul = t['multiply'] as bool?;
    final st = t['style'] as String?;
    return b.copyWith(
      style: st == null ? null : BrushStyle.values.firstWhere((k) => k.name == st, orElse: () => b.style),
      pressureCurve: (t['curve'] as num?)?.toDouble(),
      pressureSize: (t['pressure'] as num?)?.toDouble(),
      angle: (t['angle'] as num?)?.toDouble(),
      texture: tex == null ? null : TextureKind.values.firstWhere((k) => k.name == tex, orElse: () => b.texture),
      blend: mul == null ? null : (mul ? BlendMode.multiply : BlendMode.srcOver),
    );
  }

  BrushPreset get effectiveBrush => effective(brush);

  void setTweak(String key, Object value, {bool quiet = false}) {
    final m = Map<String, dynamic>.from(app.settings.brushTweaks[brush.id] ?? const {});
    m[key] = value;
    app.settings.brushTweaks[brush.id] = m;
    _saveSettingsSoon();
    if (!quiet) {
      notifyListeners();
      repaint.ping();
    }
  }

  /// Salva lo strumento attivo, con tutte le regolazioni, come nuovo pennello.
  void salvaPennello(String nome) {
    final b = effective(brush).copyWith(
      id: 'mio_${DateTime.now().microsecondsSinceEpoch}',
      name: nome,
      size: size,
      opacity: opacity,
      custom: true,
    );
    kPennelliUtente.add(b);
    app.settings.save();
    selectBrush(b);
  }

  void rinominaPennello(BrushPreset b, String nome) {
    final i = kPennelliUtente.indexWhere((x) => x.id == b.id);
    if (i < 0) return;
    kPennelliUtente[i] = kPennelliUtente[i].copyWith(name: nome);
    if (brush.id == b.id) brush = kPennelliUtente[i];
    if (lastOfCategory[b.category]?.id == b.id) lastOfCategory[b.category] = kPennelliUtente[i];
    app.settings.save();
    notifyListeners();
  }

  void eliminaPennello(BrushPreset b) {
    kPennelliUtente.removeWhere((x) => x.id == b.id);
    app.settings.brushTweaks.remove(b.id);
    if (lastOfCategory[b.category]?.id == b.id) lastOfCategory.remove(b.category);
    if (brush.id == b.id) selectBrush(brushesOf(b.category).first);
    app.settings.save();
    notifyListeners();
  }

  void resetTweaks() {
    app.settings.brushTweaks.remove(brush.id);
    _sizes.remove(brush.id);
    _opacities.remove(brush.id);
    _saveSettingsSoon();
    notifyListeners();
    repaint.ping();
  }

  void _saveSettingsSoon() {
    _settingsTimer?.cancel();
    _settingsTimer = Timer(const Duration(milliseconds: 800), () => app.settings.save());
  }

  void saveSettings() {
    _saveSettingsSoon();
    notifyListeners();
  }

  void selectBrush(BrushPreset b) {
    brush = b;
    lastOfCategory[b.category] = b;
    if ((tool != EditorTool.spiro && tool != EditorTool.machine) || b.eraser) {
      stopSpiroAnim();
      stopMachineAnim();
      tool = EditorTool.brush;
    }
    notifyListeners();
    repaint.ping();
  }

  void selectTool(EditorTool t) {
    if (t != EditorTool.select) commitSelection();
    if (t != EditorTool.spiro) stopSpiroAnim();
    if (t != EditorTool.machine) stopMachineAnim();
    if ((t == EditorTool.spiro || t == EditorTool.machine) && brush.eraser) {
      brush = lastOfCategory[BrushCategory.pens] ?? brushById('gel');
    }
    tool = t;
    notifyListeners();
    repaint.ping();
  }

  void setColor(Color c) {
    color = c;
    // un tratto che si sta disegnando da solo (spirografo, macchine) cambia colore da qui in poi
    final cur = current;
    if (cur != null && cur.color.toARGB32() != c.toARGB32() && (_spiroTimer != null || _mTimer != null)) {
      if (_mTimer != null) {
        _commitMachineStroke();
        current = _newSpiroStroke();
        _addMachinePoint();
      } else {
        _finishSpiroStroke();
        current = _newSpiroStroke();
        _addSpiroPoint();
      }
    }
    app.settings.lastColor = c.toARGB32();
    _saveSettingsSoon();
    recent.removeWhere((x) => x.toARGB32() == c.toARGB32());
    recent.insert(0, c);
    if (recent.length > 16) recent.removeLast();
    notifyListeners();
  }

  void setGuided(bool g) {
    guided = g;
    notifyListeners();
    if (g) _warmUpRegions();
  }

  /// Motivo corrente (dalle impostazioni).
  PatternSpec get patternSpec {
    final st = app.settings;
    return PatternSpec(
      st.patternId,
      scale: st.patternScale,
      angle: st.patternAngle,
      second: PatternSecond.values.firstWhere((e) => e.name == st.patternSecond, orElse: () => PatternSecond.auto),
    );
  }

  /// Il pennello corrente dipinge con il motivo.
  bool get brushUsesPattern => !brush.eraser && (brush.id == 'motivo' || app.settings.patternBrush);

  void setPattern({String? id, double? scale, double? angle, PatternSecond? second}) {
    final st = app.settings;
    if (id != null) st.patternId = id;
    if (scale != null) st.patternScale = scale;
    if (angle != null) st.patternAngle = angle;
    if (second != null) st.patternSecond = second.name;
    _saveSettingsSoon();
    notifyListeners();
  }

  /// Motivo corrente con i colori originali o con il colore scelto.
  void setPatternOriginale(bool orig) {
    app.settings.motiviOriginali = orig;
    PatternLibrary.instance.originali = orig;
    _saveSettingsSoon();
    notifyListeners();
  }

  void setPatternBrush(bool on) {
    app.settings.patternBrush = on;
    _saveSettingsSoon();
    notifyListeners();
  }

  void setFillStyle(FillStyle s) {
    if (s == FillStyle.gradient && fillStyle != FillStyle.gradient && app.settings.fillTexture == 'crayon') {
      // una sfumatura nasce liscia: la grana si può sempre aggiungere
      app.settings.fillTexture = 'none';
      saveSettings();
    }
    fillStyle = s;
    notifyListeners();
  }

  // --- Animazione

  bool animPlaying = false;
  int animIndex = 0;
  Timer? _animTimer;

  void attivaAnimazione(bool on) {
    stopAnim();
    commitSelection();
    doc.animazione = on;
    doc.dirty = true;
    if (on && layersOpen) layersOpen = false;
    _scheduleSave();
    repaint.ping();
    notifyListeners();
  }

  void playAnim() {
    if (doc.layers.length < 2) return;
    animPlaying = true;
    animIndex = doc.active;
    _animTimer?.cancel();
    _animTimer = Timer.periodic(Duration(milliseconds: (1000 / doc.fps).round()), (_) {
      animIndex = (animIndex + 1) % doc.layers.length;
      repaint.ping();
    });
    notifyListeners();
  }

  void stopAnim() {
    _animTimer?.cancel();
    _animTimer = null;
    if (animPlaying) {
      animPlaying = false;
      repaint.ping();
      notifyListeners();
    }
  }

  void setFps(int v) {
    doc.fps = v.clamp(1, 30);
    doc.dirty = true;
    if (animPlaying) playAnim();
    _scheduleSave();
    notifyListeners();
  }

  void setCipolla(int v) {
    doc.cipolla = v.clamp(0, 3);
    repaint.ping();
    notifyListeners();
  }

  // --- Guide e prospettiva

  Guide get guide => doc.guide;
  bool guideOpen = false;
  bool modificaPunti = false;
  Offset? _guideStart;
  Offset? _guideDir;
  int? _puntoTrascinato;

  void setModificaPunti(bool v) {
    modificaPunti = v;
    repaint.ping();
    notifyListeners();
  }

  void toggleGuide() {
    guideOpen = !guideOpen;
    if (!guideOpen) modificaPunti = false;
    notifyListeners();
  }

  void setGuida(TipoGuida t) {
    guide.imposta(t, Size(doc.width.toDouble(), doc.height.toDouble()));
    doc.dirty = true;
    repaint.ping();
    notifyListeners();
  }

  void aggiornaGuida(void Function(Guide g) f) {
    f(guide);
    doc.dirty = true;
    repaint.ping();
    notifyListeners();
  }

  /// Punto di fuga sotto il dito (per spostarlo).
  int? _puntoVicino(Offset d) {
    for (var i = 0; i < guide.punti.length; i++) {
      if ((guide.punti[i] - d).distance * scale < 28) return i;
    }
    return null;
  }

  // --- Regolazioni del colore del livello attivo

  /// Anteprima dal vivo (null = nessuna regolazione in corso).
  Regolazioni? regolazioni;

  void iniziaRegolazioni() {
    commitSelection();
    regolazioni = Regolazioni();
    notifyListeners();
  }

  void aggiornaRegolazioni() => repaint.ping();

  Future<void> applicaRegolazioni() async {
    final r = regolazioni;
    regolazioni = null;
    if (r == null || r.neutra) {
      repaint.ping();
      notifyListeners();
      return;
    }
    await doc.idle();
    final img = doc.layers[doc.active].image.clone();
    _commit(AdjustOp(img, r.matrice), app.textures, _afterCommit);
    repaint.ping();
    notifyListeners();
  }

  void annullaRegolazioni() {
    regolazioni = null;
    repaint.ping();
    notifyListeners();
  }

  void _warmUpRegions() {
    doc.ensureLabels(app.settings.lineThreshold, app.settings.gapClose);
  }

  void settingsChanged() {
    if (guided) _warmUpRegions();
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Vista

  void layout(Size s) {
    if (s.width <= 0 || s.height <= 0) return;
    if (!_viewReady) {
      viewSize = s;
      _fitValues();
      _viewReady = true;
    } else if (s != viewSize) {
      offset += Offset((s.width - viewSize.width) / 2, (s.height - viewSize.height) / 2);
      viewSize = s;
    }
  }

  void _fitValues() {
    const m = 16.0;
    final ins = viewInsets;
    final availW = math.max(100.0, viewSize.width - ins.horizontal - m * 2);
    final availH = math.max(100.0, viewSize.height - ins.vertical - m * 2);
    final sc = math.min(availW / doc.width, availH / doc.height);
    scale = sc.clamp(0.02, 8.0);
    offset = Offset(
      ins.left + m + (availW - doc.width * scale) / 2,
      ins.top + m + (availH - doc.height * scale) / 2,
    );
  }

  void fit() {
    rotation = 0;
    _fitValues();
    repaint.ping();
  }

  /// Rotazione della vista (radianti) e vista specchiata: cambiano solo come si guarda il foglio.
  double rotation = 0;
  bool mirrored = false;

  Offset get _c => Offset(doc.width / 2, doc.height / 2);

  /// Dal foglio al riferimento ruotato/specchiato (ancora in unità del foglio).
  Offset _giraDoc(Offset d) {
    var v = d - _c;
    if (mirrored) v = Offset(-v.dx, v.dy);
    final co = math.cos(rotation), si = math.sin(rotation);
    return _c + Offset(v.dx * co - v.dy * si, v.dx * si + v.dy * co);
  }

  Offset toDoc(Offset p) {
    var v = (p - offset) / scale - _c;
    final co = math.cos(-rotation), si = math.sin(-rotation);
    v = Offset(v.dx * co - v.dy * si, v.dx * si + v.dy * co);
    if (mirrored) v = Offset(-v.dx, v.dy);
    return _c + v;
  }

  Offset fromDoc(Offset d) => offset + _giraDoc(d) * scale;

  /// Applica alla tela la trasformazione della vista (spostamento, zoom, rotazione, specchio).
  void applyView(Canvas canvas) {
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    if (rotation != 0 || mirrored) {
      canvas.translate(_c.dx, _c.dy);
      canvas.rotate(rotation);
      if (mirrored) canvas.scale(-1, 1);
      canvas.translate(-_c.dx, -_c.dy);
    }
  }

  /// Rimette [d] (punto del foglio) sotto il punto [screen] dello schermo.
  void _ancora(Offset d, Offset screen) {
    offset = screen - _giraDoc(d) * scale;
  }

  void zoomAt(Offset focal, double factor) {
    final ns = (scale * factor).clamp(0.02, 24.0);
    final d = toDoc(focal);
    scale = ns;
    _ancora(d, focal);
    repaint.ping();
  }

  Offset get _centroVista => Offset(viewSize.width / 2, viewSize.height / 2);

  void zoomStep(int dir) => zoomAt(_centroVista, dir > 0 ? 1.25 : 0.8);

  void zoom100() {
    final d = toDoc(_centroVista);
    scale = 1;
    _ancora(d, _centroVista);
    repaint.ping();
  }

  /// Ruota la vista attorno al centro dello schermo.
  void ruotaVista(double delta, {Offset? attorno}) {
    final p = attorno ?? _centroVista;
    final d = toDoc(p);
    rotation = _norm(rotation + delta);
    _ancora(d, p);
    repaint.ping();
    notifyListeners();
  }

  void raddrizza() => ruotaVista(-rotation);

  void specchiaVista() {
    final p = _centroVista;
    final d = toDoc(p);
    mirrored = !mirrored;
    _ancora(d, p);
    repaint.ping();
    notifyListeners();
  }

  /// Pizzico con due dita: zoom, spostamento e (oltre una soglia) rotazione.
  void pinch(Offset docFocal, Offset focal, double newScale, double newRotation) {
    scale = newScale.clamp(0.02, 24.0);
    rotation = _norm(newRotation);
    _ancora(docFocal, focal);
    repaint.ping();
  }

  static double _norm(double a) {
    var r = a % (2 * math.pi);
    if (r > math.pi) r -= 2 * math.pi;
    if (r <= -math.pi) r += 2 * math.pi;
    // agganciata agli angoli retti quando ci si avvicina
    for (final k in [-math.pi, -math.pi / 2, 0.0, math.pi / 2, math.pi]) {
      if ((r - k).abs() < 0.045) return k == -math.pi ? math.pi : k;
    }
    return r;
  }

  void panBy(Offset d) {
    offset += d;
    repaint.ping();
  }

  void setView(double s, Offset o) {
    scale = s.clamp(0.02, 24.0);
    offset = o;
    repaint.ping();
  }

  void setHover(Offset? p) {
    hover = p;
    repaint.ping();
  }

  double pressureOf(PointerEvent e) {
    if (e.kind != PointerDeviceKind.stylus && e.kind != PointerDeviceKind.invertedStylus) return 1.0;
    final mn = e.pressureMin, mx = e.pressureMax;
    var p = mx > mn ? (e.pressure - mn) / (mx - mn) : e.pressure;
    p = p.clamp(0.0, 1.0);
    return math.pow(p, app.settings.pressureCurve).toDouble().clamp(0.05, 1.0);
  }

  // -------------------------------------------------------------------------
  // Input

  void beginInput(Offset screen, double p, {bool invertedPen = false}) {
    final d = toDoc(screen);
    if (modificaPunti && guide.tipo.prospettiva) {
      _puntoTrascinato = _puntoVicino(d);
      if (_puntoTrascinato != null) return;
    }
    switch (tool) {
      case EditorTool.brush:
        if (shape == ShapeKind.timbro && !invertedPen && !brush.eraser) {
          _timbroStart = d;
          _timbroMove(d);
          break;
        }
        _beginStroke(d, p, invertedPen: invertedPen);
        break;
      case EditorTool.fill:
        fillDragStart = d;
        fillDragEnd = null;
        break;
      case EditorTool.picker:
        pickAt(d);
        break;
      case EditorTool.select:
        _selectBegin(d);
        break;
      case EditorTool.spiro:
        if (invertedPen) {
          _beginStroke(d, p, invertedPen: true);
        } else {
          _spiroBegin(d);
        }
        break;
      case EditorTool.machine:
        if (invertedPen) {
          _beginStroke(d, p, invertedPen: true);
        } else {
          _machineBegin(d, p);
        }
        break;
    }
  }

  void _beginStroke(Offset d, double p, {bool invertedPen = false}) {
    final b = effective(invertedPen ? brushById('gomma') : brush);
    final s = Stroke(
      brush: b,
      color: color,
      size: sizeOf(b),
      opacity: opacityOf(b),
      seed: _rnd.nextInt(1 << 30),
    );
    if (!b.eraser && !invertedPen && brushUsesPattern) {
      s.pattern = PatternLibrary.instance.paint(patternSpec, color)?..blendMode = BlendMode.srcIn;
    }
    s.add(StrokePoint(d.dx, d.dy, p));
    _shapeStart = !invertedPen && shape.dragged ? d : null;
    _guideStart = !invertedPen && !shape.dragged && guide.tipo != TipoGuida.nessuna && guide.aggancio ? d : null;
    _guideDir = null;
    _shapeP = shape.dragged ? (p < 1 ? math.max(p, 0.6) : 1) : p;
    if (guided) {
      s.clipPending = true;
      final st = app.settings;
      s.clipFuture = doc
          .regionAt(d, threshold: st.lineThreshold, gap: st.gapClose, tolerance: st.fillTolerance, grow: st.fillGrow)
          .then((r) {
        s.clip = r; // se null (iniziato su una linea) il tratto resta libero
        s.clipPending = false;
        repaint.ping();
        return r;
      });
    }
    current = s;
    repaint.ping();
  }

  void moveInput(Offset screen, double p) {
    final d = toDoc(screen);
    if (_puntoTrascinato != null) {
      guide.punti[_puntoTrascinato!] = d;
      doc.dirty = true;
      repaint.ping();
      return;
    }
    switch (tool) {
      case EditorTool.brush:
        if (_timbroStart != null) {
          _timbroMove(d);
          break;
        }
        _moveStroke(d, p);
        break;
      case EditorTool.fill:
        if (fillDragStart != null && fillStyle == FillStyle.gradient && (d - fillDragStart!).distance * scale > 10) {
          fillDragEnd = d;
          repaint.ping();
        }
        break;
      case EditorTool.picker:
        break;
      case EditorTool.select:
        _selectMove(d);
        break;
      case EditorTool.spiro:
        if (current != null && _spiroLastAngle == null) {
          _moveStroke(d, p); // gomma della penna
        } else {
          _spiroMove(d);
        }
        break;
      case EditorTool.machine:
        if (current != null && current!.brush.eraser) {
          _moveStroke(d, p); // gomma della penna
        } else {
          _machineMove(d, p);
        }
        break;
    }
  }

  void _moveStroke(Offset d, double p) {
    final s = current;
    if (s == null) return;
    if (_shapeStart != null) {
      _shapeMove(d);
      return;
    }
    final gs = _guideStart;
    if (gs != null) {
      // dopo un breve tratto si sceglie la guida più vicina e il tratto la segue diritto
      if (_guideDir == null && (d - gs).distance * scale > 14) _guideDir = guide.migliore(gs, d - gs);
      final dir = _guideDir;
      if (dir != null) {
        final t = (d - gs).dx * dir.dx + (d - gs).dy * dir.dy;
        final end = gs + dir * t;
        final n = _freshLike(s);
        s.clipFuture?.then((r) {
          n.clip = r;
          n.clipPending = false;
        });
        final steps = math.max(1, ((end - gs).distance / 3).ceil());
        for (var i = 0; i <= steps; i++) {
          final q = Offset.lerp(gs, end, i / steps)!;
          n.add(StrokePoint(q.dx, q.dy, p < 1 ? math.max(p, 0.5) : 1));
        }
        s.disposeCache();
        current = n;
        repaint.ping();
        return;
      }
    }
    final last = s.points.last;
    final k = app.settings.smoothing.clamp(0.0, 0.9);
    final nx = last.x + (d.dx - last.x) * (1 - k);
    final ny = last.y + (d.dy - last.y) * (1 - k);
    final np = last.p + (p - last.p) * 0.6;
    if ((Offset(nx, ny) - last.o).distance < 0.6 / scale.clamp(0.5, 4.0)) return;
    s.add(StrokePoint(nx, ny, np));
    _maybeCache(s);
    repaint.ping();
  }

  void _maybeCache(Stroke s) {
    if (s.cacheable && s.points.length - s.cachedUpTo >= 48) {
      cacheStroke(s, doc.width, doc.height);
    }
  }

  void endInput(Offset screen, {required bool tap}) {
    final d = toDoc(screen);
    if (_puntoTrascinato != null) {
      _puntoTrascinato = null;
      _scheduleSave();
      notifyListeners();
      return;
    }
    switch (tool) {
      case EditorTool.brush:
        if (_timbroStart != null) {
          _timbroMove(d);
          final op = anteprimaTimbro;
          anteprimaTimbro = null;
          _timbroStart = null;
          if (op != null) _commit(_sym(op), app.textures, _afterCommit);
          repaint.ping();
          break;
        }
        _endStroke(d, tap: tap);
        break;
      case EditorTool.fill:
        final st = fillDragStart, en = fillDragEnd;
        fillDragStart = null;
        fillDragEnd = null;
        if (st != null && en != null) {
          // sfumatura trascinata: la zona è quella dove si è cominciato
          fillAt(st, gradTo: en);
        } else {
          fillAt(d);
        }
        repaint.ping();
        break;
      case EditorTool.picker:
        pickAt(d);
        break;
      case EditorTool.select:
        _selectEnd();
        break;
      case EditorTool.spiro:
        if (current != null && _spiroLastAngle == null) {
          _endStroke(d, tap: false);
        } else {
          _spiroEnd(tap: tap);
        }
        break;
      case EditorTool.machine:
        if (current != null && current!.brush.eraser) {
          _endStroke(d, tap: false);
        } else {
          _machineEnd();
        }
        break;
    }
  }

  void _endStroke(Offset d, {required bool tap}) {
    final s = current;
    if (s == null) return;
    current = null;
    if (guided && tap && app.settings.tapToFill && !s.brush.eraser) {
      fillAt(d, asBrush: s.brush);
      repaint.ping();
      return;
    }
    final wasShape = _shapeStart != null;
    _shapeStart = null;
    if (wasShape) {
      if (s.points.length < 2) {
        repaint.ping();
        return; // un tocco non disegna forme
      }
      _commit(_sym(StrokeOp(s)), app.textures, _afterCommit);
      repaint.ping();
      return;
    }
    final last = s.points.last;
    if ((d - last.o).distance > 0.5) s.add(StrokePoint(d.dx, d.dy, last.p));
    if (shape == ShapeKind.curva && !s.brush.eraser && s.points.length > 4) {
      final n = _freshLike(s);
      s.clipFuture?.then((r) {
        n.clip = r;
        n.clipPending = false;
      });
      for (final q in smoothCurve(s.points)) {
        n.add(q);
      }
      _registra(n);
      s.disposeCache();
      _commit(_sym(StrokeOp(n)), app.textures, _afterCommit);
      repaint.ping();
      return;
    }
    _registra(s);
    _commit(_sym(StrokeOp(s)), app.textures, _afterCommit);
    repaint.ping();
  }

  void cancelInput() {
    current = null;
    _timbroStart = null;
    anteprimaTimbro = null;
    fillDragStart = null;
    fillDragEnd = null;
    selPath = null;
    _drag = null;
    _shapeStart = null;
    _spiroLastAngle = null;
    _spiroDragStart = null;
    _mLastAngle = null;
    _mDragStart = null;
    machineHandleActive = null;
    _mRepeat = false;
    _mDirect = false;
    if (_mEditing) {
      _mEditing = false;
      machine.editEnd();
    }
    repaint.ping();
  }

  // --- Sfumatura del secchiello

  TipoSfumatura sfTipo = TipoSfumatura.radiale;

  /// 0 toni del colore, 1 verso il bianco, 2 verso il trasparente, 3 colori scelti.
  int sfModo = 0;
  List<Color> sfColori = [const Color(0xFFE76F51), const Color(0xFFF4A261), const Color(0xFF2A9D8F)];

  /// Trascinamento del secchiello (direzione della sfumatura).
  Offset? fillDragStart, fillDragEnd;

  void setSfumatura({TipoSfumatura? tipo, int? modo, List<Color>? colori}) {
    if (tipo != null) sfTipo = tipo;
    if (modo != null) sfModo = modo;
    if (colori != null) sfColori = colori;
    notifyListeners();
  }

  List<Color>? coloriSfumatura() {
    final hsl = HSLColor.fromColor(color);
    return switch (sfModo) {
      0 => [
          hsl.withLightness((hsl.lightness + 0.28).clamp(0.0, 1.0)).toColor(),
          color,
          hsl.withLightness((hsl.lightness - 0.18).clamp(0.0, 1.0)).toColor(),
        ],
      1 => [color, const Color(0xFFFFFFFF)],
      2 => [color, color.withValues(alpha: 0)],
      _ => sfColori,
    };
  }

  Future<void> fillAt(Offset d, {BrushPreset? asBrush, Offset? gradTo}) async {
    final st = app.settings;
    // tutto ciò che decide l'aspetto si fissa nell'istante del tocco: il calcolo della zona
    // può richiedere un attimo e intanto si può già aver scelto un altro colore
    final col = color;
    final spec = patternSpec;
    final usaMotivo = brushUsesPattern;
    final stile0 = fillStyle;
    final grad = coloriSfumatura();
    final tipoSf = sfTipo;
    busy = true;
    notifyListeners();
    try {
      final b = asBrush == null ? null : effective(asBrush);
      final byColor = b == null && (st.fillMode == 2 || (st.fillMode == 0 && !doc.hasLineRegions));
      final r = await doc.regionAt(d,
          threshold: st.lineThreshold,
          gap: st.gapClose,
          tolerance: st.fillTolerance,
          grow: st.fillGrow,
          byColor: byColor,
          soloLivello: byColor && st.fillSoloLivello);
      if (r == null || _disposed) return;
      if (byColor && !st.fillSoloLivello) doc.registraZona(r);
      final FillStyle style;
      if (b == null) {
        style = stile0;
      } else {
        style = usaMotivo
            ? FillStyle.pattern
            : (b.texture != TextureKind.none ? FillStyle.texture : FillStyle.solid);
      }
      final fillTex = TextureKind.values.firstWhere((k) => k.name == st.fillTexture, orElse: () => TextureKind.crayon);
      final op = FillOp(
        region: r,
        color: col,
        opacity: b == null ? st.fillOpacity : opacityOf(b),
        style: style,
        texture: b?.texture ?? (style == FillStyle.solid || style == FillStyle.pattern ? TextureKind.none : fillTex),
        origin: d,
        blend: b?.blend ?? BlendMode.srcOver,
        pattern: style == FillStyle.pattern ? PatternLibrary.instance.paint(spec, col) : null,
        gradColors: style == FillStyle.gradient ? grad : null,
        gradTipo: style == FillStyle.linear ? TipoSfumatura.lineare : tipoSf,
        gradTo: gradTo,
      );
      _commit(op, app.textures, _afterCommit);
      repaint.ping();
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Strumento a cui tornare dopo un colore preso col contagocce del pannello dei colori.
  EditorTool? _dopoContagocce;

  /// Contagocce «al volo»: si tocca il disegno, si prende il colore e si torna allo strumento di prima.
  void contagocceAlVolo() {
    if (tool == EditorTool.picker) return;
    _dopoContagocce = tool;
    selectTool(EditorTool.picker);
  }

  Future<void> pickAt(Offset d) async {
    final c = await doc.colorAt(d);
    if (c == null || _disposed) return;
    setColor(c);
    final prima = _dopoContagocce;
    if (prima != null) {
      _dopoContagocce = null;
      selectTool(prima);
    }
    notifyListeners();
  }

  /// Aggiunge il colore attuale alla tavolozza «I miei colori» (la crea se manca).
  bool aggiungiAllaTavolozza() {
    final st = app.settings;
    var p = st.palettes.where((p) => p.name == 'I miei colori').firstOrNull;
    if (p == null) {
      p = UserPalette('I miei colori', []);
      st.palettes.add(p);
    }
    final v = color.toARGB32();
    if (p.colors.contains(v)) return false;
    p.colors.add(v);
    st.save();
    notifyListeners();
    return true;
  }

  // --- Selezione e trasforma

  SelectShape selectShape = SelectShape.rettangolo;
  FloatingSelection? floating;
  List<Offset>? selPath; // selezione in corso
  _Drag? _drag;
  bool lifting = false;

  void setSelectShape(SelectShape s) {
    selectShape = s;
    notifyListeners();
  }

  Path _pathOf(List<Offset> pts) {
    if (selectShape == SelectShape.rettangolo && pts.length >= 2) {
      return Path()..addRect(Rect.fromPoints(pts.first, pts.last));
    }
    return Path()..addPolygon(pts, true);
  }

  Path? get selectionPreview => selPath == null || selPath!.length < 2 ? null : _pathOf(selPath!);

  /// Distanza (nel disegno) per toccare le maniglie.
  double get handleRadius => 18 / scale;
  double get rotationGap => 36 / scale;

  void _selectBegin(Offset d) {
    final f = floating;
    if (f != null) {
      if ((d - f.rotationHandle(rotationGap)).distance < handleRadius) {
        _drag = _Drag.rotate(d, f.angle, math.atan2(d.dy - f.center.dy, d.dx - f.center.dx));
        return;
      }
      for (final c in f.corners) {
        if ((d - c).distance < handleRadius) {
          _drag = _Drag.scale(d, f.scale, (d - f.center).distance);
          return;
        }
      }
      if (f.src.contains(f.toSource(d))) {
        _drag = _Drag.move(d, f.move);
        return;
      }
      commitSelection();
    }
    selPath = [d];
    repaint.ping();
  }

  void _selectMove(Offset d) {
    final f = floating, g = _drag;
    if (f != null && g != null) {
      switch (g.kind) {
        case 0:
          f.move = g.move + (d - g.start);
        case 1:
          final dist = (d - f.center).distance;
          f.scale = (g.value * dist / math.max(1, g.ref)).clamp(0.05, 20.0);
        case 2:
          var a = g.value + math.atan2(d.dy - f.center.dy, d.dx - f.center.dx) - g.ref;
          if (vincolo()) a = (a / (math.pi / 12)).round() * (math.pi / 12);
          f.angle = a;
      }
      repaint.ping();
      return;
    }
    final p = selPath;
    if (p == null) return;
    if (selectShape == SelectShape.rettangolo) {
      if (p.length < 2) {
        p.add(d);
      } else {
        p[1] = d;
      }
    } else if ((d - p.last).distance > 2 / scale) {
      p.add(d);
    }
    repaint.ping();
  }

  Future<void> _selectEnd() async {
    if (_drag != null) {
      _drag = null;
      notifyListeners();
      return;
    }
    final p = selPath;
    selPath = null;
    if (p == null || p.length < 2) {
      repaint.ping();
      return;
    }
    final path = _pathOf(p);
    final b = path.getBounds();
    if (b.width < 4 || b.height < 4) {
      repaint.ping();
      return;
    }
    lifting = true;
    await doc.idle();
    final f = await FloatingSelection.lift(doc.layers[doc.active].image, path);
    lifting = false;
    if (_disposed) {
      f?.dispose();
      return;
    }
    floating = f;
    repaint.ping();
    notifyListeners();
  }

  /// Inserisce un'immagine (testo, firma) come selezione da posizionare.
  void insertFloating(ui.Image img, {Offset? at}) {
    commitSelection();
    final c = at ?? doc.rect.center;
    final r = Rect.fromCenter(center: c, width: img.width.toDouble(), height: img.height.toDouble());
    floating = FloatingSelection(img, r, Path()..addRect(r), copy: true);
    if (tool != EditorTool.select) selectTool(EditorTool.select);
    repaint.ping();
    notifyListeners();
  }

  /// Fonde la selezione nel livello (operazione annullabile).
  void commitSelection() {
    final f = floating;
    if (f == null) return;
    floating = null;
    _drag = null;
    if (f.isNoop) {
      f.dispose();
    } else {
      _commit(f, app.textures, _afterCommit);
    }
    repaint.ping();
    notifyListeners();
  }

  void cancelSelection() {
    floating?.dispose();
    floating = null;
    selPath = null;
    _drag = null;
    repaint.ping();
    notifyListeners();
  }

  /// Lascia l'originale al suo posto e lavora su una copia.
  Future<void> duplicateSelection() async {
    final f = floating;
    if (f == null) return;
    final path = f.path.transform(f.matrix);
    commitSelection();
    await doc.idle();
    final c = await FloatingSelection.lift(doc.layers[doc.active].image, path, copy: true);
    if (_disposed) {
      c?.dispose();
      return;
    }
    c?.move = Offset(24 / scale, 24 / scale);
    floating = c;
    repaint.ping();
    notifyListeners();
  }

  void flipSelection({bool vertical = false}) {
    final f = floating;
    if (f == null) return;
    if (vertical) {
      f.flipY = !f.flipY;
    } else {
      f.flipX = !f.flipX;
    }
    repaint.ping();
  }

  void rotateSelection90() {
    final f = floating;
    if (f == null) return;
    f.angle += math.pi / 2;
    repaint.ping();
  }

  void deleteSelection() {
    final f = floating;
    if (f == null) return;
    floating = null;
    final path = f.path;
    final wasCopy = f.copy;
    f.dispose();
    if (!wasCopy) _commit(ErasePathOp(path), app.textures, _afterCommit);
    repaint.ping();
    notifyListeners();
  }

  // --- Righello e forme

  ShapeKind shape = ShapeKind.libera;
  Offset? _shapeStart;
  double _shapeP = 1;

  /// Vincolo (Maiusc): angoli a 15°, cerchi e quadrati perfetti.
  bool Function() vincolo = () => HardwareKeyboard.instance.isShiftPressed;

  // --- Timbri
  String timbroId = 'stella';
  Offset? _timbroStart;
  StampOp? anteprimaTimbro;

  void setTimbro(String id) {
    timbroId = id;
    shape = ShapeKind.timbro;
    if (tool != EditorTool.brush) selectTool(EditorTool.brush);
    notifyListeners();
  }

  double get _raggioTimbro => math.max(size * 3, math.min(doc.width, doc.height) * 0.04);

  void _timbroMove(Offset d) {
    final a = _timbroStart!;
    final v = d - a;
    final drag = v.distance * scale > 10;
    anteprimaTimbro = StampOp(timbroId, a, drag ? v.distance : _raggioTimbro, drag ? math.atan2(v.dy, v.dx) + math.pi / 2 : 0,
        color, opacityOf(brush));
    repaint.ping();
  }

  void setShape(ShapeKind k) {
    shape = k;
    notifyListeners();
  }

  Stroke _freshLike(Stroke s) => Stroke(brush: s.brush, color: s.color, size: s.size, opacity: s.opacity, seed: s.seed)
    ..pattern = s.pattern
    ..clip = s.clip
    ..clipFuture = s.clipFuture
    ..clipPending = s.clipPending;

  void _shapeMove(Offset d) {
    final s = current, a = _shapeStart;
    if (s == null || a == null) return;
    final n = _freshLike(s);
    // la zona guidata arriva dopo: aggiorna anche il tratto nuovo
    s.clipFuture?.then((r) {
      n.clip = r;
      n.clipPending = false;
    });
    for (final o in shapePoints(shape, a, d, vincola: vincolo())) {
      n.add(StrokePoint(o.dx, o.dy, _shapeP));
    }
    s.disposeCache();
    current = n;
    repaint.ping();
  }

  // --- Simmetria

  SymmetryMode symmetry = SymmetryMode.nessuna;
  int spicchi = 8;
  bool specchio = false;

  /// La simmetria vale per i tratti liberi (non in modalità guidata né con lo spirografo).
  bool get symmetryActive => symmetry != SymmetryMode.nessuna && !guided;

  List<Float64List> get symTransforms =>
      symmetryTransforms(symmetry, doc.rect.center, spicchi: spicchi, specchio: specchio);

  void setSymmetry(SymmetryMode m, {int? spicchi, bool? specchio}) {
    symmetry = m;
    if (spicchi != null) this.spicchi = spicchi;
    if (specchio != null) this.specchio = specchio;
    repaint.ping();
    notifyListeners();
  }

  PaintOp _sym(PaintOp op) => symmetryActive ? SymmetricOp(op, symTransforms) : op;

  // --- Livelli

  bool layersOpen = false;

  void toggleLayers() {
    layersOpen = !layersOpen;
    notifyListeners();
  }

  /// Esegue un'operazione sui livelli e aggiorna il disegno.
  Future<void> layerAction(Future<void> Function(CanvasDocument d) f) async {
    commitSelection();
    stopSpiroAnim();
    current = null;
    await f(doc);
    _afterCommit();
  }

  void selectLayer(int i) {
    commitSelection();
    doc.selectLayer(i);
    notifyListeners();
  }

  void setLayerOpacityLive(int i, double o) {
    doc.setLayerOpacityLive(i, o);
    repaint.ping();
    notifyListeners();
  }

  void _afterCommit() {
    if (_disposed) return;
    final d = doc;
    d.timelapse.capture(() => timelapseFrame((m) => d.compositeImage(maxSide: m)));
    repaint.ping();
    notifyListeners();
    _scheduleSave();
    if (guided && !doc.hasLineRegions) _warmUpRegions();
  }

  Future<void> undo() async {
    if (floating != null) {
      cancelSelection();
      return;
    }
    stopSpiroAnim();
    current = null;
    await doc.undo();
    _afterCommit();
  }

  /// Toglie tutto il colore da tutti i livelli (foglio bianco nel disegno libero).
  Future<void> ripristina() async {
    stopSpiroAnim();
    current = null;
    await doc.ripristina();
    _afterCommit();
    repaint.ping();
  }

  Future<void> redo() async {
    await doc.redo();
    _afterCommit();
  }

  void clearAll() {
    stopSpiroAnim();
    _commit(ClearOp(), app.textures, _afterCommit);
    repaint.ping();
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 3), () {
      save();
    });
  }

  Future<void> save() async {
    _saveTimer?.cancel();
    await app.store.save(doc);
  }

  // -------------------------------------------------------------------------
  // Spirografo

  Stroke _newSpiroStroke() {
    final b = effective(brush.eraser ? brushById('gel') : brush);
    return Stroke(
      brush: b,
      color: color,
      size: sizeOf(b),
      opacity: opacityOf(b),
      seed: _rnd.nextInt(1 << 30),
    );
  }

  void _addSpiroPoint() {
    final p = spiro.penAt(spiro.s);
    current?.add(StrokePoint(p.dx, p.dy, 1));
  }

  /// Indice del foro della ruota sotto il punto (o -1).
  int spiroHoleAt(Offset d) {
    final w = spiro.wheelAt(spiro.s);
    final tol = math.max(spiro.pitch * 0.45, 16 / scale);
    var best = -1;
    var bestD = tol;
    for (var i = 0; i < spiro.holes.length; i++) {
      final dist = (spiro.holePosition(i, spiro.s, w) - d).distance;
      if (dist <= bestD) {
        best = i;
        bestD = dist;
      }
    }
    return best;
  }

  void _spiroBegin(Offset d) {
    stopSpiroAnim();
    _spiroWheelDrag = false;
    // un tocco breve su un foro lo sceglie (deciso al rilascio)
    _spiroHoleCandidate = spiroGuideVisible ? spiroHoleAt(d) : -1;
    _spiroLastAngle = math.atan2(d.dy - spiro.center.dy, d.dx - spiro.center.dx);
    if (!spiroLocked) {
      final w = spiro.wheelAt(spiro.s);
      if ((d - w.center).distance <= spiro.r * spiro.pitch) {
        _spiroWheelDrag = true; // fa scorrere la ruota senza disegnare
      } else {
        _spiroLastAngle = null;
        _spiroDragStart = d;
        _spiroCenterStart = spiro.center;
      }
      return;
    }
    current = _newSpiroStroke();
    _addSpiroPoint();
    repaint.ping();
  }

  void _spiroMove(Offset d) {
    final st = _spiroDragStart, cs = _spiroCenterStart;
    if (st != null && cs != null) {
      spiro.center = cs + (d - st);
      repaint.ping();
      return;
    }
    final last = _spiroLastAngle;
    if (last == null) return;
    final a = math.atan2(d.dy - spiro.center.dy, d.dx - spiro.center.dx);
    var da = a - last;
    while (da > math.pi) {
      da -= 2 * math.pi;
    }
    while (da < -math.pi) {
      da += 2 * math.pi;
    }
    _spiroLastAngle = a;
    final ds = da / (2 * math.pi) * spiro.track.length;
    if (_spiroWheelDrag) {
      spiro.s += ds;
      repaint.ping();
    } else {
      _spiroAdvance(ds);
    }
  }

  void _spiroAdvance(double ds) {
    if (ds == 0) return;
    final step = spiro.step;
    final n = (ds.abs() / step).ceil().clamp(1, 400000);
    final inc = ds / n;
    for (var i = 0; i < n; i++) {
      spiro.s += inc;
      _addSpiroPoint();
    }
    final cur = current;
    if (cur != null) _maybeCache(cur);
    repaint.ping();
  }

  void _spiroEnd({bool tap = false}) {
    if (tap && _spiroHoleCandidate >= 0) {
      spiro.hole = _spiroHoleCandidate;
      _spiroHoleCandidate = -1;
      _spiroLastAngle = null;
      _spiroDragStart = null;
      _spiroCenterStart = null;
      _spiroWheelDrag = false;
      current = null; // il tocco non disegna
      repaint.ping();
      notifyListeners();
      return;
    }
    _spiroHoleCandidate = -1;
    if (_spiroDragStart != null) {
      _spiroDragStart = null;
      _spiroCenterStart = null;
      notifyListeners();
      return;
    }
    _spiroLastAngle = null;
    if (_spiroWheelDrag) {
      // i denti si incastrano: la ruota si ferma su un dente intero
      _spiroWheelDrag = false;
      spiro.s = spiro.s.roundToDouble();
      repaint.ping();
      notifyListeners();
      return;
    }
    final s = current;
    current = null;
    if (s != null && s.points.length > 1) {
      _registra(s);
      _commit(StrokeOp(s), app.textures, _afterCommit);
    }
    repaint.ping();
  }

  /// Disegna la figura completa con un'animazione.
  void spiroDrawAll({bool instant = false}) {
    stopSpiroAnim();
    current = _newSpiroStroke();
    _addSpiroPoint();
    final total = spiro.closingLength;
    if (instant) {
      _spiroAdvance(total);
      _finishSpiroStroke();
      return;
    }
    var done = 0.0;
    final perTick = total / 150;
    _spiroTimer = Timer.periodic(const Duration(milliseconds: 16), (t) {
      final ds = math.min(perTick, total - done);
      _spiroAdvance(ds);
      done += ds;
      if (done >= total - 1e-9) {
        t.cancel();
        _spiroTimer = null;
        _finishSpiroStroke();
      }
    });
    notifyListeners();
  }

  void _finishSpiroStroke() {
    final s = current;
    current = null;
    if (s != null && s.points.length > 1) {
      _registra(s);
      _commit(StrokeOp(s), app.textures, _afterCommit);
    }
    repaint.ping();
    if (!_disposed) notifyListeners();
  }

  void stopSpiroAnim() {
    final t = _spiroTimer;
    if (t != null) {
      t.cancel();
      _spiroTimer = null;
      _finishSpiroStroke();
    }
  }

  void spiroSkipTeeth(int n) {
    spiro.s += n;
    repaint.ping();
    notifyListeners();
  }

  // ------------------------------------------- ruote e anelli personalizzati

  List<CustomWheel> get customWheels =>
      [for (final j in app.settings.spiroWheels) CustomWheel.fromJson(j)].whereType<CustomWheel>().toList();
  List<CustomRing> get customRings =>
      [for (final j in app.settings.spiroRings) CustomRing.fromJson(j)].whereType<CustomRing>().toList();

  /// Ricostruisce l'elenco dei pezzi tenendo, se esiste ancora, quello in uso.
  void _refreshSpiroPieces() {
    final current = spiro.fixed.name;
    spiro.pieces = spiroPieces(customRings, customWheels);
    final i = spiro.pieces.indexWhere((p) => p.name == current);
    spiro.fixedIndex = i < 0 ? 0 : i;
    if (spiro.wheelName != null && !customWheels.any((w) => w.name == spiro.wheelName)) {
      spiro.wheelName = null;
      spiro.wheelHoles = null;
      spiro.wheelTeeth = 52;
    }
    spiro.ensureValid();
    app.settings.save();
    spiroChanged();
  }

  void addCustomWheel(CustomWheel w) {
    app.settings.spiroWheels.add(w.toJson());
    _refreshSpiroPieces();
  }

  void addCustomRing(CustomRing r) {
    app.settings.spiroRings.add(r.toJson());
    _refreshSpiroPieces();
  }

  void removeCustomWheel(int i) {
    app.settings.spiroWheels.removeAt(i);
    _refreshSpiroPieces();
  }

  void removeCustomRing(int i) {
    app.settings.spiroRings.removeAt(i);
    _refreshSpiroPieces();
  }

  void clearCustomSpiro() {
    app.settings.spiroWheels.clear();
    app.settings.spiroRings.clear();
    _refreshSpiroPieces();
  }

  void useCustomWheel(CustomWheel w) {
    stopSpiroAnim();
    spiro.wheelTeeth = w.teeth;
    spiro.wheelHoles = w.holes;
    spiro.wheelName = w.name;
    spiro.hole = spiro.hole.clamp(0, w.holes - 1);
    spiroChanged();
  }

  void spiroChanged() {
    spiro.ensureValid();
    repaint.ping();
    notifyListeners();
  }

  void spiroCenterOnPage() {
    spiro.center = Offset(doc.width / 2, doc.height / 2);
    repaint.ping();
  }

  void toggleSpiroLock() {
    spiroLocked = !spiroLocked;
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Macchine da disegno

  DrawingMachine get machine => _machines.putIfAbsent(machineKind, () {
        final m = createMachine(machineKind);
        final minSide = math.min(doc.width, doc.height).toDouble();
        m.center = Offset(doc.width / 2, doc.height / 2);
        m.unit = minSide * 0.44 / 120;
        m.page = Rect.fromLTWH(0, 0, doc.width.toDouble(), doc.height.toDouble());
        m.reset();
        m.changed();
        return m;
      });

  bool get machineAnimating => _mTimer != null;

  /// Tratto a mano libera ripetuto dalla macchina (tassellature).
  bool _mRepeat = false;
  bool _mEditing = false;
  bool _mDirect = false;
  bool get machineRepeating => _mRepeat;

  void setMachineTouchMode(int mode) {
    stopMachineAnim();
    machine.touchMode = mode;
    machineLocked = true;
    machineChanged();
  }
  Offset? _mTracerStart;
  DateTime _mNotified = DateTime(2000);

  /// Passa l'operazione al documento annotandola nella ricetta del disegno.
  void _commit(PaintOp op, BrushTextures tex, void Function() onDone) {
    try {
      _annota(op);
    } catch (_) {}
    doc.commit(op, tex, onDone);
  }

  void _annota(PaintOp op) {
    final r = doc.ricetta;
    final col = color.toARGB32();
    String pct(double v) => '${(v * 100).round()}%';
    if (op is ClearOp || op is ErasePathOp) return;
    if (op is AdjustOp) {
      r.annota('regolazione', 'regolazione', 'Regolazione dei colori', 'luminosità, contrasto, tinta', {});
      return;
    }
    if (op is StampOp) {
      r.annota('timbro', 'timbro', 'Timbri', '', {}, colore: col);
      return;
    }
    if (op is FillOp) {
      switch (fillStyle) {
        case FillStyle.pattern:
          final spec = patternSpec;
          final d = PatternLibrary.instance.def(spec.id);
          final orig = PatternLibrary.instance.originale(spec.id);
          r.annota('motivo_${spec.id}_$orig', 'motivo', 'Secchiello con motivo «${d?.name ?? spec.id}»',
              '${orig ? 'colori originali' : 'col colore scelto'} · scala ${pct(spec.scale)}',
              {'motivo': spec.id, 'originale': orig, 'scala': spec.scale},
              colore: orig ? null : col);
        case FillStyle.gradient:
        case FillStyle.linear:
          final lin = fillStyle == FillStyle.linear;
          final tipo = lin ? 'lineare' : sfTipo.name;
          r.annota('sfumatura_$tipo', 'sfumatura', 'Secchiello con sfumatura',
              lin ? 'sfumatura lineare (trascinando)' : 'sfumatura ${sfTipo.name}, centrata dove si tocca',
              {'riempimento': fillStyle.name, 'sfumatura': sfTipo.name}, colore: col);
        default:
          r.annota('secchiello_${fillStyle.name}', 'secchiello', 'Secchiello', 'colore pieno', {'riempimento': fillStyle.name},
              colore: col);
      }
      return;
    }
    if (tool == EditorTool.spiro) {
      final g = spiro;
      r.annota('spiro_${g.wheelTeeth}_${g.hole}', 'spirografo', 'Spirografo',
          'ruota ${g.wheelName ?? '${g.wheelTeeth} denti'} · foro ${g.hole}', {'denti': g.wheelTeeth, 'foro': g.hole},
          colore: col);
      return;
    }
    if (tool == EditorTool.machine) {
      final m = machine;
      r.annota('macchina_${m.kind.name}_${m.presetName}', 'macchina', m.kind.label,
          m.presetName.isEmpty ? 'regolazioni personali' : 'modello «${m.presetName}»', {'macchina': m.kind.name},
          colore: col);
      return;
    }
    final b = brush;
    final sz = size, op_ = opacity;
    if (b.eraser) {
      r.annota('gomma_${b.id}', 'gomma', b.name, 'dimensione ${sz.round()}', {'pennello': b.id, 'dimensione': sz});
      return;
    }
    final conMotivo = brushUsesPattern;
    final mot = conMotivo ? PatternLibrary.instance.def(patternSpec.id)?.name : null;
    r.annota(
        'pennello_${b.id}_${sz.round()}_${(op_ * 100).round()}${conMotivo ? '_${patternSpec.id}' : ''}',
        'pennello',
        b.name,
        'dimensione ${sz.round()} · opacità ${pct(op_)}${mot != null ? ' · con motivo «$mot»' : ''}',
        {'pennello': b.id, 'dimensione': sz, 'opacita': op_, if (conMotivo) 'motivo': patternSpec.id},
        colore: col);
  }

  /// Riprende una voce della ricetta: stesso pennello con le stesse regolazioni, stesso riempimento…
  void riusaVoce(VoceRicetta v) {
    final x = v.dati;
    switch (v.tipo) {
      case 'pennello':
      case 'gomma':
        selectBrush(brushById(x['pennello'] as String));
        if (x['dimensione'] is num) size = (x['dimensione'] as num).toDouble();
        if (x['opacita'] is num) opacity = (x['opacita'] as num).toDouble();
        if (x['motivo'] is String) {
          setPattern(id: x['motivo'] as String);
          setPatternBrush(true);
        }
      case 'motivo':
        selectTool(EditorTool.fill);
        setFillStyle(FillStyle.pattern);
        setPattern(id: x['motivo'] as String, scale: (x['scala'] as num?)?.toDouble());
        if (x['originale'] is bool) setPatternOriginale(x['originale'] as bool);
      case 'sfumatura':
      case 'secchiello':
        selectTool(EditorTool.fill);
        final fs = FillStyle.values.where((f) => f.name == x['riempimento']).firstOrNull;
        if (fs != null) setFillStyle(fs);
        final st = TipoSfumatura.values.where((t) => t.name == x['sfumatura']).firstOrNull;
        if (st != null) sfTipo = st;
      case 'spirografo':
        selectTool(EditorTool.spiro);
      case 'macchina':
        final k = MachineKind.values.where((k) => k.name == x['macchina']).firstOrNull;
        if (k != null) selectMachine(k);
    }
    notifyListeners();
  }

  void selectMachine(MachineKind k) {
    stopMachineAnim();
    stopSpiroAnim();
    commitSelection();
    machineKind = k;
    if (brush.eraser) brush = lastOfCategory[BrushCategory.pens] ?? brushById('gel');
    tool = EditorTool.machine;
    notifyListeners();
    repaint.ping();
  }

  /// Ricorda il tratto (senza la gomma) per poterlo ricopiare con il pantografo.
  void _registra(Stroke s) {
    if (s.brush.eraser || s.points.length < 2) return;
    final pts = <Offset>[];
    Offset? last;
    for (final q in s.points) {
      final o = q.o;
      if (last == null || (o - last).distance >= 1.5) {
        pts.add(o);
        last = o;
      }
    }
    if (pts.length < 2) return;
    tracciati.add(pts);
    _puntiTracciati += pts.length;
    while (_puntiTracciati > 400000 && tracciati.length > 1) {
      _puntiTracciati -= tracciati.removeAt(0).length;
    }
  }

  void _addMachinePoint([double p = 1]) {
    final q = machine.penAt(machine.t);
    current?.add(StrokePoint(q.dx, q.dy, p * machine.pressureAt(machine.t)));
  }

  /// Tratti finiti della figura in corso: si salvano tutti insieme (un solo
  /// passo da annullare) quando si stacca il dito o finisce il disegno.
  /// Intanto si vedono: gli ultimi come tratti, gli altri già fusi in
  /// [machineBatchImage].
  final List<Stroke> machineBatch = [];
  ui.Image? machineBatchImage;
  final List<Stroke> _batchAll = [];

  void _commitMachineStroke() {
    final s = current;
    current = null;
    if (s != null && s.points.length > 1) {
      if (machineKind != MachineKind.pantografo) _registra(s);
      machineBatch.add(s);
      _batchAll.add(s);
      if (s.cache != null || machineBatch.length >= 40) _rasterBatch();
    }
  }

  void _rasterBatch() {
    if (machineBatch.isEmpty) return;
    final w = doc.width, h = doc.height;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()));
    final old = machineBatchImage;
    if (old != null) c.drawImage(old, Offset.zero, Paint());
    for (final s in machineBatch) {
      drawStroke(c, s, app.textures);
      s.disposeCache();
    }
    final pic = rec.endRecording();
    machineBatchImage = pic.toImageSync(w, h);
    pic.dispose();
    old?.dispose();
    machineBatch.clear();
  }

  void _flushMachineBatch() {
    if (_batchAll.isEmpty) return;
    final ops = <PaintOp>[for (final s in _batchAll) StrokeOp(s)];
    _batchAll.clear();
    machineBatch.clear();
    _commit(ops.length == 1 ? ops.first : GroupOp(ops), app.textures, _afterCommit);
    final img = machineBatchImage;
    machineBatchImage = null;
    img?.dispose();
  }

  void _notifySoon() {
    final now = DateTime.now();
    if (now.difference(_mNotified).inMilliseconds > 120) {
      _mNotified = now;
      notifyListeners();
    }
  }

  /// Quante volte si è toccata la macchina (per nascondere il suggerimento).
  int machineTouches = 0;

  void _machineBegin(Offset d, double p) {
    machineTouches++;
    _mWasRunning = _mTimer != null;
    stopMachineAnim();
    final m = machine;
    m.ink = color;
    if (!machineLocked) {
      _mDragStart = d;
      _mCenterStart = m.center;
      _mTracerStart = m is Pantografo ? m.tracer : null;
      return;
    }
    // una maniglia vicina al tocco: la più vicina vince
    final loc = m.toLocal(d);
    final tol = 26 / scale / m.unit;
    MachineHandle? presa;
    var best = tol;
    for (final h in m.handles) {
      final dd = (h.mm - loc).distance;
      if (dd <= best) {
        best = dd;
        presa = h;
      }
    }
    if (presa != null) {
      machineHandleActive = presa.id;
      _mHandleTap = presa.tap;
      _mHandleDown = d;
      if (!presa.tap) m.handleBegin(presa.id);
      repaint.ping();
      notifyListeners();
      return;
    }
    if (m is Pantografo) {
      m.placeTracer(d);
      current = _newSpiroStroke();
      final q = m.penFor(m.tracer);
      current!.add(StrokePoint(q.dx, q.dy, p));
      repaint.ping();
      return;
    }
    if (m.directInput) {
      _mDirect = true;
      m.inputBegin(m.toLocal(d));
      current = _newSpiroStroke();
      final q = m.penAt(0);
      current!.add(StrokePoint(q.dx, q.dy, p));
      repaint.ping();
      return;
    }
    if (m.crankless) {
      _mEditing = m.editBegin(m.toLocal(d), 18 / scale / m.unit);
      repaint.ping();
      notifyListeners();
      return;
    }
    if (m.touchMode > 0) {
      if (m.repeatMode) {
        _mRepeat = true;
        current = _newSpiroStroke();
        current!.add(StrokePoint(d.dx, d.dy, p));
      } else {
        _mEditing = m.editBegin(m.toLocal(d), 18 / scale / m.unit);
        if (_mEditing) notifyListeners();
      }
      repaint.ping();
      return;
    }
    if (!m.turnsByCrank) return;
    if (m.problem != null) {
      notifyListeners();
      return;
    }
    if (m.t >= m.total - 1e-9) m.t = m.total;
    _mPivot = m.map(m.crankCenter);
    _mGiri.clear();
    _mLastAngle = (d - _mPivot).distance < 14 / scale ? null : math.atan2(d.dy - _mPivot.dy, d.dx - _mPivot.dx);
    _mSegment = m.segment(m.t);
    current = _newSpiroStroke();
    _addMachinePoint();
    repaint.ping();
  }

  void _machineMove(Offset d, double p) {
    final m = machine;
    final st = _mDragStart, cs = _mCenterStart;
    if (st != null && cs != null) {
      m.center = cs + (d - st);
      final ts = _mTracerStart;
      if (m is Pantografo && ts != null) m.tracer = ts + (d - st);
      repaint.ping();
      return;
    }
    if (_mRepeat) {
      final cur = current;
      if (cur == null) return;
      cur.add(StrokePoint(d.dx, d.dy, p));
      repaint.ping();
      return;
    }
    if (_mDirect) {
      m.inputMove(m.toLocal(d));
      final q = m.penAt(0);
      final cur = current;
      if (cur != null) {
        cur.add(StrokePoint(q.dx, q.dy, p));
        _maybeCache(cur);
      }
      repaint.ping();
      return;
    }
    if (_mEditing) {
      m.editMove(m.toLocal(d));
      repaint.ping();
      return;
    }
    final hid = machineHandleActive;
    if (hid != null) {
      if ((d - _mHandleDown).distance * scale > 8) _mHandleTap = false;
      if (!m.handles.any((h) => h.id == hid && h.tap)) {
        m.dragHandle(hid, m.toLocal(d));
        _notifySoon();
      }
      repaint.ping();
      return;
    }
    if (m is Pantografo) {
      final cur = current;
      if (cur == null) return;
      m.placeTracer(d);
      final q = m.penFor(m.tracer);
      cur.add(StrokePoint(q.dx, q.dy, p));
      _maybeCache(cur);
      repaint.ping();
      return;
    }
    if (current == null) return;
    // vicino al perno l'angolo non ha senso: si aspetta che il dito si allontani
    if ((d - _mPivot).distance < 14 / scale) {
      _mLastAngle = null;
      return;
    }
    final a = math.atan2(d.dy - _mPivot.dy, d.dx - _mPivot.dx);
    final last = _mLastAngle;
    _mLastAngle = a;
    if (last == null) return;
    var da = a - last;
    while (da > math.pi) {
      da -= 2 * math.pi;
    }
    while (da < -math.pi) {
      da += 2 * math.pi;
    }
    final ora = DateTime.now().millisecondsSinceEpoch;
    _mGiri.add((ora, da));
    _mGiri.removeWhere((e) => ora - e.$1 > 120);
    _machineAdvance(da / (2 * math.pi) * m.crankPerTurn * m.crankSign);
  }

  /// Velocità del dito sulla manovella negli ultimi istanti (radianti al secondo).
  double _velocitaManovella() {
    if (_mGiri.length < 2) return 0;
    final ora = DateTime.now().millisecondsSinceEpoch;
    if (ora - _mGiri.last.$1 > 60) return 0;
    final span = math.max(16, ora - _mGiri.first.$1);
    final tot = _mGiri.fold<double>(0, (a, e) => a + e.$2);
    return tot / span * 1000;
  }

  /// Lasciata la manovella con slancio, il volano la fa girare ancora un po'.
  bool _volano() {
    final m = machine;
    if (!m.showCrank) return false;
    var w = _velocitaManovella();
    _mGiri.clear();
    if (w.abs() < 2.5 || current == null) return false;
    w = w.clamp(-25.0, 25.0).toDouble();
    var prima = DateTime.now().microsecondsSinceEpoch;
    m.inMoto = true;
    _mTimer = Timer.periodic(const Duration(milliseconds: 16), (tm) {
      final ora = DateTime.now().microsecondsSinceEpoch;
      final dt = ((ora - prima) / 1e6).clamp(0.0, 0.05).toDouble();
      prima = ora;
      _machineAdvance(w * dt / (2 * math.pi) * machine.crankPerTurn * machine.crankSign);
      w *= math.exp(-2.2 * dt);
      final fine = machine.t >= machine.total - 1e-9 || machine.t <= 1e-9;
      if (w.abs() < 0.35 || fine) {
        tm.cancel();
        _mTimer = null;
        _finishMachine();
      }
    });
    return true;
  }

  /// Il pennino dell'armonografo: si abbassa e si parte, oppure si alza.
  void machinePenToggle() {
    if (_mTimer != null) {
      stopMachineAnim();
      return;
    }
    final m = machine;
    if (m.t >= m.total - 1e-6) m.t = 0;
    machineDrawAll();
  }

  bool get machineRunning => _mTimer != null;

  /// Fa avanzare (o tornare indietro) il movimento, disegnando con la penna.
  /// Quando la macchina passa a un'altra passata la penna si alza.
  void _machineAdvance(double dt) {
    final m = machine;
    var remaining = dt;
    var guard = 0;
    final tot = m.total;
    while (remaining.abs() > 1e-12 && guard++ < 3000000) {
      final before = m.t;
      final step = math.min(m.stepAt(m.t), remaining.abs());
      final nt = (m.t + step * remaining.sign).clamp(0.0, tot).toDouble();
      if (nt == m.t) break;
      final seg = m.segment(nt);
      if (seg != _mSegment) {
        final forward = remaining > 0;
        final boundary = (forward ? seg : _mSegment).toDouble();
        m.t = forward ? boundary - 1e-9 : boundary;
        _addMachinePoint();
        _commitMachineStroke();
        m.t = forward ? boundary : boundary - 1e-9;
        _mSegment = m.segment(m.t);
        current = _newSpiroStroke();
        _addMachinePoint();
      } else {
        m.t = nt;
        _addMachinePoint();
      }
      remaining -= m.t - before;
      if ((m.t >= tot && remaining > 0) || (m.t <= 0 && remaining < 0)) break;
    }
    final cur = current;
    if (cur != null) _maybeCache(cur);
    repaint.ping();
    _notifySoon();
  }

  void _machineEnd() {
    if (_mDragStart != null) {
      _mDragStart = null;
      _mCenterStart = null;
      _mTracerStart = null;
      notifyListeners();
      return;
    }
    if (_mRepeat) {
      _mRepeat = false;
      final s = current;
      current = null;
      if (s != null && s.points.isNotEmpty) {
        _registra(s);
        _commit(SymmetricOp(StrokeOp(s), machine.repeatTransforms()), app.textures, _afterCommit);
      }
      repaint.ping();
      notifyListeners();
      return;
    }
    if (_mEditing) {
      _mEditing = false;
      machine.editEnd();
      repaint.ping();
      notifyListeners();
      return;
    }
    if (_mDirect) {
      _mDirect = false;
      final s = current;
      current = null;
      if (s != null && s.points.length > 1) {
        _registra(s);
        _commit(StrokeOp(s), app.textures, _afterCommit);
      }
      repaint.ping();
      notifyListeners();
      return;
    }
    final hid = machineHandleActive;
    if (hid != null) {
      machineHandleActive = null;
      if (_mHandleTap && !_mWasRunning) machinePenToggle();
      repaint.ping();
      notifyListeners();
      return;
    }
    _mLastAngle = null;
    if (_volano()) {
      notifyListeners();
      return;
    }
    _commitMachineStroke();
    _flushMachineBatch();
    repaint.ping();
    notifyListeners();
  }

  /// Disegna la figura completa (o ricopia i tratti, con il pantografo).
  void machineDrawAll({bool instant = false}) {
    stopMachineAnim();
    final m = machine;
    if (m.painter) {
      machineApplyPaint();
      return;
    }
    if (m is Pantografo) {
      _pantografoRicopia(m, instant: instant);
      return;
    }
    if (m.problem != null) {
      notifyListeners();
      return;
    }
    if (m.t >= m.total - 1e-6) m.t = 0;
    _mSegment = m.segment(m.t);
    current = _newSpiroStroke();
    _addMachinePoint();
    final total = m.total - m.t;
    if (instant) {
      _machineAdvance(total);
      _finishMachine();
      return;
    }
    m.inMoto = true;
    final ticks = (m.total / m.crankPerTurn * 24).clamp(120, 600).toDouble();
    final perTick = m.total / ticks;
    var done = 0.0;
    _mTimer = Timer.periodic(const Duration(milliseconds: 16), (tm) {
      final ds = math.min(perTick, total - done);
      _machineAdvance(ds);
      done += ds;
      if (done >= total - 1e-9 || machine.t >= machine.total) {
        tm.cancel();
        _mTimer = null;
        _finishMachine();
      }
    });
    notifyListeners();
  }

  void _pantografoRicopia(Pantografo m, {bool instant = false}) {
    final src = [for (final t in tracciati) List<Offset>.of(t)];
    if (src.isEmpty) return;
    var i = 0, j = 0;
    final keep = m.tracer;
    void avanza(int budget) {
      while (budget > 0 && i < src.length) {
        final path = src[i];
        if (j == 0) {
          _commitMachineStroke();
          current = _newSpiroStroke();
        }
        m.tracer = path[j];
        final q = m.penFor(path[j]);
        current!.add(StrokePoint(q.dx, q.dy, 1));
        j++;
        budget--;
        if (j >= path.length) {
          _commitMachineStroke();
          i++;
          j = 0;
        }
      }
      final c = current;
      if (c != null) _maybeCache(c);
      repaint.ping();
    }

    final totalPts = src.fold<int>(0, (a, b) => a + b.length);
    if (instant) {
      avanza(totalPts);
      m.tracer = keep;
      _finishMachine();
      return;
    }
    final perTick = math.max(20, totalPts ~/ 240);
    _mTimer = Timer.periodic(const Duration(milliseconds: 16), (tm) {
      avanza(perTick);
      if (i >= src.length) {
        tm.cancel();
        _mTimer = null;
        m.tracer = keep;
        _finishMachine();
      }
    });
    notifyListeners();
  }

  void _finishMachine() {
    machine.inMoto = false;
    _commitMachineStroke();
    _flushMachineBatch();
    repaint.ping();
    if (!_disposed) notifyListeners();
  }

  void stopMachineAnim() {
    final t = _mTimer;
    if (t != null) {
      t.cancel();
      _mTimer = null;
      _finishMachine();
    }
  }

  /// Sposta il movimento senza disegnare (un ventiquattresimo di giro).
  void machineSkip(int dir) {
    final m = machine;
    m.t = (m.t + dir * m.crankPerTurn / 24).clamp(0.0, m.total).toDouble();
    repaint.ping();
    notifyListeners();
  }

  /// Tecniche pittoriche: la pittura passa dalla vasca (o dal disco) al foglio.
  void machineApplyPaint() {
    final m = machine;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    m.paintResult(c);
    _commit(PictureOp(rec.endRecording()), app.textures, _afterCommit);
    m.reset();
    repaint.ping();
    notifyListeners();
  }

  void machineRestart() {
    stopMachineAnim();
    machine.reset();
    repaint.ping();
    notifyListeners();
  }

  void machineChanged() {
    repaint.ping();
    notifyListeners();
  }

  void machineAction(MachineAction a) {
    stopMachineAnim();
    a.run();
    machineChanged();
  }

  void setMachineParam(String key, double value) {
    stopMachineAnim();
    machine.set(key, value);
    machineChanged();
  }

  void machineCenterOnPage() {
    final m = machine;
    final delta = Offset(doc.width / 2, doc.height / 2) - m.center;
    m.center += delta;
    if (m is Pantografo) m.tracer += delta;
    repaint.ping();
  }

  void toggleMachineLock() {
    machineLocked = !machineLocked;
    notifyListeners();
  }

  void toggleMachinePanel() {
    machinePanelOpen = !machinePanelOpen;
    notifyListeners();
  }

  List<MachinePreset> savedMachinePresets([MachineKind? k]) => [
        for (final j in app.settings.machinePresets[(k ?? machineKind).name] ?? const <Map<String, dynamic>>[])
          MachinePreset.fromJson(j)
      ].whereType<MachinePreset>().toList();

  void applyMachinePreset(MachinePreset p) {
    stopMachineAnim();
    machine.apply(p);
    machineChanged();
  }

  void saveMachinePreset(String name) {
    final list = app.settings.machinePresets.putIfAbsent(machineKind.name, () => <Map<String, dynamic>>[]);
    list.removeWhere((e) => e['name'] == name);
    list.add(MachinePreset(name, Map<String, double>.of(machine.v), custom: true).toJson());
    machine.presetName = name;
    app.settings.save();
    notifyListeners();
  }

  void deleteMachinePreset(String name) {
    app.settings.machinePresets[machineKind.name]?.removeWhere((e) => e['name'] == name);
    app.settings.save();
    notifyListeners();
  }

  bool get penOnly {
    final m = app.settings.penMode;
    return m == PenMode.penOnly || (m == PenMode.auto && stylusSeen);
  }

  @override
  void dispose() {
    _animTimer?.cancel();
    _disposed = true;
    floating?.dispose();
    floating = null;
    ref.removeListener(_refChanged);
    ref.dispose();
    _saveTimer?.cancel();
    _spiroTimer?.cancel();
    _mTimer?.cancel();
    if (_settingsTimer?.isActive ?? false) {
      _settingsTimer?.cancel();
      app.settings.save();
    }
    repaint.dispose();
    interacting.dispose();
    super.dispose();
  }
}

class _Drag {
  final int kind; // 0 sposta, 1 scala, 2 ruota
  final Offset start;
  final Offset move;
  final double value, ref;
  _Drag.move(this.start, this.move)
      : kind = 0,
        value = 0,
        ref = 0;
  _Drag.scale(this.start, this.value, this.ref)
      : kind = 1,
        move = Offset.zero;
  _Drag.rotate(this.start, this.value, this.ref)
      : kind = 2,
        move = Offset.zero;
}
