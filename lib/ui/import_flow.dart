import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';

import '../app_services.dart';
import '../engine/coloring_pages.dart';
import '../engine/document.dart';
import '../engine/image_formats.dart';
import '../engine/paper.dart';
import '../engine/util.dart';
import 'dialogs.dart';

class ImportOptions {
  final bool asLines; // true = disegno da colorare (linee sopra il colore)
  final bool clean; // converte in linee nere nette
  final int strength;
  ImportOptions(this.asLines, this.clean, this.strength);
}

const _imageExt = kEstensioniLeggibili;

bool _isPdf(Uint8List b) => b.length > 4 && b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46;

/// Sceglie un'immagine o un PDF dal dispositivo.
Future<CanvasDocument?> importFromFile(BuildContext context, AppServices app, {bool photos = false}) async {
  final res = await FilePicker.platform.pickFiles(
    // su Android il selettore nasconde i formati che non conosce (PSD, TGA…): si mostrano tutti i file
    type: photos ? FileType.image : (Platform.isAndroid ? FileType.any : FileType.custom),
    allowedExtensions: photos || Platform.isAndroid ? null : [..._imageExt, 'pdf'],
    withData: true,
  );
  if (res == null || res.files.isEmpty) return null;
  final f = res.files.first;
  var bytes = f.bytes;
  if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
  if (bytes == null) return null;
  if (!context.mounted) return null;
  final name = f.name.contains('.') ? f.name.substring(0, f.name.lastIndexOf('.')) : f.name;
  return importBytes(context, app, bytes, name);
}

/// Scarica un'immagine o un PDF da un indirizzo web.
Future<CanvasDocument?> importFromUrl(BuildContext context, AppServices app) async {
  final url = await askText(context, title: 'Scarica da internet', label: 'Indirizzo dell\'immagine o del PDF');
  if (url == null || url.isEmpty || !context.mounted) return null;
  final uri = Uri.tryParse(url.startsWith('http') ? url : 'https://$url');
  if (uri == null) return null;
  try {
    final bytes = await withBusy(context, _download(uri), message: 'Scaricamento…');
    if (!context.mounted) return null;
    final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : 'Disegno';
    final name = seg.contains('.') ? seg.substring(0, seg.lastIndexOf('.')) : seg;
    return await importBytes(context, app, bytes, name.isEmpty ? 'Disegno' : Uri.decodeComponent(name));
  } catch (e) {
    if (context.mounted) showMessage(context, 'Scaricamento non riuscito: $e');
    return null;
  }
}

Future<Uint8List> _download(Uri uri) async {
  final client = HttpClient()..userAgent = 'Mozilla/5.0 (Pictura)';
  try {
    final req = await client.getUrl(uri);
    final resp = await req.close();
    if (resp.statusCode != 200) throw 'errore HTTP ${resp.statusCode}';
    final out = <int>[];
    await for (final chunk in resp) {
      out.addAll(chunk);
    }
    return Uint8List.fromList(out);
  } finally {
    client.close();
  }
}

Future<CanvasDocument?> importBytes(BuildContext context, AppServices app, Uint8List bytes, String name) async {
  ui.Image? img;
  if (_isPdf(bytes)) {
    img = await _pickPdfPage(context, app, bytes);
  } else {
    try {
      img = await apriImmagine(bytes, latoSvg: app.settings.maxSide);
    } catch (_) {
      if (context.mounted) showMessage(context, 'Formato di immagine non riconosciuto.');
      return null;
    }
  }
  if (img == null || !context.mounted) return null;
  final opts = await _askOptions(context);
  if (opts == null || !context.mounted) return null;
  final source = img;
  return withBusy(context, _buildDoc(app, source, name, opts), message: 'Preparo il disegno…');
}

Future<CanvasDocument> _buildDoc(AppServices app, ui.Image src, String name, ImportOptions o) async {
  final maxSide = app.settings.maxSide;
  final s = math.min(1.0, maxSide / math.max(src.width, src.height));
  // Le immagini piccole vengono ingrandite per avere tratti morbidi.
  final up = math.max(src.width, src.height) < 1400 ? 1400 / math.max(src.width, src.height) : 1.0;
  final k = s < 1 ? s : up;
  final w = (src.width * k).round(), h = (src.height * k).round();
  var lines = await renderImage(w, h, (c) {
    c.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = Colors.white);
    c.drawImageRect(
      src,
      Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
  });
  if (o.clean) {
    final cleaned = await cleanLineArt(lines, o.strength);
    lines.dispose();
    lines = cleaned;
  }
  return CanvasDocument.create(
    name: name,
    width: w,
    height: h,
    paper: PaperType.white,
    textures: app.textures,
    lines: lines,
    placement: o.asLines ? LinePlacement.above : LinePlacement.below,
  );
}

/// Converte un disegno scansionato/scaricato in linee nere nette su bianco
/// (toglie grigi, ombre di scansione e artefatti JPEG).
Future<ui.Image> cleanLineArt(ui.Image img, int strength) async {
  final px = await rawRgba(img);
  final hi = (150 + strength).clamp(120, 245);
  final lo = (hi - 90).clamp(20, 200);
  final out = Uint8List(px.length);
  for (var i = 0; i < px.length; i += 4) {
    final lum = (px[i] * 299 + px[i + 1] * 587 + px[i + 2] * 114) ~/ 1000;
    int v;
    if (lum <= lo) {
      v = 0;
    } else if (lum >= hi) {
      v = 255;
    } else {
      v = ((lum - lo) * 255 ~/ (hi - lo));
    }
    out[i] = v;
    out[i + 1] = v;
    out[i + 2] = v;
    out[i + 3] = 255;
  }
  return imageFromRgba(out, img.width, img.height);
}

Future<ImportOptions?> _askOptions(BuildContext context) {
  var asLines = true;
  var clean = true;
  var strength = 40.0;
  return showDialog<ImportOptions>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return AlertDialog(
        title: const Text('Come vuoi usare l\'immagine?'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RadioListTile<bool>(
                value: true,
                groupValue: asLines,
                title: const Text('Disegno da colorare'),
                subtitle: const Text('Le linee restano sempre sopra il colore; modalità guidata disponibile.'),
                onChanged: (v) => setState(() {
                  asLines = true;
                  clean = true;
                }),
              ),
              RadioListTile<bool>(
                value: false,
                groupValue: asLines,
                title: const Text('Immagine di sfondo'),
                subtitle: const Text('Foto o illustrazione su cui dipingere sopra liberamente.'),
                onChanged: (v) => setState(() {
                  asLines = false;
                  clean = false;
                }),
              ),
              const Divider(),
              SwitchListTile(
                value: clean,
                title: const Text('Pulisci le linee (bianco e nero netto)'),
                subtitle: const Text('Consigliato per disegni scaricati o scansionati.'),
                onChanged: (v) => setState(() => clean = v),
              ),
              if (clean) ...[
                Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: Text('Intensità: ${strength.round()}'),
                ),
                Slider(
                  value: strength,
                  min: 0,
                  max: 90,
                  onChanged: (v) => setState(() => strength = v),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ImportOptions(asLines, clean, strength.round())),
            child: const Text('Apri'),
          ),
        ],
      );
    }),
  );
}

/// Mostra le pagine del PDF e restituisce quella scelta, ad alta risoluzione.
Future<ui.Image?> _pickPdfPage(BuildContext context, AppServices app, Uint8List bytes) async {
  final thumbs = <ui.Image>[];
  try {
    await withBusy(context, () async {
      var count = 0;
      await for (final page in Printing.raster(bytes, dpi: 30)) {
        thumbs.add(await page.toImage());
        count++;
        if (count >= 60) break;
      }
    }(), message: 'Leggo il PDF…');
  } catch (e) {
    if (context.mounted) showMessage(context, 'Impossibile leggere il PDF: $e');
    return null;
  }
  if (thumbs.isEmpty || !context.mounted) return null;
  int? index = 0;
  if (thumbs.length > 1) {
    index = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Scegli la pagina (${thumbs.length})'),
        content: SizedBox(
          width: 560,
          height: 460,
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 130,
              childAspectRatio: 0.72,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: thumbs.length,
            itemBuilder: (ctx, i) => InkWell(
              onTap: () => Navigator.pop(ctx, i),
              child: Column(
                children: [
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(border: Border.all(color: Colors.black26)),
                      child: RawImage(image: thumbs[i], fit: BoxFit.contain),
                    ),
                  ),
                  Text('${i + 1}'),
                ],
              ),
            ),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla'))],
      ),
    );
  }
  if (index == null || !context.mounted) return null;
  final t = thumbs[index];
  // 30 dpi → dimensione della pagina in pollici
  final inches = math.max(t.width, t.height) / 30.0;
  final dpi = (app.settings.maxSide / inches).clamp(72.0, 600.0);
  final pageIndex = index;
  try {
    return await withBusy(context, () async {
      await for (final page in Printing.raster(bytes, pages: [pageIndex], dpi: dpi)) {
        return page.toImage();
      }
      return null;
    }(), message: 'Preparo la pagina…');
  } catch (e) {
    if (context.mounted) showMessage(context, 'Impossibile leggere la pagina: $e');
    return null;
  }
}

/// Crea un nuovo documento da una pagina da colorare inclusa nell'app.
Future<CanvasDocument> createFromColoringPage(AppServices app, ColoringPage page) async {
  ui.Image? immagine;
  if (page.asset != null) {
    final dati = await rootBundle.load('${page.asset}.png');
    immagine = await decodeImageBytes(dati.buffer.asUint8List(dati.offsetInBytes, dati.lengthInBytes));
  }
  final lines = await renderImage(page.width, page.height, (c) {
    final size = Size(page.width.toDouble(), page.height.toDouble());
    c.drawRect(Offset.zero & size, Paint()..color = Colors.white);
    if (immagine != null) {
      c.drawImageRect(immagine, Rect.fromLTWH(0, 0, immagine.width.toDouble(), immagine.height.toDouble()),
          Offset.zero & size, Paint()..filterQuality = FilterQuality.high);
    } else {
      page.draw(c, size);
    }
  });
  immagine?.dispose();
  return CanvasDocument.create(
    name: page.name,
    width: page.width,
    height: page.height,
    paper: PaperType.white,
    textures: app.textures,
    lines: lines,
  );
}
