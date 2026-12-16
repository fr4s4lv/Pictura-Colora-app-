import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as im;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../engine/document.dart';
import 'dialogs.dart';
import 'export_sheet.dart';
import 'theme.dart';

/// «Rivedi il disegno»: il disegno che nasce tratto dopo tratto.
class TimelapseScreen extends StatefulWidget {
  final CanvasDocument doc;
  const TimelapseScreen({super.key, required this.doc});

  @override
  State<TimelapseScreen> createState() => _TimelapseScreenState();
}

class _TimelapseScreenState extends State<TimelapseScreen> {
  List<Uint8List> get frames => widget.doc.timelapse.frames;
  int i = 0;
  bool playing = true;
  int speed = 1; // 1×, 2×, 4×
  Timer? _timer;

  /// Durata della riproduzione a 1×: tra 6 e 20 secondi, secondo i tratti.
  Duration get _step {
    final n = frames.length.clamp(1, 100000);
    final total = (n * 120).clamp(6000, 20000);
    return Duration(milliseconds: (total / n / speed).round().clamp(16, 600));
  }

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _timer?.cancel();
    if (!playing || frames.isEmpty) return;
    _timer = Timer.periodic(_step, (_) {
      if (!mounted) return;
      setState(() {
        if (i >= frames.length - 1) {
          playing = false;
          _timer?.cancel();
        } else {
          i++;
        }
      });
    });
  }

  void _toggle() {
    setState(() {
      if (!playing && i >= frames.length - 1) i = 0;
      playing = !playing;
    });
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _gif({required bool share, required BuildContext button}) async {
    final box = button.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    final safe = widget.doc.name.replaceAll(RegExp(r'[^A-Za-z0-9À-ÿ _\-]'), '').trim();
    final name = '${safe.isEmpty ? 'Disegno' : safe} (timelapse).gif';
    try {
      final bytes = await withBusy(context, compute(encodeTimelapseGif, List<Uint8List>.of(frames)),
          message: 'Preparazione della GIF…');
      if (share) {
        final dir = await getTemporaryDirectory();
        final f = File('${dir.path}/$name');
        await f.writeAsBytes(bytes, flush: true);
        await Share.shareXFiles([XFile(f.path, mimeType: 'image/gif')], sharePositionOrigin: origin);
      } else {
        final msg = await saveToGallery(bytes, name);
        if (mounted) mostraSalvato(context, ultimoFileImmagini ?? '', msg);
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Non è stato possibile preparare la GIF.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final empty = frames.isEmpty;
    return Scaffold(
      backgroundColor: Studio.fondoPagina.last,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Studio.text,
        title: Text('Rivedi il disegno', style: Studio.titolo(20)),
        actions: [
          if (!empty) ...[
            Builder(
              builder: (b) => IconButton(
                tooltip: 'Condividi la GIF',
                icon: const Icon(Icons.ios_share_rounded),
                onPressed: () => _gif(share: true, button: b),
              ),
            ),
            if (Platform.isIOS || Platform.isMacOS || Platform.isWindows || Platform.isAndroid)
              Builder(
                builder: (b) => IconButton(
                  tooltip: Platform.isWindows ? 'Salva la GIF in Immagini' : 'Salva la GIF in Foto',
                  icon: const Icon(Icons.download_rounded),
                  onPressed: () => _gif(share: false, button: b),
                ),
              ),
          ],
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: empty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.movie_creation_outlined, size: 56, color: Studio.textDim),
                    const SizedBox(height: 14),
                    Text('Ancora niente da rivedere', style: Studio.titolo(20)),
                    const SizedBox(height: 8),
                    Text(
                      'Pictura registra il disegno tratto dopo tratto da quando è attiva questa funzione: '
                      'continuando a disegnare, qui si vedrà nascere l\'opera.',
                      textAlign: TextAlign.center,
                      style: Studio.body.copyWith(color: Studio.textDim),
                    ),
                  ]),
                ),
              )
            : Column(children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Center(
                      child: GestureDetector(
                        onTap: _toggle,
                        child: Container(
                          decoration: BoxDecoration(boxShadow: [
                            BoxShadow(color: Studio.palette.shadow, blurRadius: 24, offset: const Offset(0, 8)),
                          ]),
                          child: Image.memory(frames[i.clamp(0, frames.length - 1)],
                              gaplessPlayback: true, filterQuality: FilterQuality.medium),
                        ),
                      ),
                    ),
                  ),
                ),
                StudioPanel(
                  radius: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Row(children: [
                      StudioIconButton(
                        icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        tooltip: playing ? 'Pausa' : 'Riproduci',
                        onPressed: _toggle,
                      ),
                      Expanded(
                        child: Slider(
                          value: i.toDouble().clamp(0, (frames.length - 1).toDouble()),
                          max: (frames.length - 1).clamp(1, 1 << 30).toDouble(),
                          onChanged: (v) {
                            _timer?.cancel();
                            setState(() {
                              playing = false;
                              i = v.round();
                            });
                          },
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() => speed = speed == 4 ? 1 : speed * 2);
                          _start();
                        },
                        child: Text('$speed×', style: Studio.title.copyWith(color: Studio.accent)),
                      ),
                    ]),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 14),
                  child: Text('${i + 1} di ${frames.length} passaggi', style: Studio.body.copyWith(color: Studio.textDim, fontSize: 12)),
                ),
              ]),
      ),
    );
  }
}

/// GIF animata (in un isolate): al massimo 150 fotogrammi e una pausa finale sull'opera finita.
Uint8List encodeTimelapseGif(List<Uint8List> frames) {
  const maxFrames = 150;
  final pick = <int>[];
  if (frames.length <= maxFrames) {
    pick.addAll(List.generate(frames.length, (i) => i));
  } else {
    for (var k = 0; k < maxFrames; k++) {
      pick.add((k * (frames.length - 1) / (maxFrames - 1)).round());
    }
  }
  final delay = (1000 / pick.length).clamp(4, 20).round(); // centesimi di secondo
  final enc = im.GifEncoder(delay: delay, repeat: 0, samplingFactor: 20);
  im.Image? last;
  for (final i in pick) {
    final img = im.decodePng(frames[i]);
    if (img == null) continue;
    enc.addFrame(img);
    last = img;
  }
  if (last != null) {
    // circa due secondi sull'opera finita
    for (var k = 0; k < (200 / delay).ceil(); k++) {
      enc.addFrame(last);
    }
  }
  return enc.finish()!;
}
