import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_services.dart';
import '../engine/brushes.dart';
import '../engine/colori_immagine.dart';
import '../engine/document.dart';
import '../engine/image_formats.dart';
import '../engine/lessons.dart';
import '../engine/paper.dart';
import '../engine/shapes.dart';
import '../engine/symmetry.dart';
import 'canvas_view.dart';
import 'color_picker.dart';
import 'dialogs.dart';
import 'drop_zone.dart';
import 'editor_controller.dart';
import 'adjust_panel.dart';
import 'export_sheet.dart';
import 'guide_panel.dart';
import 'shortcuts.dart';
import 'stamp_picker.dart';
import '../engine/guides.dart';
import 'select_bar.dart';
import 'text_sign.dart';
import 'timelapse_screen.dart';
import 'timeline_bar.dart';
import 'zoom_bar.dart';
import 'layers_panel.dart';
import 'machine_bar.dart';
import '../engine/machines.dart';
import 'reference.dart';
import 'ricetta_sheet.dart';
import 'theme.dart';
import 'tool_panels.dart';

class EditorScreen extends StatefulWidget {
  final AppServices app;
  final CanvasDocument doc;
  final EditorTool? initialTool;
  final MachineKind? initialMachine;
  final Lesson? lesson;

  /// Foto modello già caricata (usata dalle anteprime automatiche).
  final ReferenceState? reference;
  const EditorScreen(
      {super.key, required this.app, required this.doc, this.initialTool, this.initialMachine, this.lesson, this.reference});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final EditorController ctrl;
  BrushCategory? openCategory;
  bool showFillOptions = false;
  bool? colorDockOpen;
  Offset? refPos;

  Widget _refPanel(BoxConstraints cons, {required bool compact, required double defaultLeft, required double defaultTop}) {
    // Sempre un Positioned: un figlio non posizionato ridurrebbe lo Stack a zero.
    if (!ctrl.ref.loaded) return const Positioned(left: 0, top: 0, child: SizedBox.shrink());
    final w = compact ? 170.0 : 270.0;
    final p = refPos ?? Offset(defaultLeft, defaultTop);
    final pos = Offset(
      p.dx.clamp(0.0, math.max(0.0, cons.maxWidth - w - 16)),
      p.dy.clamp(0.0, math.max(0.0, cons.maxHeight - 120)),
    );
    return Positioned(
      left: pos.dx,
      top: pos.dy,
      child: ReferencePanel(
        ref: ctrl.ref,
        width: w,
        onDrag: (d) => setState(() => refPos = pos + d.delta),
        onChange: () => setState(() {}),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    ctrl = EditorController(widget.app, widget.doc,
        initialTool: widget.initialTool, initialMachine: widget.initialMachine, lesson: widget.lesson, reference: widget.reference);
    widget.app.store.conflitto.addListener(_conflitto);
  }

  /// Il disegno era stato modificato su un altro dispositivo: le modifiche fatte qui sono diventate una copia.
  void _conflitto() {
    final c = widget.app.store.conflitto.value;
    if (c == null || !mounted || c.$2 != widget.doc.name) return;
    widget.app.store.conflitto.value = null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 10),
      content: Text('«${c.$1}» era stato modificato su un altro dispositivo. Per non perdere niente, '
          'le modifiche fatte qui continuano in una copia: «${c.$2}».'),
    ));
    setState(() {});
  }

  @override
  void dispose() {
    widget.app.store.conflitto.removeListener(_conflitto);
    ctrl.stopSpiroAnim();
    final doc = widget.doc;
    if (doc.dirty || doc.pending.isNotEmpty) widget.app.store.save(doc);
    ctrl.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    ctrl.stopSpiroAnim();
    ctrl.commitSelection();
    await withBusy(context, ctrl.save(), message: 'Salvataggio…');
    if (mounted) Navigator.of(context).pop();
  }

  /// Immagine trascinata sul foglio: nuovo livello, da sistemare sul livello attivo o foto modello.
  Future<void> _rilasciati(List<FileRilasciato> file) async {
    final f = file.first;
    if (f.bytes.length > 4 && f.bytes[0] == 0x25 && f.bytes[1] == 0x50 && f.bytes[2] == 0x44 && f.bytes[3] == 0x46) {
      showMessage(context, 'I PDF si aprono dalla galleria: trascinarli lì o usare «Importa».');
      return;
    }
    final ui.Image img;
    try {
      img = await withBusy(context, apriImmagine(f.bytes, latoSvg: math.max(widget.doc.width, widget.doc.height)),
          message: 'Apertura dell\'immagine…');
    } catch (_) {
      if (mounted) showMessage(context, 'Formato di immagine non riconosciuto.');
      return;
    }
    if (!mounted) return;
    final doc = widget.doc;
    final pieno = doc.layers.length >= doc.limiteLivelli;
    final scelta = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('«${f.nome}»'),
        children: [
          SimpleDialogOption(
            onPressed: pieno ? null : () => Navigator.pop(ctx, 'livello'),
            child: ListTile(
              enabled: !pieno,
              leading: const Icon(Icons.layers_outlined),
              title: Text(doc.animazione ? 'Nuovo fotogramma' : 'Nuovo livello'),
              subtitle: Text(pieno ? 'Si è raggiunto il numero massimo' : 'Adattata al foglio, sopra il livello attivo'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'sposta'),
            child: const ListTile(
              leading: Icon(Icons.open_with_rounded),
              title: Text('Sul livello attivo'),
              subtitle: Text('Da spostare, ingrandire e ruotare prima di fissarla'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'modello'),
            child: const ListTile(
              leading: Icon(Icons.photo_rounded),
              title: Text('Foto modello da copiare'),
              subtitle: Text('Nel riquadro accanto al foglio, non si disegna sopra'),
            ),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (scelta) {
      case 'livello':
        final nome = f.nome.contains('.') ? f.nome.substring(0, f.nome.lastIndexOf('.')) : f.nome;
        await ctrl.layerAction((d) => d.addImageLayer(img, nome));
        img.dispose();
      case 'sposta':
        final s = math.min(1.0, math.min(doc.width * 0.8 / img.width, doc.height * 0.8 / img.height));
        if (s < 1) {
          final r = await ridimensiona(img, (img.width * s).round(), (img.height * s).round());
          img.dispose();
          ctrl.selectTool(EditorTool.select);
          ctrl.insertFloating(r);
        } else {
          ctrl.selectTool(EditorTool.select);
          ctrl.insertFloating(img);
        }
      case 'modello':
        await ctrl.ref.setImage(img);
        setState(() {});
      default:
        img.dispose();
    }
  }

  void _closePopovers() => setState(() {
        openCategory = null;
        showFillOptions = false;
      });

  void _onCategory(BrushCategory cat) {
    setState(() {
      showFillOptions = false;
      if (ctrl.tool == EditorTool.brush && ctrl.brush.category == cat) {
        openCategory = openCategory == cat ? null : cat;
      } else {
        ctrl.selectBrush(ctrl.lastOfCategory[cat] ?? brushesOf(cat).first);
        openCategory = cat;
      }
    });
  }

  void _onFill() {
    setState(() {
      openCategory = null;
      if (ctrl.tool == EditorTool.fill) {
        showFillOptions = !showFillOptions;
      } else {
        ctrl.selectTool(EditorTool.fill);
        showFillOptions = true;
      }
    });
  }

  void _onSelect() {
    _closePopovers();
    ctrl.selectTool(ctrl.tool == EditorTool.select ? EditorTool.brush : EditorTool.select);
  }

  void _onPicker() {
    _closePopovers();
    ctrl.selectTool(EditorTool.picker);
  }

  void _onSpiro() {
    _closePopovers();
    ctrl.selectTool(ctrl.tool == EditorTool.spiro ? EditorTool.brush : EditorTool.spiro);
  }

  void _onMachine() {
    _closePopovers();
    showMachinePicker(context, ctrl);
  }

  bool get _barra => ctrl.tool == EditorTool.spiro || ctrl.tool == EditorTool.machine;

  // -------------------------------------------------------------------------
  // Esportazione e menu

  Future<void> _export({required bool share, Rect? origin}) async {
    final doc = ctrl.doc;
    final bytes = await withBusy(context, doc.exportPng(), message: 'Preparazione dell\'immagine…');
    final safe = doc.name.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ _\-]'), '').trim();
    await shareArtwork(bytes, '${safe.isEmpty ? 'Disegno' : safe}.png', ExportFormat.png, origin);
  }

  Rect? _originOf(BuildContext c) {
    final box = c.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _menu(String v, BuildContext buttonContext) async {
    final doc = ctrl.doc;
    switch (v) {
      case 'fit':
        ctrl.fit();
        break;
      case 'save':
        await showSaveSheet(context, doc, origin: _originOf(buttonContext));
        break;
      case 'share':
        await _export(share: true, origin: _originOf(buttonContext));
        break;
      case 'anim':
        if (!ctrl.doc.animazione) {
          final ok = await confirm(
              context,
              'Animazione',
              'Ogni livello diventa un fotogramma: se ne vede uno alla volta, con i vicini in trasparenza '
                  '(«carta velina»). Si possono aggiungere fino a 36 fotogrammi e riprodurli o esportarli come GIF. '
                  'Si può tornare ai livelli in ogni momento.',
              ok: 'Comincia');
          if (!ok) return;
        }
        ctrl.attivaAnimazione(!ctrl.doc.animazione);
        break;
      case 'keys':
        await mostraScorciatoie(context, _scorciatoie.where((s) => s.tasti.isNotEmpty).toList());
        break;
      case 'adjust':
        ctrl.iniziaRegolazioni();
        break;
      case 'text':
        final spec = await showTestoDialog(context, ctrl.color);
        if (spec == null || !mounted) return;
        ctrl.insertFloating(await renderTesto(spec, ctrl.color, doc.width));
        break;
      case 'sign':
      case 'newSign':
        final root = widget.app.store.root;
        if (v == 'newSign' || !await firmaFile(root).exists()) {
          if (!mounted) return;
          if (!await showFirmaPad(context, root)) return;
        }
        final img = await loadFirma(root, ctrl.color, doc.width * 0.28);
        if (img == null || !mounted) return;
        // in basso a destra, come si firma un quadro
        ctrl.insertFloating(img,
            at: Offset(doc.width - img.width / 2 - doc.width * 0.05, doc.height - img.height / 2 - doc.height * 0.05));
        break;
      case 'ricetta':
        final img = await doc.compositeImage(maxSide: 360);
        final cols = await coloriPrincipali(img);
        img.dispose();
        if (!mounted) return;
        await showRicetta(
          context,
          titolo: ctrl.app.store.items.where((m) => m.id == doc.id).firstOrNull?.name ?? 'questo disegno',
          ricetta: doc.ricetta,
          coloriImmagine: cols,
          settings: ctrl.app.settings,
          onRiusa: ctrl.riusaVoce,
          onColore: ctrl.setColor,
          onRivedi: doc.timelapse.frames.isEmpty ? null : () => _menu('replay', context),
        );
        break;
      case 'replay':
        await doc.timelapse.idle();
        if (!mounted) return;
        await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => TimelapseScreen(doc: doc)));
        break;
      case 'ref':
        if (ctrl.ref.loaded) {
          ctrl.ref.clear();
        } else {
          await pickReference(context, ctrl.ref);
        }
        setState(() {});
        break;
      case 'paper':
        final p = await pickPaper(context, widget.app.textures, doc.paper);
        if (p != null) {
          await doc.setPaper(p, widget.app.textures);
          ctrl.repaint.ping();
          ctrl.save();
        }
        break;
      case 'lines':
        doc.linePlacement = doc.linePlacement == LinePlacement.above ? LinePlacement.below : LinePlacement.above;
        doc.dirty = true;
        ctrl.repaint.ping();
        setState(() {});
        break;
      case 'hideLines':
        doc.linesVisible = !doc.linesVisible;
        doc.dirty = true;
        ctrl.repaint.ping();
        setState(() {});
        break;
      case 'rename':
        final n = await askText(context, title: 'Rinomina disegno', initial: doc.name);
        if (n != null && n.isNotEmpty) {
          doc.name = n;
          doc.dirty = true;
          setState(() {});
          ctrl.save();
        }
        break;
      case 'clear':
        if (await confirm(context, 'Cancellare il colore del livello?',
            'Viene rimosso il colore steso sul livello attivo; gli altri livelli, la carta e il disegno restano. L\'operazione si può annullare.',
            ok: 'Cancella')) {
          ctrl.clearAll();
        }
        break;
      case 'reset':
        final daColorare = doc.lines != null;
        if (await confirm(
            context,
            daColorare ? 'Ripristinare il disegno?' : 'Ripristinare il foglio bianco?',
            daColorare
                ? 'Viene tolto tutto il colore da tutti i livelli: resta solo il disegno da colorare, come all\'inizio.'
                : 'Viene cancellato tutto ciò che è stato disegnato, su tutti i livelli: resta il foglio bianco.',
            ok: 'Ripristina')) {
          await ctrl.ripristina();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            duration: const Duration(seconds: 8),
            content: Text(daColorare ? 'Disegno ripristinato.' : 'Foglio ripristinato.'),
            action: SnackBarAction(label: 'Annulla', onPressed: () => ctrl.undo()),
          ));
        }
        break;
      case 'settings':
        await showSettingsDialog(context, widget.app.settings);
        ctrl.settingsChanged();
        break;
    }
  }

  PopupMenuItem<String> _item(String value, IconData icon, String text) => PopupMenuItem(
        value: value,
        height: 42,
        child: Row(children: [
          Icon(icon, size: 19, color: Studio.textDim),
          const SizedBox(width: 12),
          Text(text, style: Studio.body),
        ]),
      );

  Widget _moreMenu({required bool compact}) {
    final doc = ctrl.doc;
    return Builder(builder: (bctx) {
      return PopupMenuButton<String>(
        tooltip: 'Altro',
        icon: Icon(Icons.more_horiz_rounded, color: Studio.text),
        position: PopupMenuPosition.under,
        onSelected: (v) => _menu(v, bctx),
        itemBuilder: (_) => [
          if (compact) _item('fit', Icons.fit_screen_rounded, 'Adatta alla finestra'),
          _item('save', Icons.save_alt_rounded, 'Esporta (immagine, SVG, PDF…)'),
          _item('share', Icons.ios_share_rounded, 'Condividi…'),
          _item('replay', Icons.movie_creation_outlined, 'Rivedi il disegno'),
          _item('ricetta', Icons.receipt_long_rounded, 'Come l\'ho fatto'),
          _item('anim', Icons.animation_rounded, ctrl.doc.animazione ? 'Torna al disegno con i livelli' : 'Animazione (fotogrammi)'),
          const PopupMenuDivider(),
          _item('adjust', Icons.tune_rounded, 'Regola i colori del livello…'),
          if (!compact) _item('keys', Icons.keyboard_rounded, 'Scorciatoie da tastiera'),
          _item('text', Icons.text_fields_rounded, 'Aggiungi un testo…'),
          _item('sign', Icons.draw_rounded, 'Aggiungi la firma'),
          _item('newSign', Icons.edit_note_rounded, 'Cambia la firma…'),
          const PopupMenuDivider(),
          _item('ref', Icons.photo_rounded, ctrl.ref.loaded ? 'Togli la foto modello' : 'Foto modello da copiare…'),
          _item('paper', Icons.texture_rounded, 'Carta: ${doc.paper.label}'),
          if (doc.lines != null) ...[
            _item(
                'lines',
                Icons.layers_rounded,
                doc.linePlacement == LinePlacement.above
                    ? 'Disegno sotto il colore'
                    : 'Disegno sopra il colore'),
            _item('hideLines', doc.linesVisible ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                doc.linesVisible ? 'Nascondi il disegno' : 'Mostra il disegno'),
          ],
          _item('rename', Icons.drive_file_rename_outline_rounded, 'Rinomina'),
          _item('clear', Icons.delete_sweep_rounded, 'Cancella il colore del livello attivo'),
          _item('reset', Icons.restart_alt_rounded,
              doc.lines != null ? 'Ripristina il disegno com\'era all\'inizio' : 'Ripristina il foglio bianco'),
          const PopupMenuDivider(),
          _item('settings', Icons.tune_rounded, 'Impostazioni'),
        ],
      );
    });
  }

  // -------------------------------------------------------------------------
  // Barre

  static const _shapeIcons = {
    ShapeKind.libera: Icons.gesture_rounded,
    ShapeKind.linea: Icons.straighten_rounded,
    ShapeKind.cerchio: Icons.circle_outlined,
    ShapeKind.ellisse: Icons.egg_outlined,
    ShapeKind.rettangolo: Icons.crop_square_rounded,
    ShapeKind.triangolo: Icons.change_history_rounded,
    ShapeKind.poligono: Icons.hexagon_outlined,
    ShapeKind.stella: Icons.star_outline_rounded,
    ShapeKind.curva: Icons.timeline_rounded,
    ShapeKind.timbro: Icons.approval_rounded,
  };

  void _categoria(BrushCategory c) {
    setState(() {
      showFillOptions = false;
      openCategory = null;
    });
    ctrl.selectBrush(ctrl.lastOfCategory[c] ?? brushesOf(c).first);
  }

  void _esc() {
    if (ctrl.regolazioni != null) {
      ctrl.annullaRegolazioni();
    } else if (ctrl.floating != null) {
      ctrl.cancelSelection();
    } else if (openCategory != null || showFillOptions) {
      setState(() {
        openCategory = null;
        showFillOptions = false;
      });
    } else if (ctrl.layersOpen) {
      ctrl.toggleLayers();
    } else if (ctrl.guideOpen) {
      ctrl.toggleGuide();
    }
  }

  List<Scorciatoia> get _scorciatoie {
    final m = modTasto;
    return [
      Scorciatoia('$m+Z', 'Annulla', [mod(LogicalKeyboardKey.keyZ)], ctrl.undo),
      Scorciatoia('$m+Maiusc+Z / $m+Y', 'Ripeti',
          [mod(LogicalKeyboardKey.keyZ, shift: true), mod(LogicalKeyboardKey.keyY)], ctrl.redo),
      Scorciatoia('$m+S', 'Salva', [mod(LogicalKeyboardKey.keyS)], () => withBusy(context, ctrl.save(), message: 'Salvataggio…')),
      Scorciatoia('$m+E', 'Esporta (immagine, SVG, PDF…)', [mod(LogicalKeyboardKey.keyE)],
          () => showSaveSheet(context, ctrl.doc)),
      Scorciatoia('B', 'Matite', [const SingleActivator(LogicalKeyboardKey.keyB)], () => _categoria(BrushCategory.pencils)),
      Scorciatoia('P', 'Penne', [const SingleActivator(LogicalKeyboardKey.keyP)], () => _categoria(BrushCategory.pens)),
      Scorciatoia('M', 'Pennarelli', [const SingleActivator(LogicalKeyboardKey.keyM)], () => _categoria(BrushCategory.markers)),
      Scorciatoia('N', 'Pennelli', [const SingleActivator(LogicalKeyboardKey.keyN)], () => _categoria(BrushCategory.brushes)),
      Scorciatoia('E', 'Gomma', [const SingleActivator(LogicalKeyboardKey.keyE)], () => _categoria(BrushCategory.erasers)),
      Scorciatoia('G', 'Secchiello', [const SingleActivator(LogicalKeyboardKey.keyG)], () => ctrl.selectTool(EditorTool.fill)),
      Scorciatoia('I', 'Contagocce', [const SingleActivator(LogicalKeyboardKey.keyI)], () => ctrl.selectTool(EditorTool.picker)),
      Scorciatoia('S', 'Selezione e trasforma', [const SingleActivator(LogicalKeyboardKey.keyS)],
          () => ctrl.selectTool(EditorTool.select)),
      Scorciatoia('[ / ]', 'Pennello più piccolo / più grande',
          [const SingleActivator(LogicalKeyboardKey.bracketLeft), const SingleActivator(LogicalKeyboardKey.bracketRight)], () {}),
      Scorciatoia('L', 'Livelli', [const SingleActivator(LogicalKeyboardKey.keyL)], ctrl.toggleLayers),
      Scorciatoia('+ / −', 'Ingrandisci / riduci', [
        const SingleActivator(LogicalKeyboardKey.equal),
        const SingleActivator(LogicalKeyboardKey.add),
        const SingleActivator(LogicalKeyboardKey.numpadAdd),
      ], () => ctrl.zoomStep(1)),
      Scorciatoia('$m+0', 'Adatta alla finestra e raddrizza', [mod(LogicalKeyboardKey.digit0)], ctrl.fit),
      Scorciatoia('$m+1', 'Zoom al 100 %', [mod(LogicalKeyboardKey.digit1)], ctrl.zoom100),
      Scorciatoia('R / Maiusc+R', 'Ruota il foglio di 15° a destra / a sinistra', [const SingleActivator(LogicalKeyboardKey.keyR)],
          () => ctrl.ruotaVista(math.pi / 12)),
      Scorciatoia('F', 'Vista specchiata', [const SingleActivator(LogicalKeyboardKey.keyF)], ctrl.specchiaVista),
      Scorciatoia('Invio', 'Conferma la selezione', [const SingleActivator(LogicalKeyboardKey.enter)], ctrl.commitSelection),
      Scorciatoia('Canc', 'Elimina la parte selezionata',
          [const SingleActivator(LogicalKeyboardKey.delete), const SingleActivator(LogicalKeyboardKey.backspace)], ctrl.deleteSelection),
      Scorciatoia('Esc', 'Annulla la selezione o chiude i pannelli', [const SingleActivator(LogicalKeyboardKey.escape)], _esc),
      Scorciatoia('?', 'Questo elenco', [const SingleActivator(LogicalKeyboardKey.slash, shift: true)],
          () => mostraScorciatoie(context, _scorciatoie.where((s) => s.tasti.isNotEmpty).toList())),
      // varianti senza voce propria nell'elenco
      Scorciatoia('', '', [const SingleActivator(LogicalKeyboardKey.bracketLeft)], () => ctrl.size = math.max(0.5, ctrl.size / 1.2)),
      Scorciatoia('', '', [const SingleActivator(LogicalKeyboardKey.bracketRight)], () => ctrl.size = math.min(400, ctrl.size * 1.2)),
      Scorciatoia('', '', [const SingleActivator(LogicalKeyboardKey.minus), const SingleActivator(LogicalKeyboardKey.numpadSubtract)],
          () => ctrl.zoomStep(-1)),
      Scorciatoia('', '', [const SingleActivator(LogicalKeyboardKey.keyR, shift: true)], () => ctrl.ruotaVista(-math.pi / 12)),
    ];
  }

  Future<void> _sceltaForma(ShapeKind k) async {
    if (k == ShapeKind.timbro) {
      final id = await scegliTimbro(context, ctrl.color, ctrl.timbroId);
      if (id != null) ctrl.setTimbro(id);
      return;
    }
    ctrl.setShape(k);
    if (ctrl.tool != EditorTool.brush) ctrl.selectTool(EditorTool.brush);
  }

  Widget _shapeMenu() {
    final on = ctrl.shape != ShapeKind.libera;
    return PopupMenuButton<ShapeKind>(
      tooltip: 'Righello e forme',
      position: PopupMenuPosition.under,
      icon: Icon(on ? _shapeIcons[ctrl.shape] : Icons.architecture_rounded, color: on ? Studio.accent : Studio.text),
      onSelected: _sceltaForma,
      itemBuilder: (_) => [
        for (final k in ShapeKind.values) ...[
          if (k == ShapeKind.linea || k == ShapeKind.curva || k == ShapeKind.timbro) const PopupMenuDivider(),
          PopupMenuItem(
            value: k,
            height: 40,
            child: Row(children: [
              Icon(_shapeIcons[k], size: 19, color: ctrl.shape == k ? Studio.accent : Studio.textDim),
              const SizedBox(width: 12),
              Expanded(child: Text(k.label, style: Studio.body)),
              if (ctrl.shape == k) Icon(Icons.check_rounded, size: 18, color: Studio.accent),
            ]),
          ),
        ],
        PopupMenuItem(
          enabled: false,
          height: 36,
          child: Text('Trascinare dal punto di partenza. Con Maiusc: angoli a 15°, cerchi e quadrati perfetti.',
              style: Studio.body.copyWith(fontSize: 12, color: Studio.textDim)),
        ),
      ],
    );
  }

  Widget _symmetryMenu() {
    final on = ctrl.symmetry != SymmetryMode.nessuna;
    return PopupMenuButton<String>(
      tooltip: 'Simmetria',
      position: PopupMenuPosition.under,
      icon: Icon(ctrl.symmetry == SymmetryMode.mandala ? Icons.filter_vintage_rounded : Icons.flip_rounded,
          color: on ? Studio.accent : Studio.text),
      onSelected: (v) {
        if (v == 'specchio') {
          ctrl.setSymmetry(SymmetryMode.mandala, specchio: !ctrl.specchio);
        } else if (v.startsWith('m')) {
          ctrl.setSymmetry(SymmetryMode.mandala, spicchi: int.parse(v.substring(1)));
        } else {
          ctrl.setSymmetry(SymmetryMode.values.byName(v));
        }
        if (ctrl.guided && ctrl.symmetry != SymmetryMode.nessuna) {
          showMessage(context, 'La simmetria vale nella modalità Libera.');
        }
      },
      itemBuilder: (_) {
        PopupMenuItem<String> it(String v, IconData icon, String text, bool sel) => PopupMenuItem(
              value: v,
              height: 40,
              child: Row(children: [
                Icon(icon, size: 19, color: sel ? Studio.accent : Studio.textDim),
                const SizedBox(width: 12),
                Expanded(child: Text(text, style: Studio.body)),
                if (sel) Icon(Icons.check_rounded, size: 18, color: Studio.accent),
              ]),
            );
        final m = ctrl.symmetry;
        return [
          it('nessuna', Icons.block_rounded, 'Nessuna simmetria', m == SymmetryMode.nessuna),
          it('verticale', Icons.flip_rounded, 'Specchio verticale', m == SymmetryMode.verticale),
          it('orizzontale', Icons.flip_rounded, 'Specchio orizzontale', m == SymmetryMode.orizzontale),
          it('quattro', Icons.grid_view_rounded, 'Quattro quadranti', m == SymmetryMode.quattro),
          const PopupMenuDivider(),
          for (final n in [4, 6, 8, 12, 16])
            it('m$n', Icons.filter_vintage_rounded, 'Mandala a $n spicchi', m == SymmetryMode.mandala && ctrl.spicchi == n),
          it('specchio', Icons.auto_awesome_rounded, 'Caleidoscopio (spicchi speculari)', ctrl.specchio),
        ];
      },
    );
  }

  Future<void> _aidsSheet() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Studio.panelSolid,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: ListenableBuilder(
            listenable: ctrl,
            builder: (ctx, _) {
              Widget chip(String label, IconData icon, bool sel, VoidCallback onTap) => ChoiceChip(
                    avatar: Icon(icon, size: 17, color: sel ? Studio.accent : Studio.textDim),
                    label: Text(label),
                    selected: sel,
                    showCheckmark: false,
                    onSelected: (_) => onTap(),
                  );
              final m = ctrl.symmetry;
              void sym(SymmetryMode mode, {int? n}) => ctrl.setSymmetry(mode, spicchi: n);
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Righello e forme', style: Studio.title),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final k in ShapeKind.values)
                      chip(k.label, _shapeIcons[k]!, ctrl.shape == k, () {
                        if (k == ShapeKind.timbro) Navigator.pop(ctx);
                        _sceltaForma(k);
                      }),
                  ]),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      ctrl.toggleGuide();
                    },
                    icon: const Icon(Icons.grid_4x4_rounded),
                    label: const Text('Guide e prospettiva…'),
                  ),
                  const SizedBox(height: 18),
                  Text('Simmetria', style: Studio.title),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    chip('Nessuna', Icons.block_rounded, m == SymmetryMode.nessuna, () => sym(SymmetryMode.nessuna)),
                    chip('Verticale', Icons.flip_rounded, m == SymmetryMode.verticale, () => sym(SymmetryMode.verticale)),
                    chip('Orizzontale', Icons.flip_rounded, m == SymmetryMode.orizzontale, () => sym(SymmetryMode.orizzontale)),
                    chip('Quattro quadranti', Icons.grid_view_rounded, m == SymmetryMode.quattro, () => sym(SymmetryMode.quattro)),
                    for (final n in [4, 6, 8, 12, 16])
                      chip('Mandala $n', Icons.filter_vintage_rounded, m == SymmetryMode.mandala && ctrl.spicchi == n,
                          () => sym(SymmetryMode.mandala, n: n)),
                    chip('Caleidoscopio', Icons.auto_awesome_rounded, ctrl.specchio,
                        () => ctrl.setSymmetry(SymmetryMode.mandala, specchio: !ctrl.specchio)),
                  ]),
                ]),
              );
            },
          ),
        ),
      );

  Future<void> _layersSheet() => showModalBottomSheet<void>(
        context: context,
        backgroundColor: Studio.panelSolid,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Center(child: LayersPanel(ctrl: ctrl)),
          ),
        ),
      );

  Widget _topBar({required bool compact}) {
    final doc = ctrl.doc;
    final left = StudioPanel(
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        StudioIconButton(icon: Icons.arrow_back_ios_new_rounded, tooltip: 'Galleria', onPressed: _close),
        if (!compact)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Padding(
              padding: const EdgeInsets.only(right: 14),
              child: Text(doc.name, style: Studio.title, overflow: TextOverflow.ellipsis),
            ),
          ),
      ]),
    );
    final mode = StudioPanel(
      radius: 24,
      padding: const EdgeInsets.all(4),
      child: PillToggle<bool>(
        showLabels: !compact,
        value: ctrl.guided,
        onChanged: ctrl.setGuided,
        options: const [
          (false, 'Libera', Icons.gesture_rounded),
          (true, 'Guidata', Icons.format_shapes_rounded),
        ],
      ),
    );
    final right = StudioPanel(
      radius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (ctrl.busy)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 10),
            child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        if (compact)
          StudioIconButton(
            icon: Icons.architecture_rounded,
            tooltip: 'Righello, forme e simmetria',
            active: ctrl.shape != ShapeKind.libera || ctrl.symmetry != SymmetryMode.nessuna,
            onPressed: _aidsSheet,
          )
        else ...[
          _shapeMenu(),
          _symmetryMenu(),
        ],
        if (!compact)
          StudioIconButton(
            icon: Icons.grid_4x4_rounded,
            tooltip: 'Guide e prospettiva',
            active: ctrl.guideOpen || ctrl.guide.tipo != TipoGuida.nessuna,
            onPressed: ctrl.toggleGuide,
          ),
        if (!ctrl.doc.animazione)
        StudioIconButton(
          icon: Icons.layers_rounded,
          tooltip: 'Livelli',
          active: ctrl.layersOpen,
          onPressed: compact ? _layersSheet : ctrl.toggleLayers,
        ),
        StudioIconButton(icon: Icons.undo_rounded, tooltip: 'Annulla', onPressed: ctrl.doc.canUndo ? ctrl.undo : null),
        StudioIconButton(icon: Icons.redo_rounded, tooltip: 'Ripeti', onPressed: ctrl.doc.canRedo ? ctrl.redo : null),
        _moreMenu(compact: compact),
      ]),
    );
    return Row(
      children: [
        left,
        const Spacer(),
        mode,
        const Spacer(),
        right,
      ],
    );
  }

  Widget _fading(Widget child) {
    return ValueListenableBuilder<bool>(
      valueListenable: ctrl.interacting,
      builder: (context, busy, _) => IgnorePointer(
        ignoring: busy,
        child: AnimatedOpacity(
          opacity: busy ? 0.0 : 1.0,
          duration: Duration(milliseconds: busy ? 140 : 380),
          curve: Curves.easeOut,
          child: child,
        ),
      ),
    );
  }

  Widget _popovers({required bool compact, required double leftInset, required double bottomInset}) {
    final cat = openCategory;
    final fill = showFillOptions && ctrl.tool == EditorTool.fill;
    if (cat == null && !fill) return const SizedBox.shrink();
    final panel = cat != null
        ? BrushPopover(ctrl: ctrl, category: cat, onClose: _closePopovers, maxWidth: compact ? 600 : 700)
        : FillPopover(ctrl: ctrl, onClose: _closePopovers);
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _closePopovers),
      ),
      if (compact)
        Positioned(left: 10, right: 10, bottom: bottomInset, child: Center(child: panel))
      else
        Positioned(left: leftInset, top: 72, child: panel),
    ]);
  }

  // -------------------------------------------------------------------------

  Widget _wideLayout(BoxConstraints cons) {
    final dockOpen = colorDockOpen ?? cons.maxWidth >= 1050;
    ctrl.viewInsets = EdgeInsets.fromLTRB(
      cons.maxHeight >= 960 ? 84 : 150,
      60,
      dockOpen ? 268 : 72,
      ctrl.doc.animazione ? 140 : (_barra || ctrl.lesson != null ? 110 : 0),
    );
    final tallEnough = cons.maxHeight >= 960;
    final dock = ToolDock(
      ctrl: ctrl,
      vertical: true,
      onCategory: _onCategory,
      onFill: _onFill,
      onPicker: _onPicker,
      onSpiro: _onSpiro,
      onMachine: _onMachine,
      onSelect: _onSelect,
    );
    final showSliders = ctrl.tool == EditorTool.brush || _barra;
    final leftColumn = tallEnough
        ? Column(mainAxisSize: MainAxisSize.min, children: [
            dock,
            if (showSliders) ...[const SizedBox(height: 12), SliderPod(ctrl: ctrl)],
          ])
        : Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            dock,
            if (showSliders) ...[const SizedBox(width: 10), SliderPod(ctrl: ctrl)],
          ]);
    return Stack(
      children: [
        Positioned.fill(child: CanvasView(ctrl: ctrl)),
        if (ctrl.tool == EditorTool.machine)
          Positioned(top: 76, left: 12, right: 12, child: Center(child: MachineHint(ctrl: ctrl))),
        Positioned(
          left: 12,
          top: 72,
          bottom: 12,
          child: _fading(Align(
            alignment: Alignment.centerLeft,
            child: SingleChildScrollView(child: leftColumn),
          )),
        ),
        Positioned(
          right: 12,
          top: 72,
          bottom: _barra ? 84 : 12,
          child: _fading(Align(
            alignment: Alignment.topRight,
            child: dockOpen
                ? ColorDock(ctrl: ctrl, onCollapse: () => setState(() => colorDockOpen = false))
                : ColorButton(color: ctrl.color, size: 54, onTap: () => setState(() => colorDockOpen = true)),
          )),
        ),
        if (ctrl.doc.animazione && !_barra)
          Positioned(
            left: 170,
            right: 400,
            bottom: 14,
            child: Center(child: TimelineBar(ctrl: ctrl)),
          )
        else if (ctrl.tool == EditorTool.spiro)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: _fading(Center(child: SpiroBar(ctrl: ctrl))),
          )
        else if (ctrl.tool == EditorTool.machine)
          Positioned(
            left: 12,
            right: 12,
            bottom: 14,
            child: _fading(Center(child: MachineBar(ctrl: ctrl))),
          )
        else if (ctrl.tool == EditorTool.select)
          Positioned(
            left: 100,
            right: 400,
            bottom: 14,
            child: _fading(Center(child: SelectBar(ctrl: ctrl))),
          )
        else if (ctrl.lesson != null)
          Positioned(
            left: 100,
            right: 400,
            bottom: 14,
            child: _fading(Center(child: LessonBar(ctrl: ctrl))),
          ),
        Positioned(
          right: 12,
          bottom: _barra ? 84 : 14,
          child: _fading(ZoomBar(ctrl: ctrl)),
        ),
        if (ctrl.tool == EditorTool.machine && ctrl.machinePanelOpen)
          Positioned(
            left: 110,
            bottom: 84,
            top: 72,
            child: _fading(Align(
              alignment: Alignment.bottomLeft,
              child: MachinePanel(ctrl: ctrl, maxHeight: math.max(160, cons.maxHeight - 260)),
            )),
          ),
        if (ctrl.guideOpen)
          Positioned(
            right: dockOpen ? 280 : 80,
            top: 72,
            child: _fading(StudioPanel(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
              child: GuidePanel(ctrl: ctrl, onClose: ctrl.toggleGuide),
            )),
          ),
        if (ctrl.regolazioni != null)
          Positioned(
            right: dockOpen ? 280 : 80,
            top: 72,
            child: StudioPanel(radius: 20, padding: const EdgeInsets.fromLTRB(14, 10, 10, 8), child: AdjustPanel(ctrl: ctrl)),
          ),
        if (ctrl.layersOpen)
          Positioned(
            right: dockOpen ? 280 : 80,
            top: 72,
            child: _fading(StudioPanel(
              radius: 20,
              padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
              child: LayersPanel(ctrl: ctrl, onClose: ctrl.toggleLayers),
            )),
          ),
        _refPanel(cons, compact: false, defaultLeft: cons.maxWidth - (dockOpen ? 268 : 72) - 300, defaultTop: 80),
        Positioned(left: 12, right: 12, top: 12, child: _fading(_topBar(compact: false))),
        Positioned.fill(child: _popovers(compact: false, leftInset: 92, bottomInset: 0)),
      ],
    );
  }

  Widget _compactLayout(BoxConstraints cons) {
    ctrl.viewInsets = EdgeInsets.fromLTRB(0, 56, 0, (_barra || ctrl.lesson != null ? 230 : 150) + (ctrl.doc.animazione ? 120 : 0));
    final bottom = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (ctrl.doc.animazione) ...[TimelineBar(ctrl: ctrl, compact: true), const SizedBox(height: 8)],
        if (ctrl.tool == EditorTool.machine && ctrl.machinePanelOpen) ...[
          MachinePanel(ctrl: ctrl, maxHeight: math.max(120, cons.maxHeight * 0.32)),
          const SizedBox(height: 8),
        ],
        if (ctrl.tool == EditorTool.spiro) ...[SpiroBar(ctrl: ctrl), const SizedBox(height: 8)]
        else if (ctrl.tool == EditorTool.machine) ...[MachineBar(ctrl: ctrl), const SizedBox(height: 8)]
        else if (ctrl.tool == EditorTool.select) ...[SelectBar(ctrl: ctrl, compact: true), const SizedBox(height: 8)]
        else if (ctrl.lesson != null) ...[LessonBar(ctrl: ctrl, compact: true), const SizedBox(height: 8)],
        StudioPanel(
          radius: 22,
          padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
          child: Row(children: [
            ColorButton(
              color: ctrl.color,
              size: 42,
              onTap: () => showColorSheet(context, ctrl.color, ctrl.recent, ctrl.app.settings, ctrl.setColor),
            ),
            const SizedBox(width: 4),
            Expanded(child: CompactSliders(ctrl: ctrl)),
          ]),
        ),
        const SizedBox(height: 8),
        ToolDock(
          ctrl: ctrl,
          vertical: false,
          onCategory: _onCategory,
          onFill: _onFill,
          onPicker: _onPicker,
          onSpiro: _onSpiro,
          onMachine: _onMachine,
          onSelect: _onSelect,
        ),
      ],
    );
    final bottomInset = (_barra ? 64 : 0) + 150.0;
    return Stack(
      children: [
        Positioned.fill(child: CanvasView(ctrl: ctrl)),
        if (ctrl.tool == EditorTool.machine)
          Positioned(top: 76, left: 12, right: 12, child: Center(child: MachineHint(ctrl: ctrl))),
        Positioned(
          left: 8,
          right: 8,
          bottom: 8,
          child: ctrl.guideOpen && ctrl.regolazioni == null
              ? Center(
                  child: StudioPanel(
                      radius: 20,
                      padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
                      child: SizedBox(
                          height: 330, child: SingleChildScrollView(child: GuidePanel(ctrl: ctrl, onClose: ctrl.toggleGuide)))))
              : ctrl.regolazioni != null
              ? Center(
                  child: StudioPanel(radius: 20, padding: const EdgeInsets.fromLTRB(14, 10, 10, 8), child: AdjustPanel(ctrl: ctrl)))
              : _fading(bottom),
        ),
        _refPanel(cons, compact: true, defaultLeft: cons.maxWidth - 200, defaultTop: 64),
        Positioned(right: 8, top: 64, child: _fading(ZoomBar(ctrl: ctrl, compact: true))),
        Positioned(left: 8, right: 8, top: 8, child: _fading(_topBar(compact: true))),
        Positioned.fill(child: _popovers(compact: true, leftInset: 0, bottomInset: bottomInset)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ctrl,
      builder: (context, _) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _close();
          },
          child: ScorciatoieEditor(
            scorciatoie: _scorciatoie,
            child: Scaffold(
              backgroundColor: Studio.bgDeep,
              body: ZonaRilascio(
                messaggio: 'Rilascia qui l\'immagine',
                onFile: _rilasciati,
                child: SafeArea(
                  child: LayoutBuilder(builder: (context, cons) {
                    return cons.maxWidth >= 700 ? _wideLayout(cons) : _compactLayout(cons);
                  }),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Barra dell'esercizio guidato del corso.
class LessonBar extends StatefulWidget {
  final EditorController ctrl;
  final bool compact;
  const LessonBar({super.key, required this.ctrl, this.compact = false});

  @override
  State<LessonBar> createState() => _LessonBarState();
}

class _LessonBarState extends State<LessonBar> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.ctrl;
    final l = c.lesson!;
    final n = l.steps.length;
    final st = l.steps[c.lessonStep];
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: StudioPanel(
        radius: 22,
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Text('PASSO ${c.lessonStep + 1}/$n', style: Studio.label.copyWith(color: Studio.accent)),
              const SizedBox(width: 10),
              Expanded(child: Text(st.title, style: Studio.title, overflow: TextOverflow.ellipsis)),
              if (l.id == 'ritratto_foto')
                StudioIconButton(
                  icon: Icons.add_photo_alternate_rounded,
                  tooltip: c.ref.loaded ? 'Cambia la foto modello' : 'Scegli la foto modello',
                  size: 34,
                  active: !c.ref.loaded,
                  onPressed: () => pickReference(context, c.ref),
                ),
              StudioIconButton(
                icon: c.lessonGuide ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                tooltip: c.lessonGuide ? 'Nascondi la guida' : 'Mostra la guida',
                size: 34,
                onPressed: c.toggleLessonGuide,
              ),
              StudioIconButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Passo precedente',
                size: 34,
                onPressed: c.lessonStep > 0 ? () => c.setLessonStep(c.lessonStep - 1) : null,
              ),
              StudioIconButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Passo successivo',
                size: 34,
                onPressed: c.lessonStep < n - 1 ? () => c.setLessonStep(c.lessonStep + 1) : null,
              ),
            ]),
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => setState(() => expanded = !expanded),
              child: Text(
                st.text,
                maxLines: expanded ? 12 : (widget.compact ? 2 : 3),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Studio.textDim, fontSize: 13.5, height: 1.4),
              ),
            ),
            if (!widget.compact)
              Row(children: [
                Text('GUIDA', style: Studio.label),
                SizedBox(
                  width: 160,
                  height: 30,
                  child: Slider(value: c.lessonOpacity, min: 0.15, max: 1, onChanged: c.setLessonOpacity),
                ),
                const Spacer(),
                Text('Ripassare le linee blu, poi passare al passo successivo.',
                    style: TextStyle(color: Studio.textFaint, fontSize: 12)),
                const SizedBox(width: 8),
              ]),
          ],
        ),
      ),
    );
  }
}
