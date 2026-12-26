// Genera le anteprime dell'interfaccia (eseguito su GitHub).
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:colora/app_services.dart';
import 'package:colora/engine/coloring_pages.dart';
import 'package:colora/engine/image_formats.dart';
import 'package:colora/engine/layered_export.dart';
import 'package:image/image.dart' as im;
import 'package:colora/engine/document.dart';
import 'package:colora/engine/lessons.dart';
import 'package:colora/engine/machines.dart';
import 'package:colora/engine/paper.dart';
import 'package:colora/engine/stroke.dart';
import 'package:colora/engine/textures.dart';
import 'package:colora/engine/util.dart';
import 'package:colora/ui/colors_screen.dart';
import 'package:colora/ui/course_screen.dart';
import 'package:colora/ui/editor_screen.dart';
import 'package:colora/ui/editor_controller.dart';
import 'package:colora/ui/home_screen.dart';
import 'package:colora/ui/import_flow.dart';
import 'package:colora/ui/reference.dart';
import 'package:colora/ui/patterns_screen.dart';
import 'package:colora/ui/tool_panels.dart';
import 'package:colora/engine/patterns.dart';
import 'package:colora/ui/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

final _key = GlobalKey();

String _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  final r = Process.runSync('which', ['flutter']);
  final path = File((r.stdout as String).trim()).resolveSymbolicLinksSync();
  return File(path).parent.parent.path;
}

Future<void> _loadFonts() async {
  final dir = '${_flutterRoot()}/bin/cache/artifacts/material_fonts';
  Future<void> load(String family, List<String> files) async {
    final l = FontLoader(family);
    for (final f in files) {
      final file = File('$dir/$f');
      if (file.existsSync()) l.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    }
    await l.load();
  }

  await load('Roboto', [
    'Roboto-Regular.ttf',
    'Roboto-Medium.ttf',
    'Roboto-Bold.ttf',
    'Roboto-Black.ttf',
    'Roboto-Light.ttf',
  ]);
  await load('MaterialIcons', ['MaterialIcons-Regular.otf']);

  // Per le anteprime, un carattere con le grazie del sistema al posto di Georgia (che c'è su Mac, iPad e Windows).
  final serif = FontLoader('Georgia');
  final fonts = Directory('/usr/share/fonts');
  if (fonts.existsSync()) {
    final files = fonts
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => RegExp(r'(DejaVuSerif|LiberationSerif|NotoSerif-)[A-Za-z-]*\.ttf$').hasMatch(f.path))
        .where((f) => !f.path.contains('Condensed'))
        .take(6);
    for (final f in files) {
      serif.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
  }
  await serif.load();
}

Widget _wrap(Widget child) => RepaintBoundary(
      key: _key,
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: Studio.theme(), home: child),
    );

Future<void> _shot(WidgetTester t, String name) async {
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 600));
  await t.runAsync(() async {
    final b = t.renderObject<RenderRepaintBoundary>(find.byKey(_key));
    final img = await b.toImage(pixelRatio: 1);
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    Directory('anteprime').createSync(recursive: true);
    File('anteprime/$name.png').writeAsBytesSync(bd!.buffer.asUint8List());
  });
}

void main() {
  testWidgets(timeout: const Timeout(Duration(minutes: 25)), 'anteprime', (t) async {
    t.view.physicalSize = const Size(1440, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);

    late AppServices app;
    late CanvasDocument doc;
    late CanvasDocument spiroDoc;
    await t.runAsync(() async {
      await _loadFonts();
      final tmp = Directory.systemTemp.createTempSync('colora');
      app = await AppServices.inDirectory(tmp);
      await loadPlates();
      doc = await createFromColoringPage(app, kColoringPages.first);
      final st = app.settings;
      const colors = [
        Color(0xFFE85D75), Color(0xFFFFB347), Color(0xFF5DADE2), Color(0xFF58D68D),
        Color(0xFFAF7AC5), Color(0xFFF7DC6F),
      ];
      for (var i = 0; i < 18; i++) {
        final a = i * 0.7;
        final rad = 180.0 + (i % 6) * 120;
        final p = Offset(1024 + math.cos(a) * rad, 1024 + math.sin(a) * rad);
        final r = await doc.regionAt(p, threshold: st.lineThreshold, gap: st.gapClose, tolerance: 40);
        if (r == null) continue;
        await doc.commit(
          FillOp(
            region: r,
            color: colors[i % colors.length],
            opacity: 1,
            style: i.isEven ? FillStyle.texture : FillStyle.gradient,
            texture: TextureKind.crayon,
            origin: p,
          ),
          app.textures,
          () {},
        );
      }
      await app.store.save(doc);
      final other = await createFromColoringPage(app, kColoringPages[3]);
      await app.store.save(other);
      // disegno a immagine (sezione Mare)
      final polpo = await createFromColoringPage(app, kColoringPages.firstWhere((p) => p.name == 'Polpo'));
      debugPrint('Disegno a immagine: ${polpo.width}×${polpo.height}');
      await app.store.save(polpo);
      final blank = await CanvasDocument.create(
        name: 'Schizzo su tela',
        width: 2048,
        height: 1448,
        paper: PaperType.canvas,
        textures: app.textures,
      );
      await app.store.save(blank);
      spiroDoc = await CanvasDocument.create(
        name: 'Spirografia',
        width: 2048,
        height: 2048,
        paper: PaperType.white,
        textures: app.textures,
      );
    });

    // 1. Galleria
    await t.pumpWidget(_wrap(HomeScreen(app: app)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await _shot(t, '01_galleria');
    await t.scrollUntilVisible(find.text('Macchine da disegno'), 300, scrollable: find.byType(Scrollable).first);
    await t.pump();
    await _shot(t, '01_galleria_macchine');
    await t.tap(find.text('Macchine da disegno'));
    await t.pump(const Duration(seconds: 2));
    await _shot(t, '01_cartella_macchine');
    await t.tap(find.byTooltip('Indietro'));
    await t.pump(const Duration(seconds: 1));
    await t.pumpWidget(_wrap(HomeScreen(key: const ValueKey('home2'), app: app)));
    await t.pump();

    // Disegni da colorare per categoria
    await t.tap(find.text('Disegni da colorare').first);
    await t.pumpAndSettle();
    for (final (k, n) in [('Natale e inverno', '45_dc_natale'), ('Carnevale', '46_dc_carnevale'),
        ('Pasqua e primavera', '47_dc_pasqua'), ('Estate', '48_dc_estate'), ('Halloween e autunno', '48_dc_halloween'),
        ('Feste', '48_dc_feste'), ('Animali', '48_dc_animali')]) {
      await t.ensureVisible(find.textContaining('$k (').first);
      await t.pumpAndSettle();
      await t.tap(find.textContaining('$k (').first);
      await t.pumpAndSettle();
      await _shot(t, n);
    }
    await t.tap(find.byTooltip('Chiudi').last);
    await t.pumpAndSettle();

    // I nuovi disegni da colorare, grandi, 4 per volta
    final nuovi = kColoringPages.take(29).toList();
    for (var g = 0; g * 4 < nuovi.length; g++) {
      final gruppo = nuovi.skip(g * 4).take(4).toList();
      await t.pumpWidget(_wrap(Container(
        key: ValueKey('pagine$g'),
        color: Colors.white,
        child: Row(children: [
          for (final p in gruppo)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Center(
                  child: AspectRatio(aspectRatio: p.width / p.height, child: CustomPaint(painter: _Pagina(p))),
                ),
              ),
            ),
        ]),
      )));
      await t.pump();
      await _shot(t, '49_pagine_$g');
    }
    await t.pumpWidget(_wrap(HomeScreen(key: const ValueKey('home2'), app: app)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();

    // Caleidoscopio
    await t.scrollUntilVisible(find.text('Caleidoscopio'), 300, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await t.tap(find.text('Caleidoscopio'));
    for (var i = 0; i < 40; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await _shot(t, '51_caleidoscopio');
    for (final s in ['Disegna', '8 spicchi', 'Tramonto', 'Notte']) {
      debugPrint('Caleidoscopio: $s');
      await t.ensureVisible(find.text(s).first);
      await t.pump();
      await t.tap(find.text(s).first);
      await t.pump();
    }
    final cen = t.getCenter(find.byKey(const ValueKey('caleidoscopio')));
    final gk = await t.startGesture(cen + const Offset(60, -20));
    for (var i = 1; i <= 20; i++) {
      await gk.moveTo(cen + Offset(60 + i * 8.0, -20 + math.sin(i / 3) * 40));
      await t.pump(const Duration(milliseconds: 16));
    }
    await gk.up();
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await _shot(t, '52_caleidoscopio_luce');
    for (final s in ['Controluce', 'Tre specchi: tutto il campo']) {
      await t.ensureVisible(find.text(s).first);
      await t.pump();
      await t.tap(find.text(s).first);
      await t.pump();
    }
    for (var i = 0; i < 10; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await _shot(t, '52_caleidoscopio_tre_specchi');
    for (final (stile, nome) in [('Luce', '52_caleidoscopio_stile_luce'), ('Arcobaleno', '52_caleidoscopio_stile_arcobaleno')]) {
      await t.ensureVisible(find.widgetWithText(ChoiceChip, stile));
      await t.pump();
      await t.tap(find.widgetWithText(ChoiceChip, stile));
      for (var i = 0; i < 6; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
      await _shot(t, nome);
    }
    await t.ensureVisible(find.widgetWithText(ChoiceChip, 'Vetri'));
    await t.tap(find.widgetWithText(ChoiceChip, 'Vetri'));
    await t.pump();
    await t.tap(find.byTooltip('Caleidoscopio a tutto schermo'));
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await _shot(t, '53_caleidoscopio_schermo_intero');
    await t.pageBack();
    await t.pump(const Duration(milliseconds: 500));

    // Sfide e diario
    await t.scrollUntilVisible(find.text('Sfide e diario'), -300, scrollable: find.byType(Scrollable).first);
    await t.pumpAndSettle();
    await _shot(t, '49_home_sfide');
    await t.tap(find.text('Sfide e diario'));
    await t.pumpAndSettle();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.pump();
    await _shot(t, '50_diario');
    await t.pageBack();
    await t.pumpAndSettle();

    // 2. Editor
    await t.pumpWidget(_wrap(EditorScreen(key: ValueKey('e-${doc.id}'), app: app, doc: doc)));
    await _shot(t, '02_editor');

    // 3. Scelta delle matite
    await t.tap(find.byTooltip('Matite · Matita colorata'));
    await _shot(t, '03_matite');
    await t.tap(find.byTooltip('Chiudi'));
    await t.pump();

    // 4. Secchiello
    await t.tap(find.byTooltip('Secchiello'));
    await _shot(t, '04_secchiello');

    // 5. Spirografo
    await t.pumpWidget(_wrap(EditorScreen(key: ValueKey('s-${spiroDoc.id}'), app: app, doc: spiroDoc)));
    await t.pump();
    await t.tap(find.byTooltip('Spirografo'));
    await t.pump();
    await t.tap(find.byTooltip('Figura completa all\'istante'));
    await _shot(t, '05_spirografo');

    // Macchine da disegno
    for (final k in MachineKind.values) {
      late CanvasDocument md;
      await t.runAsync(() async {
        md = await CanvasDocument.create(
            name: k.docName, width: 2048, height: 2048, paper: PaperType.white, textures: app.textures);
      });
      await t.pumpWidget(_wrap(EditorScreen(
          key: ValueKey('m-${k.name}'), app: app, doc: md, initialTool: EditorTool.machine, initialMachine: k)));
      await t.pump();
      if (k == MachineKind.pantografo) {
        // si ricalca un cerchio: la penna lo copia ingrandito
        final g = await t.startGesture(const Offset(700, 470));
        for (var i = 1; i <= 40; i++) {
          final a = i / 40 * 2 * math.pi;
          await g.moveTo(Offset(660 + 40 * math.cos(a), 470 + 40 * math.sin(a)));
          await t.pump(const Duration(milliseconds: 16));
        }
        await g.up();
        await t.pump();
      } else if (k.family != MachineFamily.tecniche) {
        await t.tap(find.byTooltip('Figura completa all\'istante'));
        await t.pump();
      }
      if (k == MachineKind.armonografo || k == MachineKind.rosetta || k == MachineKind.mandala) {
        await t.tap(find.byTooltip('Regolazioni della macchina'));
        await t.pump();
      }
      await _shot(t, '05_macchina_${k.name}');
      if (k == MachineKind.mandala) {
        for (final p in ['Sole', 'Rosone']) {
          for (var u = 0; u < 800; u++) {
            final b = t.widget<StudioIconButton>(
                find.ancestor(of: find.byTooltip('Annulla'), matching: find.byType(StudioIconButton)).first);
            if (b.onPressed == null) {
              debugPrint('Mandala: $u annullamenti');
              break;
            }
            b.onPressed!();
            await t.pump();
          }
          await t.tap(find.textContaining('Mandala ·').first);
          await t.pumpAndSettle();
          await t.tap(find.text(p).last);
          await t.pumpAndSettle();
          await t.tap(find.byTooltip('Figura completa all\'istante'));
          await t.pump();
          await _shot(t, '05_macchina_mandala_${p.toLowerCase()}');
        }
        for (var u = 0; u < 800; u++) {
          final b = t.widget<StudioIconButton>(
              find.ancestor(of: find.byTooltip('Annulla'), matching: find.byType(StudioIconButton)).first);
          if (b.onPressed == null) {
            debugPrint('Mandala: $u annullamenti');
            break;
          }
          b.onPressed!();
          await t.pump();
        }
        await t.tap(find.text('Genera a caso'));
        await t.pump();
        await t.tap(find.byTooltip('Figura completa all\'istante'));
        await t.pump();
        await _shot(t, '05_macchina_mandala_caso');
        await t.tap(find.byTooltip('Chiudi le regolazioni').first);
        await t.pump();
      }
      if (k == MachineKind.tassellature) {
        await t.tap(find.text('Traccia i contorni'));
        await t.pumpAndSettle();
        await t.tap(find.text('Modifica la tessera').last);
        await t.pumpAndSettle();
        await _shot(t, '05_macchina_tassellature_modifica');
      }
    }
    // scelta della macchina dalla barra degli strumenti
    await t.tap(find.byTooltip('Macchine da disegno'));
    await t.pumpAndSettle();
    await _shot(t, '05_macchine_scelta');
    await t.tapAt(const Offset(20, 20));
    await t.pumpAndSettle();

    // Corso
    await t.pumpWidget(_wrap(CourseScreen(key: const ValueKey('corso'), app: app)));
    await _shot(t, '08_corso');
    await t.pumpWidget(_wrap(LessonScreen(key: const ValueKey('lezione'), app: app, lesson: lessonById('viso')!)));
    await t.tap(find.text('Inizia'));
    await t.pump();
    await t.tap(find.text('Avanti'));
    await t.pump();
    await t.tap(find.text('Avanti'));
    await t.pump();
    await t.tap(find.text('Avanti'));
    await _shot(t, '09_lezione');
    late CanvasDocument lessonDoc;
    await t.runAsync(() async {
      lessonDoc = await CanvasDocument.create(
          name: 'Esercizio', width: 2048, height: 2048, paper: PaperType.drawing, textures: app.textures);
    });
    await t.pumpWidget(_wrap(EditorScreen(key: const ValueKey('es'), app: app, doc: lessonDoc, lesson: lessonById('albero')!)));
    await t.pump();
    await t.tap(find.byTooltip('Passo successivo'));
    await t.pump();
    await t.tap(find.byTooltip('Passo successivo'));
    await _shot(t, '10_esercizio');
    late CanvasDocument fotoDoc;
    final refState = ReferenceState();
    await t.runAsync(() async {
      fotoDoc = await CanvasDocument.create(
          name: 'Ritratto', width: 1536, height: 2048, paper: PaperType.drawing, textures: app.textures);
      final photo = await renderImage(600, 800, (c) {
        c.drawRect(const Rect.fromLTWH(0, 0, 600, 800), Paint()..color = const Color(0xFFB8A994));
        c.scale(2.5);
        paintLesson(c, lessonById('viso')!, 6, const Rect.fromLTWH(0, 24, 240, 272),
            past: const Color(0xFF3A2A20), current: const Color(0xFF3A2A20), finalStyle: false);
      });
      await refState.setImage(photo);
    });
    await t.pumpWidget(_wrap(EditorScreen(
        key: const ValueKey('foto'), app: app, doc: fotoDoc, lesson: lessonById('ritratto_foto')!, reference: refState)));
    await t.pump();
    await _shot(t, '14_ritratto_da_foto');
    await t.pumpWidget(_wrap(ColorsScreen(key: const ValueKey('colori'), app: app)));
    await _shot(t, '11_colori');
    if (find.text('Nomi italiani').evaluate().isNotEmpty) {
      await t.tap(find.text('Nomi italiani').first);
      await t.pumpAndSettle();
      await _shot(t, '11_colori_italiani');
    }
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('tutte'),
      color: const Color(0xFFF4F1EA),
      child: Wrap(children: [
        for (final l in kLessons)
          SizedBox(width: 180, height: 180, child: CustomPaint(painter: LessonPainter(l, l.steps.length - 1, finalStyle: true))),
      ]),
    )));
    await _shot(t, '12_lezioni_tutte');
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('ritratto-grande'),
      color: const Color(0xFFF4F1EA),
      alignment: Alignment.center,
      child: SizedBox(width: 900, height: 900, child: CustomPaint(painter: LessonPainter(lessonById('viso')!, 6, finalStyle: true))),
    )));
    await _shot(t, '15_ritratto');
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('motivi'),
      color: const Color(0xFF222226),
      padding: const EdgeInsets.all(16),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, d) in PatternLibrary.instance.all.indexed)
          SizedBox(
            width: 84,
            height: 84,
            child: CustomPaint(
              painter: PatternSwatchPainter(d.id, [
                const Color(0xFF1E88E5), const Color(0xFFE53935), const Color(0xFF43A047), const Color(0xFF8D6E63),
                const Color(0xFFFB8C00), const Color(0xFF8E24AA),
              ][i % 6], PatternSecond.auto, 0),
            ),
          ),
      ]),
    )));
    await _shot(t, '16_motivi');
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('motivi-nuovi'),
      color: const Color(0xFF222226),
      padding: const EdgeInsets.all(12),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        for (final (i, d) in kExtraPatterns.indexed)
          SizedBox(
            width: 150,
            height: 150,
            child: CustomPaint(
              painter: PatternSwatchPainter(d.id, [
                const Color(0xFF1E88E5), const Color(0xFFC62828), const Color(0xFF2E7D32), const Color(0xFF6D4C41),
                const Color(0xFFFB8C00), const Color(0xFF6A1B9A),
              ][i % 6], PatternSecond.auto, 0),
            ),
          ),
      ]),
    )));
    await _shot(t, '17_motivi_nuovi');
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('motivi-ricchi'),
      color: const Color(0xFF222226),
      padding: const EdgeInsets.all(12),
      child: Wrap(spacing: 10, runSpacing: 10, children: [
        for (final (i, d) in kRichPatterns.indexed)
          SizedBox(
            width: 340,
            height: 340,
            child: CustomPaint(
              painter: PatternSwatchPainter(d.id, [
                const Color(0xFF1E3A8A), const Color(0xFF9E9E8E), const Color(0xFFC9A227), const Color(0xFFC8102E),
                const Color(0xFFB71C1C), const Color(0xFFF2E6C9), const Color(0xFFEFE7D4), const Color(0xFFFFFFFF), const Color(0xFF1B3A2A),
              ][i % 9], PatternSecond.auto, 0),
            ),
          ),
      ]),
    )));
    await _shot(t, '18_motivi_ricchi');
    await t.pumpWidget(_wrap(PatternsScreen(key: const ValueKey('galleria-motivi'), app: app)));
    await t.pump();
    await _shot(t, '19_galleria_motivi');
    for (final id in ['mani', 'corpo', 'movimento']) {
      final l = lessonById(id)!;
      await t.pumpWidget(_wrap(Container(
        key: ValueKey('passi-$id'),
        color: const Color(0xFFF4F1EA),
        child: Wrap(children: [
          for (var i = 0; i < l.steps.length; i++)
            SizedBox(width: 360, height: 360, child: CustomPaint(painter: LessonPainter(l, i))),
        ]),
      )));
      await _shot(t, '13_passi_$id');
    }

    // Corso di pittura
    await t.pumpWidget(_wrap(CourseScreen(key: const ValueKey('corso-pittura'), app: app, course: 'pittura')));
    await t.pump();
    await _shot(t, '20_corso_pittura');
    await t.pumpWidget(_wrap(LessonScreen(key: const ValueKey('lezione-pittura'), app: app, lesson: lessonById('p_ottica')!)));
    await t.pump();
    await _shot(t, '21_lezione_pittura');
    for (final l in lessonsOfCourse('pittura')) {
      await t.pumpWidget(_wrap(Container(
        key: ValueKey('ppassi-${l.id}'),
        color: const Color(0xFFF4F1EA),
        child: Wrap(children: [
          for (var i = 0; i < l.steps.length; i++)
            SizedBox(width: 320, height: 320, child: CustomPaint(painter: LessonPainter(l, i))),
        ]),
      )));
      await _shot(t, '22_${l.id}');
    }

    // Pennelli con regolazioni
    await t.pumpWidget(_wrap(EditorScreen(key: ValueKey('b-${doc.id}'), app: app, doc: doc)));
    await t.pump();
    await t.tap(find.byTooltip('Pennelli · Pennello tondo'));
    await _shot(t, '12_pennelli');

    // Pennello personale: punta a spruzzo, risposta decisa, salvato con un nome
    await t.ensureVisible(find.text('Spruzzo'));
    await t.pump();
    await t.tap(find.text('Spruzzo'));
    await t.pump();
    await t.ensureVisible(find.text('Salva come pennello mio'));
    await t.pump();
    await t.tap(find.text('Salva come pennello mio'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Nuvole di spruzzo');
    await t.tap(find.text('OK'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Nuvole di spruzzo').first);
    await t.pump();
    await _shot(t, '69_pennello_mio');
    await t.ensureVisible(find.text('Pennello tondo').first);
    await t.tap(find.text('Pennello tondo').first);
    await t.pump();
    await t.ensureVisible(find.text('Valori originali'));
    await t.tap(find.text('Valori originali'));
    await t.pump();

    // 6. Telefono
    t.view.physicalSize = const Size(390, 844);
    await t.pumpWidget(_wrap(EditorScreen(key: ValueKey('p-${doc.id}'), app: app, doc: doc)));
    await _shot(t, '06_telefono');
    await t.pumpWidget(_wrap(HomeScreen(key: const ValueKey('home2'), app: app)));
    await _shot(t, '07_telefono_galleria');

    // Tema chiaro (con una cartella nella galleria)
    await t.runAsync(() async {
      await app.store.moveToFolder(app.store.items.last, 'Mandala');
      await app.store.createFolder('Studi');
    });
    Studio.apply('chiaro', Brightness.light);
    await t.pumpWidget(_wrap(HomeScreen(key: const ValueKey('home-chiaro-tel'), app: app)));
    await _shot(t, '30_chiaro_telefono');
    t.view.physicalSize = const Size(1440, 900);
    await t.pumpWidget(_wrap(HomeScreen(key: const ValueKey('home-chiaro'), app: app)));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await _shot(t, '31_chiaro_galleria');
    await t.tap(find.byTooltip('Cartella dei disegni'));
    await t.pumpAndSettle();
    await _shot(t, '70_cartella_disegni');
    await t.tap(find.text('Chiudi').last);
    await t.pumpAndSettle();
    await t.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await _shot(t, '31_chiaro_sezioni');
    await t.drag(find.byType(CustomScrollView), const Offset(0, 500));
    await t.pump();
    await t.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await _shot(t, '37_chiaro_opere');
    await t.pumpWidget(_wrap(EditorScreen(key: ValueKey('c-${doc.id}'), app: app, doc: doc)));
    await t.pump();
    await t.tap(find.byTooltip('Pennelli · Pennello tondo'));
    await _shot(t, '32_chiaro_editor');
    await t.tap(find.byTooltip('Chiudi').first);
    await t.pump();
    await t.tap(find.byTooltip('Livelli'));
    await t.pump();
    await t.tap(find.byTooltip('Nuovo livello'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    await _shot(t, '38_chiaro_livelli');

    // Mandala a 8 spicchi su un foglio bianco
    await t.pumpWidget(_wrap(EditorScreen(key: const ValueKey('mandala'), app: app, doc: spiroDoc)));
    await t.pump();
    await t.tap(find.byTooltip('Simmetria'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mandala a 8 spicchi'));
    await t.pumpAndSettle();
    final g = await t.startGesture(const Offset(720, 300));
    for (var i = 1; i <= 30; i++) {
      await g.moveTo(Offset(720 + i * 4.0, 300 + math.sin(i / 4) * 40 + i * 2));
      await t.pump(const Duration(milliseconds: 16));
    }
    await g.up();
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.pump();
    await _shot(t, '39_mandala');

    // Righello e forme
    await t.pumpWidget(_wrap(EditorScreen(key: const ValueKey('forme'), app: app, doc: spiroDoc)));
    await t.pump();
    Future<void> forma(String nome, Offset a, Offset b) async {
      await t.tap(find.byTooltip('Righello e forme'));
      await t.pumpAndSettle();
      await t.tap(find.text(nome));
      await t.pumpAndSettle();
      final g = await t.startGesture(a);
      for (var i = 1; i <= 12; i++) {
        await g.moveTo(Offset.lerp(a, b, i / 12)!);
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump();
    }
    await forma('Stella', const Offset(560, 330), const Offset(560, 220));
    await forma('Cerchio', const Offset(820, 330), const Offset(900, 330));
    await forma('Rettangolo', const Offset(480, 520), const Offset(640, 640));
    await forma('Righello (linea dritta)', const Offset(700, 520), const Offset(960, 660));
    await forma('Ellisse', const Offset(720, 680), const Offset(960, 780));
    await _shot(t, '40_forme');

    // Vista ruotata e specchiata, con un tratto disegnato da ruotato
    await t.tap(find.byTooltip('Ruota il foglio di 15° a destra'));
    await t.tap(find.byTooltip('Ruota il foglio di 15° a destra'));
    await t.pump();
    await t.tap(find.byTooltip('Ingrandisci'));
    await t.pump();
    await forma('Mano libera', const Offset(600, 450), const Offset(860, 450));
    await _shot(t, '56_vista_ruotata');
    await t.tap(find.byTooltip('Vista specchiata (per controllare le proporzioni)'));
    await t.pump();
    await _shot(t, '57_vista_specchiata');
    await t.tap(find.byTooltip('Torna alla vista normale'));
    await t.tap(find.byTooltip('Adatta alla finestra (e raddrizza)'));
    await t.pump();
    await _shot(t, '58_vista_raddrizzata');

    // Secchiello sfumato, trascinato
    await t.tap(find.byTooltip('Secchiello'));
    await t.pumpAndSettle();
    if (find.text('Sfumatura').evaluate().isEmpty) {
      await t.tap(find.byTooltip('Secchiello'));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Sfumatura'));
    await t.pump();
    await t.tap(find.text('Colori scelti'));
    await t.pump();
    await t.tap(find.text('Lineare'));
    await t.pump();
    await _shot(t, '59_sfumatura_opzioni');
    await t.tap(find.byTooltip('Secchiello'));
    await t.pumpAndSettle();
    {
      final g = await t.startGesture(const Offset(620, 110));
      for (var i = 1; i <= 10; i++) {
        await g.moveTo(Offset(620 + i * 40.0, 110 + i * 70.0));
        await t.pump(const Duration(milliseconds: 16));
      }
      await _shot(t, '60_sfumatura_traccia');
      await g.up();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
      await t.pump();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump();
      await _shot(t, '61_sfumatura_fatta');
    }

    // Regolazioni del colore
    await t.tap(find.byTooltip('Altro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Regola i colori del livello…'));
    await t.pumpAndSettle();
    await t.drag(find.byType(Slider).at(3), const Offset(80, 0));
    await t.tap(find.text('Seppia'));
    await t.pump();
    await _shot(t, '62_regolazioni');
    await t.tap(find.text('Applica'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
    await t.pump();
    await _shot(t, '63_regolazioni_applicate');

    // Guide: prospettiva a due punti e un tratto agganciato
    await t.tap(find.byTooltip('Guide e prospettiva'));
    await t.pumpAndSettle();
    await t.tap(find.text('Prospettiva a 2 punti'));
    await t.pump();
    await t.tap(find.byWidgetPredicate((w) => w is Tooltip && (w.message ?? '').contains(' · ')).first);
    await t.pumpAndSettle();
    if (find.text('Valori originali').evaluate().isNotEmpty) {
      await t.tap(find.byWidgetPredicate((w) => w is Tooltip && (w.message ?? '').contains(' · ')).first);
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('Guide e prospettiva'));
    await t.pumpAndSettle();
    {
      final g = await t.startGesture(const Offset(600, 600));
      for (var i = 1; i <= 12; i++) {
        await g.moveTo(Offset(600 + i * 25.0, 600 - i * 6.0 + (i.isEven ? 8 : -8)));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump();
    }
    await _shot(t, '64_guide_prospettiva');
    // Timbri
    await t.tap(find.byTooltip('Righello e forme'));
    await t.pumpAndSettle();
    await t.tap(find.text('Timbri').last);
    await t.pumpAndSettle();
    await _shot(t, '65_timbri');
    await t.tap(find.byTooltip('Fiore'));
    await t.pumpAndSettle();
    for (final (a, b) in [(const Offset(420, 200), const Offset(480, 200)), (const Offset(950, 250), const Offset(950, 330)),
        (const Offset(450, 780), const Offset(520, 830))]) {
      final g = await t.startGesture(a);
      for (var i = 1; i <= 6; i++) {
        await g.moveTo(Offset.lerp(a, b, i / 6)!);
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await t.pump();
    }
    await t.tapAt(const Offset(700, 820));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await t.pump();
    await _shot(t, '66_timbri_stampati');
    // Scorciatoie: «?» apre l'elenco, Ctrl+Z annulla l'ultimo timbro
    await t.sendKeyDownEvent(LogicalKeyboardKey.control);
    await t.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await t.sendKeyUpEvent(LogicalKeyboardKey.control);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    await t.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await t.sendKeyEvent(LogicalKeyboardKey.slash);
    await t.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await t.pumpAndSettle();
    await _shot(t, '67_scorciatoie');
    if (find.text('Scorciatoie da tastiera').evaluate().isNotEmpty) {
      await t.tap(find.text('Chiudi').last);
      await t.pumpAndSettle();
    }
    await t.tap(find.byTooltip('Righello e forme'));
    await t.pumpAndSettle();
    await t.tap(find.text('Mano libera').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Guide e prospettiva'));
    await t.pumpAndSettle();
    await t.tap(find.text('Nessuna'));
    await t.tap(find.byTooltip('Guide e prospettiva'));
    await t.pump();

    // Selezione e trasforma: la stella sollevata, spostata e ruotata
    await t.tap(find.byTooltip('Selezione e trasforma'));
    await t.pumpAndSettle();
    Future<void> trascina(Offset a, Offset b) async {
      final g = await t.startGesture(a);
      for (var i = 1; i <= 10; i++) {
        await g.moveTo(Offset.lerp(a, b, i / 10)!);
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump();
    }
    await trascina(const Offset(440, 205), const Offset(680, 345));
    await trascina(const Offset(560, 290), const Offset(420, 760));
    await t.tap(find.byTooltip('Ruota di 90°'));
    await t.pump();
    await _shot(t, '42_selezione');
    await t.tap(find.text('Fatto'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();

    // Testo
    await t.tap(find.byTooltip('Altro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Aggiungi un testo…'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Primavera 2026');
    await t.pump();
    await _shot(t, '43_testo_dialogo');
    await t.tap(find.text('Aggiungi'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pumpAndSettle();
    await _shot(t, '44_testo');

    // Finestra «Salva» con i formati
    await t.tap(find.text('Fatto'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    await t.tap(find.byTooltip('Altro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Esporta (immagine, SVG, PDF…)'));
    await t.pumpAndSettle();
    if (find.text('SVG vettoriale').evaluate().isNotEmpty) {
      await t.tap(find.text('SVG vettoriale'));
      await t.pumpAndSettle();
      await _shot(t, '54_salva_formati');
      await t.tap(find.text('Annulla').last);
      await t.pumpAndSettle();
    }

    // SVG vettoriale: ricalco e riapertura (andata e ritorno)
    ui.Image? originale, riletta, fotoOriginale, fotoRicalco;
    String info = '';
    await t.runAsync(() async {
      // un foglio semplice a tinte piatte, come quelli per cui è pensato l'SVG vettoriale
      final disegno = await renderImage(600, 450, (c) {
        c.drawRect(const Rect.fromLTWH(60, 60, 220, 140), Paint()..color = const Color(0xFFE76F51));
        c.drawCircle(const Offset(400, 160), 110, Paint()..color = const Color(0xFF2A9D8F));
        c.drawCircle(const Offset(400, 160), 50, Paint()..color = const Color(0xFFE9C46A));
        c.drawPath(
            Path()
              ..moveTo(80, 400)
              ..quadraticBezierTo(300, 220, 540, 400),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 14
              ..color = const Color(0xFF264653));
      });
      final provaDoc = await CanvasDocument.create(
          name: 'Prova', width: 600, height: 450, paper: PaperType.white, textures: app.textures, paint: disegno);
      originale = await provaDoc.compositeImage();
      final svg = await codificaImmagine(originale!,
          const OpzioniUscita(FormatoImmagine.svgVettoriale, colori: 8, dettaglio: 0.7, profilo: ProfiloVettoriale.disegno));
      // foto: un dipinto del corso, ricalcato con il profilo «Foto»
      final quadro = await leggiPixel(File('assets/pittura/cezanne_mele.jpg').readAsBytesSync());
      final fotoSvg = await codificaPixel(quadro, const OpzioniUscita(FormatoImmagine.svgVettoriale, colori: 64, dettaglio: 0.8, profilo: ProfiloVettoriale.fotoFedele), avanzamento: (_) {});
      fotoOriginale = await immagineDaPixel(quadro);
      fotoRicalco = await apriImmagine(fotoSvg, latoSvg: 1400);
      debugPrint('SVG foto: ${fotoSvg.length ~/ 1024} kB');
      riletta = await apriImmagine(svg, latoSvg: 700);
      final tif = await codificaImmagine(originale!, const OpzioniUscita(FormatoImmagine.tiff));
      final bmp = await codificaImmagine(originale!, const OpzioniUscita(FormatoImmagine.bmp));
      final tif2 = await apriImmagine(tif);
      final psd = await esportaPsd(provaDoc);
      final ora = await esportaOra(provaDoc);
      int u32(int o) => (psd[o] << 24) | (psd[o + 1] << 16) | (psd[o + 2] << 8) | psd[o + 3];
      var o = 26;
      o += 4 + u32(o); // modo colore
      o += 4 + u32(o); // risorse
      o += 8; // lunghezze delle sezioni livelli
      final nLivelli = ((psd[o] << 8) | psd[o + 1]).toSigned(16).abs();
      final psdImg = im.decodePsd(psd);
      // conversione come nel convertitore: lettura dei pixel senza scheda grafica, poi JPEG
      final px = await leggiPixel(await encodePng(originale!));
      final jp = im.decodeJpg(await codificaPixel(px, const OpzioniUscita(FormatoImmagine.jpg), w: px.w ~/ 2, h: px.h ~/ 2))!;
      var somma = 0.0;
      for (final q in jp) {
        somma += q.luminanceNormalized;
      }
      debugPrint('JPEG dal convertitore: ${jp.width}×${jp.height}, luminosità media ${(somma / (jp.width * jp.height)).toStringAsFixed(2)}');
      info = 'SVG ${svg.length ~/ 1024} kB · TIFF ${tif.length ~/ 1024} kB (${tif2.width}×${tif2.height}) · BMP ${bmp.length ~/ 1024} kB · '
          'PSD ${psd.length ~/ 1024} kB ${psdImg?.width}×${psdImg?.height} livelli $nLivelli · ORA ${ora.length ~/ 1024} kB';
    });
    debugPrint('Formati: $info');
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('svgprova'),
      color: Colors.white,
      child: Column(children: [
        Text(info),
        Expanded(
          child: Row(children: [
            Expanded(child: RawImage(image: originale, fit: BoxFit.contain)),
            Expanded(child: RawImage(image: riletta, fit: BoxFit.contain)),
          ]),
        ),
      ]),
    )));
    await t.pump();
    await _shot(t, '55_svg_vettoriale');
    await t.pumpWidget(_wrap(Container(
      key: const ValueKey('svgfoto'),
      color: Colors.white,
      child: Row(children: [
        Expanded(child: RawImage(image: fotoOriginale, fit: BoxFit.contain)),
        Expanded(child: RawImage(image: fotoRicalco, fit: BoxFit.contain)),
      ]),
    )));
    await t.pump();
    await _shot(t, '71_svg_foto');
    await t.pumpWidget(_wrap(EditorScreen(key: const ValueKey('forme2'), app: app, doc: spiroDoc)));
    await t.pump();

    // Animazione: fotogrammi con carta velina
    await t.tap(find.byTooltip('Altro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Animazione (fotogrammi)'));
    await t.pumpAndSettle();
    await t.tap(find.text('Comincia'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Nuovo fotogramma vuoto'));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await t.pump();
    {
      final g = await t.startGesture(const Offset(560, 300));
      for (var i = 1; i <= 12; i++) {
        await g.moveTo(Offset(560 + i * 20.0, 300 + i * 12.0));
        await t.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await t.pump();
    }
    await _shot(t, '68_animazione');
    await t.tap(find.byTooltip('Altro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Torna al disegno con i livelli'));
    await t.pumpAndSettle();

    // Rivedi il disegno
    await t.runAsync(() async {
      for (var k = 0; k < 40 && spiroDoc.timelapse.frames.length < 3; k++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    debugPrint('Fotogrammi registrati: ${spiroDoc.timelapse.frames.length}');
    await t.tap(find.byTooltip('Altro'));
    await t.pumpAndSettle();
    await t.tap(find.text('Rivedi il disegno'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pump(const Duration(milliseconds: 400));
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await t.pump();
    await _shot(t, '41_rivedi');
    await t.pageBack();
    await t.pumpAndSettle();
    await t.pumpWidget(_wrap(CourseScreen(key: const ValueKey('corso-chiaro'), app: app, course: 'pittura')));
    await _shot(t, '33_chiaro_corso');
    await t.pumpWidget(_wrap(LessonScreen(key: const ValueKey('lez-chiaro'), app: app, lesson: lessonById('p_acquerello')!)));
    await _shot(t, '34_chiaro_lezione');
    await t.pumpWidget(_wrap(ColorsScreen(key: const ValueKey('colori-chiaro'), app: app)));
    await _shot(t, '35_chiaro_colori');
    await t.pumpWidget(_wrap(PatternsScreen(key: const ValueKey('motivi-chiaro'), app: app)));
    await _shot(t, '36_chiaro_motivi');
    Studio.apply('scuro', Brightness.dark);
  });
}

class _Pagina extends CustomPainter {
  final ColoringPage p;
  _Pagina(this.p);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    canvas.scale(size.width / p.width);
    p.draw(canvas, Size(p.width.toDouble(), p.height.toDouble()));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
