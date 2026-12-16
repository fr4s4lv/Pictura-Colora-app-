import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as im;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'util.dart';
import 'vectorize.dart';

/// Formati di uscita per l'esportazione e il convertitore.
enum FormatoImmagine {
  png('PNG', 'png', 'image/png', 'Senza perdita di qualità, con la trasparenza.'),
  jpg('JPEG', 'jpg', 'image/jpeg', 'File leggero, adatto a messaggi e social; qualità regolabile.'),
  tiff('TIFF', 'tif', 'image/tiff', 'Per la stampa professionale e l\'archivio, senza perdite.'),
  bmp('BMP', 'bmp', 'image/bmp', 'Formato semplice di Windows, non compresso.'),
  gif('GIF', 'gif', 'image/gif', 'Al massimo 256 colori: per disegni a tinte piatte.'),
  ico('ICO', 'ico', 'image/x-icon', 'Icona per Windows (256×256 al massimo).'),
  tga('TGA', 'tga', 'image/x-tga', 'Per giochi e programmi 3D.'),
  pdf('PDF (A4)', 'pdf', 'application/pdf', 'Pagina A4 pronta da stampare.'),
  pdfA3('PDF (A3)', 'pdf', 'application/pdf', 'Pagina A3 pronta da stampare.'),
  svg('SVG (immagine)', 'svg', 'image/svg+xml', 'SVG che contiene l\'immagine così com\'è: si apre ovunque, ma non è vettoriale.'),
  svgVettoriale('SVG vettoriale', 'svg', 'image/svg+xml',
      'Ricalca le zone di colore in forme vettoriali: si ingrandisce senza sgranare. Ideale per disegni a tinte piatte e linee.'),
  psd('Photoshop (PSD)', 'psd', 'image/vnd.adobe.photoshop',
      'Con tutti i livelli (anche carta e linee), opacità e fusioni: si apre con Photoshop, Procreate, Krita, GIMP, Affinity.'),
  ora('OpenRaster (ORA)', 'ora', 'image/openraster', 'Con tutti i livelli: formato aperto di Krita, GIMP e MyPaint.');

  final String label, ext, mime, hint;
  const FormatoImmagine(this.label, this.ext, this.mime, this.hint);

  bool get raster => this != pdf && this != pdfA3 && this != svg && this != svgVettoriale && !conLivelli;

  /// Formati che conservano i livelli (solo per i disegni, non per il convertitore).
  bool get conLivelli => this == psd || this == ora;

  /// Formati che la libreria Foto accetta.
  bool get perFoto => this == png || this == jpg || this == gif || this == tiff || this == bmp;

  bool get conTrasparenza =>
      this == png || this == tiff || this == gif || this == ico || this == tga || name.startsWith('svg') || conLivelli;
}

class OpzioniUscita {
  final FormatoImmagine formato;
  final int qualita; // JPEG 1-100
  final int colori; // SVG vettoriale
  final double dettaglio; // SVG vettoriale 0-1
  final ui.Color? sfondo; // per i formati senza trasparenza (JPEG, BMP, PDF)
  final String titolo;
  const OpzioniUscita(this.formato,
      {this.qualita = 90, this.colori = 12, this.dettaglio = 0.6, this.sfondo = const ui.Color(0xFFFFFFFF), this.titolo = 'Pictura'});
}

/// Codifica un'immagine nel formato richiesto.
Future<Uint8List> codificaImmagine(ui.Image img, OpzioniUscita o) async {
  final f = o.formato;
  var src = img;
  var temp = false;
  if (f == FormatoImmagine.ico && math.max(img.width, img.height) > 256) {
    final s = 256 / math.max(img.width, img.height);
    src = await ridimensiona(img, (img.width * s).round(), (img.height * s).round());
    temp = true;
  }
  try {
    final w = src.width, h = src.height;
    switch (f) {
      case FormatoImmagine.png:
        return await encodePng(src);
      case FormatoImmagine.svg:
        final png = await encodePng(src);
        return Uint8List.fromList(utf8.encode('<svg xmlns="http://www.w3.org/2000/svg" '
            'xmlns:xlink="http://www.w3.org/1999/xlink" width="$w" height="$h" viewBox="0 0 $w $h">\n'
            '<image width="$w" height="$h" xlink:href="data:image/png;base64,${base64Encode(png)}"/>\n</svg>\n'));
      case FormatoImmagine.svgVettoriale:
        // si lavora al massimo a 1600 px di lato: abbastanza per contorni fedeli, in tempi ragionevoli
        const lim = 1200;
        ui.Image v = src;
        var tv = false;
        if (math.max(w, h) > lim) {
          final s = lim / math.max(w, h);
          v = await ridimensiona(src, (w * s).round(), (h * s).round());
          tv = true;
        }
        final px = await rawRgba(v);
        final job = VectorizeJob(px, v.width, v.height, colors: o.colori, detail: o.dettaglio);
        if (tv) v.dispose();
        var svg = await compute(vectorizeToSvg, job);
        if (tv) {
          // si riportano le misure a quelle originali
          svg = svg.replaceFirst(RegExp(r'width="\d+" height="\d+"'), 'width="$w" height="$h"');
        }
        return Uint8List.fromList(utf8.encode(svg));
      case FormatoImmagine.pdf:
      case FormatoImmagine.pdfA3:
        final flat = await _appiattisci(src, o.sfondo ?? const ui.Color(0xFFFFFFFF));
        final png = await encodePng(flat);
        flat.dispose();
        final doc = pw.Document(title: o.titolo, creator: 'Pictura');
        final page = f == FormatoImmagine.pdfA3 ? PdfPageFormat.a3 : PdfPageFormat.a4;
        doc.addPage(pw.Page(
          pageFormat: w > h ? page.landscape : page,
          margin: const pw.EdgeInsets.all(28),
          build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain)),
        ));
        return await doc.save();
      default:
        final senzaAlfa = f == FormatoImmagine.jpg || f == FormatoImmagine.bmp;
        final base = senzaAlfa ? await _appiattisci(src, o.sfondo ?? const ui.Color(0xFFFFFFFF)) : src;
        final px = await rawRgba(base);
        if (senzaAlfa) base.dispose();
        return await compute(_codificaRaster, _Raster(px, w, h, f.name, o.qualita));
    }
  } finally {
    if (temp) src.dispose();
  }
}

class _Raster {
  final Uint8List px;
  final int w, h, q;
  final String fmt;
  _Raster(this.px, this.w, this.h, this.fmt, this.q);
}

Uint8List _codificaRaster(_Raster r) {
  final image = im.Image.fromBytes(width: r.w, height: r.h, bytes: r.px.buffer, numChannels: 4);
  final out = switch (r.fmt) {
    'jpg' => im.encodeJpg(image, quality: r.q),
    'tiff' => im.encodeTiff(image),
    'bmp' => im.encodeBmp(image),
    'gif' => im.encodeGif(image),
    'ico' => im.encodeIco(image),
    'tga' => im.encodeTga(image),
    _ => im.encodePng(image),
  };
  return Uint8List.fromList(out);
}

Future<ui.Image> _appiattisci(ui.Image img, ui.Color fondo) => renderImage(img.width, img.height, (c) {
      c.drawRect(ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), ui.Paint()..color = fondo);
      c.drawImage(img, ui.Offset.zero, ui.Paint());
    });

Future<ui.Image> ridimensiona(ui.Image img, int w, int h) => renderImage(math.max(1, w), math.max(1, h), (c) {
      c.drawImageRect(img, ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          ui.Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), ui.Paint()..filterQuality = ui.FilterQuality.high);
    });

// ---------------------------------------------------------------------------
// Lettura

/// Formati che si possono aprire.
const kEstensioniLeggibili = ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp', 'heic', 'heif', 'tif', 'tiff', 'tga', 'ico', 'psd', 'svg'];

bool eSvg(Uint8List b) {
  final head = utf8.decode(b.sublist(0, math.min(b.length, 1024)), allowMalformed: true).trimLeft().toLowerCase();
  return head.startsWith('<svg') || (head.startsWith('<?xml') && head.contains('<svg')) || head.contains('<svg');
}

/// Apre qualsiasi immagine supportata: prima con i decodificatori del sistema,
/// poi con quelli interni (TIFF, TGA, PSD…), e gli SVG disegnandoli alla grandezza [latoSvg].
Future<ui.Image> apriImmagine(Uint8List bytes, {int latoSvg = 2048}) async {
  if (eSvg(bytes)) return _rasterizzaSvg(utf8.decode(bytes, allowMalformed: true), latoSvg);
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  } catch (_) {
    final px = await compute(_decodificaInterna, bytes);
    if (px == null) throw const FormatException('Formato non riconosciuto');
    final c = ui.ImmutableBuffer.fromUint8List(px.$3);
    final buf = await c;
    final desc = ui.ImageDescriptor.raw(buf, width: px.$1, height: px.$2, pixelFormat: ui.PixelFormat.rgba8888);
    final codec = await desc.instantiateCodec();
    final frame = await codec.getNextFrame();
    codec.dispose();
    desc.dispose();
    buf.dispose();
    return frame.image;
  }
}

(int, int, Uint8List)? _decodificaInterna(Uint8List b) {
  final d = im.decodeImage(b);
  if (d == null) return null;
  final rgba = d.convert(numChannels: 4, format: im.Format.uint8);
  return (rgba.width, rgba.height, Uint8List.fromList(rgba.getBytes(order: im.ChannelOrder.rgba)));
}

Future<ui.Image> _rasterizzaSvg(String svg, int lato) async {
  final info = await vg.loadPicture(SvgStringLoader(svg), null);
  try {
    var sw = info.size.width, sh = info.size.height;
    if (sw <= 0 || sh <= 0) {
      sw = lato.toDouble();
      sh = lato.toDouble();
    }
    final s = lato / math.max(sw, sh);
    final w = math.max(1, (sw * s).round()), h = math.max(1, (sh * s).round());
    return await renderImage(w, h, (c) {
      c.scale(s);
      c.drawPicture(info.picture);
    });
  } finally {
    info.picture.dispose();
  }
}

/// Nome del formato riconosciuto dai primi byte (per il convertitore).
String nomeFormato(Uint8List b, String nomeFile) {
  if (b.length > 8 && b[0] == 0x89 && b[1] == 0x50) return 'PNG';
  if (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8) return 'JPEG';
  if (b.length > 4 && b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46) return 'GIF';
  if (b.length > 12 && b[0] == 0x52 && b[1] == 0x49 && b[8] == 0x57 && b[9] == 0x45) return 'WebP';
  if (b.length > 2 && b[0] == 0x42 && b[1] == 0x4D) return 'BMP';
  if (b.length > 4 && ((b[0] == 0x49 && b[1] == 0x49) || (b[0] == 0x4D && b[1] == 0x4D))) return 'TIFF';
  if (b.length > 4 && b[0] == 0x38 && b[1] == 0x42 && b[2] == 0x50 && b[3] == 0x53) return 'PSD';
  if (b.length > 12 && b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70) return 'HEIC';
  if (b.length > 4 && b[0] == 0 && b[1] == 0 && b[2] == 1 && b[3] == 0) return 'ICO';
  if (eSvg(b)) return 'SVG';
  final dot = nomeFile.lastIndexOf('.');
  return dot < 0 ? '?' : nomeFile.substring(dot + 1).toUpperCase();
}
