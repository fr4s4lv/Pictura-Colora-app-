import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../engine/image_formats.dart';
import '../engine/util.dart';
import 'theme.dart';

/// Foto modello per il ritratto (o qualsiasi soggetto) da copiare:
/// si mostra in un riquadro accanto al foglio oppure sovrapposta in trasparenza,
/// con griglia di copia condivisa fra foto e foglio.
class ReferenceState extends ChangeNotifier {
  ui.Image? image;
  ui.Image? _gray;
  ui.Image? _values3;
  ui.Image? _values5;

  /// Sovrapposta al foglio (ricalco) invece che a lato.
  bool overlay = false;
  double opacity = 0.35;

  /// Divisioni della griglia (0 = nessuna).
  int grid = 4;

  /// 0 colori, 1 grigi, 2 tre valori, 3 cinque valori.
  int view = 0;

  /// Capovolta di 180°: si copiano le forme senza «riconoscerle».
  bool upsideDown = false;

  static const gridSteps = [0, 3, 4, 6, 8];
  static const viewNames = ['Colori', 'Grigi', '3 valori', '5 valori'];

  bool get loaded => image != null;

  ui.Image? get shown => switch (view) {
        1 => _gray,
        2 => _values3,
        3 => _values5,
        _ => image,
      } ??
      image;

  Future<void> setImage(ui.Image src) async {
    // Ridimensiona per tenere leggeri disegno e calcoli.
    const maxSide = 1600;
    var img = src;
    final big = math.max(src.width, src.height);
    if (big > maxSide) {
      final k = maxSide / big;
      final w = (src.width * k).round(), h = (src.height * k).round();
      img = await renderImage(w, h, (c) {
        c.drawImageRect(src, Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
            Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..filterQuality = FilterQuality.medium);
      });
    }
    final px = await rawRgba(img);
    final n = img.width * img.height;
    final lum = Uint8List(n);
    for (var i = 0; i < n; i++) {
      final o = i * 4;
      lum[i] = (0.299 * px[o] + 0.587 * px[o + 1] + 0.114 * px[o + 2]).round();
    }
    // Soglie dai percentili, così i valori si adattano a foto chiare o scure.
    final hist = List<int>.filled(256, 0);
    for (final v in lum) {
      hist[v]++;
    }
    int pct(double p) {
      var acc = 0;
      final target = n * p;
      for (var v = 0; v < 256; v++) {
        acc += hist[v];
        if (acc >= target) return v;
      }
      return 255;
    }

    final t3 = [pct(0.33), pct(0.66)];
    final t5 = [pct(0.2), pct(0.4), pct(0.6), pct(0.8)];
    const l3 = [60, 150, 238];
    const l5 = [40, 95, 150, 200, 245];
    Future<ui.Image> build(int Function(int) f) {
      final out = Uint8List(n * 4);
      for (var i = 0; i < n; i++) {
        final v = f(lum[i]);
        final o = i * 4;
        out[o] = v;
        out[o + 1] = v;
        out[o + 2] = v;
        out[o + 3] = 255;
      }
      return imageFromRgba(out, img.width, img.height);
    }

    int level(int v, List<int> th, List<int> lv) {
      var i = 0;
      while (i < th.length && v > th[i]) {
        i++;
      }
      return lv[i];
    }

    final gray = await build((v) => v);
    final v3 = await build((v) => level(v, t3, l3));
    final v5 = await build((v) => level(v, t5, l5));
    _disposeAll();
    image = img;
    _gray = gray;
    _values3 = v3;
    _values5 = v5;
    notifyListeners();
  }

  void _disposeAll() {
    for (final i in [_gray, _values3, _values5]) {
      i?.dispose();
    }
    image = _gray = _values3 = _values5 = null;
  }

  void clear() {
    _disposeAll();
    notifyListeners();
  }

  void update(VoidCallback f) {
    f();
    notifyListeners();
  }

  void cycleGrid() => update(() => grid = gridSteps[(gridSteps.indexOf(grid) + 1) % gridSteps.length]);
  void cycleView() => update(() => view = (view + 1) % viewNames.length);

  /// Rettangolo con le proporzioni della foto, centrato dentro [r].
  Rect fitIn(Rect r) {
    final img = image;
    if (img == null) return r;
    final k = math.min(r.width / img.width, r.height / img.height);
    return Rect.fromCenter(center: r.center, width: img.width * k, height: img.height * k);
  }

  void paintImage(Canvas c, Rect dst, {double opacity = 1}) {
    final img = shown;
    if (img == null) return;
    c.save();
    if (upsideDown) {
      c.translate(dst.center.dx, dst.center.dy);
      c.rotate(math.pi);
      c.translate(-dst.center.dx, -dst.center.dy);
    }
    c.drawImageRect(
      img,
      Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, opacity),
    );
    c.restore();
  }

  void paintGrid(Canvas c, Rect r, {required double width, Color color = const Color(0xDDFF8A3D)}) {
    if (grid <= 0) return;
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    for (var i = 0; i <= grid; i++) {
      final x = r.left + r.width * i / grid;
      final y = r.top + r.height * i / grid;
      c.drawLine(Offset(x, r.top), Offset(x, r.bottom), p);
      c.drawLine(Offset(r.left, y), Offset(r.right, y), p);
    }
    // Diagonali leggere nella cella centrale aiutano a trovare il centro.
    final d = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.6
      ..color = color.withAlpha((color.a * 127).round());
    c.drawLine(r.topLeft, r.bottomRight, d);
    c.drawLine(r.topRight, r.bottomLeft, d);
  }

  @override
  void dispose() {
    _disposeAll();
    super.dispose();
  }
}

/// Sceglie la foto modello dal dispositivo.
Future<bool> pickReference(BuildContext context, ReferenceState ref) async {
  final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
  if (res == null || res.files.isEmpty) return false;
  final f = res.files.first;
  var bytes = f.bytes;
  if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
  if (bytes == null) return false;
  try {
    final img = await apriImmagine(bytes);
    await ref.setImage(img);
    return true;
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Impossibile aprire l\'immagine.')));
    }
    return false;
  }
}

/// Riquadro mobile con la foto modello e i suoi comandi.
class ReferencePanel extends StatelessWidget {
  final ReferenceState ref;
  final double width;
  final GestureDragUpdateCallback onDrag;
  final VoidCallback onChange;
  const ReferencePanel({
    super.key,
    required this.ref,
    required this.width,
    required this.onDrag,
    required this.onChange,
  });

  @override
  Widget build(BuildContext context) {
    final img = ref.image!;
    final h = math.min(width * img.height / img.width, width * 1.4);
    Widget btn(IconData icon, String tip, VoidCallback f, {bool on = false}) => StudioIconButton(
          icon: icon,
          tooltip: tip,
          size: 32,
          active: on,
          onPressed: f,
        );
    return StudioPanel(
      radius: 18,
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: SizedBox(
        width: width,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          GestureDetector(
            onPanUpdate: onDrag,
            behavior: HitTestBehavior.opaque,
            child: Row(children: [
              Icon(Icons.drag_indicator_rounded, size: 18, color: Studio.textFaint),
              const SizedBox(width: 4),
              Expanded(child: Text('MODELLO', style: Studio.label)),
              btn(Icons.close_rounded, 'Togli la foto modello', () {
                ref.clear();
                onChange();
              }),
            ]),
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: width,
              height: h,
              child: ListenableBuilder(
                listenable: ref,
                builder: (_, __) => CustomPaint(painter: _RefPainter(ref)),
              ),
            ),
          ),
          const SizedBox(height: 6),
          ListenableBuilder(
            listenable: ref,
            builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
              Wrap(alignment: WrapAlignment.center, spacing: 2, children: [
                btn(Icons.grid_on_rounded, ref.grid == 0 ? 'Griglia: nessuna' : 'Griglia: ${ref.grid}×${ref.grid}',
                    ref.cycleGrid,
                    on: ref.grid > 0),
                btn(Icons.contrast_rounded, 'Vista: ${ReferenceState.viewNames[ref.view]}', ref.cycleView,
                    on: ref.view > 0),
                btn(Icons.screen_rotation_alt_rounded, 'Capovolgi', () => ref.update(() => ref.upsideDown = !ref.upsideDown),
                    on: ref.upsideDown),
                btn(Icons.layers_rounded, ref.overlay ? 'Togli dal foglio' : 'Sovrapponi al foglio',
                    () => ref.update(() => ref.overlay = !ref.overlay),
                    on: ref.overlay),
              ]),
              Text(
                [
                  if (ref.grid > 0) 'Griglia ${ref.grid}×${ref.grid}',
                  ReferenceState.viewNames[ref.view],
                  if (ref.upsideDown) 'capovolta',
                ].join(' · '),
                style: TextStyle(color: Studio.textDim, fontSize: 11.5),
              ),
              if (ref.overlay)
                Row(children: [
                  Text('TRASP.', style: Studio.label),
                  Expanded(
                    child: SizedBox(
                      height: 28,
                      child: Slider(
                        value: ref.opacity,
                        min: 0.1,
                        max: 0.9,
                        onChanged: (v) => ref.update(() => ref.opacity = v),
                      ),
                    ),
                  ),
                ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _RefPainter extends CustomPainter {
  final ReferenceState ref;
  _RefPainter(this.ref);

  @override
  void paint(Canvas canvas, Size size) {
    final r = ref.fitIn(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF151518));
    ref.paintImage(canvas, r);
    ref.paintGrid(canvas, r, width: 1.2);
  }

  @override
  bool shouldRepaint(covariant _RefPainter old) => true;
}
