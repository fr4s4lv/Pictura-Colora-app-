import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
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

  /// Revisione: cambia a ogni salvataggio, per riconoscere le modifiche fatte altrove.
  String rev;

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
    this.rev = '',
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
        if (rev.isNotEmpty) 'rev': rev,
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
        rev: (j['rev'] as String?) ?? '',
      );
}

/// Il disegno non è ancora arrivato del tutto dalla cartella sincronizzata.
class DisegnoIncompleto implements Exception {
  const DisegnoIncompleto();
  @override
  String toString() =>
      'il disegno non è ancora arrivato del tutto dalla cartella sincronizzata: riprovare tra qualche istante';
}

/// Nome breve di questo dispositivo, per le copie in conflitto.
String nomeDispositivo() {
  try {
    final h = Platform.localHostname.replaceAll(RegExp(r'\.local$'), '').trim();
    if (h.isNotEmpty && h.toLowerCase() != 'localhost') return h;
  } catch (_) {}
  if (Platform.isMacOS) return 'Mac';
  if (Platform.isWindows) return 'PC';
  if (Platform.isIOS) return 'iPad o iPhone';
  if (Platform.isAndroid) return 'Android';
  return 'questo dispositivo';
}

String nuovaRevisione() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}-${math.Random().nextInt(1 << 30).toRadixString(36)}';

/// Archivio delle opere: una cartella per opera con PNG e metadati.
class ArtworkStore extends ChangeNotifier {
  Directory root;
  final List<ArtworkMeta> items = [];
  Future<void> _saving = Future<void>.value();

  ArtworkStore(this.root);

  /// Un disegno aperto era stato cambiato altrove: (nome originale, nome della copia).
  final conflitto = ValueNotifier<(String, String)?>(null);

  /// Chiamato dopo ogni salvataggio (per avvisare il servizio di sincronizzazione).
  void Function(Directory dir)? dopoSalvataggio;

  /// Chiamato quando mancano file di un disegno (per chiederne lo scaricamento).
  Future<void> Function(Directory dir)? seMancanoFile;

  String? _firma;

  /// Passa a un'altra cartella dei disegni.
  Future<void> usaRadice(Directory r) async {
    await _saving;
    root = r;
    items.clear();
    folders.clear();
    _firma = null;
    await init();
  }

  /// «Impronta» della cartella: cambia se arrivano, spariscono o cambiano disegni.
  Future<String> _calcolaFirma() async {
    final parti = <String>[];
    try {
      await for (final e in root.list()) {
        if (e is Directory) {
          final f = File('${e.path}/meta.json');
          try {
            final st = await f.stat();
            if (st.type != FileSystemEntityType.notFound) parti.add('${e.path}:${st.modified.millisecondsSinceEpoch}');
          } catch (_) {}
        } else if (e.path.endsWith('cartelle.json')) {
          parti.add('c:${(await e.stat()).modified.millisecondsSinceEpoch}');
        }
      }
    } catch (_) {
      return '';
    }
    parti.sort();
    return parti.join('|');
  }

  /// Ricarica l'elenco solo se nella cartella qualcosa è cambiato (per esempio per la sincronizzazione).
  Future<bool> aggiornaSeCambiato() async {
    final f = await _calcolaFirma();
    if (f == _firma) return false;
    await reload();
    return true;
  }

  /// Cartelle della galleria, anche vuote, nell'ordine in cui sono state create.
  final List<String> folders = [];
  File get _foldersFile => File('${root.path}/cartelle.json');

  Future<void> init() async {
    if (!await root.exists()) await root.create(recursive: true);
    await reload();
  }

  Future<void> _caricaCartelle() async {
    try {
      if (await _foldersFile.exists()) {
        final j = jsonDecode(await _foldersFile.readAsString());
        if (j is List) {
          for (final e in j) {
            if (!folders.contains(e.toString())) folders.add(e.toString());
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _saveFolders() async {
    try {
      await _foldersFile.writeAsString(jsonEncode(folders), flush: true);
    } catch (_) {}
  }

  /// Riscrive i metadati partendo da quelli sul disco, che possono essere più recenti
  /// (arrivati da un altro dispositivo): si cambiano solo i campi indicati.
  Future<void> _writeMeta(ArtworkMeta m, {String? name, String? folder}) async {
    final f = File('${dirOf(m.id).path}/meta.json');
    Map<String, dynamic> j;
    try {
      j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      j = m.toJson();
    }
    if (name != null) j['name'] = name;
    if (folder != null) {
      if (folder.isEmpty) {
        j.remove('folder');
      } else {
        j['folder'] = folder;
      }
    }
    await f.writeAsString(jsonEncode(j), flush: true);
    dopoSalvataggio?.call(dirOf(m.id));
  }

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
      await _writeMeta(m, folder: name);
    }
    await _saveFolders();
    notifyListeners();
  }

  /// Elimina la cartella: le opere che conteneva tornano fuori, non vengono cancellate.
  Future<void> deleteFolder(String name) async {
    folders.remove(name);
    for (final m in items.where((m) => m.folder == name)) {
      m.folder = '';
      await _writeMeta(m, folder: '');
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
    await _writeMeta(m, folder: folder);
    notifyListeners();
  }

  Future<void> reload() async {
    final nuovi = <ArtworkMeta>[];
    await _caricaCartelle();
    final firma = await _calcolaFirma();
    if (!await root.exists()) {
      items.clear();
      _firma = firma;
      notifyListeners();
      return;
    }
    await for (final e in root.list()) {
      if (e is! Directory) continue;
      final f = File('${e.path}/meta.json');
      if (!await f.exists()) continue;
      try {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final m = ArtworkMeta.fromJson(j);
        if (m.id != e.uri.pathSegments.where((x) => x.isNotEmpty).last) continue;
        nuovi.add(m);
        if (m.folder.isNotEmpty && !folders.contains(m.folder)) folders.add(m.folder);
      } catch (_) {}
    }
    nuovi.sort((a, b) => b.modified.compareTo(a.modified));
    items
      ..clear()
      ..addAll(nuovi);
    _firma = firma;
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
    var dir = dirOf(d.id);
    Map<String, dynamic>? disco;
    try {
      final mf = File('${dir.path}/meta.json');
      if (await mf.exists()) disco = jsonDecode(await mf.readAsString()) as Map<String, dynamic>;
    } catch (_) {}
    if (disco != null && ((disco['rev'] as String?) ?? '') != d.rev) {
      // un altro dispositivo ha salvato lo stesso disegno dopo che è stato aperto qui:
      // non si sovrascrive niente, le modifiche fatte qui diventano una copia
      final originale = d.name;
      d.id = CanvasDocument.newId();
      d.name = '$originale (copia in conflitto, ${nomeDispositivo()})';
      d.savedImages.clear();
      d.linesDirty = true;
      d.timelapse.dirty = true;
      d.rev = '';
      conflitto.value = (originale, d.name);
      dir = dirOf(d.id);
    }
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
    if (d.ricetta.dirty) await d.ricetta.save(File('${dir.path}/ricetta.json'));
    final thumb = await d.compositeImage(maxSide: 420);
    await thumbFile(d.id).writeAsBytes(await encodePng(thumb), flush: true);
    thumb.dispose();
    final prev = disco != null && disco['id'] == d.id
        ? ArtworkMeta.fromJson(disco)
        : items.where((m) => m.id == d.id).firstOrNull;
    final rev = nuovaRevisione();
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
      rev: rev,
    );
    await File('${dir.path}/meta.json').writeAsString(jsonEncode(meta.toJson()), flush: true);
    d.rev = rev;
    d.dirty = false;
    await _segnaOggi();
    items.removeWhere((m) => m.id == d.id);
    items.insert(0, meta);
    _firma = await _calcolaFirma();
    dopoSalvataggio?.call(dir);
    notifyListeners();
  }

  /// File che servono per aprire il disegno.
  List<File> _fileNecessari(ArtworkMeta m) {
    final dir = dirOf(m.id).path;
    return [
      if (m.layers.isNotEmpty)
        for (final j in m.layers) File('$dir/layer_${j['id']}.png')
      else
        File('$dir/paint.png'),
      if (m.hasLines) File('$dir/lines.png'),
    ];
  }

  Future<CanvasDocument> open(ArtworkMeta m0, BrushTextures tex) async {
    final dir = dirOf(m0.id);
    // i metadati sul disco possono essere più recenti di quelli in elenco
    var m = m0;
    try {
      m = ArtworkMeta.fromJson(jsonDecode(await File('${dir.path}/meta.json').readAsString()) as Map<String, dynamic>);
    } catch (_) {}
    Future<bool> mancano() async {
      for (final f in _fileNecessari(m)) {
        if (!await f.exists()) return true;
      }
      return false;
    }

    if (await mancano()) {
      // può essere ancora in arrivo dal drive: si chiede di scaricarlo e si aspetta un po'
      final chiedi = seMancanoFile?.call(dir);
      for (var i = 0; i < 30 && await mancano(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      await chiedi;
      if (await mancano()) throw const DisegnoIncompleto();
    }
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
    d.rev = m.rev;
    await d.timelapse.load(File('${dir.path}/timelapse.bin'));
    await d.ricetta.load(File('${dir.path}/ricetta.json'));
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
    await _writeMeta(m, name: name);
    notifyListeners();
  }

  Future<void> duplicate(ArtworkMeta m) async {
    final id = CanvasDocument.newId();
    final src = dirOf(m.id);
    final dst = dirOf(id);
    await dst.create(recursive: true);
    await for (final e in src.list()) {
      final name = e.uri.pathSegments.last;
      if (e is File && (name.endsWith('.png') || name == 'timelapse.bin' || name == 'ricetta.json')) await e.copy('${dst.path}/$name');
    }
    final copy = ArtworkMeta.fromJson(m.toJson()..['id'] = id);
    copy.name = '${m.name} (copia)';
    copy.modified = DateTime.now();
    copy.created = DateTime.now();
    copy.rev = nuovaRevisione();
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
