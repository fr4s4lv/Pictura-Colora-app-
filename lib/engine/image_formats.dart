import 'dart:convert';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image/image.dart' as im;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pictura_nativo/pictura_nativo.dart';

import 'util.dart';
import 'vectorize.dart';

export 'vectorize.dart' show ProfiloVettoriale;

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
      'Ricalca le zone di colore in forme vettoriali: si ingrandisce senza sgranare. Per disegni, loghi e illustrazioni; non adatto alle foto.'),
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
  final ProfiloVettoriale profilo; // SVG vettoriale
  const OpzioniUscita(this.formato,
      {this.qualita = 90,
      this.colori = 16,
      this.dettaglio = 0.6,
      this.sfondo = const ui.Color(0xFFFFFFFF),
      this.titolo = 'Pictura',
      this.profilo = ProfiloVettoriale.illustrazione});
}

/// Pixel RGBA non premoltiplicati, pronti per i codificatori: tutto il lavoro
/// di conversione si fa qui, senza passare dalla scheda grafica.
class Pixel {
  final int w, h;
  final Uint8List rgba;
  const Pixel(this.w, this.h, this.rgba);

  /// Vero se l'immagine è del tutto trasparente (lettura non riuscita o immagine vuota).
  bool get vuota {
    final px = rgba;
    for (var i = 3; i < px.length; i += 4 * 7) {
      if (px[i] != 0) return false;
    }
    for (var i = 3; i < px.length; i += 4) {
      if (px[i] != 0) return false;
    }
    return true;
  }
}

class ImmagineVuota implements Exception {
  const ImmagineVuota();
  @override
  String toString() => 'l\'immagine letta è vuota (nessun pixel visibile)';
}

/// Legge i pixel di un'immagine già disegnata (colori non premoltiplicati).
Future<Pixel> pixelDa(ui.Image img) async {
  final bd = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  if (bd == null) throw const ImmagineVuota();
  return Pixel(img.width, img.height, bd.buffer.asUint8List(bd.offsetInBytes, bd.lengthInBytes));
}

/// Codifica un'immagine nel formato richiesto, eventualmente ridimensionandola a [w]×[h].
Future<Uint8List> codificaImmagine(ui.Image img, OpzioniUscita o, {int? w, int? h}) async {
  final p = await pixelDa(img);
  if (p.vuota) throw const ImmagineVuota();
  return codificaPixel(p, o, w: w, h: h);
}

/// Codifica dei pixel nel formato richiesto (in un isolate a parte).
/// Con [avanzamento] si riceve l'avanzamento da 0 a 1 (per il ricalco vettoriale).
Future<Uint8List> codificaPixel(Pixel p, OpzioniUscita o, {int? w, int? h, void Function(double)? avanzamento}) async {
  final job = _Lavoro(p, o.formato.name, o.qualita, o.colori, o.dettaglio, o.sfondo?.toARGB32() ?? 0xFFFFFFFF,
      o.titolo, w ?? p.w, h ?? p.h, o.profilo.index);
  if (avanzamento == null) return compute(_codificaCpu, job);
  final porta = ReceivePort();
  await Isolate.spawn(_codificaConAvanzamento, (job, porta.sendPort), onError: porta.sendPort, errorsAreFatal: true);
  try {
    await for (final m in porta) {
      if (m is double) {
        avanzamento(m);
      } else if (m is Uint8List) {
        return m;
      } else if (m is List) {
        throw Exception(m.isEmpty ? 'errore nel ricalco' : m.first);
      }
    }
    throw Exception('il ricalco si è interrotto');
  } finally {
    porta.close();
  }
}

void Function(double)? _avanzamentoIsolate;

Future<void> _codificaConAvanzamento((_Lavoro, SendPort) a) async {
  final (job, porta) = a;
  _avanzamentoIsolate = porta.send;
  final r = await _codificaCpu(job);
  porta.send(r);
}

class _Lavoro {
  final Pixel p;
  final String fmt, titolo;
  final int qualita, colori, sfondo, w, h, profilo;
  final double dettaglio;
  _Lavoro(this.p, this.fmt, this.qualita, this.colori, this.dettaglio, this.sfondo, this.titolo, this.w, this.h,
      this.profilo);
}

im.Image _daPixel(Pixel p) =>
    im.Image.fromBytes(width: p.w, height: p.h, bytes: Uint8List.fromList(p.rgba).buffer, numChannels: 4, order: im.ChannelOrder.rgba);

im.Image _misura(im.Image src, int w, int h) {
  w = math.max(1, w);
  h = math.max(1, h);
  if (w == src.width && h == src.height) return src;
  final riduci = w < src.width || h < src.height;
  return im.copyResize(src, width: w, height: h, interpolation: riduci ? im.Interpolation.average : im.Interpolation.cubic);
}

/// Posa l'immagine su un fondo pieno (per i formati senza trasparenza).
im.Image _suFondo(im.Image src, int argb) {
  final br = (argb >> 16) & 255, bg = (argb >> 8) & 255, bb = argb & 255;
  final out = im.Image(width: src.width, height: src.height, numChannels: 3);
  final s = src.toUint8List(), d = out.toUint8List();
  for (var i = 0, j = 0; i < s.length; i += 4, j += 3) {
    final a = s[i + 3];
    if (a == 255) {
      d[j] = s[i];
      d[j + 1] = s[i + 1];
      d[j + 2] = s[i + 2];
    } else {
      final ia = 255 - a;
      d[j] = (s[i] * a + br * ia + 127) ~/ 255;
      d[j + 1] = (s[i + 1] * a + bg * ia + 127) ~/ 255;
      d[j + 2] = (s[i + 2] * a + bb * ia + 127) ~/ 255;
    }
  }
  return out;
}

Future<Uint8List> _codificaCpu(_Lavoro j) async {
  final f = FormatoImmagine.values.byName(j.fmt);
  var img = _misura(_daPixel(j.p), j.w, j.h);
  switch (f) {
    case FormatoImmagine.png:
      return im.encodePng(img);
    case FormatoImmagine.jpg:
      return im.encodeJpg(_suFondo(img, j.sfondo), quality: j.qualita);
    case FormatoImmagine.bmp:
      return im.encodeBmp(_suFondo(img, j.sfondo));
    case FormatoImmagine.tiff:
      return im.encodeTiff(img);
    case FormatoImmagine.gif:
      return im.encodeGif(img);
    case FormatoImmagine.tga:
      return im.encodeTga(img);
    case FormatoImmagine.ico:
      if (math.max(img.width, img.height) > 256) {
        final s = 256 / math.max(img.width, img.height);
        img = _misura(img, (img.width * s).round(), (img.height * s).round());
      }
      return im.encodeIco(img);
    case FormatoImmagine.svg:
      final w = img.width, h = img.height;
      final png = im.encodePng(img);
      return Uint8List.fromList(utf8.encode('<svg xmlns="http://www.w3.org/2000/svg" '
          'xmlns:xlink="http://www.w3.org/1999/xlink" width="$w" height="$h" viewBox="0 0 $w $h">\n'
          '<image width="$w" height="$h" xlink:href="data:image/png;base64,${base64Encode(png)}"/>\n</svg>\n'));
    case FormatoImmagine.svgVettoriale:
      final w = img.width, h = img.height;
      final profilo = ProfiloVettoriale.values[j.profilo];
      final lato = latoDiLavoro(profilo, j.dettaglio, w, h);
      final s = lato / math.max(w, h);
      final v = s == 1 ? img : _misura(img, (w * s).round(), (h * s).round());
      final rgba = v.convert(numChannels: 4).getBytes(order: im.ChannelOrder.rgba);
      final svg = vectorizeToSvg(VectorizeJob(rgba, v.width, v.height,
          colors: j.colori, detail: j.dettaglio, profilo: profilo, outW: w, outH: h, avanzamento: _avanzamentoIsolate));
      return Uint8List.fromList(utf8.encode(svg));
    case FormatoImmagine.pdf:
    case FormatoImmagine.pdfA3:
      final png = im.encodePng(_suFondo(img, j.sfondo));
      final doc = pw.Document(title: j.titolo, creator: 'Pictura');
      final page = f == FormatoImmagine.pdfA3 ? PdfPageFormat.a3 : PdfPageFormat.a4;
      doc.addPage(pw.Page(
        pageFormat: img.width > img.height ? page.landscape : page,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain)),
      ));
      return await doc.save();
    case FormatoImmagine.psd:
    case FormatoImmagine.ora:
      throw UnsupportedError('I formati con i livelli si esportano solo dai disegni');
  }
}

/// Ridimensiona sulla scheda grafica (per le anteprime).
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

/// Legge i pixel di qualsiasi immagine supportata, senza passare dalla scheda grafica
/// quando possibile: prima con i decodificatori interni (PNG, JPEG, GIF, WebP, BMP, TIFF,
/// TGA, ICO, PSD), poi con quelli del sistema (HEIC su iPhone, iPad e Mac); gli SVG
/// si disegnano alla grandezza [latoSvg].
Future<Pixel> leggiPixel(Uint8List bytes, {int latoSvg = 2048}) async {
  if (eSvg(bytes)) {
    final img = await _rasterizzaSvg(utf8.decode(bytes, allowMalformed: true), latoSvg);
    try {
      return await pixelDa(img);
    } finally {
      img.dispose();
    }
  }
  final cpu = await compute(_decodificaInterna, bytes);
  if (cpu != null) return cpu;
  final png = await PicturaNativo.inPng(bytes);
  if (png != null) {
    final p = await compute(_decodificaInterna, png);
    if (p != null) return p;
  }
  // ultima possibilità: il decodificatore di Flutter
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  codec.dispose();
  try {
    final p = await pixelDa(frame.image);
    if (p.vuota) throw const ImmagineVuota();
    return p;
  } finally {
    frame.image.dispose();
  }
}

/// Crea un'immagine da disegnare a partire dai pixel.
Future<ui.Image> immagineDaPixel(Pixel p) async {
  final buf = await ui.ImmutableBuffer.fromUint8List(p.rgba);
  final desc = ui.ImageDescriptor.raw(buf, width: p.w, height: p.h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await desc.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  desc.dispose();
  buf.dispose();
  return frame.image;
}

/// Apre qualsiasi immagine supportata. I pixel si leggono con [leggiPixel], così
/// l'immagine è sempre in sRGB a 8 bit (le foto in Display P3 o a 16 bit
/// davano esportazioni bianche o nere).
Future<ui.Image> apriImmagine(Uint8List bytes, {int latoSvg = 2048}) async {
  if (eSvg(bytes)) return _rasterizzaSvg(utf8.decode(bytes, allowMalformed: true), latoSvg);
  try {
    return await immagineDaPixel(await leggiPixel(bytes, latoSvg: latoSvg));
  } catch (_) {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }
}

Pixel? _decodificaInterna(Uint8List b) {
  try {
    final dec = im.findDecoderForData(b);
    if (dec == null) return null;
    var d = dec.decode(b, frame: 0);
    if (d == null) return null;
    d = im.bakeOrientation(d);
    final rgba = d.convert(numChannels: 4, format: im.Format.uint8, alpha: 255);
    return Pixel(rgba.width, rgba.height, Uint8List.fromList(rgba.getBytes(order: im.ChannelOrder.rgba)));
  } catch (_) {
    return null;
  }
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
