import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

import 'fill.dart';
import 'paper.dart';
import 'stroke.dart';
import 'textures.dart';
import 'guides.dart';
import 'ricetta.dart';
import 'timelapse.dart';
import 'util.dart';

enum LinePlacement { above, below }

/// Modo di fusione di un livello con quelli sotto.
enum LayerBlend {
  normale('Normale', BlendMode.srcOver),
  moltiplica('Moltiplica', BlendMode.multiply),
  schiarisci('Schiarisci', BlendMode.screen),
  sovrapponi('Sovrapponi', BlendMode.overlay),
  colore('Colore', BlendMode.color);

  final String label;
  final BlendMode mode;
  const LayerBlend(this.label, this.mode);
}

/// Un livello di colore: immagine trasparente con nome, visibilità, opacità e fusione.
class PaintLayer {
  final String id;
  String name;
  ui.Image image;
  bool visible;
  double opacity;
  LayerBlend blend;
  PaintLayer({
    required this.id,
    required this.name,
    required this.image,
    this.visible = true,
    this.opacity = 1,
    this.blend = LayerBlend.normale,
  });

  PaintLayer copy() =>
      PaintLayer(id: id, name: name, image: image, visible: visible, opacity: opacity, blend: blend);

  Paint get drawPaint => Paint()
    ..color = Color.fromRGBO(0, 0, 0, opacity)
    ..blendMode = blend.mode;

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'visible': visible, 'opacity': opacity, 'blend': blend.name};
}

class _Snap {
  final List<PaintLayer> layers;
  final int active;
  final List<ZonaRiempita> zone;
  _Snap(this.layers, this.active, this.zone);
}

/// Un disegno aperto: carta, livello colore, disegno al tratto importato.
class CanvasDocument {
  /// Registrazione del disegno per «Rivedi il disegno».
  final Timelapse timelapse = Timelapse();

  /// Strumenti, pennelli e colori usati (per «Come l'ho fatto»).
  final Ricetta ricetta = Ricetta();

  /// Guide sul foglio (griglia, prospettiva).
  Guide guide = Guide();

  /// Tema della sfida del giorno (per i disegni nati da una sfida).
  String challenge = '';

  /// Può cambiare se, salvando, si scopre che un altro dispositivo ha modificato
  /// lo stesso disegno: allora le modifiche diventano una copia in conflitto.
  String id;
  String name;
  final int width, height;
  PaperType paper;

  /// Revisione del disegno sul disco quando è stato aperto o salvato l'ultima volta.
  String rev = '';

  /// Livelli del colore, dal basso verso l'alto (trasparenti dove non si è dipinto).
  List<PaintLayer> layers;

  /// Livello su cui si dipinge.
  int active;

  /// Immagine del livello attivo.
  ui.Image get paint => layers[active].image;
  set paint(ui.Image v) => layers[active].image = v;

  static const int maxLayers = 10;

  /// Animazione: ogni livello è un fotogramma; si vede uno alla volta, con la «carta velina».
  bool animazione = false;
  int fps = 8;
  int cipolla = 1; // fotogrammi vicini mostrati in trasparenza (0 = nessuno)
  static const int maxFotogrammi = 36;

  int get limiteLivelli => animazione ? maxFotogrammi : maxLayers;

  /// Immagine di ciascun livello all'ultimo salvataggio (per non riscrivere quelli invariati).
  final Map<String, ui.Image> savedImages = {};

  /// Disegno da colorare / immagine importata (opaca, su bianco).
  ui.Image? lines;
  LinePlacement linePlacement;
  bool linesVisible = true;

  ui.Image? paperImage;

  final List<_Snap> _undo = [];
  final List<_Snap> _redo = [];
  /// Passi di annullamento: limitati da un budget di memoria (~400 MB).
  int get maxUndo => (400 * 1024 * 1024 ~/ (width * height * 4)).clamp(6, 30).toInt();

  /// Operazioni in attesa di essere fuse nel livello colore.
  final List<PaintOp> pending = [];
  Future<void> _chain = Future<void>.value();

  int revision = 0;
  bool dirty = false;
  bool linesDirty = false;

  CanvasDocument({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.paper,
    required ui.Image paint,
    List<PaintLayer>? layers,
    this.active = 0,
    this.lines,
    this.linePlacement = LinePlacement.above,
  }) : layers = layers ?? [PaintLayer(id: 'l1', name: 'Livello 1', image: paint)] {
    active = active.clamp(0, this.layers.length - 1);
  }

  static String newId() => DateTime.now().microsecondsSinceEpoch.toString();

  static Future<CanvasDocument> create({
    required String name,
    required int width,
    required int height,
    required PaperType paper,
    required BrushTextures textures,
    ui.Image? lines,
    LinePlacement placement = LinePlacement.above,
    ui.Image? paint,
  }) async {
    final blank = paint ?? await renderImage(width, height, (_) {});
    final d = CanvasDocument(
      id: newId(),
      name: name,
      width: width,
      height: height,
      paper: paper,
      paint: blank,
      lines: lines,
      linePlacement: placement,
    );
    d.dirty = true;
    d.linesDirty = lines != null;
    await d.rebuildPaper(textures);
    return d;
  }

  Rect get rect => Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Future<void> rebuildPaper(BrushTextures tex) async {
    final old = paperImage;
    paperImage = await renderImage(width, height, (c) => paintPaper(c, rect, paper, tex));
    old?.dispose();
  }

  Future<void> setPaper(PaperType p, BrushTextures tex) async {
    paper = p;
    dirty = true;
    await rebuildPaper(tex);
  }

  /// Aggiunge un'operazione: viene mostrata subito e fusa nel livello colore
  /// in sequenza, senza bloccare l'interfaccia.
  Future<void> commit(PaintOp op, BrushTextures tex, void Function() onDone) {
    pending.add(op);
    final layerId = layers[active].id;
    _chain = _chain.then((_) async {
      try {
        await op.ready;
        if (op.isNoop) return;
        final layer = layers.firstWhere((l) => l.id == layerId, orElse: () => layers[active]);
        final base = layer.image;
        final img = await renderImage(width, height, (c) {
          c.drawImage(base, Offset.zero, Paint());
          op.paint(c, tex);
        });
        _pushUndo();
        layer.image = img;
        revision++;
        dirty = true;
      } finally {
        pending.remove(op);
        op.dispose();
        onDone();
      }
    });
    return _chain;
  }

  _Snap _snapshot() => _Snap([for (final l in layers) l.copy()], active, zone);

  void _restore(_Snap s) {
    layers = [for (final l in s.layers) l.copy()];
    active = s.active.clamp(0, layers.length - 1);
    zone = s.zone;
  }

  /// Zone riempite col secchiello «per colore» (con l'annullamento tornano com'erano).
  List<ZonaRiempita> zone = const [];

  /// Ultima zona calcolata per colore: diventa una zona riempita quando il riempimento si fa.
  ZonaRiempita? _ultimaZona;
  Region? _ultimaRegione;

  /// Da chiamare subito prima di eseguire un riempimento con [r].
  void registraZona(Region r) {
    final z = _ultimaZona;
    if (z == null || !identical(r, _ultimaRegione)) return;
    final nuove = [...zone, z];
    while (nuove.length > 40) {
      nuove.removeAt(0);
    }
    zone = nuove;
  }

  /// Salva lo stato attuale per l'annullamento (le immagini sono condivise, non copiate).
  void _pushUndo() {
    _undo.add(_snapshot());
    final dropped = <_Snap>[];
    while (_undo.length > maxUndo) {
      dropped.add(_undo.removeAt(0));
    }
    dropped.addAll(_redo);
    _redo.clear();
    _release(dropped);
  }

  /// Libera le immagini degli stati scartati che non servono più a nessuno.
  void _release(List<_Snap> dropped) {
    if (dropped.isEmpty) return;
    final used = <ui.Image>{
      for (final l in layers) l.image,
      for (final s in [..._undo, ..._redo])
        for (final l in s.layers) l.image,
    };
    final gone = <ui.Image>{
      for (final s in dropped)
        for (final l in s.layers)
          if (!used.contains(l.image)) l.image,
    };
    for (final i in gone) {
      i.dispose();
    }
  }

  Future<void> undo() async {
    await _chain;
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    _restore(_undo.removeLast());
    revision++;
    dirty = true;
  }

  Future<void> redo() async {
    await _chain;
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _restore(_redo.removeLast());
    revision++;
    dirty = true;
  }

  // -------------------------------------------------------------------------
  // Livelli

  /// Esegue un cambiamento dei livelli in coda alle pitture, con annullamento.
  Future<void> _layerOp(FutureOr<void> Function() f, {bool undoable = true}) {
    _chain = _chain.then((_) async {
      if (undoable) _pushUndo();
      await f();
      revision++;
      dirty = true;
    });
    return _chain;
  }

  String _newLayerId() => 'l${DateTime.now().microsecondsSinceEpoch}';

  String _nextName() {
    final base = animazione ? 'Fotogramma' : 'Livello';
    var n = layers.length + 1;
    while (layers.any((l) => l.name == '$base $n')) {
      n++;
    }
    return '$base $n';
  }

  /// Riporta il disegno com'era all'inizio: un solo livello vuoto, senza zone riempite.
  /// Il disegno al tratto e la carta restano. Si può annullare.
  Future<void> ripristina() => _layerOp(() async {
        final img = await renderImage(width, height, (_) {});
        layers = [PaintLayer(id: _newLayerId(), name: animazione ? 'Fotogramma 1' : 'Livello 1', image: img)];
        active = 0;
        zone = const [];
        _ultimaZona = null;
        _ultimaRegione = null;
      });

  Future<void> addLayer() => _layerOp(() async {
        if (layers.length >= limiteLivelli) return;
        final img = await renderImage(width, height, (_) {});
        layers.insert(active + 1, PaintLayer(id: _newLayerId(), name: _nextName(), image: img));
        active++;
      });

  /// Nuovo livello con un'immagine, adattata e centrata nel foglio (per esempio trascinata da fuori).
  Future<void> addImageLayer(ui.Image src, String nome) => _layerOp(() async {
        if (layers.length >= limiteLivelli) return;
        final s = math.min(width / src.width, height / src.height);
        final w = src.width * s, h = src.height * s;
        final dst = Rect.fromLTWH((width - w) / 2, (height - h) / 2, w, h);
        final img = await renderImage(width, height, (c) {
          c.drawImageRect(src, Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()), dst,
              Paint()..filterQuality = FilterQuality.high);
        });
        final n = nome.trim().isEmpty ? _nextName() : nome.trim();
        layers.insert(active + 1, PaintLayer(id: _newLayerId(), name: n.length > 40 ? n.substring(0, 40) : n, image: img));
        active++;
      });

  Future<void> duplicateLayer(int i) => _layerOp(() {
        if (layers.length >= limiteLivelli) return;
        final src = layers[i];
        layers.insert(
            i + 1,
            PaintLayer(
                id: _newLayerId(),
                name: '${src.name} (copia)',
                image: src.image.clone(),
                visible: src.visible,
                opacity: src.opacity,
                blend: src.blend));
        active = i + 1;
      });

  Future<void> deleteLayer(int i) => _layerOp(() {
        if (layers.length <= 1) return;
        layers.removeAt(i);
        if (active >= layers.length) active = layers.length - 1;
        if (active > i) active--;
      });

  /// Sposta un livello di una posizione (+1 = più in alto).
  Future<void> moveLayer(int i, int dir) => _layerOp(() {
        final j = i + dir;
        if (j < 0 || j >= layers.length) return;
        final l = layers.removeAt(i);
        layers.insert(j, l);
        if (active == i) {
          active = j;
        } else if (active == j) {
          active = i;
        }
      });

  /// Fonde un livello con quello sotto, rispettando opacità e fusione.
  Future<void> mergeDown(int i) => _layerOp(() async {
        if (i <= 0) return;
        final top = layers[i], below = layers[i - 1];
        final img = await renderImage(width, height, (c) {
          c.drawImage(below.image, Offset.zero, Paint());
          if (top.visible) c.drawImage(top.image, Offset.zero, top.drawPaint);
        });
        below.image = img;
        layers.removeAt(i);
        active = i - 1;
      });

  Future<void> setLayerVisible(int i, bool v) => _layerOp(() => layers[i].visible = v);
  Future<void> setLayerBlend(int i, LayerBlend b) => _layerOp(() => layers[i].blend = b);
  Future<void> renameLayer(int i, String name) => _layerOp(() => layers[i].name = name);

  /// Opacità: si applica subito; l'annullamento si registra quando si lascia il cursore.
  void setLayerOpacityLive(int i, double o) {
    layers[i].opacity = o;
    revision++;
    dirty = true;
  }

  Future<void> commitLayerOpacity(int i, double from) {
    _chain = _chain.then((_) {
      if (i >= layers.length) return;
      final now = layers[i].opacity;
      layers[i].opacity = from;
      _pushUndo();
      layers[i].opacity = now;
      revision++;
      dirty = true;
    });
    return _chain;
  }

  void selectLayer(int i) {
    active = i.clamp(0, layers.length - 1);
  }

  Future<void> idle() => _chain;

  void setLines(ui.Image? img) {
    lines = img;
    linesDirty = true;
    dirty = true;
    _labelsFuture = null;
    _regionCache.clear();
    _compRev = -1;
  }

  // -------------------------------------------------------------------------
  // Composizione, esportazione, riempimenti

  void drawComposite(Canvas c, {required bool withPaper, bool whiteBase = false, int? fotogramma}) {
    if (whiteBase) {
      c.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    } else if (withPaper && paperImage != null && paper != PaperType.transparent) {
      c.drawImage(paperImage!, Offset.zero, Paint());
    }
    final l = linesVisible ? lines : null;
    if (l != null && linePlacement == LinePlacement.below) {
      c.drawImage(l, Offset.zero, Paint());
    }
    if (animazione) {
      final i = (fotogramma ?? active).clamp(0, layers.length - 1);
      c.drawImage(layers[i].image, Offset.zero, Paint());
    } else {
      for (final layer in layers) {
        if (layer.visible) c.drawImage(layer.image, Offset.zero, layer.drawPaint);
      }
    }
    if (l != null && linePlacement == LinePlacement.above) {
      c.drawImage(l, Offset.zero, Paint()..blendMode = BlendMode.multiply);
    }
  }

  Future<ui.Image> compositeImage({bool withPaper = true, int? maxSide, int? fotogramma}) async {
    await idle();
    var w = width, h = height;
    double s = 1;
    if (maxSide != null && (w > maxSide || h > maxSide)) {
      s = maxSide / (w > h ? w : h);
      w = (w * s).round();
      h = (h * s).round();
    }
    return renderImage(w, h, (c) {
      c.scale(s);
      drawComposite(c, withPaper: withPaper, fotogramma: fotogramma);
    });
  }

  Future<Uint8List> exportPng({bool withPaper = true}) async {
    final img = await compositeImage(withPaper: withPaper);
    final bytes = await encodePng(img);
    img.dispose();
    return bytes;
  }

  Uint8List? _compBytes;
  int _compRev = -1;

  /// Pixel dell'immagine composta su fondo bianco (per secchiello e contagocce).
  Future<Uint8List> compositeBytes() async {
    await idle();
    final cached = _compBytes;
    if (cached != null && _compRev == revision) return cached;
    final rev = revision;
    final img = await renderImage(width, height, (c) => drawComposite(c, withPaper: false, whiteBase: true));
    final bytes = await rawRgba(img);
    img.dispose();
    _compBytes = bytes;
    _compRev = rev;
    return bytes;
  }

  /// Pixel del solo livello attivo su fondo bianco (secchiello «solo il livello attivo»).
  Future<Uint8List> activeLayerBytes() async {
    await idle();
    final layer = layers[active].image;
    final img = await renderImage(width, height, (c) {
      c.drawRect(Rect.fromLTWH(0, 0, width * 1.0, height * 1.0), Paint()..color = const Color(0xFFFFFFFF));
      c.drawImage(layer, Offset.zero, Paint());
    });
    final bytes = await rawRgba(img);
    img.dispose();
    return bytes;
  }

  Future<Color?> colorAt(Offset p) async {
    final x = p.dx.floor(), y = p.dy.floor();
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    final b = await compositeBytes();
    final i = (y * width + x) * 4;
    return Color.fromARGB(255, b[i], b[i + 1], b[i + 2]);
  }

  Future<LabelMap?>? _labelsFuture;
  String _labelsKey = '';

  /// Zone delimitate: dalle linee del disegno importato oppure, se manca,
  /// dai tratti scuri disegnati sul foglio.
  Future<LabelMap?> ensureLabels(int threshold, int gap) {
    final l = hasLineRegions ? lines : null;
    final key = l != null ? 'L-$threshold-$gap' : 'C$revision-$gap';
    final existing = _labelsFuture;
    if (existing != null && _labelsKey == key) return existing;
    _labelsKey = key;
    _regionCache.clear();
    final f = () async {
      final bytes = l != null ? await rawRgba(l) : await compositeBytes();
      final th = l != null ? threshold : 70;
      final LabelMap m = await compute(computeLabels, LabelJob(bytes, width, height, th, gap));
      return m;
    }();
    _labelsFuture = f;
    return f;
  }

  final Map<int, Region> _regionCache = {};
  LabelMap? _regionCacheMap;
  int _regionGrow = 2;

  bool get hasLineRegions => lines != null && linesVisible;

  /// Zona del disegno nel punto [p]. Con un disegno al tratto usa le linee;
  /// altrimenti cerca l'area di colore simile (secchiello classico).
  Future<Region?> regionAt(Offset p,
      {required int threshold,
      required int gap,
      required int tolerance,
      int grow = 2,
      bool byColor = false,
      bool soloLivello = false}) async {
    final x = p.dx.floor(), y = p.dy.floor();
    if (x < 0 || y < 0 || x >= width || y >= height) return null;
    if (!byColor) {
      final m = await ensureLabels(threshold, gap);
      if (m == null) return null;
      final label = m.findNear(x, y, 14);
      if (label <= 0) return null;
      if (grow != _regionGrow) {
        _regionCache.clear();
        _regionGrow = grow;
      }
      final cached = _regionCache.remove(label);
      if (cached != null && identical(_regionCacheMap, m)) {
        _regionCache[label] = cached; // in fondo = usata di recente
        return cached;
      }
      if (!identical(_regionCacheMap, m)) {
        _regionCache.clear();
        _regionCacheMap = m;
      }
      final region = await buildLabelRegion(m, label, gap + grow);
      _regionCache[label] = region;
      while (_regionCache.length > 8) {
        _regionCache.remove(_regionCache.keys.first);
      }
      return region;
    }
    final bytes = soloLivello ? await activeLayerBytes() : await compositeBytes();
    final FloodResult? res =
        await compute(floodByColor, FloodJob(bytes, width, height, x, y, tolerance, soloLivello ? const [] : zone));
    if (res == null) return null;
    final img = await imageFromRgba(res.rgba, res.w, res.h);
    final region = Region(img, Rect.fromLTWH(res.x0.toDouble(), res.y0.toDouble(), res.w.toDouble(), res.h.toDouble()));
    final m = Uint8List(res.w * res.h);
    for (var i = 0; i < m.length; i++) {
      m[i] = res.rgba[i * 4 + 3];
    }
    _ultimaZona = ZonaRiempita(res.x0, res.y0, res.w, res.h, m);
    _ultimaRegione = region;
    return region;
  }

  void disposeAll() {
    final all = <ui.Image>{
      for (final s in [..._undo, ..._redo])
        for (final l in s.layers) l.image,
    }..removeAll(layers.map((l) => l.image));
    for (final i in all) {
      i.dispose();
    }
    _undo.clear();
    _redo.clear();
  }
}
