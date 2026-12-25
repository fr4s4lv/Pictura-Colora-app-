import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../app_services.dart';
import '../engine/challenges.dart';
import '../engine/coloring_pages.dart';
import '../engine/document.dart';
import '../engine/kaleido.dart';
import '../engine/lessons.dart';
import '../engine/machines.dart';
import '../engine/paper.dart';
import '../engine/patterns.dart';
import '../engine/store.dart';
import '../engine/sync_folder.dart';
import 'colors_screen.dart';
import 'patterns_screen.dart';
import 'course_screen.dart';
import 'diario_screen.dart';
import 'dialogs.dart';
import 'editor_controller.dart';
import 'editor_screen.dart';
import 'drop_zone.dart';
import 'import_flow.dart';
import 'sync_panel.dart';
import 'converter_screen.dart';
import 'kaleido_screen.dart';
import 'machine_bar.dart';
import 'theme.dart';
import '../engine/colori_immagine.dart';
import '../engine/localita.dart';
import '../engine/ricetta.dart';
import '../engine/util.dart';
import 'ricetta_sheet.dart';
import 'tool_glyphs.dart';

class HomeScreen extends StatefulWidget {
  final AppServices app;
  const HomeScreen({super.key, required this.app});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  AppServices get app => widget.app;

  @override
  void initState() {
    super.initState();
    _aggiornaLocalita();
  }

  /// Cerca la località una volta al giorno (se è permesso usare la posizione).
  Future<void> _aggiornaLocalita({bool forza = false}) async {
    final st = app.settings;
    if (!st.localitaAuto) return;
    final oggi = chiaveGiorno(DateTime.now());
    if (!forza && st.localitaGiorno == oggi && st.localitaTrovata != null) return;
    final nome = await trovaLocalita();
    if (!mounted || nome == null) return;
    setState(() {
      st.localitaTrovata = nome;
      st.localitaGiorno = oggi;
    });
    st.save();
  }

  String get _luogo {
    final st = app.settings;
    final auto = st.localitaAuto ? st.localitaTrovata : null;
    return (auto ?? st.citta).trim();
  }

  /// Ordine delle opere: per data (recenti prima) o per nome.
  bool _perNome = false;
  String _cerca = '';

  /// Cartella mostrata nella galleria (null = tutte).
  String? _cartella;

  Future<void> _nuovaCartella({ArtworkMeta? sposta}) async {
    final n = (await askText(context, title: 'Nuova cartella', label: 'Nome della cartella'))?.trim();
    if (n == null || n.isEmpty) return;
    await app.store.createFolder(n);
    if (sposta != null) await app.store.moveToFolder(sposta, n);
    if (mounted) setState(() => _cartella = n);
  }

  Future<void> _gestisciCartella(String f, String azione) async {
    if (azione == 'rename') {
      final n = (await askText(context, title: 'Rinomina cartella', initial: f, label: 'Nome della cartella'))?.trim();
      if (n == null || n.isEmpty) return;
      await app.store.renameFolder(f, n);
      if (mounted) setState(() => _cartella = n);
    } else if (azione == 'delete') {
      if (!await confirm(context, 'Eliminare la cartella «$f»?',
          'Le opere che contiene non vengono cancellate: tornano nella galleria, fuori dalle cartelle.',
          ok: 'Elimina cartella')) {
        return;
      }
      await app.store.deleteFolder(f);
      if (mounted) setState(() => _cartella = null);
    }
  }

  Future<void> _spostaIn(ArtworkMeta m) async {
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Studio.panelSolid,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('Sposta «${m.name}» in…', style: Studio.titolo(18)),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Nessuna cartella'),
            trailing: m.folder.isEmpty ? Icon(Icons.check_rounded, color: Studio.accent) : null,
            onTap: () => Navigator.pop(ctx, ''),
          ),
          for (final f in app.store.folders)
            ListTile(
              leading: const Icon(Icons.folder_outlined),
              title: Text(f),
              trailing: m.folder == f ? Icon(Icons.check_rounded, color: Studio.accent) : null,
              onTap: () => Navigator.pop(ctx, f),
            ),
          ListTile(
            leading: const Icon(Icons.create_new_folder_outlined),
            title: const Text('Nuova cartella…'),
            onTap: () => Navigator.pop(ctx, '\u0000nuova'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (scelta == null || !mounted) return;
    if (scelta == '\u0000nuova') {
      await _nuovaCartella(sposta: m);
    } else {
      await app.store.moveToFolder(m, scelta);
    }
  }

  Future<void> _openDoc(CanvasDocument doc, {EditorTool? tool, MachineKind? machine}) async {
    await Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 280),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => EditorScreen(app: app, doc: doc, initialTool: tool, initialMachine: machine),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
        child: child,
      ),
    ));
    if (doc.dirty) await app.store.save(doc);
    doc.disposeAll();
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    if (mounted) setState(() {});
  }

  Future<void> _new({EditorTool? tool, MachineKind? machine}) async {
    final macchina = tool == EditorTool.spiro || tool == EditorTool.machine;
    final spec = await showNewDrawingDialog(
      context,
      app,
      initialPaper: macchina ? PaperType.white : PaperType.drawing,
      initialFormat: macchina ? 2 : 0,
    );
    if (spec == null || !mounted) return;
    final doc = await withBusy(
      context,
      CanvasDocument.create(
        name: tool == EditorTool.spiro
            ? 'Spirografia'
            : (tool == EditorTool.machine && machine != null ? machine.docName : spec.name),
        width: spec.width,
        height: spec.height,
        paper: spec.paper,
        textures: app.textures,
      ),
    );
    if (!mounted) return;
    await _openDoc(doc, tool: tool, machine: machine);
  }

  /// File trascinati nella galleria: si importa il primo come disegno da colorare.
  Future<void> _rilasciati(List<FileRilasciato> file) async {
    if (file.length > 1) {
      showMessage(context, 'Si importa un file alla volta: si apre «${file.first.nome}».');
    }
    final f = file.first;
    final nome = f.nome.contains('.') ? f.nome.substring(0, f.nome.lastIndexOf('.')) : f.nome;
    await _import(() => importBytes(context, app, f.bytes, nome));
  }

  Future<void> _import(Future<CanvasDocument?> Function() f) async {
    try {
      final doc = await f();
      if (doc != null && mounted) await _openDoc(doc);
    } catch (e) {
      if (mounted) showMessage(context, 'Importazione non riuscita: $e');
    }
  }

  Future<void> _coloringPages() async {
    String? cat;
    final page = await showDialog<ColoringPage>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final pages = cat == null ? kColoringPages : kColoringPages.where((p) => p.category == cat).toList();
        return Dialog(
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900, maxHeight: 700),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text('Disegni da colorare',
                        style: Studio.titolo(20)),
                  ),
                  StudioIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi', onPressed: () => Navigator.pop(ctx)),
                ]),
                const SizedBox(height: 4),
                Text('Si aprono in modalità guidata: il colore resta dentro i contorni.',
                    style: TextStyle(color: Studio.textDim, fontSize: 13)),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final k in [null, ...kColoringCategories])
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(k == null
                              ? 'Tutti (${kColoringPages.length})'
                              : '$k (${kColoringPages.where((p) => p.category == k).length})'),
                          selected: cat == k,
                          showCheckmark: false,
                          onSelected: (_) => setD(() => cat = k),
                        ),
                      ),
                  ]),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: GridView.builder(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 200,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: pages.length,
                    itemBuilder: (ctx, i) {
                      final p = pages[i];
                      return _HoverCard(
                        onTap: () => Navigator.pop(ctx, p),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                padding: const EdgeInsets.all(8),
                                child: Center(
                                  child: AspectRatio(
                                    aspectRatio: p.width / p.height,
                                    child: p.asset != null
                                        ? Image.asset('${p.asset}_mini.png', fit: BoxFit.contain, filterQuality: FilterQuality.medium)
                                        : CustomPaint(painter: _PagePreview(p)),
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                              child: Text(p.name, style: Studio.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      }),
    );
    if (page == null || !mounted) return;
    final doc = await withBusy(context, createFromColoringPage(app, page));
    if (mounted) await _openDoc(doc);
  }

  Future<void> _importMenu(bool mobile) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Studio.panelSolid,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (mobile)
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Dalle Foto'),
              subtitle: const Text('Un\'immagine della libreria'),
              onTap: () => Navigator.pop(ctx, 'photos'),
            ),
          ListTile(
            leading: const Icon(Icons.folder_open_outlined),
            title: Text(mobile ? 'Dai File' : 'Immagine o PDF dal computer'),
            subtitle: const Text('PNG, JPEG, HEIC, WebP, PDF'),
            onTap: () => Navigator.pop(ctx, 'file'),
          ),
          ListTile(
            leading: const Icon(Icons.public),
            title: const Text('Da internet'),
            subtitle: const Text('Incollare l\'indirizzo di un disegno o di un PDF'),
            onTap: () => Navigator.pop(ctx, 'web'),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'photos':
        await _import(() => importFromFile(context, app, photos: true));
        break;
      case 'file':
        await _import(() => importFromFile(context, app));
        break;
      case 'web':
        await _import(() => importFromUrl(context, app));
        break;
    }
  }

  Future<void> _sfida(Sfida sf) async {
    final maxSide = app.settings.maxSide;
    final doc = await withBusy(
      context,
      CanvasDocument.create(
        name: 'Sfida · ${sf.tema}',
        width: (maxSide * 210 / 297).round(),
        height: maxSide,
        paper: PaperType.drawing,
        textures: app.textures,
      ),
    );
    doc.challenge = sf.tema;
    doc.dirty = true;
    if (!mounted) return;
    await _openDoc(doc);
  }

  Future<void> _diario() => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => DiarioScreen(app: app, onSfida: _sfida, onOpen: _openMeta),
      ));

  Future<void> _openMeta(ArtworkMeta m) async {
    try {
      final doc = await withBusy(context, app.store.open(m, app.textures), message: 'Apertura…');
      if (mounted) await _openDoc(doc);
    } catch (e) {
      if (mounted) showMessage(context, 'Impossibile aprire il disegno: $e');
    }
  }

  Future<void> _metaAction(ArtworkMeta m, String action, Rect? origin) async {
    switch (action) {
      case 'open':
        await _openMeta(m);
        break;
      case 'rename':
        final n = await askText(context, title: 'Rinomina disegno', initial: m.name);
        if (n != null && n.isNotEmpty) await app.store.rename(m, n);
        break;
      case 'duplicate':
        await app.store.duplicate(m);
        break;
      case 'ricetta':
        final dir = app.store.dirOf(m.id);
        final r = await Ricetta.leggi(dir);
        var cols = <int>[];
        try {
          final f = app.store.thumbFile(m.id);
          if (await f.exists()) {
            final img = await decodeImageBytes(await f.readAsBytes());
            cols = await coloriPrincipali(img);
            img.dispose();
          }
        } catch (_) {}
        if (!mounted) return;
        await showRicetta(context, titolo: m.name, ricetta: r, coloriImmagine: cols, settings: app.settings);
        break;
      case 'folder':
        await _spostaIn(m);
        break;
      case 'export':
        final bytes = await withBusy(context, app.store.exportBytes(m, app.textures));
        if (bytes == null) return;
        final name = '${m.name.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ _\-]'), '').trim()}.png';
        if (Platform.isIOS || Platform.isAndroid) {
          final dir = await getTemporaryDirectory();
          final f = File('${dir.path}/$name');
          await f.writeAsBytes(bytes, flush: true);
          await Share.shareXFiles([XFile(f.path, mimeType: 'image/png')], sharePositionOrigin: origin);
        } else {
          final path = await FilePicker.platform.saveFile(
              dialogTitle: 'Esporta immagine', fileName: name, type: FileType.custom, allowedExtensions: ['png']);
          if (path != null) {
            await File(path.toLowerCase().endsWith('.png') ? path : '$path.png').writeAsBytes(bytes, flush: true);
            if (mounted) showMessage(context, 'Immagine esportata');
          }
        }
        break;
      case 'delete':
        if (await confirm(context, 'Eliminare «${m.name}»?', 'Il disegno verrà eliminato definitivamente.',
            ok: 'Elimina')) {
          await app.store.delete(m.id);
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mobile = Platform.isIOS || Platform.isAndroid;
    final create = <_Action>[
      _Action('Nuovo foglio', 'Carta, tela, lavagna e altro', const [Color(0xFF3C3A44), Color(0xFF26252B)],
          _ActionArt.sheet, () => _new()),
      _Action('Disegni da colorare', 'Mandala, animali, paesaggi', const [Color(0xFF41364A), Color(0xFF28222E)],
          _ActionArt.mandala, _coloringPages),
      _Action('Importa', mobile ? 'Foto, File, PDF o internet' : 'Immagini, PDF o da internet',
          const [Color(0xFF2E4136), Color(0xFF1E2A23)], _ActionArt.file, () => _importMenu(mobile)),
      _Action('Convertitore', 'Immagini da un formato all\'altro, anche SVG', const [Color(0xFF2E4A44), Color(0xFF1C302C)],
          _ActionArt.converter, () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ConverterScreen()))),
    ];
    const coloriMacchine = <MachineKind, List<Color>>{
      MachineKind.armonografo: [Color(0xFF4A3F2A), Color(0xFF2E271A)],
      MachineKind.dischi: [Color(0xFF2A3F4A), Color(0xFF1A282E)],
      MachineKind.rosetta: [Color(0xFF3A3A44), Color(0xFF24242B)],
      MachineKind.ellissografo: [Color(0xFF2A4A3A), Color(0xFF1B2E24)],
      MachineKind.pantografo: [Color(0xFF4A2F2A), Color(0xFF2E1E1A)],
      MachineKind.oscilloscopio: [Color(0xFF243F2A), Color(0xFF16281B)],
      MachineKind.rose: [Color(0xFF4A2A3C), Color(0xFF2E1A26)],
      MachineKind.spirali: [Color(0xFF3F3A24), Color(0xFF282416)],
      MachineKind.filo: [Color(0xFF2A344A), Color(0xFF1A202E)],
      MachineKind.tassellature: [Color(0xFF3A2A4A), Color(0xFF241A2E)],
      MachineKind.arabeschi: [Color(0xFF4A3A24), Color(0xFF2E2416)],
      MachineKind.nodi: [Color(0xFF24443F), Color(0xFF162A27)],
      MachineKind.truchet: [Color(0xFF44262A), Color(0xFF2A181B)],
      MachineKind.mandala: [Color(0xFF3D2A4A), Color(0xFF241830)],
      MachineKind.alberi: [Color(0xFF2E4426), Color(0xFF1C2A17)],
      MachineKind.curveFrattali: [Color(0xFF263A4A), Color(0xFF17232E)],
      MachineKind.fiocchi: [Color(0xFF2A3E4F), Color(0xFF1A2632)],
      MachineKind.marmorizzazione: [Color(0xFF3F2A4A), Color(0xFF271A2E)],
      MachineKind.centrifuga: [Color(0xFF4A2A2A), Color(0xFF2E1A1A)],
      MachineKind.lavagna: [Color(0xFF3A3A3A), Color(0xFF242424)],
    };
    _Action strumento(MachineKind k) => _Action(k.label, k.subtitle, coloriMacchine[k]!, _ActionArt.machine,
        () => _new(tool: EditorTool.machine, machine: k),
        machine: k);
    List<_Action> famiglia(MachineFamily f) => [
          for (final k in MachineKind.values.where((k) => k.family == f)) strumento(k),
        ];
    final cartelle = <_Cartella>[
      _Cartella(MachineFamily.macchine.label, 'Ruote, pendoli e leve', const [Color(0xFF4A3A2A), Color(0xFF2E241B)], [
        _Action('Spirografo', 'Ruote e anelli dentati', const [Color(0xFF4A3A2A), Color(0xFF2E241B)],
            _ActionArt.spiro, () => _new(tool: EditorTool.spiro)),
        ...famiglia(MachineFamily.macchine),
      ]),
      _Cartella(MachineFamily.curve.label, 'Onde, rose e spirali', const [Color(0xFF243F2A), Color(0xFF16281B)],
          famiglia(MachineFamily.curve)),
      _Cartella(MachineFamily.motivi.label, 'Mandala, tessere e intrecci', const [Color(0xFF3D2A4A), Color(0xFF241830)],
          famiglia(MachineFamily.motivi)),
      _Cartella(MachineFamily.frattali.label, 'Alberi, curve e fiocchi', const [Color(0xFF263A4A), Color(0xFF17232E)],
          famiglia(MachineFamily.frattali)),
    ];
    (int, int) avanzamento(String course) {
      final all = lessonsOfCourse(course);
      return (all.where((l) => app.settings.completedLessons.contains(l.id)).length, all.length);
    }

    final learn = <_Action>[
      _Action('Corso di disegno', 'Ritratto, natura, colore', const [Color(0xFF2B3A52), Color(0xFF1C2535)],
          _ActionArt.course, () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => CourseScreen(app: app)),
              ),
          progress: avanzamento('disegno')),
      _Action('Corso di pittura', 'Colore, tecniche, maestri', const [Color(0xFF3D4A2B), Color(0xFF252D1B)],
          _ActionArt.painting, () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => CourseScreen(app: app, course: 'pittura')),
              ),
          badge: avanzamento('pittura').$1 == 0 ? 'Nuovo' : null,
          progress: avanzamento('pittura')),
      _Action('Sfide e diario', 'Oggi: ${sfidaDel(DateTime.now()).tema}', const [Color(0xFF52402A), Color(0xFF33281A)],
          _ActionArt.diary, _diario,
          badge: app.store.giorni.contains(dayKey(DateTime.now())) ? null : 'Oggi'),
    ];
    final colors = <_Action>[
      _Action('Colori', 'RAL, Munsell, pigmenti storici', const [Color(0xFF4A2E3E), Color(0xFF2C1D26)],
          _ActionArt.colors, () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ColorsScreen(app: app)));
      }),
      _Action('Motivi', '${PatternLibrary.instance.all.length} fantasie e glitter', const [Color(0xFF3B2F4F), Color(0xFF241D31)],
          _ActionArt.patterns, () async {
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PatternsScreen(app: app)));
      }),
      _Action('Caleidoscopio', 'Vetri, specchi e colori', const [Color(0xFF2A2F4A), Color(0xFF1A1D30)],
          _ActionArt.kaleido, () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => KaleidoScreen(app: app, onOpenDoc: _openDoc),
              ))),
      for (final k in MachineKind.values.where((k) => k.family == MachineFamily.tecniche))
        _Action(
            k.label,
            k.subtitle,
            coloriMacchine[k]!,
            switch (k) {
              MachineKind.marmorizzazione => _ActionArt.marmo,
              MachineKind.centrifuga => _ActionArt.centrifuga,
              _ => _ActionArt.lavagna,
            },
            () => _new(tool: EditorTool.machine, machine: k)),
    ];
    Widget grid(List<_Action> list) => _gridPiena([for (final a in list) _ActionCard(action: a)]);
    return Scaffold(
      backgroundColor: Studio.bgDeep,
      body: ZonaRilascio(
        messaggio: 'Rilascia qui un\'immagine o un PDF da colorare',
        onFile: _rilasciati,
        child: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(-0.7, -1.1),
            radius: 1.6,
            colors: Studio.fondoPagina,
          ),
        ),
        child: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([app.store, app.settings]),
            builder: (context, _) {
              final items = app.store.items;
              final opere = [
                for (final m in items)
                  if ((_cerca.isEmpty || m.name.toLowerCase().contains(_cerca)) &&
                      (_cartella == null || m.folder == _cartella))
                    m,
              ];
              if (_cartella != null && !app.store.folders.contains(_cartella)) _cartella = null;
              if (_perNome) opere.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Stack(clipBehavior: Clip.none, children: [
                    Positioned(
                      left: 0,
                      right: 0,
                      top: -60,
                      height: 300,
                      child: IgnorePointer(
                        child: CustomPaint(
                          painter: _TestataPainter(
                              DateTime.now().hour, DateTime.now().difference(DateTime(2026)).inDays, Studio.isLight),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(28, 26, 16, 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Image.asset('assets/icon/icon_macos.png', width: 64, height: 64),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ShaderMask(
                                  shaderCallback: (r) => const LinearGradient(
                                    colors: [Color(0xFFFFB26B), Color(0xFFFF6F61), Color(0xFFC86BFF)],
                                  ).createShader(r),
                                  child: Text('Pictura',
                                      style: Studio.titolo(38, color: Colors.white, style: FontStyle.italic)),
                                ),
                                Text(_saluto(DateTime.now().hour),
                                    style: TextStyle(
                                        color: Studio.text, fontSize: 17, fontWeight: FontWeight.w700, height: 1.25)),
                                ListenableBuilder(
                                  listenable: app.settings,
                                  builder: (context, _) {
                                    final data = dataEstesa(DateTime.now());
                                    final luogo = _luogo;
                                    return Text(
                                      luogo.isEmpty
                                          ? '${data[0].toUpperCase()}${data.substring(1)}'
                                          : '$luogo · $data',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: Studio.textDim, fontSize: 13.5),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          ListenableBuilder(
                            listenable: app.cartella,
                            builder: (context, _) => StudioIconButton(
                              icon: iconaCartella(app.cartella),
                              tooltip: 'Cartella dei disegni',
                              active: app.cartella.stato == StatoCartella.collegata,
                              onPressed: () => mostraCartellaDisegni(context, app),
                            ),
                          ),
                          StudioIconButton(
                            icon: Icons.tune_rounded,
                            tooltip: 'Impostazioni',
                            onPressed: () async {
                              final prima = app.settings.localitaAuto;
                              await showSettingsDialog(context, app.settings);
                              if (!prima && app.settings.localitaAuto) _aggiornaLocalita(forza: true);
                              if (mounted) setState(() {});
                            },
                          ),
                        ],
                      ),
                    ),
                  ]),
                  ),
                  SliverToBoxAdapter(child: AvvisoCartella(app: app)),
                  if (items.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                        child: _ContinueCard(
                          meta: items.first,
                          thumb: app.store.thumbFile(items.first.id),
                          onOpen: () => _openMeta(items.first),
                        ),
                      ),
                    ),
                  const SliverToBoxAdapter(child: _SectionTitle('Creazioni')),
                  grid(create),
                  const SliverToBoxAdapter(child: _SectionTitle('Apprendimento')),
                  grid(learn),
                  const SliverToBoxAdapter(child: _SectionTitle('Colori e motivi')),
                  grid(colors),
                  const SliverToBoxAdapter(child: _SectionTitle('Strumenti')),
                  _gridPiena([for (final c in cartelle) _FolderCard(cartella: c)]),
                  SliverToBoxAdapter(
                    child: _SectionTitle('Le mie opere', trailing: items.isEmpty ? null : '${items.length}'),
                  ),
                  if (items.length > 3)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                        child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          SizedBox(
                            width: 260,
                            height: 38,
                            child: TextField(
                              onChanged: (v) => setState(() => _cerca = v.trim().toLowerCase()),
                              style: TextStyle(color: Studio.text, fontSize: 13.5),
                              decoration: InputDecoration(
                                isDense: true,
                                hintText: 'Cerca per nome',
                                hintStyle: TextStyle(color: Studio.textFaint),
                                prefixIcon: Icon(Icons.search_rounded, size: 18, color: Studio.textDim),
                                filled: true,
                                fillColor: Studio.ink(0x10),
                                contentPadding: const EdgeInsets.symmetric(vertical: 8),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(19), borderSide: BorderSide.none),
                              ),
                            ),
                          ),
                          ChoiceChip(
                            label: const Text('Recenti'),
                            selected: !_perNome,
                            onSelected: (_) => setState(() => _perNome = false),
                          ),
                          ChoiceChip(
                            label: const Text('Per nome'),
                            selected: _perNome,
                            onSelected: (_) => setState(() => _perNome = true),
                          ),
                        ]),
                      ),
                    ),
                  if (items.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 14),
                        child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                          ChoiceChip(
                            label: Text('Tutte  ${items.length}'),
                            selected: _cartella == null,
                            onSelected: (_) => setState(() => _cartella = null),
                          ),
                          for (final f in app.store.folders)
                            ChoiceChip(
                              avatar: Icon(_cartella == f ? Icons.folder_open_rounded : Icons.folder_outlined, size: 16),
                              label: Text('$f  ${items.where((m) => m.folder == f).length}'),
                              selected: _cartella == f,
                              onSelected: (_) => setState(() => _cartella = f),
                            ),
                          if (_cartella != null)
                            PopupMenuButton<String>(
                              tooltip: 'Gestisci la cartella',
                              icon: Icon(Icons.more_horiz_rounded, color: Studio.textDim),
                              onSelected: (a) => _gestisciCartella(_cartella!, a),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'rename', child: Text('Rinomina cartella')),
                                PopupMenuItem(value: 'delete', child: Text('Elimina cartella')),
                              ],
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.create_new_folder_outlined, size: 16),
                            label: const Text('Nuova cartella'),
                            onPressed: () => _nuovaCartella(),
                          ),
                        ]),
                      ),
                    ),
                  if (items.isNotEmpty && opere.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(28, 4, 28, 40),
                        child: Text(
                          _cartella != null && _cerca.isEmpty
                              ? 'La cartella è vuota. Per aggiungere un\'opera: menu ⋯ della scheda, «Sposta in cartella».'
                              : 'Nessuna opera con questo nome.',
                          style: TextStyle(color: Studio.textDim, fontSize: 13.5),
                        ),
                      ),
                    ),
                  if (items.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 24, 40),
                        child: _PrimaOpera(onStart: () => _new()),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                      sliver: SliverGrid(
                        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 240,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          childAspectRatio: 0.82,
                        ),
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => _ArtCard(
                            meta: opere[i],
                            thumb: app.store.thumbFile(opere[i].id),
                            onOpen: () => _openMeta(opere[i]),
                            onAction: (a, origin) => _metaAction(opere[i], a, origin),
                          ),
                          childCount: opere.length,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  final String? trailing;
  const _SectionTitle(this.text, {this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 26, 28, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Container(
          width: 5,
          height: 22,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFB26B), Color(0xFFFF6F61), Color(0xFFC86BFF)],
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(text, style: Studio.titolo(21)),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: Studio.ink(0x1A), borderRadius: BorderRadius.circular(10)),
            child: Text(trailing!, style: TextStyle(color: Studio.textDim, fontSize: 12)),
          ),
        ],
        const SizedBox(width: 14),
        Expanded(
          child: Container(
            height: 1,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Studio.ink(0x30), Studio.ink(0x00)]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Scheda con leggero sollevamento al passaggio del puntatore.
class _HoverCard extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final List<Color>? gradient;
  const _HoverCard({required this.child, required this.onTap, this.gradient});

  @override
  State<_HoverCard> createState() => _HoverCardState();
}

class _HoverCardState extends State<_HoverCard> {
  bool hover = false;
  bool pressed = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => pressed = true),
        onTapUp: (_) => setState(() => pressed = false),
        onTapCancel: () => setState(() => pressed = false),
        child: AnimatedScale(
          scale: pressed ? 0.97 : 1,
          duration: const Duration(milliseconds: 120),
          curve: Curves.easeOut,
          child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          transform: Matrix4.translationValues(0, hover ? -3 : 0, 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: widget.gradient == null ? Studio.panelSolid : null,
            gradient: widget.gradient == null
                ? null
                : LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: Studio.tinte(widget.gradient!),
                  ),
            border: Border.all(color: hover ? Studio.ink(0x40) : Studio.line),
            boxShadow: [
              BoxShadow(
                color: Studio.palette.shadow,
                blurRadius: hover ? 22 : 12,
                offset: Offset(0, hover ? 10 : 5),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: RadialGradient(
              center: const Alignment(-0.95, -1.15),
              radius: 1.25,
              colors: [
                Colors.white.withValues(alpha: Studio.isLight ? (hover ? 0.42 : 0.32) : (hover ? 0.12 : 0.08)),
                Colors.white.withValues(alpha: 0),
              ],
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: widget.child,
        ),
        ),
      ),
    );
  }
}

final ScenaCaleido _scenaArte = () {
  final s = ScenaCaleido(palette: kTavolozzeCaleido.first.colori, spicchi: 12, seed: 5, quanti: 50);
  for (var i = 0; i < 80; i++) {
    s.passo(0.03);
  }
  return s;
}();

enum _ActionArt { sheet, mandala, photo, file, web, spiro, course, colors, patterns, painting, diary, kaleido, converter, machine, marmo, centrifuga, lavagna }

class _Action {
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final _ActionArt art;
  final VoidCallback onTap;
  final String? badge;

  /// Lezioni completate e totali, per l'anello di avanzamento dei corsi.
  final (int, int)? progress;

  /// Macchina da disegno della scheda (anteprima della figura).
  final MachineKind? machine;
  _Action(this.title, this.subtitle, this.gradient, this.art, this.onTap, {this.badge, this.progress, this.machine});
}

/// Riquadro «Continua»: l'ultima opera, in grande.
class _ContinueCard extends StatelessWidget {
  final ArtworkMeta meta;
  final File thumb;
  final VoidCallback onOpen;
  const _ContinueCard({required this.meta, required this.thumb, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return _HoverCard(
      onTap: onOpen,
      gradient: const [Color(0xFF3A2F2B), Color(0xFF242129)],
      child: LayoutBuilder(builder: (context, cons) {
        final narrow = cons.maxWidth < 560;
        return SizedBox(
        height: narrow ? 96 : 132,
        child: Row(children: [
          AspectRatio(
            aspectRatio: 4 / 3,
            child: Container(
              color: Studio.paper,
              child: thumb.existsSync()
                  ? Image.file(thumb, fit: BoxFit.cover, gaplessPlayback: true)
                  : const Icon(Icons.brush_rounded, color: Colors.black26, size: 40),
            ),
          ),
          SizedBox(width: narrow ? 12 : 20),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('CONTINUA', style: Studio.label),
              const SizedBox(height: 4),
              Text(meta.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Studio.titolo(20)),
              const SizedBox(height: 2),
              Text('Ultima modifica: ${dataBreve(meta.modified)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Studio.textDim, fontSize: 13)),
            ]),
          ),
          Padding(
            padding: EdgeInsets.only(right: narrow ? 12 : 20),
            child: narrow
                ? Icon(Icons.play_circle_fill_rounded, color: Studio.accent, size: 36)
                : FilledButton.icon(onPressed: onOpen, icon: const Icon(Icons.play_arrow_rounded), label: const Text('Riprendi')),
          ),
        ]),
      );
      }),
    );
  }
}

class _ActionCard extends StatelessWidget {
  final _Action action;
  const _ActionCard({required this.action});

  @override
  Widget build(BuildContext context) {
    return _HoverCard(
      onTap: action.onTap,
      gradient: action.gradient,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _ActionArtPainter(action.art))),
                if (action.machine != null)
                  Positioned.fill(
                    child: Center(
                      child: Transform.rotate(
                        angle: -0.05,
                        child: MachinePreview(kind: action.machine!, size: 78, color: const Color(0xFF27407A)),
                      ),
                    ),
                  ),
                if (action.progress != null)
                  Positioned(top: 0, left: 0, child: _Anello(fatti: action.progress!.$1, totale: action.progress!.$2)),
                if (action.badge != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: Studio.accent, borderRadius: BorderRadius.circular(10)),
                      child: Text(action.badge!,
                          style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
            ),
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(action.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Studio.titolo(16)),
                  const SizedBox(height: 3),
                  Text(action.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
                ]),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

/// Invito a creare la prima opera, con un piccolo cavalletto dipinto.
class _PrimaOpera extends StatelessWidget {
  final VoidCallback onStart;
  const _PrimaOpera({required this.onStart});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Studio.ink(0x0A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Studio.line),
      ),
      child: Row(children: [
        SizedBox(width: 120, height: 100, child: CustomPaint(painter: _ActionArtPainter(_ActionArt.painting))),
        const SizedBox(width: 20),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('La prima opera comincia qui', style: Studio.titolo(19)),
            const SizedBox(height: 4),
            Text('I disegni compaiono in questa galleria e si salvano da soli, a ogni tratto.',
                style: TextStyle(color: Studio.textDim, fontSize: 13.5)),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onStart,
              icon: const Icon(Icons.brush_rounded, size: 18),
              label: const Text('Nuovo foglio'),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Anello di avanzamento di un corso, con il numero di lezioni completate.
class _Anello extends StatelessWidget {
  final int fatti, totale;
  const _Anello({required this.fatti, required this.totale});

  @override
  Widget build(BuildContext context) {
    final v = totale == 0 ? 0.0 : fatti / totale;
    return Tooltip(
      message: '$fatti di $totale lezioni completate',
      child: SizedBox(
        width: 38,
        height: 38,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(
            width: 38,
            height: 38,
            child: CircularProgressIndicator(
              value: v,
              strokeWidth: 3.5,
              strokeCap: StrokeCap.round,
              backgroundColor: Studio.ink(0x22),
              color: v >= 1 ? const Color(0xFF4CAF50) : Studio.accent,
            ),
          ),
          Text(v >= 1 ? '✓' : '$fatti', style: TextStyle(color: Studio.text, fontSize: 12, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}

/// Striscia dipinta ad acquerello in cima alla home: i colori cambiano con l'ora del giorno.
class _TestataPainter extends CustomPainter {
  final int ora;
  final int giorno;
  final bool chiaro;
  _TestataPainter(this.ora, this.giorno, this.chiaro);

  static List<Color> tinte(int ora) {
    if (ora >= 5 && ora < 11) return const [Color(0xFFF6C28B), Color(0xFFF2A0A8), Color(0xFF9CC7E8), Color(0xFFF7E08A)];
    if (ora >= 11 && ora < 17) return const [Color(0xFF8EC5E8), Color(0xFFF3D27A), Color(0xFF9AD0A8), Color(0xFFB8A6E6)];
    if (ora >= 17 && ora < 21) return const [Color(0xFFF59E6B), Color(0xFFE07A9A), Color(0xFF9C88D8), Color(0xFFF6C26B)];
    return const [Color(0xFF4A5FA8), Color(0xFF7A5FB0), Color(0xFF2E7E9E), Color(0xFF9A6FC0)];
  }

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final cols = tinte(ora);
    final rnd = math.Random(giorno);
    canvas.saveLayer(r, Paint());
    final a = chiaro ? 0.42 : 0.26;
    for (var i = 0; i < 11; i++) {
      final cx = size.width * (i / 10) + (rnd.nextDouble() - 0.5) * 120;
      final cy = 30 + rnd.nextDouble() * size.height * 0.45;
      final rad = 90 + rnd.nextDouble() * 90;
      final col = cols[(i + rnd.nextInt(2)) % cols.length];
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rad * 2.4, height: rad * 1.3), Paint()
        ..color = col.withValues(alpha: a)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 38));
      // bordo asciugato più intenso, come nell'acquerello
      canvas.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: rad * 2.0, height: rad * 1.0), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = col.withValues(alpha: a * 0.35)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    }
    final dot = Paint()..color = (chiaro ? const Color(0xFF5A4030) : Colors.white).withValues(alpha: 0.05);
    for (var i = 0; i < 900; i++) {
      canvas.drawCircle(Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height), 0.8 + rnd.nextDouble() * 1.4, dot);
    }
    // sfuma verso il basso, nel fondo della pagina
    canvas.drawRect(
        r,
        Paint()
          ..blendMode = BlendMode.dstIn
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.white, Color(0xAAFFFFFF), Color(0x00FFFFFF)],
            stops: [0, 0.55, 1],
          ).createShader(r));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TestataPainter old) => old.ora != ora || old.giorno != giorno || old.chiaro != chiaro;
}

String _saluto(int ora) {
  if (ora >= 5 && ora < 13) return 'Buongiorno';
  if (ora >= 13 && ora < 18) return 'Buon pomeriggio';
  return 'Buonasera';
}

/// Piccole illustrazioni delle schede "Inizia".
class _ActionArtPainter extends CustomPainter {
  final _ActionArt art;
  _ActionArtPainter(this.art);

  void _sheet(Canvas c, Rect r, {double angle = 0, Color color = Studio.paper}) {
    c.save();
    c.translate(r.center.dx, r.center.dy);
    c.rotate(angle);
    final rr = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: r.width, height: r.height),
        const Radius.circular(4));
    c.drawRRect(rr.shift(const Offset(0, 4)), Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    c.drawRRect(rr, Paint()..color = color);
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    final cx = size.width / 2;
    switch (art) {
      case _ActionArt.sheet:
        _sheet(canvas, Rect.fromCenter(center: Offset(cx - 10, h / 2), width: h * 0.72, height: h * 0.92), angle: -0.06);
        final wave = Path()..moveTo(cx - h * 0.3, h * 0.62);
        wave.cubicTo(cx - h * 0.15, h * 0.35, cx, h * 0.8, cx + h * 0.1, h * 0.45);
        canvas.drawPath(
            wave,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xFFE5533D));
        ToolGlyphPainter(ToolGlyph.pencil, const Color(0xFFE5533D))
            .paint(_shifted(canvas, Offset(cx + h * 0.05, h * 0.05)), Size.square(h * 0.9));
        canvas.restore();
        break;
      case _ActionArt.mandala:
        _sheet(canvas, Rect.fromCenter(center: Offset(cx, h / 2), width: h * 0.95, height: h * 0.95), color: Colors.white);
        canvas.save();
        final s = h * 0.85 / 2048;
        canvas.translate(cx - 1024 * s, h / 2 - 1024 * s);
        canvas.scale(s);
        kColoringPages.first.draw(canvas, const Size(2048, 2048));
        canvas.restore();
        // un po' di colore
        canvas.drawCircle(Offset(cx, h / 2), h * 0.05, Paint()..color = const Color(0xCCFFB300));
        break;
      case _ActionArt.photo:
        _sheet(canvas, Rect.fromCenter(center: Offset(cx, h / 2), width: h * 1.1, height: h * 0.8), color: Colors.white);
        final inner = Rect.fromCenter(center: Offset(cx, h / 2 - 4), width: h * 0.98, height: h * 0.6);
        canvas.drawRect(inner, Paint()..color = const Color(0xFF8EC5FF));
        canvas.drawCircle(inner.topRight + Offset(-h * 0.18, h * 0.14), h * 0.07, Paint()..color = const Color(0xFFFFE082));
        final hills = Path()
          ..moveTo(inner.left, inner.bottom)
          ..lineTo(inner.left + inner.width * 0.35, inner.top + inner.height * 0.4)
          ..lineTo(inner.left + inner.width * 0.6, inner.bottom - inner.height * 0.2)
          ..lineTo(inner.left + inner.width * 0.75, inner.top + inner.height * 0.55)
          ..lineTo(inner.right, inner.bottom)
          ..close();
        canvas.drawPath(hills, Paint()..color = const Color(0xFF4CAF50));
        break;
      case _ActionArt.file:
        _sheet(canvas, Rect.fromCenter(center: Offset(cx + 12, h / 2 - 4), width: h * 0.66, height: h * 0.86),
            angle: 0.08, color: const Color(0xFFE8E2D8));
        _sheet(canvas, Rect.fromCenter(center: Offset(cx - 6, h / 2 + 2), width: h * 0.66, height: h * 0.86));
        final tag = RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx - 6, h * 0.72), width: h * 0.42, height: h * 0.2),
            const Radius.circular(5));
        canvas.drawRRect(tag, Paint()..color = const Color(0xFFE53935));
        _text(canvas, 'PDF', Offset(cx - 6, h * 0.72), h * 0.12, Colors.white);
        for (var i = 0; i < 3; i++) {
          canvas.drawLine(Offset(cx - h * 0.22, h * (0.22 + i * 0.1)), Offset(cx + h * 0.14, h * (0.22 + i * 0.1)),
              Paint()
                ..color = const Color(0x33000000)
                ..strokeWidth = 3);
        }
        break;
      case _ActionArt.web:
        final r = h * 0.42;
        final cen = Offset(cx, h / 2);
        canvas.drawCircle(cen, r, Paint()..shader = const RadialGradient(
          center: Alignment(-0.3, -0.4),
          colors: [Color(0xFF7FC4FF), Color(0xFF2F6FD6)],
        ).createShader(Rect.fromCircle(center: cen, radius: r)));
        final grid = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0x99FFFFFF);
        canvas.drawOval(Rect.fromCenter(center: cen, width: r * 0.9, height: r * 2), grid);
        canvas.drawLine(cen - Offset(r, 0), cen + Offset(r, 0), grid);
        canvas.drawLine(cen - Offset(0, r), cen + Offset(0, r), grid);
        canvas.drawOval(Rect.fromCenter(center: cen, width: r * 2, height: r * 0.9), grid);
        break;
      case _ActionArt.course:
        _sheet(canvas, Rect.fromCenter(center: Offset(cx, h / 2), width: h * 0.95, height: h * 0.95));
        paintLesson(
          canvas,
          lessonById('viso') ?? kLessons.first,
          (lessonById('viso') ?? kLessons.first).steps.length - 1,
          Rect.fromCenter(center: Offset(cx, h / 2), width: h * 0.9, height: h * 0.9),
          past: const Color(0xFF3A3632),
          current: const Color(0xFF1F6FE0),
          width: 9,
          finalStyle: true,
        );
        break;
      case _ActionArt.converter:
        // due fogli con le sigle dei formati e una freccia che li unisce
        void foglio(Offset o, String sigla, Color col, double rot) {
          canvas.save();
          canvas.translate(o.dx, o.dy);
          canvas.rotate(rot);
          final r = Rect.fromCenter(center: Offset.zero, width: h * 0.42, height: h * 0.54);
          canvas.drawRRect(RRect.fromRectAndRadius(r.shift(const Offset(2, 3)), const Radius.circular(6)),
              Paint()
                ..color = const Color(0x55000000)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(6)), Paint()..color = const Color(0xFFF8F5EE));
          canvas.drawRRect(
              RRect.fromRectAndRadius(Rect.fromLTWH(r.left + 6, r.top + 8, r.width - 12, r.height * 0.42), const Radius.circular(3)),
              Paint()..color = col.withValues(alpha: 0.35));
          final tp = TextPainter(
            text: TextSpan(text: sigla, style: TextStyle(color: col, fontSize: h * 0.11, fontWeight: FontWeight.w800)),
            textDirection: TextDirection.ltr,
          )..layout();
          tp.paint(canvas, Offset(-tp.width / 2, r.bottom - tp.height - 8));
          canvas.restore();
        }
        foglio(Offset(cx - h * 0.34, h * 0.52), 'JPG', const Color(0xFFC0503A), -0.12);
        foglio(Offset(cx + h * 0.34, h * 0.52), 'SVG', const Color(0xFF2A9D8F), 0.12);
        final arr = Paint()
          ..color = const Color(0xFFE9C46A)
          ..strokeWidth = h * 0.05
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(cx - h * 0.1, h * 0.52), Offset(cx + h * 0.1, h * 0.52), arr);
        canvas.drawLine(Offset(cx + h * 0.1, h * 0.52), Offset(cx + h * 0.03, h * 0.45), arr);
        canvas.drawLine(Offset(cx + h * 0.1, h * 0.52), Offset(cx + h * 0.03, h * 0.59), arr);
        break;
      case _ActionArt.kaleido:
        final r = h * 0.4;
        final ct = Offset(cx, h * 0.52);
        canvas.drawCircle(ct + const Offset(1, 3), r * 1.08,
            Paint()
              ..color = const Color(0x66000000)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawCircle(ct, r * 1.08, Paint()..color = const Color(0xFFB89B6A));
        canvas.save();
        canvas.clipPath(Path()..addOval(Rect.fromCircle(center: ct, radius: r)));
        paintCaleido(canvas, ct, r, _scenaArte);
        canvas.restore();
        break;
      case _ActionArt.diary:
        // agenda ad anelli con il giorno segnato da una stella
        final page = Rect.fromCenter(center: Offset(cx, h * 0.56), width: h * 0.86, height: h * 0.78);
        canvas.drawRRect(RRect.fromRectAndRadius(page.shift(const Offset(2, 3)), const Radius.circular(8)),
            Paint()
              ..color = const Color(0x55000000)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
        canvas.drawRRect(RRect.fromRectAndRadius(page, const Radius.circular(8)), Paint()..color = const Color(0xFFF8F5EE));
        final band = Rect.fromLTWH(page.left, page.top, page.width, page.height * 0.22);
        canvas.drawRRect(RRect.fromRectAndCorners(band, topLeft: const Radius.circular(8), topRight: const Radius.circular(8)),
            Paint()..color = const Color(0xFFC0503A));
        for (var i = 0; i < 4; i++) {
          final x = page.left + page.width * (0.2 + i * 0.2);
          canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, page.top), width: h * 0.04, height: h * 0.14), const Radius.circular(4)),
              Paint()..color = const Color(0xFF8A847A));
        }
        final cw = page.width / 5, ch = (page.height * 0.74) / 4;
        for (var r = 0; r < 4; r++) {
          for (var c = 0; c < 5; c++) {
            final cell = Rect.fromLTWH(page.left + c * cw + 3, page.top + page.height * 0.25 + r * ch + 2, cw - 6, ch - 4);
            final done = (r * 5 + c) < 11 && (r * 5 + c) % 3 != 2;
            canvas.drawRRect(RRect.fromRectAndRadius(cell, const Radius.circular(3)),
                Paint()..color = done ? const Color(0xFFE9C46A) : const Color(0xFFE6E0D4));
          }
        }
        final sc = Offset(page.left + 2.5 * cw, page.top + page.height * 0.25 + 2.5 * ch);
        final star = Path();
        for (var i = 0; i < 10; i++) {
          final rr = i.isEven ? h * 0.12 : h * 0.05;
          final a = -math.pi / 2 + i * math.pi / 5;
          final q = sc + Offset(math.cos(a) * rr, math.sin(a) * rr);
          if (i == 0) {
            star.moveTo(q.dx, q.dy);
          } else {
            star.lineTo(q.dx, q.dy);
          }
        }
        canvas.drawPath(star..close(), Paint()..color = const Color(0xFFE8833A));
        break;
      case _ActionArt.colors:
        // mazzetta di campioni aperta a ventaglio
        final cols = [
          0xFF7B1F2A, 0xFFC8102E, 0xFFE65100, 0xFFF2C12E, 0xFF8BC34A, 0xFF2E7D32, 0xFF00838F, 0xFF1E88E5, 0xFF3949AB, 0xFF8E24AA,
        ];
        final pivot = Offset(cx, h * 0.98);
        for (var i = 0; i < cols.length; i++) {
          final a = -1.05 + i * 2.1 / (cols.length - 1);
          canvas.save();
          canvas.translate(pivot.dx, pivot.dy);
          canvas.rotate(a);
          final r = Rect.fromLTWH(-h * 0.11, -h * 0.92, h * 0.22, h * 0.92);
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)).shift(const Offset(1.5, 2)),
              Paint()
                ..color = const Color(0x55000000)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
          canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), Paint()..color = const Color(0xFFF8F5EE));
          final base = Color(cols[i]);
          for (var k = 0; k < 3; k++) {
            final t = 0.25 - k * 0.22;
            final col = Color.lerp(base, t > 0 ? Colors.white : Colors.black, t.abs())!;
            canvas.drawRect(Rect.fromLTWH(r.left + 2.5, r.top + 3 + k * h * 0.16, r.width - 5, h * 0.15), Paint()..color = col);
          }
          canvas.restore();
        }
        canvas.drawCircle(pivot - Offset(0, h * 0.06), h * 0.045, Paint()..color = const Color(0xFFB0A89A));
        canvas.drawCircle(pivot - Offset(0, h * 0.06), h * 0.02, Paint()..color = const Color(0xFF5A544C));
        break;
      case _ActionArt.patterns:
        // tre campioni di stoffa con motivi diversi
        final ids = ['scozzese', 'damasco_oro', 'fiori_misti'];
        final tint = [const Color(0xFFC8102E), const Color(0xFF1E3A8A), const Color(0xFFF48FB1)];
        for (var i = 0; i < 3; i++) {
          final r = Rect.fromCenter(center: Offset(cx - h * 0.28 + i * h * 0.28, h / 2 + (i - 1) * 4), width: h * 0.62, height: h * 0.8);
          canvas.save();
          canvas.translate(r.center.dx, r.center.dy);
          canvas.rotate((i - 1) * 0.16);
          canvas.translate(-r.center.dx, -r.center.dy);
          final rr = RRect.fromRectAndRadius(r, const Radius.circular(6));
          canvas.drawRRect(rr.shift(const Offset(0, 3)),
              Paint()
                ..color = const Color(0x66000000)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
          canvas.save();
          canvas.clipRRect(rr);
          canvas.translate(r.left, r.top);
          final d = PatternLibrary.instance.def(ids[i]);
          final p = d == null ? null : PatternLibrary.instance.paint(PatternSpec(ids[i], scale: r.width * 0.9 / d.size), tint[i]);
          canvas.drawRect(Offset.zero & r.size, p ?? (Paint()..color = tint[i]));
          canvas.restore();
          canvas.restore();
        }
        break;
      case _ActionArt.painting:
        // tela sul cavalletto e tavolozza
        final leg = Paint()
          ..color = const Color(0xFF8D6E4C)
          ..strokeWidth = h * 0.045
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(cx - h * 0.32, h * 0.98), Offset(cx, h * 0.02), leg);
        canvas.drawLine(Offset(cx + h * 0.32, h * 0.98), Offset(cx, h * 0.02), leg);
        final cv = Rect.fromCenter(center: Offset(cx, h * 0.42), width: h * 0.72, height: h * 0.56);
        _sheet(canvas, cv, color: const Color(0xFFF6F1E6));
        canvas.save();
        canvas.clipRect(cv.deflate(4));
        canvas.drawRect(cv, Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
              colors: [Color(0xFF8EC5FF), Color(0xFFFFE0B2)]).createShader(cv));
        canvas.drawCircle(cv.center + Offset(cv.width * 0.2, -cv.height * 0.12), cv.height * 0.12, Paint()..color = const Color(0xFFFFB74D));
        canvas.drawPath(
            Path()
              ..moveTo(cv.left, cv.bottom)
              ..quadraticBezierTo(cv.left + cv.width * 0.3, cv.top + cv.height * 0.45, cv.left + cv.width * 0.6, cv.bottom - cv.height * 0.2)
              ..quadraticBezierTo(cv.left + cv.width * 0.8, cv.top + cv.height * 0.55, cv.right, cv.bottom)
              ..close(),
            Paint()..color = const Color(0xFF558B2F));
        canvas.restore();
        canvas.drawLine(Offset(cx - h * 0.4, h * 0.72), Offset(cx + h * 0.4, h * 0.72), leg);
        // tavolozza
        final pal = Path()..addOval(Rect.fromCenter(center: Offset(cx + h * 0.5, h * 0.8), width: h * 0.5, height: h * 0.32));
        canvas.drawPath(pal, Paint()..color = const Color(0xFFD7B48A));
        for (final (o, col) in [
          (const Offset(-0.12, -0.05), const Color(0xFFE53935)),
          (const Offset(0.0, -0.09), const Color(0xFFFFEB3B)),
          (const Offset(0.12, -0.05), const Color(0xFF1E88E5)),
          (const Offset(0.1, 0.06), const Color(0xFF43A047)),
        ]) {
          canvas.drawCircle(Offset(cx + h * 0.5, h * 0.8) + o * h, h * 0.04, Paint()..color = col);
        }
        break;
      case _ActionArt.marmo:
        // foglio marmorizzato: bande di colore pettinate a onde
        final r = Rect.fromCenter(center: Offset(cx, h / 2), width: h * 0.95, height: h * 0.95);
        _sheet(canvas, r, angle: -0.05);
        canvas.save();
        canvas.translate(r.center.dx, r.center.dy);
        canvas.rotate(-0.05);
        final q = Rect.fromCenter(center: Offset.zero, width: r.width - 8, height: r.height - 8);
        canvas.clipRRect(RRect.fromRectAndRadius(q, const Radius.circular(3)));
        const cols = [Color(0xFF1F4E8C), Color(0xFFE9B949), Color(0xFFC0392B), Color(0xFF2E8B74), Color(0xFFF4EFE6)];
        final bh = q.height / 9;
        for (var b = -1; b < 10; b++) {
          final path = Path();
          for (var i = 0; i <= 40; i++) {
            final x = q.left + q.width * i / 40;
            final y = q.top + b * bh + math.sin(i / 40 * math.pi * 4 + b * 0.7) * bh * 0.55 +
                math.sin(i / 40 * math.pi * 13) * bh * 0.18;
            if (i == 0) {
              path.moveTo(x, y);
            } else {
              path.lineTo(x, y);
            }
          }
          path
            ..lineTo(q.right, q.bottom + bh)
            ..lineTo(q.left, q.bottom + bh)
            ..close();
          canvas.drawPath(path, Paint()..color = cols[(b + 5) % cols.length]);
        }
        canvas.restore();
        break;
      case _ActionArt.centrifuga:
        // disco bianco con schizzi di colore trascinati in spirale
        final ct = Offset(cx, h * 0.5);
        final r = h * 0.44;
        canvas.drawCircle(ct + const Offset(1, 4), r,
            Paint()
              ..color = const Color(0x66000000)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
        canvas.drawCircle(ct, r, Paint()..color = const Color(0xFFF8F5EE));
        const cols = [Color(0xFFE5533D), Color(0xFF2F6FDB), Color(0xFFF2B33D), Color(0xFF3BA776), Color(0xFF9B59B6)];
        for (var k = 0; k < 15; k++) {
          final a0 = k * 2.399;
          final d0 = r * (0.12 + 0.18 * ((k * 37) % 5) / 4);
          final path = Path();
          for (var i = 0; i <= 18; i++) {
            final t = i / 18;
            final d = d0 + (r * 0.92 - d0) * t;
            final a = a0 + t * 0.9;
            final p = ct + Offset(math.cos(a), math.sin(a)) * d;
            if (i == 0) {
              path.moveTo(p.dx, p.dy);
            } else {
              path.lineTo(p.dx, p.dy);
            }
          }
          canvas.drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeCap = StrokeCap.round
                ..strokeWidth = h * (0.035 - 0.002 * (k % 4))
                ..color = cols[k % cols.length]);
          canvas.drawCircle(ct + Offset(math.cos(a0), math.sin(a0)) * d0, h * 0.04, Paint()..color = cols[k % cols.length]);
        }
        canvas.drawCircle(ct, h * 0.035, Paint()..color = const Color(0xFF8A8F98));
        break;
      case _ActionArt.lavagna:
        // lavagna a manopole: cornice rossa, schermo grigio, due manopole bianche
        final fr = Rect.fromCenter(center: Offset(cx, h * 0.5), width: h * 1.25, height: h * 0.95);
        canvas.drawRRect(RRect.fromRectAndRadius(fr.shift(const Offset(1, 4)), Radius.circular(h * 0.1)),
            Paint()
              ..color = const Color(0x66000000)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
        canvas.drawRRect(RRect.fromRectAndRadius(fr, Radius.circular(h * 0.1)), Paint()..color = const Color(0xFFC8352E));
        final sc = Rect.fromLTRB(fr.left + h * 0.1, fr.top + h * 0.09, fr.right - h * 0.1, fr.bottom - h * 0.25);
        canvas.drawRRect(RRect.fromRectAndRadius(sc, Radius.circular(h * 0.03)), Paint()..color = const Color(0xFFC9CBC6));
        final scr = Path()..moveTo(sc.left + sc.width * 0.12, sc.bottom - sc.height * 0.2);
        final passi = [(0.0, -0.45), (0.22, 0.0), (0.0, 0.3), (0.2, 0.0), (0.0, -0.55), (0.25, 0.0)];
        var pt = Offset(sc.left + sc.width * 0.12, sc.bottom - sc.height * 0.2);
        for (final (dx, dy) in passi) {
          pt += Offset(dx * sc.width, dy * sc.height);
          scr.lineTo(pt.dx, pt.dy);
        }
        canvas.drawPath(
            scr,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.6
              ..strokeJoin = StrokeJoin.round
              ..color = const Color(0xFF55585A));
        for (final x in [fr.left + h * 0.16, fr.right - h * 0.16]) {
          final kc = Offset(x, fr.bottom - h * 0.12);
          canvas.drawCircle(kc + const Offset(0, 1.5), h * 0.075, Paint()..color = const Color(0x55000000));
          canvas.drawCircle(kc, h * 0.075, Paint()..color = const Color(0xFFF4F1EA));
          canvas.drawCircle(kc, h * 0.035, Paint()..color = const Color(0xFFDAD5CB));
        }
        break;
      case _ActionArt.machine:
        _sheet(canvas, Rect.fromCenter(center: Offset(cx, h / 2), width: h * 0.95, height: h * 0.95), angle: -0.05);
        break;
      case _ActionArt.spiro:
        ToolGlyphPainter(ToolGlyph.spiro, const Color(0xFFFFB074))
            .paint(_shifted(canvas, Offset(cx - h / 2, 0)), Size.square(h));
        canvas.restore();
        break;
    }
  }

  Canvas _shifted(Canvas c, Offset o) {
    c.save();
    c.translate(o.dx, o.dy);
    return c;
  }

  void _text(Canvas c, String s, Offset center, double size, Color color) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(color: color, fontSize: size, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _ActionArtPainter old) => old.art != art;
}

class _ArtCard extends StatelessWidget {
  final ArtworkMeta meta;
  final File thumb;
  final VoidCallback onOpen;
  final void Function(String action, Rect? origin) onAction;
  const _ArtCard({required this.meta, required this.thumb, required this.onOpen, required this.onAction});

  PopupMenuItem<String> _item(String v, IconData icon, String text, {Color? color}) => PopupMenuItem(
        value: v,
        height: 40,
        child: Row(children: [
          Icon(icon, size: 18, color: color ?? Studio.textDim),
          const SizedBox(width: 12),
          Text(text, style: Studio.body.copyWith(color: color)),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    return _HoverCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Container(
              color: Studio.isLight ? const Color(0xFFEFE8DC) : const Color(0xFF2B2A30),
              padding: const EdgeInsets.all(12),
              child: Center(
                child: thumb.existsSync()
                    ? DecoratedBox(
                        decoration: const BoxDecoration(
                          boxShadow: [BoxShadow(color: Color(0x80000000), blurRadius: 10, offset: Offset(0, 4))],
                        ),
                        child: Image.file(
                          thumb,
                          key: ValueKey('${meta.id}-${meta.modified.millisecondsSinceEpoch}'),
                          fit: BoxFit.contain,
                          gaplessPlayback: true,
                        ),
                      )
                    : Icon(Icons.image_outlined, size: 40, color: Studio.textFaint),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 2, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(meta.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Studio.text, fontSize: 13.5, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(dataBreve(meta.modified), style: TextStyle(color: Studio.textFaint, fontSize: 11.5)),
                    ],
                  ),
                ),
                Builder(builder: (bctx) {
                  return PopupMenuButton<String>(
                    tooltip: 'Azioni',
                    icon: Icon(Icons.more_horiz_rounded, color: Studio.textDim),
                    onSelected: (a) {
                      final box = bctx.findRenderObject() as RenderBox?;
                      final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
                      onAction(a, origin);
                    },
                    itemBuilder: (_) => [
                      _item('open', Icons.open_in_new_rounded, 'Apri'),
                      _item('rename', Icons.drive_file_rename_outline_rounded, 'Rinomina'),
                      _item('duplicate', Icons.copy_rounded, 'Duplica'),
                      _item('ricetta', Icons.receipt_long_rounded, 'Come l\'ho fatto'),
                      _item('folder', Icons.drive_file_move_outline, 'Sposta in cartella…'),
                      _item('export', Icons.ios_share_rounded, 'Esporta immagine'),
                      const PopupMenuDivider(),
                      _item('delete', Icons.delete_outline_rounded, 'Elimina', color: const Color(0xFFFF6B6B)),
                    ],
                  );
                }),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PagePreview extends CustomPainter {
  final ColoringPage page;
  _PagePreview(this.page);

  /// Disegni registrati una volta sola: la griglia resta fluida anche con le pagine ricche.
  static final Map<String, ui.Picture> _cache = {};

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / page.width;
    final pic = _cache.putIfAbsent(page.name, () {
      final rec = ui.PictureRecorder();
      page.draw(Canvas(rec), Size(page.width.toDouble(), page.height.toDouble()));
      return rec.endRecording();
    });
    canvas.save();
    canvas.scale(s);
    canvas.drawPicture(pic);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PagePreview old) => old.page != page;
}


/// Griglia con le file sempre piene: in ogni sezione si sceglie il numero di colonne
/// che divide esattamente i riquadri, così sono tutti uguali e nessuna fila resta a metà.
Widget _gridPiena(List<Widget> tiles, {double larghezza = 230, double altezza = 176}) =>
    SliverLayoutBuilder(builder: (context, cons) {
      const pad = 24.0, gap = 14.0;
      final w = cons.crossAxisExtent - 2 * pad;
      final n = tiles.length;
      // sul telefono bastano riquadri più stretti, così stanno in due per fila
      final minimo = w < 700 ? 150.0 : larghezza;
      final maxCol = math.max(1, ((w + gap) / (minimo + gap)).floor());
      var c = 1;
      for (var k = math.min(n, maxCol); k >= 1; k--) {
        if (n % k == 0) {
          c = k;
          break;
        }
      }
      // un numero che non si divide (5, 7…): meglio una fila incompleta che riquadri enormi
      if (c == 1 && n > 3 && maxCol > 1) c = math.min(n, maxCol);
      return SliverPadding(
        padding: const EdgeInsets.symmetric(horizontal: pad),
        sliver: SliverGrid(
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: c,
            mainAxisExtent: c == 1 && w < 700 ? altezza * 0.8 : altezza,
            mainAxisSpacing: gap,
            crossAxisSpacing: gap,
          ),
          delegate: SliverChildListDelegate(tiles),
        ),
      );
    });

/// Una cartella di strumenti nella home.
class _Cartella {
  final String titolo;
  final String sottotitolo;
  final List<Color> gradient;
  final List<_Action> strumenti;
  const _Cartella(this.titolo, this.sottotitolo, this.gradient, this.strumenti);
}

/// Miniatura di uno strumento, come un foglietto della pila.
class _Foglietto extends StatelessWidget {
  final _Action action;
  static const double w = 76, h = 76;
  const _Foglietto(this.action);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        color: action.machine != null ? Studio.paper : null,
        gradient: action.machine != null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: Studio.tinte(action.gradient),
              ),
        border: Border.all(color: const Color(0x22000000)),
        boxShadow: [
          BoxShadow(color: Studio.palette.shadow, blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: action.machine != null
            ? Center(child: MachinePreview(kind: action.machine!, size: h - 12, color: const Color(0xFF27407A)))
            : CustomPaint(painter: _ActionArtPainter(action.art)),
      ),
    );
  }
}

/// Riquadro-cartella: una pila di foglietti che al passaggio si apre a ventaglio.
class _FolderCard extends StatefulWidget {
  final _Cartella cartella;
  const _FolderCard({required this.cartella});

  @override
  State<_FolderCard> createState() => _FolderCardState();
}

class _FolderCardState extends State<_FolderCard> {
  bool hover = false;

  void _apri() {
    Navigator.of(context).push(PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, __, ___) => _CartellaScreen(cartella: widget.cartella),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
          child: child,
        ),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cartella;
    final pila = c.strumenti.take(3).toList().reversed.toList();
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: _HoverCard(
        onTap: _apri,
        gradient: c.gradient,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Stack(children: [
                Positioned.fill(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: hover ? 1 : 0),
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutBack,
                    builder: (context, v, _) => Stack(alignment: Alignment.center, children: [
                      for (var i = 0; i < pila.length; i++)
                        () {
                          // 0 = dietro, l'ultimo = davanti
                          final pos = pila.length == 1 ? 0.0 : i / (pila.length - 1) * 2 - 1;
                          final dietro = (pila.length - 1 - i).toDouble();
                          return Transform.translate(
                            offset: Offset(pos * (24 + 22 * v), -dietro * (3 - 2 * v) + (4 + 6 * v) * pos.abs()),
                            child: Transform.rotate(
                              angle: pos * (0.13 + 0.12 * v),
                              child: _Foglietto(pila[i]),
                            ),
                          );
                        }(),
                    ]),
                  ),
                ),
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Studio.ink(0x22),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Studio.ink(0x22)),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.layers_outlined, size: 13, color: Studio.textDim),
                      const SizedBox(width: 4),
                      Text('${c.strumenti.length}',
                          style: TextStyle(color: Studio.text, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            Text(c.titolo, maxLines: 1, overflow: TextOverflow.ellipsis, style: Studio.titolo(16)),
            const SizedBox(height: 3),
            Text(c.sottotitolo,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
          ]),
        ),
      ),
    );
  }
}

/// La cartella aperta: i riquadri degli strumenti escono dalla pila a ventaglio.
class _CartellaScreen extends StatefulWidget {
  final _Cartella cartella;
  const _CartellaScreen({required this.cartella});

  @override
  State<_CartellaScreen> createState() => _CartellaScreenState();
}

class _CartellaScreenState extends State<_CartellaScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: Duration(milliseconds: 420 + 70 * widget.cartella.strumenti.length))
        ..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cartella;
    final n = c.strumenti.length;
    return Scaffold(
      backgroundColor: Studio.bgDeep,
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(center: const Alignment(-0.7, -1.1), radius: 1.6, colors: Studio.fondoPagina),
        ),
        child: SafeArea(
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 18, 24, 6),
                child: Row(children: [
                  StudioIconButton(
                    icon: Icons.arrow_back_rounded,
                    tooltip: 'Indietro',
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Strumenti', style: TextStyle(color: Studio.textDim, fontSize: 13)),
                      Text(c.titolo, style: Studio.titolo(30)),
                    ]),
                  ),
                ]),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 0, 28, 16),
                child: Text('${c.sottotitolo} · $n ${n == 1 ? 'strumento' : 'strumenti'}',
                    style: TextStyle(color: Studio.textDim, fontSize: 14)),
              ),
            ),
            _gridPiena([
              for (var i = 0; i < n; i++)
                AnimatedBuilder(
                  animation: _a,
                  builder: (context, child) {
                    final start = (i * 0.09).clamp(0.0, 0.6);
                    final v = Curves.easeOutBack
                        .transform(((_a.value - start) / (1 - start) * 1.6).clamp(0.0, 1.0));
                    final o = ((_a.value - start) / (1 - start) * 3).clamp(0.0, 1.0);
                    return Opacity(
                      opacity: o,
                      child: Transform.translate(
                        offset: Offset(-(1 - v) * 40 * (i % 4), -(1 - v) * 60),
                        child: Transform.rotate(
                          angle: (1 - v) * (i.isEven ? -0.18 : 0.14),
                          child: Transform.scale(scale: 0.8 + 0.2 * v, child: child),
                        ),
                      ),
                    );
                  },
                  child: _ActionCard(action: c.strumenti[i]),
                ),
            ]),
            const SliverToBoxAdapter(child: SizedBox(height: 40)),
          ]),
        ),
      ),
    );
  }
}
