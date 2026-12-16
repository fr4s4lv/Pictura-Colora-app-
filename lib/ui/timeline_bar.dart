import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as im;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../engine/image_formats.dart';
import 'dialogs.dart';
import 'editor_controller.dart';
import 'theme.dart';

/// Barra dei fotogrammi: riproduzione, carta velina, fotogrammi ed esportazione.
class TimelineBar extends StatelessWidget {
  final EditorController ctrl;
  final bool compact;
  const TimelineBar({super.key, required this.ctrl, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final d = ctrl.doc;
    final n = d.layers.length;
    final a = d.active;
    final pieno = n >= d.limiteLivelli;
    return StudioPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            StudioIconButton(
              icon: ctrl.animPlaying ? Icons.stop_rounded : Icons.play_arrow_rounded,
              tooltip: ctrl.animPlaying ? 'Ferma' : 'Riproduci',
              active: ctrl.animPlaying,
              onPressed: ctrl.animPlaying ? ctrl.stopAnim : ctrl.playAnim,
            ),
            PopupMenuButton<int>(
              tooltip: 'Fotogrammi al secondo',
              initialValue: d.fps,
              onSelected: ctrl.setFps,
              itemBuilder: (_) => [for (final f in const [2, 4, 6, 8, 10, 12, 15, 24]) PopupMenuItem(value: f, child: Text('$f al secondo'))],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Text('${d.fps} fps', style: Studio.body.copyWith(fontWeight: FontWeight.w600)),
              ),
            ),
            PopupMenuButton<int>(
              tooltip: 'Carta velina',
              initialValue: d.cipolla,
              onSelected: ctrl.setCipolla,
              itemBuilder: (_) => [
                const PopupMenuItem(value: 0, child: Text('Senza carta velina')),
                const PopupMenuItem(value: 1, child: Text('Carta velina: 1 fotogramma')),
                const PopupMenuItem(value: 2, child: Text('Carta velina: 2 fotogrammi')),
                const PopupMenuItem(value: 3, child: Text('Carta velina: 3 fotogrammi')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                child: Icon(Icons.layers_outlined, color: d.cipolla > 0 ? Studio.accent : Studio.textDim),
              ),
            ),
            const SizedBox(width: 4),
            Text('Fotogramma ${a + 1} di $n', style: Studio.body.copyWith(color: Studio.textDim, fontSize: 12.5)),
            const Spacer(),
            StudioIconButton(
              icon: Icons.add_rounded,
              tooltip: 'Nuovo fotogramma vuoto',
              onPressed: pieno ? null : () => ctrl.layerAction((x) => x.addLayer()),
            ),
            StudioIconButton(
              icon: Icons.copy_rounded,
              tooltip: 'Duplica il fotogramma',
              onPressed: pieno ? null : () => ctrl.layerAction((x) => x.duplicateLayer(a)),
            ),
            StudioIconButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Sposta prima',
              onPressed: a > 0 ? () => ctrl.layerAction((x) => x.moveLayer(a, -1)) : null,
            ),
            StudioIconButton(
              icon: Icons.arrow_forward_rounded,
              tooltip: 'Sposta dopo',
              onPressed: a < n - 1 ? () => ctrl.layerAction((x) => x.moveLayer(a, 1)) : null,
            ),
            StudioIconButton(
              icon: Icons.delete_outline_rounded,
              tooltip: 'Elimina il fotogramma',
              onPressed: n > 1 ? () => ctrl.layerAction((x) => x.deleteLayer(a)) : null,
            ),
            Builder(
              builder: (b) => StudioIconButton(
                icon: Icons.ios_share_rounded,
                tooltip: 'Esporta l\'animazione',
                onPressed: () => _esporta(context, b),
              ),
            ),
          ]),
          SizedBox(
            height: compact ? 56 : 70,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: n,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                final sel = i == a;
                final ratio = d.width / d.height;
                return GestureDetector(
                  onTap: () => ctrl.selectLayer(i),
                  child: Container(
                    width: (compact ? 52 : 66) * ratio.clamp(0.6, 1.6),
                    decoration: BoxDecoration(
                      color: Studio.paper,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: sel ? Studio.accent : Studio.line, width: sel ? 2.5 : 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Stack(fit: StackFit.expand, children: [
                      RawImage(image: d.layers[i].image, fit: BoxFit.contain),
                      Positioned(
                        left: 3,
                        top: 2,
                        child: Text('${i + 1}', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: sel ? Studio.accent : Colors.black54)),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }

  Future<void> _esporta(BuildContext context, BuildContext b) async {
    final box = b.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final scelta = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Esporta l\'animazione'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'gif'),
            child: const ListTile(
              leading: Icon(Icons.gif_box_outlined),
              title: Text('GIF animata'),
              subtitle: Text('Si apre ovunque e si ripete all\'infinito'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, 'zip'),
            child: const ListTile(
              leading: Icon(Icons.folder_zip_outlined),
              title: Text('Fotogrammi PNG (ZIP)'),
              subtitle: Text('Un\'immagine per fotogramma, per montare un video'),
            ),
          ),
        ],
      ),
    );
    if (scelta == null || !context.mounted) return;
    final d = ctrl.doc;
    try {
      final bytes = await withBusy(context, () async {
        final frames = <Pixel>[];
        final lato = scelta == 'gif' ? 720 : null;
        for (var i = 0; i < d.layers.length; i++) {
          final img = await d.compositeImage(fotogramma: i, maxSide: lato);
          try {
            frames.add(await pixelDa(img));
          } finally {
            img.dispose();
          }
        }
        if (frames.every((f) => f.vuota)) throw const ImmagineVuota();
        return scelta == 'gif' ? compute(_gif, (frames, d.fps)) : compute(_zip, frames);
      }(), message: 'Preparazione dell\'animazione…');
      final safe = d.name.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ _\-]'), '').trim();
      final name = '${safe.isEmpty ? 'Animazione' : safe}.${scelta == 'gif' ? 'gif' : 'zip'}';
      final mime = scelta == 'gif' ? 'image/gif' : 'application/zip';
      final desktop = Platform.isMacOS || Platform.isWindows || Platform.isLinux;
      if (desktop) {
        final path = await FilePicker.platform.saveFile(
            dialogTitle: 'Salva l\'animazione', fileName: name, type: FileType.custom, allowedExtensions: [scelta]);
        if (path == null) return;
        final finale = path.toLowerCase().endsWith('.$scelta') ? path : '$path.$scelta';
        await File(finale).writeAsBytes(bytes, flush: true);
        if (context.mounted) mostraSalvato(context, finale, 'Animazione salvata');
      } else {
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}/$name');
        await f.writeAsBytes(bytes, flush: true);
        await Share.shareXFiles([XFile(f.path, mimeType: mime)], sharePositionOrigin: origin);
      }
    } catch (e) {
      if (context.mounted) showMessage(context, 'Esportazione non riuscita: $e');
    }
  }
}

im.Image _img(Pixel p) => im.Image.fromBytes(
    width: p.w, height: p.h, bytes: Uint8List.fromList(p.rgba).buffer, numChannels: 4, order: im.ChannelOrder.rgba);

Uint8List _gif((List<Pixel>, int) a) {
  final (frames, fps) = a;
  final enc = im.GifEncoder(delay: (100 / fps).round().clamp(2, 100), repeat: 0, samplingFactor: 10);
  for (final f in frames) {
    enc.addFrame(_img(f));
  }
  return enc.finish()!;
}

Uint8List _zip(List<Pixel> frames) {
  final a = Archive();
  for (var i = 0; i < frames.length; i++) {
    final png = im.encodePng(_img(frames[i]));
    a.addFile(ArchiveFile('fotogramma_${(i + 1).toString().padLeft(3, '0')}.png', png.length, png));
  }
  return Uint8List.fromList(ZipEncoder().encode(a)!);
}
