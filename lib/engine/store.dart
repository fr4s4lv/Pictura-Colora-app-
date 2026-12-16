import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'challenges.dart';
import 'document.dart';
import 'guides.dart';
import 'paper.dart';
import 'textures.dart';
import 'util.dart';

class ArtworkMeta {
  final String id;
  String name;
  final int width, height;
  String paper;
  bool hasLines;
  String linePlacement;
  bool linesVisible;

  /// Guide sul foglio (griglia, prospettiva).
  Map<String, dynamic>? guide;

  /// Animazione (i livelli sono fotogrammi) e fotogrammi al secondo.
  bool animazione;
  int fps;
  DateTime modified;

  /// Giorno di creazione (per il diario).
  DateTime created;

  /// Tema della sfida del giorno, se il disegno è nato da una sfida.
  String challenge;

  /// Cartella della galleria ('' = nessuna).
  String folder;

  /// Livelli (dal basso): id, nome, visibilità, opacità, fusione. Vuoto nei disegni di prima dei livelli.
  List<Map<String, dynamic>> layers;
  int activeLayer;

  ArtworkMeta({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.paper,
    required this.hasLines,
    required this.linePlacement,
    required this.linesVisible,
    this.guide,
    this.animazione = false,
    this.fps = 8,
    required this.modified,
    DateTime? created,
    this.challenge = '',
    this.folder = '',
    this.layers = const [],
    this.activeLayer = 0,
  }) : created = created ?? modified;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'width': width,
        'height': height,
        'paper': paper,
        'hasLines': hasLines,
        'linePlacement': linePlacement,
        'linesVisible': linesVisible,
        if (guide != null) 'guide': guide,
        if (animazione) 'animazione': true,
        if (animazione) 'fps': fps,
        'modified': modified.toIso8601String(),
        'created': created.toIso8601String(),
        if (challenge.isNotEmpty) 'challenge': challenge,
        if (folder.isNotEmpty) 'folder': folder,
        if (layers.isNotEmpty) 'layers': layers,
        if (layers.isNotEmpty) 'activeLayer': activeLayer,
      };

  static ArtworkMeta fromJson(Map<String, dynamic> j) => ArtworkMeta(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? 'Disegno',
        width: (j['width'] as num).toInt(),
        height: (j['height'] as num).toInt(),
        paper: (j['paper'] as String?) ?? 'white',
        hasLines: (j['hasLines'] as bool?) ?? false,
        linePlacement: (j['linePlacement'] as String?) ?? 'above',
        linesVisible: (j['linesVisible'] as bool?) ?? true,
        guide: (j['guide'] as Map?)?.cast<String, dynamic>(),
        animazione: (j['animazione'] as bool?) ?? false,
        fps: (j['fps'] as num?)?.toInt() ?? 8,
        modified: DateTime.tryParse((j['modified'] as String?) ?? '') ?? DateTime.now(),
        created: DateTime.tryParse((j['created'] as String?) ?? '') ??
            DateTime.tryParse((j['modified'] as String?) ?? ''),
        challenge: (j['challenge'] as String?) ?? '',
        folder: (j['folder'] as String?) ?? '',
        layers: [
          for (final l in (j['layers'] as List?) ?? const [])
            if (l is Map) Map<String, dynamic>.from(l),
        ],
        activeLayer: (j['activeLayer'] as num?)?.toInt() ?? 0,
      );
}

/// Archivio delle opere: una cartella per opera con PNG e metadati.
class ArtworkStore extends ChangeNotifier {
  final Directory root;
  final List<ArtworkMeta> items = [];
  Future<void> _saving = Future<void>.value();

  ArtworkStore(this.root);

  /// Cartelle della galleria, anche vuote, nell'ordine in cui sono state create.
  final List<String> folders = [];
  File get _foldersFile => File('${root.path}/cartelle.json');

  Future<void> init() async {
    if (!await root.exists()) await root.create(recursive: true);
    try {
      if (await _foldersFile.exists()) {
        final j = jsonDecode(await _foldersFile.readAsString());
        if (j is List) folders.addAll(j.map((e) => e.toString()));
      }
    } catch (_) {}
    await reload();
  }

  Future<void> _saveFolders() async {
    try {
      await _foldersFile.writeAsString(jsonEncode(folders), flush: true);
    } catch (_) {}
  }

  Future<void> _writeMeta(ArtworkMeta m) =>
      File('${dirOf(m.id).path}/meta.json').writeAsString(jsonEncode(m.toJson()), flush: true);

  Future<void> createFolder(String name) async {
    if (name.isEmpty || folders.contains(name)) return;
    folders.add(name);
    await _saveFolders();
    notifyListeners();
  }

  Future<void> renameFolder(String old, String name) async {
    if (name.isEmpty || old == name || folders.contains(name)) return;
    final i = folders.indexOf(old);
    if (i < 0) return;
    folders[i] = name;
    for (final m in items.where((m) => m.folder == old)) {
      m.folder = name;
      await _writeMeta(m);
    }
    await _saveFolders();
    notifyListeners();
  }

  /// Elimina la cartella: le opere che conteneva tornano fuori, non vengono cancellate.
  Future<void> deleteFolder(String name) async {
    folders.remove(name);
    for (final m in items.where((m) => m.folder == name)) {
      m.folder = '';
      await _writeMeta(m);
    }
    await _saveFolders();
    notifyListeners();
  }

  Future<void> moveToFolder(ArtworkMeta m, String folder) async {
    if (folder.isNotEmpty && !folders.contains(folder)) {
      folders.add(folder);
      await _saveFolders();
    }
    m.folder = folder;
    await _writeMeta(m);
    notifyListeners();
  }

  Future<void> reload() async {
    items.clear();
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final f = File('${e.path}/meta.json');
      if (!await f.exists()) continue;
      try {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final m = ArtworkMeta.fromJson(j);
        items.add(m);
        if (m.folder.isNotEmpty && !folders.contains(m.folder)) folders.add(m.folder);
      } catch (_) {}
    }
    items.sort((a, b) => b.modified.compareTo(a.modified));
    await _caricaGiorni();
    notifyListeners();
  }

  /// Giorni in cui si è disegnato (aaaa-mm-gg), per il diario e i giorni di fila.
  final Set<String> giorni = {};

  Future<void> _caricaGiorni() async {
    giorni.clear();
    final f = File('${root.path}/giorni.json');
    try {
      if (await f.exists()) giorni.addAll(((jsonDecode(await f.readAsString()) as List).cast<String>()));
    } catch (_) {}
    for (final m in items) {
      giorni.add(dayKey(m.created));
      giorni.add(dayKey(m.modified));
    }
  }

  Future<void> _segnaOggi() async {
    if (giorni.add(dayKey(DateTime.now()))) {
      final list = giorni.toList()..sort();
      await File('${root.path}/giorni.json').writeAsString(jsonEncode(list), flush: true);
    }
  }

  Directory dirOf(String id) => Directory('${root.path}/$id');
  File thumbFile(String id) => File('${root.path}/$id/thumb.png');

  Future<void> save(CanvasDocument d) {
    _saving = _saving.then((_) => _save(d)).catchError((Object e) {
      debugPrint('Salvataggio non riuscito: $e');
    });
    return _saving;
  }

  Future<void> _save(CanvasDocument d) async {
    await d.idle();
    final dir = dirOf(d.id);
    if (!await dir.exists()) await dir.create(recursive: true);
    // un file per livello; quelli non cambiati dall'ultimo salvataggio restano come sono
    final ids = <String>{};
    for (final layer in d.layers) {
      ids.add(layer.id);
      final f = File('${dir.path}/layer_${layer.id}.png');
      if (identical(d.savedImages[layer.id], layer.image) && await f.exists()) continue;
      await f.writeAsBytes(await encodePng(layer.image), flush: true);
      d.savedImages[layer.id] = layer.image;
    }
    await for (final e in dir.list()) {
      final name = e.uri.pathSegments.last;
      final m = RegExp(r'^layer_(.+)\.png$').firstMatch(name);
      if ((m != null && !ids.contains(m.group(1))) || name == 'paint.png') {
        try {
          await e.delete();
        } catch (_) {}
      }
    }
    final l = d.lines;
    final linesFile = File('${dir.path}/lines.png');
    if (l != null && (d.linesDirty || !await linesFile.exists())) {
      await linesFile.writeAsBytes(await encodePng(l), flush: true);
      d.linesDirty = false;
    } else if (l == null && await linesFile.exists()) {
      await linesFile.delete();
    }
    if (d.timelapse.dirty) await d.timelapse.save(File('${dir.path}/timelapse.bin'));
    final thumb = await d.compositeImage(maxSide: 420);
    await thumbFile(d.id).writeAsBytes(await encodePng(thumb), flush: true);
    thumb.dispose();
    final prev = items.where((m) => m.id == d.id).firstOrNull;
    final meta = ArtworkMeta(
      id: d.id,
      name: d.name,
      width: d.width,
      height: d.height,
      paper: d.paper.name,
      hasLines: l != null,
      linePlacement: d.linePlacement.name,
      linesVisible: d.linesVisible,
      guide: d.guide.tipo == TipoGuida.nessuna ? null : d.guide.toJson(),
      animazione: d.animazione,
      fps: d.fps,
      modified: DateTime.now(),
      folder: prev?.folder ?? '',
      created: prev?.created ?? DateTime.now(),
      challenge: prev?.challenge ?? d.challenge,
      layers: [for (final l in d.layers) l.toJson()],
      activeLayer: d.active,
    );
    await File('${dir.path}/meta.json').writeAsString(jsonEncode(meta.toJson()), flush: true);
    d.dirty = false;
    await _segnaOggi();
    items.removeWhere((m) => m.id == d.id);
    items.insert(0, meta);
    notifyListeners();
  }

  Future<CanvasDocument> open(ArtworkMeta m, BrushTextures tex) async {
    final dir = dirOf(m.id);
    Future<ui.Image> load(File f) async =>
        await f.exists() ? await decodeImageBytes(await f.readAsBytes()) : await renderImage(m.width, m.height, (_) {});
    List<PaintLayer>? layers;
    if (m.layers.isNotEmpty) {
      layers = [];
      for (final j in m.layers) {
        final id = j['id'] as String;
        layers.add(PaintLayer(
          id: id,
          name: (j['name'] as String?) ?? 'Livello',
          image: await load(File('${dir.path}/layer_$id.png')),
          visible: (j['visible'] as bool?) ?? true,
          opacity: (j['opacity'] as num?)?.toDouble() ?? 1,
          blend: LayerBlend.values.firstWhere((b) => b.name == j['blend'], orElse: () => LayerBlend.normale),
        ));
      }
    }
    final paintImg = layers != null ? layers.first.image : await load(File('${dir.path}/paint.png'));
    ui.Image? lines;
    final lf = File('${dir.path}/lines.png');
    if (m.hasLines && await lf.exists()) {
      lines = await decodeImageBytes(await lf.readAsBytes());
    }
    final d = CanvasDocument(
      id: m.id,
      name: m.name,
      width: m.width,
      height: m.height,
      paper: PaperType.values.firstWhere((p) => p.name == m.paper, orElse: () => PaperType.white),
      paint: paintImg,
      layers: layers,
      active: m.activeLayer,
      lines: lines,
      linePlacement: m.linePlacement == 'below' ? LinePlacement.below : LinePlacement.above,
    );
    d.linesVisible = m.linesVisible;
    d.guide = Guide.fromJson(m.guide);
    d.animazione = m.animazione;
    d.fps = m.fps;
    d.challenge = m.challenge;
    await d.timelapse.load(File('${dir.path}/timelapse.bin'));
    await d.rebuildPaper(tex);
    return d;
  }

  Future<void> delete(String id) async {
    final dir = dirOf(id);
    if (await dir.exists()) await dir.delete(recursive: true);
    items.removeWhere((m) => m.id == id);
    notifyListeners();
  }

  Future<void> rename(ArtworkMeta m, String name) async {
    m.name = name;
    final f = File('${dirOf(m.id).path}/meta.json');
    await f.writeAsString(jsonEncode(m.toJson()), flush: true);
    notifyListeners();
  }

  Future<void> duplicate(ArtworkMeta m) async {
    final id = CanvasDocument.newId();
    final src = dirOf(m.id);
    final dst = dirOf(id);
    await dst.create(recursive: true);
    await for (final e in src.list()) {
      final name = e.uri.pathSegments.last;
      if (e is File && (name.endsWith('.png') || name == 'timelapse.bin')) await e.copy('${dst.path}/$name');
    }
    final copy = ArtworkMeta.fromJson(m.toJson()..['id'] = id);
    copy.name = '${m.name} (copia)';
    copy.modified = DateTime.now();
    copy.created = DateTime.now();
    await File('${dst.path}/meta.json').writeAsString(jsonEncode(copy.toJson()), flush: true);
    items.insert(0, copy);
    notifyListeners();
  }

  Future<Uint8List?> exportBytes(ArtworkMeta m, BrushTextures tex) async {
    final d = await open(m, tex);
    final b = await d.exportPng();
    return b;
  }
}
