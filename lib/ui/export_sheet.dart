import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../engine/document.dart';
import '../engine/image_formats.dart';
import '../engine/layered_export.dart';
import 'dialogs.dart';
import 'theme.dart';

enum ExportFormat { png, transparent, jpg, pdf, pdfA3 }

extension ExportFormatInfo on ExportFormat {
  String get label => switch (this) {
        ExportFormat.png => 'PNG',
        ExportFormat.transparent => 'PNG trasparente',
        ExportFormat.jpg => 'JPEG',
        ExportFormat.pdf => 'PDF (A4)',
        ExportFormat.pdfA3 => 'PDF (A3)',
      };
  String get ext => switch (this) {
        ExportFormat.jpg => 'jpg',
        ExportFormat.pdf || ExportFormat.pdfA3 => 'pdf',
        _ => 'png',
      };
  String get mime => switch (this) {
        ExportFormat.jpg => 'image/jpeg',
        ExportFormat.pdf || ExportFormat.pdfA3 => 'application/pdf',
        _ => 'image/png',
      };
  String get hint => switch (this) {
        ExportFormat.png => 'Qualità piena, con la carta.',
        ExportFormat.transparent => 'Senza carta: solo linee e colori, per montaggi e adesivi.',
        ExportFormat.jpg => 'File più leggero, adatto a messaggi e social.',
        ExportFormat.pdf => 'Pagina A4 pronta da stampare.',
        ExportFormat.pdfA3 => 'Pagina A3 pronta da stampare (o da ridurre in A4).',
      };
}

bool get _photosSupported => Platform.isIOS || Platform.isMacOS || Platform.isAndroid;

String get photosLabel => Platform.isWindows ? 'Salva in Immagini' : 'Salva in Foto';

Future<Uint8List> encodeArtwork(CanvasDocument doc, ExportFormat f) async {
  switch (f) {
    case ExportFormat.png:
      return doc.exportPng();
    case ExportFormat.transparent:
      return doc.exportPng(withPaper: false);
    case ExportFormat.jpg:
      final img = await doc.compositeImage();
      try {
        return await codificaImmagine(img, OpzioniUscita(FormatoImmagine.jpg, qualita: 92, titolo: doc.name));
      } finally {
        img.dispose();
      }
    case ExportFormat.pdf:
    case ExportFormat.pdfA3:
      final png = await doc.exportPng();
      final pdf = pw.Document(title: doc.name, creator: 'Pictura');
      final image = pw.MemoryImage(png);
      final page = f == ExportFormat.pdfA3 ? PdfPageFormat.a3 : PdfPageFormat.a4;
      final format = doc.width > doc.height ? page.landscape : page;
      pdf.addPage(pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
      ));
      return pdf.save();
  }
}


/// Salva nella libreria Foto (iPhone, iPad, Mac) o nella cartella Immagini (Windows).
/// Percorso dell'ultimo file salvato in Immagini (solo Windows), per mostrarlo nella cartella.
String? ultimoFileImmagini;

Future<String> saveToGallery(Uint8List bytes, String fileName) async {
  ultimoFileImmagini = null;
  if (Platform.isWindows) {
    final home = Platform.environment['USERPROFILE'] ?? '';
    final dir = Directory('$home\\Pictures\\Pictura');
    if (!await dir.exists()) await dir.create(recursive: true);
    var name = fileName;
    final dot = name.lastIndexOf('.');
    for (var i = 2; await File('${dir.path}\\$name').exists(); i++) {
      name = '${fileName.substring(0, dot)} ($i)${fileName.substring(dot)}';
    }
    await File('${dir.path}\\$name').writeAsBytes(bytes, flush: true);
    ultimoFileImmagini = '${dir.path}\\$name';
    return 'Salvato in Immagini › Pictura';
  }
  if (!_photosSupported) throw UnsupportedError('Galleria non disponibile');
  if (!await Gal.hasAccess(toAlbum: true)) {
    final ok = await Gal.requestAccess(toAlbum: true);
    if (!ok) return 'Accesso a Foto non consentito: si può abilitare nelle Impostazioni del sistema.';
  }
  final tmp = await getTemporaryDirectory();
  final f = File('${tmp.path}/$fileName');
  await f.writeAsBytes(bytes, flush: true);
  await Gal.putImage(f.path, album: 'Pictura');
  return 'Salvato in Foto, album «Pictura»';
}

/// Salva su un file scelto dall'utente. Restituisce false se annullato.
Future<bool> saveToFile(Uint8List bytes, String fileName, ExportFormat f) async {
  final mobile = Platform.isIOS || Platform.isAndroid;
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Salva il disegno',
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: [f.ext],
    bytes: mobile ? bytes : null,
  );
  if (path == null) return false;
  if (!mobile) {
    final finalPath = path.toLowerCase().endsWith('.${f.ext}') ? path : '$path.${f.ext}';
    await File(finalPath).writeAsBytes(bytes, flush: true);
  }
  return true;
}

Future<void> shareArtwork(Uint8List bytes, String fileName, ExportFormat f, Rect? origin) async {
  final dir = await getTemporaryDirectory();
  final file = File('${dir.path}/$fileName');
  await file.writeAsBytes(bytes, flush: true);
  await Share.shareXFiles([XFile(file.path, mimeType: f.mime)], sharePositionOrigin: origin);
}

/// Fa scegliere dove salvare e scrive il file; restituisce il percorso (vuoto su iPhone e iPad).
Future<String?> salvaFile(Uint8List bytes, String fileName, FormatoImmagine f) async {
  final mobile = Platform.isIOS || Platform.isAndroid;
  final path = await FilePicker.platform.saveFile(
    dialogTitle: 'Salva l\'immagine',
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: [f.ext],
    bytes: mobile ? bytes : null,
  );
  if (path == null) return null;
  if (mobile) return '';
  final finalPath = path.toLowerCase().endsWith('.${f.ext}') ? path : '$path.${f.ext}';
  await File(finalPath).writeAsBytes(bytes, flush: true);
  return finalPath;
}

Future<void> condividiFile(List<(Uint8List, String, FormatoImmagine)> files, Rect? origin) async {
  final dir = await getTemporaryDirectory();
  final x = <XFile>[];
  for (final (bytes, name, f) in files) {
    final file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    x.add(XFile(file.path, mimeType: f.mime));
  }
  await Share.shareXFiles(x, sharePositionOrigin: origin);
}

/// Pannello delle opzioni di uscita, condiviso da «Salva» e dal convertitore.
class OpzioniUscitaPanel extends StatelessWidget {
  final FormatoImmagine formato;
  final int qualita, colori, scala;
  final double dettaglio;
  final bool? carta; // null = opzione non mostrata
  final ValueChanged<FormatoImmagine> onFormato;
  final ValueChanged<int> onQualita, onColori, onScala;
  final ValueChanged<double> onDettaglio;
  final ValueChanged<bool>? onCarta;
  final List<int> scale;
  final bool livelli;
  final ProfiloVettoriale profilo;
  final ValueChanged<ProfiloVettoriale>? onProfilo;

  /// Mostra il confronto tra originale e ricalco (solo per l'SVG vettoriale).
  final VoidCallback? onAnteprima;
  const OpzioniUscitaPanel({
    super.key,
    required this.formato,
    required this.qualita,
    required this.colori,
    required this.dettaglio,
    required this.scala,
    required this.onFormato,
    required this.onQualita,
    required this.onColori,
    required this.onDettaglio,
    required this.onScala,
    this.carta,
    this.onCarta,
    this.scale = const [100, 75, 50, 25],
    this.livelli = false,
    this.profilo = ProfiloVettoriale.illustrazione,
    this.onProfilo,
    this.onAnteprima,
  });

  @override
  Widget build(BuildContext context) {
    Widget gruppo(String t, List<FormatoImmagine> fs) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t, style: TextStyle(color: Studio.textDim, fontSize: 12)),
            const SizedBox(height: 4),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final f in fs)
                ChoiceChip(label: Text(f.label), selected: formato == f, showCheckmark: false, onSelected: (_) => onFormato(f)),
            ]),
          ]),
        );
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('FORMATO', style: Studio.label),
      const SizedBox(height: 6),
      gruppo('Immagini', const [FormatoImmagine.png, FormatoImmagine.jpg, FormatoImmagine.tiff, FormatoImmagine.bmp,
        FormatoImmagine.gif, FormatoImmagine.tga, FormatoImmagine.ico]),
      gruppo('Vettoriali', const [FormatoImmagine.svgVettoriale, FormatoImmagine.svg]),
      gruppo('Da stampare', const [FormatoImmagine.pdf, FormatoImmagine.pdfA3]),
      if (livelli) gruppo('Con i livelli', const [FormatoImmagine.psd, FormatoImmagine.ora]),
      Text(formato.hint, style: TextStyle(color: Studio.textDim, fontSize: 13)),
      if (formato == FormatoImmagine.jpg) ...[
        const SizedBox(height: 10),
        Row(children: [
          Text('Qualità', style: Studio.body),
          Expanded(child: Slider(value: qualita.toDouble(), min: 30, max: 100, divisions: 14, onChanged: (v) => onQualita(v.round()))),
          SizedBox(width: 44, child: Text('$qualita', textAlign: TextAlign.right, style: Studio.body)),
        ]),
      ],
      if (formato == FormatoImmagine.svgVettoriale) ...[
        const SizedBox(height: 12),
        Text('TIPO DI IMMAGINE', style: Studio.label),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final p in ProfiloVettoriale.values)
            ChoiceChip(
              label: Text(p.label),
              selected: profilo == p,
              showCheckmark: false,
              onSelected: onProfilo == null ? null : (_) => onProfilo!(p),
            ),
        ]),
        const SizedBox(height: 4),
        Text(profilo.hint, style: TextStyle(color: Studio.textDim, fontSize: 12)),
        const SizedBox(height: 6),
        Row(children: [
          Text('Colori', style: Studio.body),
          Expanded(child: Slider(value: colori.toDouble().clamp(2, 64), min: 2, max: 64, divisions: 62, onChanged: (v) => onColori(v.round()))),
          SizedBox(width: 44, child: Text('$colori', textAlign: TextAlign.right, style: Studio.body)),
        ]),
        Row(children: [
          Text('Dettaglio', style: Studio.body),
          Expanded(child: Slider(value: dettaglio, onChanged: onDettaglio)),
          SizedBox(width: 44, child: Text('${(dettaglio * 100).round()} %', textAlign: TextAlign.right, style: Studio.body)),
        ]),
        Text('Pochi colori e poco dettaglio danno file leggeri e forme pulite; tanti colori si avvicinano all\'originale. '
            'Il ricalco è pensato per disegni, loghi e illustrazioni: per le foto conviene «SVG (immagine)», che contiene la foto identica.',
            style: TextStyle(color: Studio.textDim, fontSize: 12)),
        if (onAnteprima != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onAnteprima,
            icon: const Icon(Icons.compare_rounded),
            label: const Text('Anteprima: originale e ricalco affiancati'),
          ),
        ],
      ],
      if (formato != FormatoImmagine.pdf && formato != FormatoImmagine.pdfA3 && formato != FormatoImmagine.ico) ...[
        const SizedBox(height: 12),
        Text('DIMENSIONE', style: Studio.label),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final sc in scale)
            ChoiceChip(
              label: Text(sc > 100 ? '$sc px' : '$sc %'),
              selected: scala == sc,
              showCheckmark: false,
              onSelected: (_) => onScala(sc),
            ),
        ]),
      ],
      if (carta != null) ...[
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: carta!,
          onChanged: onCarta,
          title: const Text('Con la carta'),
          subtitle: Text(
            formato.conTrasparenza ? 'Spento: solo linee e colori su fondo trasparente.' : 'Spento: fondo bianco al posto della carta.',
            style: TextStyle(color: Studio.textDim, fontSize: 12),
          ),
        ),
      ],
    ]);
  }
}

String pesoFile(int b) => b < 1024
    ? '$b byte'
    : b < 1024 * 1024
        ? '${(b / 1024).toStringAsFixed(0)} kB'
        : '${(b / 1024 / 1024).toStringAsFixed(1)} MB';

/// Confronto tra l'originale e il ricalco vettoriale, con zoom collegato e peso del file.
Future<void> mostraAnteprimaVettoriale(BuildContext context, Pixel src, OpzioniUscita o) async {
  final ui.Image originale, ricalco;
  final int peso;
  final sw = Stopwatch()..start();
  final avanz = ValueNotifier<double>(0);
  try {
    final r = await withBusy(context, avanzamento: avanz, () async {
      final svg = await codificaPixel(src, o, avanzamento: (v) => avanz.value = v);
      final lato = math.min(2048, math.max(src.w, src.h));
      return (await immagineDaPixel(src), await apriImmagine(svg, latoSvg: lato), svg.length);
    }(), message: 'Ricalco delle forme…');
    originale = r.$1;
    ricalco = r.$2;
    peso = r.$3;
  } catch (e) {
    if (context.mounted) showMessage(context, 'Anteprima non riuscita: $e');
    return;
  }
  sw.stop();
  if (!context.mounted) {
    originale.dispose();
    ricalco.dispose();
    return;
  }
  final zoom = TransformationController();
  Widget riquadro(String titolo, ui.Image img) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(titolo, style: Studio.label),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: ColoredBox(
                color: Colors.white,
                child: InteractiveViewer(
                  transformationController: zoom,
                  maxScale: 16,
                  child: Center(child: RawImage(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.medium)),
                ),
              ),
            ),
          ),
        ]),
      );
  await showDialog<void>(
    context: context,
    builder: (ctx) {
      final largo = MediaQuery.sizeOf(ctx).width > 700;
      return Dialog(
        insetPadding: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Text('Anteprima del ricalco', style: Studio.titolo(20))),
              IconButton(tooltip: 'Chiudi', icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(ctx)),
            ]),
            Text(
              '${o.profilo.label} · ${o.colori} colori · dettaglio ${(o.dettaglio * 100).round()} % · '
              'file SVG di ${pesoFile(peso)} · ricalcato in ${(sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} s. '
              'Allargare con due dita o la rotella: le due immagini si ingrandiscono insieme.',
              style: Studio.body.copyWith(color: Studio.textDim, fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: largo
                  ? Row(children: [riquadro('ORIGINALE', originale), const SizedBox(width: 12), riquadro('RICALCO SVG', ricalco)])
                  : Column(children: [riquadro('ORIGINALE', originale), const SizedBox(height: 10), riquadro('RICALCO SVG', ricalco)]),
            ),
          ]),
        ),
      );
    },
  );
  zoom.dispose();
  originale.dispose();
  ricalco.dispose();
}

/// Finestra «Salva»: formato, opzioni e destinazione.
Future<void> showSaveSheet(BuildContext context, CanvasDocument doc, {Rect? origin}) async {
  var formato = FormatoImmagine.png;
  var profilo = ProfiloVettoriale.illustrazione;
  var qualita = 90, colori = profilo.colori, scala = 100;
  var dettaglio = profilo.dettaglio;
  var carta = true;
  final action = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        backgroundColor: Studio.panelSolid,
        title: const Text('Esporta il disegno'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              OpzioniUscitaPanel(
                formato: formato,
                qualita: qualita,
                colori: colori,
                dettaglio: dettaglio,
                scala: scala,
                carta: carta,
                onFormato: (f) => setS(() => formato = f),
                onQualita: (v) => setS(() => qualita = v),
                onColori: (v) => setS(() => colori = v),
                onDettaglio: (v) => setS(() => dettaglio = v),
                onScala: (v) => setS(() => scala = v),
                onCarta: (v) => setS(() => carta = v),
                livelli: true,
                profilo: profilo,
                onProfilo: (p) => setS(() {
                  profilo = p;
                  colori = p.colori;
                  dettaglio = p.dettaglio;
                }),
                onAnteprima: () async {
                  final img = await doc.compositeImage(withPaper: carta);
                  final Pixel px;
                  try {
                    px = await pixelDa(img);
                  } finally {
                    img.dispose();
                  }
                  if (!ctx.mounted) return;
                  await mostraAnteprimaVettoriale(
                      ctx, px, OpzioniUscita(formato, colori: colori, dettaglio: dettaglio, profilo: profilo));
                },
              ),
              const SizedBox(height: 14),
              if (formato.perFoto && (_photosSupported || Platform.isWindows))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(ctx, 'photos'),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: Text(photosLabel),
                    ),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'file'),
                  icon: const Icon(Icons.save_alt_rounded),
                  label: const Text('Salva su file…'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => Navigator.pop(ctx, 'share'),
                  icon: const Icon(Icons.ios_share_rounded),
                  label: const Text('Condividi…'),
                ),
              ),
            ]),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla'))],
      ),
    ),
  );
  if (action == null || !context.mounted) return;
  final avanz = ValueNotifier<double>(0);
  Future<Uint8List> prepara() async {
    if (formato == FormatoImmagine.psd) return esportaPsd(doc, carta: carta, scala: scala / 100);
    if (formato == FormatoImmagine.ora) return esportaOra(doc, carta: carta, scala: scala / 100);
    final img = await doc.compositeImage(withPaper: carta);
    final Pixel px;
    try {
      px = await pixelDa(img);
    } finally {
      img.dispose();
    }
    if (px.vuota) throw const ImmagineVuota();
    return codificaPixel(
        px,
        OpzioniUscita(formato, qualita: qualita, colori: colori, dettaglio: dettaglio, titolo: doc.name, profilo: profilo),
        w: (px.w * scala / 100).round(),
        h: (px.h * scala / 100).round(),
        avanzamento: formato == FormatoImmagine.svgVettoriale ? (v) => avanz.value = v : null);
  }

  final Uint8List bytes;
  try {
    bytes = await withBusy(context, prepara(),
        avanzamento: formato == FormatoImmagine.svgVettoriale ? avanz : null,
        message: formato == FormatoImmagine.svgVettoriale
            ? 'Ricalco delle forme…'
            : (formato.conLivelli ? 'Preparazione dei livelli…' : 'Preparazione del file…'));
  } catch (e) {
    if (context.mounted) showMessage(context, 'Non è stato possibile preparare il file: $e');
    return;
  }
  final safe = doc.name.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ _\-]'), '').trim();
  final name = '${safe.isEmpty ? 'Disegno' : safe}.${formato.ext}';
  try {
    switch (action) {
      case 'photos':
        final msg = await saveToGallery(bytes, name);
        if (context.mounted) mostraSalvato(context, ultimoFileImmagini ?? '', msg);
        break;
      case 'file':
        final path = await salvaFile(bytes, name, formato);
        if (path != null && context.mounted) mostraSalvato(context, path, 'File salvato');
        break;
      case 'share':
        await condividiFile([(bytes, name, formato)], origin);
        break;
    }
  } catch (e) {
    if (context.mounted) showMessage(context, 'Salvataggio non riuscito: $e');
  }
}
