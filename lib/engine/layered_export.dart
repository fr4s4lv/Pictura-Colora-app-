import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';

import 'document.dart';
import 'image_formats.dart';
import 'util.dart';

/// Un livello pronto per l'esportazione: pixel RGBA, nome, visibilità, opacità, fusione.
class LivelloEsportato {
  final String nome;
  final Uint8List rgba;
  final Uint8List png;
  final bool visibile;
  final double opacita;
  final String fusione; // normale, moltiplica, schiarisci, sovrapponi, colore
  LivelloEsportato(this.nome, this.rgba, this.png, this.visibile, this.opacita, this.fusione);
}

class _Lavoro {
  final int w, h;
  final List<LivelloEsportato> livelli; // dal basso verso l'alto
  final Uint8List unito; // RGBA dell'immagine finale
  final Uint8List unitoPng;
  _Lavoro(this.w, this.h, this.livelli, this.unito, this.unitoPng);
}

Future<ui.Image> _scala(ui.Image img, double s) async {
  if (s == 1) return img;
  final w = (img.width * s).round(), h = (img.height * s).round();
  return renderImage(w, h, (c) {
    c.scale(s);
    c.drawImage(img, ui.Offset.zero, ui.Paint()..filterQuality = ui.FilterQuality.high);
  });
}

Future<_Lavoro> _prepara(CanvasDocument d, {required bool carta, double scala = 1}) async {
  await d.idle();
  final liv = <LivelloEsportato>[];
  Future<void> aggiungi(String nome, ui.Image img, bool vis, double op, String fus, {bool tieni = true}) async {
    final s = await _scala(img, scala);
    liv.add(LivelloEsportato(nome, (await pixelDa(s)).rgba, await encodePng(s), vis, op, fus));
    if (s != img) s.dispose();
  }

  if (carta && d.paperImage != null) await aggiungi('Carta', d.paperImage!, true, 1, 'normale');
  if (d.lines != null && d.linesVisible && d.linePlacement == LinePlacement.below) {
    await aggiungi('Linee del disegno', d.lines!, true, 1, 'normale');
  }
  for (final l in d.layers) {
    await aggiungi(l.name, l.image, l.visible, l.opacity, l.blend.name);
  }
  if (d.lines != null && d.linesVisible && d.linePlacement != LinePlacement.below) {
    await aggiungi('Linee del disegno', d.lines!, true, 1, 'normale');
  }
  final tutto = await d.compositeImage(withPaper: carta);
  final u = await _scala(tutto, scala);
  final rgba = (await pixelDa(u)).rgba, png = await encodePng(u);
  final w = u.width, h = u.height;
  if (u != tutto) u.dispose();
  tutto.dispose();
  return _Lavoro(w, h, liv, rgba, png);
}

/// Photoshop (PSD) con un livello per ciascun livello di Pictura (più carta e linee).
Future<Uint8List> esportaPsd(CanvasDocument d, {bool carta = true, double scala = 1}) async =>
    compute(_psd, await _prepara(d, carta: carta, scala: scala));

/// OpenRaster (ORA): si apre con Krita, GIMP, MyPaint.
Future<Uint8List> esportaOra(CanvasDocument d, {bool carta = true, double scala = 1}) async =>
    compute(_ora, await _prepara(d, carta: carta, scala: scala));

// ---------------------------------------------------------------------------
// PSD

class _B {
  final BytesBuilder b = BytesBuilder(copy: false);
  void u8(int v) => b.addByte(v & 0xFF);
  void u16(int v) => b.add([(v >> 8) & 0xFF, v & 0xFF]);
  void u32(int v) => b.add([(v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF]);
  void str(String s) => b.add(ascii.encode(s));
  void bytes(List<int> v) => b.add(v);
  int get length => b.length;
  Uint8List take() => b.takeBytes();
}

/// PackBits di una riga.
void _packBits(Uint8List src, int start, int n, BytesBuilder out) {
  var i = 0;
  while (i < n) {
    // ripetizione?
    var run = 1;
    while (i + run < n && run < 128 && src[start + i + run] == src[start + i]) {
      run++;
    }
    if (run >= 3) {
      out.addByte((257 - run) & 0xFF);
      out.addByte(src[start + i]);
      i += run;
      continue;
    }
    // tratto letterale
    final s = i;
    var lit = 0;
    while (i < n && lit < 128) {
      if (i + 2 < n && src[start + i] == src[start + i + 1] && src[start + i] == src[start + i + 2]) break;
      i++;
      lit++;
    }
    out.addByte(lit - 1);
    out.add(Uint8List.sublistView(src, start + s, start + s + lit));
  }
}

/// Canale compresso RLE: [compressione=1][conteggi delle righe][righe].
Uint8List _canaleRle(Uint8List rgba, int w, int h, int ch) {
  final plane = Uint8List(w);
  final counts = BytesBuilder(copy: false);
  final data = BytesBuilder(copy: false);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      plane[x] = rgba[(y * w + x) * 4 + ch];
    }
    final before = data.length;
    _packBits(plane, 0, w, data);
    final len = data.length - before;
    counts.add([(len >> 8) & 0xFF, len & 0xFF]);
  }
  final out = BytesBuilder(copy: false)
    ..add([0, 1])
    ..add(counts.takeBytes())
    ..add(data.takeBytes());
  return out.takeBytes();
}

String _chiavePsd(String f) => switch (f) {
      'moltiplica' => 'mul ',
      'schiarisci' => 'scrn',
      'sovrapponi' => 'over',
      'colore' => 'colr',
      _ => 'norm',
    };

Uint8List _psd(_Lavoro j) {
  final w = j.w, h = j.h;
  final o = _B()
    ..str('8BPS')
    ..u16(1)
    ..bytes(List.filled(6, 0))
    ..u16(4) // RGB + alfa nell'immagine unita
    ..u32(h)
    ..u32(w)
    ..u16(8)
    ..u16(3)
    ..u32(0) // dati del modo colore
    ..u32(0); // risorse
  // --- informazioni sui livelli
  final records = _B();
  final canali = <List<Uint8List>>[];
  for (final l in j.livelli) {
    final ch = [for (final c in [3, 0, 1, 2]) _canaleRle(l.rgba, w, h, c)];
    canali.add(ch);
    records
      ..u32(0)
      ..u32(0)
      ..u32(h)
      ..u32(w)
      ..u16(4);
    for (var k = 0; k < 4; k++) {
      records
        ..u16(k == 0 ? 0xFFFF : k - 1) // -1 = trasparenza, poi R, G, B
        ..u32(ch[k].length);
    }
    records
      ..str('8BIM')
      ..str(_chiavePsd(l.fusione))
      ..u8((l.opacita * 255).round().clamp(0, 255))
      ..u8(0)
      ..u8(l.visibile ? 0 : 2)
      ..u8(0);
    // dati extra: maschera (0), intervalli di fusione (0), nome pascal + nome Unicode
    final extra = _B()
      ..u32(0)
      ..u32(0);
    final asciiName = l.nome.codeUnits.map((c) => c < 128 ? c : 0x3F).take(255).toList();
    extra.u8(asciiName.length);
    extra.bytes(asciiName);
    var pad = (1 + asciiName.length) % 4;
    if (pad != 0) extra.bytes(List.filled(4 - pad, 0));
    final uni = _B()..u32(l.nome.length);
    for (final c in l.nome.codeUnits) {
      uni.u16(c);
    }
    var ub = uni.take();
    if (ub.length.isOdd) ub = Uint8List.fromList([...ub, 0]);
    extra
      ..str('8BIM')
      ..str('luni')
      ..u32(ub.length)
      ..bytes(ub);
    final eb = extra.take();
    records
      ..u32(eb.length)
      ..bytes(eb);
  }
  final info = _B()..u16(j.livelli.length);
  info.bytes(records.take());
  for (final ch in canali) {
    for (final c in ch) {
      info.bytes(c);
    }
  }
  var ib = info.take();
  if (ib.length.isOdd) ib = Uint8List.fromList([...ib, 0]);
  final lm = _B()
    ..u32(ib.length)
    ..bytes(ib)
    ..u32(0); // maschera globale
  final lmb = lm.take();
  o
    ..u32(lmb.length)
    ..bytes(lmb);
  // --- immagine unita (RLE, canali uno dopo l'altro)
  o.u16(1);
  final counts = _B();
  final data = BytesBuilder(copy: false);
  final plane = Uint8List(w);
  for (final c in [0, 1, 2, 3]) {
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        plane[x] = j.unito[(y * w + x) * 4 + c];
      }
      final before = data.length;
      _packBits(plane, 0, w, data);
      counts.u16(data.length - before);
    }
  }
  o
    ..bytes(counts.take())
    ..bytes(data.takeBytes());
  return o.take();
}

// ---------------------------------------------------------------------------
// OpenRaster

String _xml(String s) => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

String _oraOp(String f) => switch (f) {
      'moltiplica' => 'svg:multiply',
      'schiarisci' => 'svg:screen',
      'sovrapponi' => 'svg:overlay',
      'colore' => 'svg:color',
      _ => 'svg:src-over',
    };

Uint8List _ora(_Lavoro j) {
  final a = Archive();
  final mt = ArchiveFile('mimetype', 16, ascii.encode('image/openraster'))..compress = false;
  a.addFile(mt);
  final sb = StringBuffer()
    ..writeln("<?xml version='1.0' encoding='UTF-8'?>")
    ..writeln('<image version="0.0.5" w="${j.w}" h="${j.h}" xres="72" yres="72">')
    ..writeln('<stack>');
  // in stack.xml il primo livello è quello in cima
  for (var i = j.livelli.length - 1; i >= 0; i--) {
    final l = j.livelli[i];
    final src = 'data/livello$i.png';
    sb.writeln('<layer name="${_xml(l.nome)}" src="$src" x="0" y="0" opacity="${l.opacita.toStringAsFixed(3)}" '
        'visibility="${l.visibile ? 'visible' : 'hidden'}" composite-op="${_oraOp(l.fusione)}"/>');
    a.addFile(ArchiveFile(src, l.png.length, l.png));
  }
  sb
    ..writeln('</stack>')
    ..writeln('</image>');
  final xml = utf8.encode(sb.toString());
  a.addFile(ArchiveFile('stack.xml', xml.length, xml));
  a.addFile(ArchiveFile('mergedimage.png', j.unitoPng.length, j.unitoPng));
  a.addFile(ArchiveFile('Thumbnails/thumbnail.png', j.unitoPng.length, j.unitoPng));
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}
