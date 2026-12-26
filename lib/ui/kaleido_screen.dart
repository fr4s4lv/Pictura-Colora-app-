import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:image/image.dart' as im;
import 'package:path_provider/path_provider.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../app_services.dart';
import '../engine/coloring_pages.dart';
import '../engine/document.dart';
import '../engine/kaleido.dart';
import '../engine/paper.dart';
import '../engine/plates.dart';
import '../engine/settings.dart';
import '../engine/util.dart';
import 'color_picker.dart';
import 'dialogs.dart';
import 'export_sheet.dart';
import 'import_flow.dart';
import 'theme.dart';

/// Caleidoscopio virtuale: si gira, si scuote, ci si disegna dentro, se ne salva il risultato.
class KaleidoScreen extends StatefulWidget {
  final AppServices app;

  /// Apre un disegno nell'editor (dalla schermata iniziale).
  final Future<void> Function(CanvasDocument doc) onOpenDoc;
  const KaleidoScreen({super.key, required this.app, required this.onOpenDoc});

  @override
  State<KaleidoScreen> createState() => _KaleidoScreenState();
}

class _KaleidoScreenState extends State<KaleidoScreen> with SingleTickerProviderStateMixin {
  late final ScenaCaleido scena;
  late final Ticker _ticker;
  final _repaint = ValueNotifier<int>(0);
  Duration _last = Duration.zero;

  bool disegna = false;
  bool gira = true;

  /// Pannello dei comandi visibile (chiuso = caleidoscopio a tutto schermo).
  bool comandiAperti = true;
  /// Velocità della rotazione automatica (0 = ferma, 1 = veloce) e verso.
  double velocita = 0.4;
  bool orario = true;

  /// Inclinando iPhone o iPad i vetri cadono verso il basso (sensore di movimento).
  bool inclina = false;
  Offset _gravita = const Offset(0, 1);
  StreamSubscription<AccelerometerEvent>? _sensore;
  bool _orizzontale = false;
  double _dpr = 1;

  static bool get sensoreDisponibile => Platform.isIOS || Platform.isAndroid;

  /// Radianti al secondo: piano e preciso in basso, più deciso in alto.
  double get _radSec => (orario ? 1 : -1) * (0.04 + 1.4 * velocita * velocita);

  void setInclina(bool on) {
    _sensore?.cancel();
    _sensore = null;
    inclina = on;
    _gravita = const Offset(0, 1);
    if (!on || !sensoreDisponibile) return;
    try {
      _sensore = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
        // gravità nelle coordinate dello schermo verticale (y verso il basso)
        var gx = -e.x, gy = e.y;
        final m = math.sqrt(gx * gx + gy * gy);
        if (m < 1.5) return; // appoggiato piatto: nessuna direzione
        gx /= m;
        gy /= m;
        // l'interfaccia ruota con il dispositivo: si sceglie la rotazione compatibile con la forma dello schermo
        final candidati = _orizzontale ? [math.pi / 2, -math.pi / 2] : [0.0, math.pi];
        var best = candidati.first;
        var bd = -2.0;
        for (final a in candidati) {
          // componente «in giù» della gravità nell'interfaccia ruotata di a
          final y = -gx * math.sin(a) + gy * math.cos(a);
          if (y > bd) {
            bd = y;
            best = a;
          }
        }
        final co = math.cos(-best), si = math.sin(-best);
        final g = Offset(gx * co - gy * si, gx * si + gy * co);
        _gravita = Offset.lerp(_gravita, g, 0.25)!;
      }, onError: (_) {});
    } catch (_) {
      inclina = false;
    }
  }
  int coloreTratto = 0;
  double spessore = 0.025;
  String nomeTavolozza = kTavolozzeCaleido.first.nome;

  // gesto
  Offset? _centro;
  double _raggio = 1;
  double? _angoloPrec;
  TrattoCaleido? _tratto;

  @override
  void initState() {
    super.initState();
    scena = ScenaCaleido(palette: kTavolozzeCaleido.first.colori, seed: DateTime.now().millisecond + 1);
    // i vetri si posano prima di mostrarli
    for (var i = 0; i < 90; i++) {
      scena.passo(0.03);
    }
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero ? 0.016 : (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (gira && _angoloPrec == null) scena.tubo += _radSec * dt;
    // piccoli passi: la simulazione resta stabile anche girando in fretta
    final n = (dt / 0.008).ceil().clamp(1, 6);
    for (var i = 0; i < n; i++) {
      scena.passo(dt / n, gravita: inclina ? _gravita : const Offset(0, 1));
    }
    _repaint.value++;
  }

  @override
  void dispose() {
    _sensore?.cancel();
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Gesti sul caleidoscopio

  Offset _locale(Offset p) {
    final c = _centro ?? Offset.zero;
    final v = (p - c) / _raggio;
    final co = math.cos(-scena.tubo), si = math.sin(-scena.tubo);
    return Offset(v.dx * co - v.dy * si, v.dx * si + v.dy * co);
  }

  void _inizio(Offset p) {
    final c = _centro;
    if (c == null) return;
    if (disegna) {
      final q = piegaNelloSpicchio(_locale(p), scena.spicchi, specchi: scena.specchi);
      if (q.distance > 1) return;
      final t = TrattoCaleido([q], scena.colore(coloreTratto), spessore);
      scena.tratti.add(t);
      _tratto = t;
    } else {
      _angoloPrec = math.atan2(p.dy - c.dy, p.dx - c.dx);
    }
  }

  void _muovi(Offset p) {
    final c = _centro;
    if (c == null) return;
    final t = _tratto;
    if (t != null) {
      final q = piegaNelloSpicchio(_locale(p), scena.spicchi, specchi: scena.specchi);
      if (q.distance <= 1.0 && (q - t.pts.last).distance > 0.004) t.pts.add(q);
      return;
    }
    final prev = _angoloPrec;
    if (prev == null) return;
    final a = math.atan2(p.dy - c.dy, p.dx - c.dx);
    var d = a - prev;
    if (d > math.pi) d -= 2 * math.pi;
    if (d < -math.pi) d += 2 * math.pi;
    scena.tubo += d;
    _angoloPrec = a;
  }

  void _fine() {
    _tratto = null;
    _angoloPrec = null;
  }

  // -------------------------------------------------------------------------
  // Tavolozze

  void aggiorna(VoidCallback f) => setState(f);

  void _usa(String nome, List<Color> colori) {
    if (colori.isEmpty) return;
    setState(() {
      nomeTavolozza = nome;
      scena.palette = List.of(colori);
      coloreTratto = coloreTratto % colori.length;
    });
  }

  Future<void> _creaTavolozza() async {
    final colori = List<Color>.of(scena.palette);
    final nome = TextEditingController(text: 'La mia tavolozza');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Tavolozza personale'),
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              TextField(controller: nome, decoration: const InputDecoration(labelText: 'Nome')),
              const SizedBox(height: 14),
              Text('Toccare un colore per cambiarlo.', style: Studio.body.copyWith(color: Studio.textDim)),
              const SizedBox(height: 10),
              Wrap(spacing: 10, runSpacing: 10, children: [
                for (var i = 0; i < colori.length; i++)
                  GestureDetector(
                    onTap: () => showColorSheet(ctx, colori[i], const [], widget.app.settings, (c) => set(() => colori[i] = c)),
                    onLongPress: colori.length > 2 ? () => set(() => colori.removeAt(i)) : null,
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: colori[i],
                        shape: BoxShape.circle,
                        border: Border.all(color: Studio.ink(60), width: 1.5),
                      ),
                    ),
                  ),
                if (colori.length < 10)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => showColorSheet(ctx, colori.last, const [], widget.app.settings, (c) => set(() => colori.add(c))),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Studio.ink(90), width: 1.5)),
                      child: Icon(Icons.add_rounded, color: Studio.textDim),
                    ),
                  ),
              ]),
              const SizedBox(height: 8),
              Text('Tenere premuto un colore per toglierlo.', style: Studio.body.copyWith(color: Studio.textDim, fontSize: 12)),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Salva e usa')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final n = nome.text.trim().isEmpty ? 'La mia tavolozza' : nome.text.trim();
    final st = widget.app.settings;
    st.palettes.add(UserPalette(n, [for (final c in colori) c.toARGB32()]));
    await st.save();
    _usa(n, colori);
  }

  Future<void> _armonie() async {
    var base = scena.palette.first;
    var tipo = Armonia.triade;
    final res = await showDialog<List<Color>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        final colori = armonia(base, tipo);
        return AlertDialog(
          title: const Text('Armonie di colore'),
          content: SizedBox(
            width: 440,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Text('Colore di partenza', style: Studio.body),
                const Spacer(),
                GestureDetector(
                  onTap: () => showColorSheet(ctx, base, const [], widget.app.settings, (c) => set(() => base = c)),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: base, shape: BoxShape.circle, border: Border.all(color: Studio.ink(60), width: 1.5)),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in Armonia.values)
                  ChoiceChip(label: Text(a.label), selected: a == tipo, showCheckmark: false, onSelected: (_) => set(() => tipo = a)),
              ]),
              const SizedBox(height: 16),
              _Striscia(colori, height: 44),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            FilledButton(onPressed: () => Navigator.pop(ctx, colori), child: const Text('Usa')),
          ],
        );
      }),
    );
    if (res != null) _usa('Armonia', res);
  }

  Future<List<Color>> _dominanti(ui.Image img) async {
    const n = 72;
    final small = await renderImage(n, n, (c) {
      c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          const Rect.fromLTWH(0, 0, n * 1.0, n * 1.0), Paint()..filterQuality = FilterQuality.medium);
    });
    final px = await rawRgba(small);
    small.dispose();
    return compute(_kmedie, px);
  }

  Future<void> _daFoto() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
    if (res == null || res.files.isEmpty) return;
    final f = res.files.first;
    var bytes = f.bytes;
    if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
    if (bytes == null) return;
    try {
      final img = await decodeImageBytes(bytes);
      final colori = await _dominanti(img);
      img.dispose();
      _usa('Dalla foto', colori);
    } catch (_) {
      if (mounted) showMessage(context, 'Formato di immagine non riconosciuto.');
    }
  }

  Future<void> _daOpera() async {
    final nomi = [for (final n in kPaintPlates.keys) if (plateImage(n) != null) n];
    final scelta = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('I colori di un\'opera'),
        content: SizedBox(
          width: 560,
          height: 460,
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 130, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.8),
            itemCount: nomi.length,
            itemBuilder: (_, i) {
              final n = nomi[i];
              final credito = kPaintPlates[n] ?? n;
              return InkWell(
                onTap: () => Navigator.pop(ctx, n),
                borderRadius: BorderRadius.circular(10),
                child: Column(children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: RawImage(image: plateImage(n), fit: BoxFit.cover, width: double.infinity),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(credito.split(',').first, maxLines: 1, overflow: TextOverflow.ellipsis, style: Studio.body.copyWith(fontSize: 11.5)),
                ]),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla'))],
      ),
    );
    if (scelta == null) return;
    final img = plateImage(scelta);
    if (img == null) return;
    _usa((kPaintPlates[scelta] ?? scelta).split(',').first, await _dominanti(img));
  }

  // -------------------------------------------------------------------------
  // Risultati

  Future<ui.Image> _immagine(int lato, {bool contorni = false, ScenaCaleido? s}) {
    final sc = s ?? scena;
    return renderImage(lato, lato, (c) {
      c.drawRect(Rect.fromLTWH(0, 0, lato.toDouble(), lato.toDouble()),
          Paint()..color = contorni ? Colors.white : sc.fondo.color);
      paintCaleido(c, Offset(lato / 2, lato / 2), lato / 2 * 0.98, sc, contorni: contorni, rotazione: sc.tubo);
    });
  }

  String get _nomeFile => 'Caleidoscopio ${DateTime.now().millisecondsSinceEpoch % 100000}';

  Future<void> _salva({required bool condividi, BuildContext? origine}) async {
    final box = origine?.findRenderObject() as RenderBox?;
    final rect = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final img = await _immagine(2048);
    final bytes = await encodePng(img);
    img.dispose();
    if (condividi) {
      await shareArtwork(bytes, '$_nomeFile.png', ExportFormat.png, rect);
    } else {
      final msg = await saveToGallery(bytes, '$_nomeFile.png');
      if (mounted) mostraSalvato(context, ultimoFileImmagini ?? '', msg);
    }
  }

  Future<void> _comeDisegno() async {
    final lato = widget.app.settings.maxSide;
    final doc = await withBusy(context, () async {
      final img = await _immagine(lato);
      return CanvasDocument.create(
        name: 'Caleidoscopio',
        width: lato,
        height: lato,
        paper: PaperType.white,
        textures: widget.app.textures,
        paint: img,
      );
    }());
    if (!mounted) return;
    await widget.onOpenDoc(doc);
  }

  Future<void> _daColorare() async {
    final fermo = scena.copia();
    final pagina = ColoringPage('Caleidoscopio da colorare', 2048, 2048,
        (c, s) => paintCaleido(c, Offset(s.width / 2, s.height / 2), s.width / 2 * 0.97, fermo, contorni: true, rotazione: fermo.tubo),
        'Mandala');
    final doc = await withBusy(context, createFromColoringPage(widget.app, pagina));
    if (!mounted) return;
    await widget.onOpenDoc(doc);
  }

  Future<void> _gif(BuildContext origine) async {
    final box = origine.findRenderObject() as RenderBox?;
    final rect = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      final bytes = await withBusy(context, () async {
        final s = scena.copia();
        final v = _radSec.abs() < 0.1 ? 0.35 : _radSec;
        final frames = <Uint8List>[];
        for (var f = 0; f < 60; f++) {
          for (var k = 0; k < 5; k++) {
            s.tubo += v * 0.016 * 1.6;
            s.passo(0.016);
          }
          final img = await _immagine(420, s: s);
          frames.add(await encodePng(img));
          img.dispose();
        }
        return compute(_gifAnimata, frames);
      }(), message: 'Preparazione della GIF…');
      final dir = await getTemporaryDirectory();
      final f = File('${dir.path}/$_nomeFile.gif');
      await f.writeAsBytes(bytes, flush: true);
      await Share.shareXFiles([XFile(f.path, mimeType: 'image/gif')], sharePositionOrigin: rect);
    } catch (_) {
      if (mounted) showMessage(context, 'Non è stato possibile preparare la GIF.');
    }
  }

  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final sz = MediaQuery.sizeOf(context);
    final wide = sz.width >= 860;
    _orizzontale = sz.width > sz.height;
    _dpr = MediaQuery.devicePixelRatioOf(context);
    final vista = LayoutBuilder(builder: (ctx, cons) {
      final lato = math.min(cons.maxWidth, cons.maxHeight);
      _raggio = lato / 2 * 0.96;
      _centro = Offset(cons.maxWidth / 2, cons.maxHeight / 2);
      return GestureDetector(
        key: const ValueKey('caleidoscopio'),
        behavior: HitTestBehavior.opaque,
        onPanStart: (d) => _inizio(d.localPosition),
        onPanUpdate: (d) => _muovi(d.localPosition),
        onPanEnd: (_) => _fine(),
        onPanCancel: _fine,
        onDoubleTap: () => scena.agita(),
        child: CustomPaint(
          size: Size(cons.maxWidth, cons.maxHeight),
          painter: _CaleidoPainter(scena, _repaint, _dpr),
        ),
      );
    });
    final comandi = _Comandi(stato: this);
    return Scaffold(
      backgroundColor: Studio.fondoPagina.last,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Studio.text,
        title: Text('Caleidoscopio', style: Studio.titolo(22)),
        actions: [
          IconButton(
            tooltip: comandiAperti ? 'Caleidoscopio a tutto schermo' : 'Mostra i comandi',
            icon: Icon(comandiAperti ? Icons.fullscreen_rounded : Icons.tune_rounded),
            onPressed: () => setState(() => comandiAperti = !comandiAperti),
          ),
          Builder(
            builder: (b) => IconButton(
              tooltip: 'Condividi l\'immagine',
              icon: const Icon(Icons.ios_share_rounded),
              onPressed: () => _salva(condividi: true, origine: b),
            ),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: !comandiAperti
            ? Padding(padding: const EdgeInsets.all(8), child: vista)
            : wide
                ? Row(children: [
                    Expanded(child: Padding(padding: const EdgeInsets.all(16), child: vista)),
                    SizedBox(width: 360, child: comandi),
                  ])
                : Column(children: [
                    Expanded(flex: 5, child: Padding(padding: const EdgeInsets.all(8), child: vista)),
                    Expanded(flex: 4, child: comandi),
                  ]),
      ),
    );
  }
}

List<Color> _kmedie(Uint8List px) => coloriDominanti(px);

Uint8List _gifAnimata(List<Uint8List> frames) {
  final enc = im.GifEncoder(delay: 8, repeat: 0, samplingFactor: 20);
  for (final f in frames) {
    final img = im.decodePng(f);
    if (img != null) enc.addFrame(img);
  }
  return enc.finish()!;
}

class _CaleidoPainter extends CustomPainter {
  final ScenaCaleido s;
  final double dpr;
  _CaleidoPainter(this.s, Listenable repaint, this.dpr) : super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 * 0.96;
    // ombra e anello del tubo
    canvas.drawCircle(
        c + const Offset(0, 6),
        r * 1.02,
        Paint()
          ..color = const Color(0x55000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    canvas.drawCircle(
        c,
        r * 1.035,
        Paint()
          ..shader = SweepGradient(colors: const [Color(0xFF6B5A44), Color(0xFFCDB48A), Color(0xFF6B5A44), Color(0xFFCDB48A), Color(0xFF6B5A44)],
                  transform: GradientRotation(s.tubo))
              .createShader(Rect.fromCircle(center: c, radius: r * 1.04)));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
    paintCaleido(canvas, c, r, s, rotazione: s.tubo, pixelRatio: dpr);
    // oculare: i bordi si scuriscono (vignettatura) e il vetro riflette un poco
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: const [Color(0x00000000), Color(0x00000000), Color(0x55000000), Color(0xDD000000)],
            stops: const [0, 0.72, 0.93, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r)));
    canvas.drawArc(
        Rect.fromCircle(center: c, radius: r * 0.9),
        3.6,
        0.9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.05
          ..strokeCap = StrokeCap.round
          ..color = const Color(0x12FFFFFF)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.03));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CaleidoPainter old) => true;
}

class _Striscia extends StatelessWidget {
  final List<Color> colori;
  final double height;
  const _Striscia(this.colori, {this.height = 22});

  @override
  Widget build(BuildContext context) {
    final n = colori.length;
    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(height / 3),
        gradient: n == 0
            ? null
            : LinearGradient(
                colors: [for (final c in colori) ...[c, c]],
                stops: [for (var i = 0; i < n; i++) ...[i / n, (i + 1) / n]],
              ),
      ),
    );
  }
}

class _Comandi extends StatelessWidget {
  final _KaleidoScreenState stato;
  const _Comandi({required this.stato});

  @override
  Widget build(BuildContext context) {
    final s = stato.scena;
    final st = stato;
    void set(VoidCallback f) => st.aggiorna(f);
    Widget titolo(String t) => Padding(
          padding: const EdgeInsets.only(top: 16, bottom: 8),
          child: Text(t.toUpperCase(), style: Studio.body.copyWith(fontSize: 11.5, letterSpacing: 1.1, color: Studio.textDim)),
        );
    Widget tav(String nome, List<Color> colori) {
      final sel = st.nomeTavolozza == nome;
      return Padding(
        padding: const EdgeInsets.only(right: 10),
        child: InkWell(
          onTap: () => st._usa(nome, colori),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 112,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: sel ? Studio.accent : Studio.ink(30), width: sel ? 2 : 1),
            ),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Striscia(colori),
              const SizedBox(height: 6),
              Text(nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: Studio.body.copyWith(fontSize: 12)),
            ]),
          ),
        ),
      );
    }

    final personali = stato.widget.app.settings.palettes;
    return StudioPanel(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 6, 12, 12),
      child: ListView(children: [
        titolo('Come si usa'),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, icon: Icon(Icons.threesixty_rounded, size: 18), label: Text('Gira')),
            ButtonSegment(value: true, icon: Icon(Icons.brush_rounded, size: 18), label: Text('Disegna')),
          ],
          selected: {st.disegna},
          onSelectionChanged: (v) => set(() => st.disegna = v.first),
        ),
        const SizedBox(height: 6),
        Text(
          st.disegna
              ? 'Disegnare sul cerchio: gli specchi moltiplicano il tratto.'
              : 'Trascinare in cerchio per girare il tubo; doppio tocco per scuotere.',
          style: Studio.body.copyWith(fontSize: 12.5, color: Studio.textDim),
        ),
        const SizedBox(height: 6),
        Row(children: [
          StudioIconButton(
            icon: st.gira ? Icons.pause_rounded : Icons.play_arrow_rounded,
            tooltip: st.gira ? 'Ferma la rotazione' : 'Gira da solo',
            active: st.gira,
            onPressed: () => set(() => st.gira = !st.gira),
          ),
          StudioIconButton(
            icon: st.orario ? Icons.rotate_right_rounded : Icons.rotate_left_rounded,
            tooltip: st.orario ? 'Gira in senso orario' : 'Gira in senso antiorario',
            onPressed: () => set(() => st.orario = !st.orario),
          ),
          Expanded(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Slider(
                value: st.velocita,
                onChanged: (v) => set(() {
                  st.velocita = v;
                  st.gira = true;
                }),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22),
                child: Row(children: [
                  Text('Piano', style: Studio.body.copyWith(fontSize: 11, color: Studio.textDim)),
                  const Spacer(),
                  Text('Veloce', style: Studio.body.copyWith(fontSize: 11, color: Studio.textDim)),
                ]),
              ),
            ]),
          ),
          StudioIconButton(icon: Icons.vibration_rounded, tooltip: 'Scuoti', onPressed: s.agita),
          StudioIconButton(
            icon: Icons.casino_rounded,
            tooltip: 'Vetri nuovi',
            onPressed: () => set(() => s.nuoviVetri(DateTime.now().microsecond + 1)),
          ),
        ]),
        if (_KaleidoScreenState.sensoreDisponibile)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            title: Text('Inclinare per muovere i vetri', style: Studio.body),
            value: st.inclina,
            onChanged: (v) => set(() => st.setInclina(v)),
          ),
        if (st.disegna) ...[
          titolo('Tratto'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (var i = 0; i < s.palette.length; i++)
              GestureDetector(
                onTap: () => set(() => st.coloreTratto = i),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: s.palette[i],
                    shape: BoxShape.circle,
                    border: Border.all(color: st.coloreTratto == i ? Studio.accent : Studio.ink(50), width: st.coloreTratto == i ? 3 : 1.2),
                  ),
                ),
              ),
          ]),
          Row(children: [
            Text('Spessore', style: Studio.body),
            Expanded(child: Slider(value: st.spessore, min: 0.005, max: 0.08, onChanged: (v) => set(() => st.spessore = v))),
            TextButton(
              onPressed: s.tratti.isEmpty ? null : () => set(s.tratti.removeLast),
              child: const Text('Annulla'),
            ),
            TextButton(
              onPressed: s.tratti.isEmpty ? null : () => set(s.tratti.clear),
              child: const Text('Cancella'),
            ),
          ]),
        ],
        titolo('Specchi'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(
              label: const Text('Due specchi: rosone'),
              selected: s.specchi == 2,
              showCheckmark: false,
              onSelected: (_) => set(() => s.specchi = 2)),
          ChoiceChip(
              label: const Text('Tre specchi: tutto il campo'),
              selected: s.specchi == 3,
              showCheckmark: false,
              onSelected: (_) => set(() => s.specchi = 3)),
        ]),
        if (s.specchi == 2) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final n in [6, 8, 10, 12, 16, 24])
              ChoiceChip(
                  label: Text('$n spicchi'), selected: s.spicchi == n, showCheckmark: false, onSelected: (_) => set(() => s.spicchi = n)),
          ]),
        ],
        titolo('Colori'),
        SizedBox(
          height: 70,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final p in kTavolozzeCaleido) tav(p.nome, p.colori),
            for (final p in personali)
              if (p.colors.length >= 2) tav(p.name, [for (final c in p.colors) Color(c)]),
          ]),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          ActionChip(avatar: const Icon(Icons.palette_outlined, size: 18), label: const Text('Crea una tavolozza'), onPressed: st._creaTavolozza),
          ActionChip(avatar: const Icon(Icons.auto_awesome_rounded, size: 18), label: const Text('Armonie'), onPressed: st._armonie),
          ActionChip(avatar: const Icon(Icons.photo_outlined, size: 18), label: const Text('Da una foto'), onPressed: st._daFoto),
          ActionChip(avatar: const Icon(Icons.museum_outlined, size: 18), label: const Text('Da un\'opera'), onPressed: st._daOpera),
        ]),
        titolo('Stile'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in StileCaleido.values)
            ChoiceChip(label: Text(f.label), selected: s.stile == f, showCheckmark: false, onSelected: (_) => set(() => s.stile = f)),
        ]),
        if (s.stile != StileCaleido.vetri)
          Row(children: [
            Text('Ricchezza', style: Studio.body),
            Expanded(child: Slider(value: s.ricchezza, onChanged: (v) => set(() => s.ricchezza = v))),
          ]),
        titolo(s.stile == StileCaleido.vetri ? 'Vetri e fondo' : 'Forme e fondo'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in FormaVetri.values)
            ChoiceChip(
              label: Text(switch (f) { FormaVetri.vetri => 'Schegge', FormaVetri.perline => 'Perline', FormaVetri.misti => 'Misti' }),
              selected: s.forma == f,
              showCheckmark: false,
              onSelected: (_) => set(() {
                s.forma = f;
                s.nuoviVetri();
              }),
            ),
        ]),
        Row(children: [
          Text('Quanti', style: Studio.body),
          Expanded(
            child: Slider(
              value: s.quanti.toDouble(),
              min: 16,
              max: 90,
              onChanged: (v) => set(() => s.quanti = v.round()),
              onChangeEnd: (_) => set(s.nuoviVetri),
            ),
          ),
        ]),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in FondoCaleido.values)
            ChoiceChip(label: Text(f.label), selected: s.fondo == f, showCheckmark: false, onSelected: (_) => set(() => s.fondo = f)),
        ]),
        titolo('Il risultato'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          if (Platform.isIOS || Platform.isMacOS || Platform.isWindows || Platform.isAndroid)
            ActionChip(
              avatar: const Icon(Icons.download_rounded, size: 18),
              label: Text(Platform.isWindows ? 'Salva in Immagini' : 'Salva in Foto'),
              onPressed: () => st._salva(condividi: false),
            ),
          ActionChip(avatar: const Icon(Icons.brush_outlined, size: 18), label: const Text('Apri come disegno'), onPressed: st._comeDisegno),
          ActionChip(avatar: const Icon(Icons.format_paint_outlined, size: 18), label: const Text('Disegno da colorare'), onPressed: st._daColorare),
          Builder(
            builder: (b) => ActionChip(
              avatar: const Icon(Icons.gif_box_outlined, size: 18),
              label: const Text('GIF animata'),
              onPressed: () => st._gif(b),
            ),
          ),
        ]),
        const SizedBox(height: 8),
      ]),
    );
  }
}
