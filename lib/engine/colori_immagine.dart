import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// I colori principali di un'immagine, dal più presente: si riduce l'immagine,
/// si raggruppano i colori simili e si tiene la media di ogni gruppo.
Future<List<int>> coloriPrincipali(ui.Image img, {int n = 12}) async {
  const lato = 72;
  final s = lato / math.max(img.width, img.height);
  final w = math.max(1, (img.width * s).round()), h = math.max(1, (img.height * s).round());
  final rec = ui.PictureRecorder();
  Canvas(rec).drawImageRect(img, Rect.fromLTWH(0, 0, img.width * 1.0, img.height * 1.0),
      Rect.fromLTWH(0, 0, w * 1.0, h * 1.0), Paint()..filterQuality = FilterQuality.medium);
  final pic = rec.endRecording();
  final small = await pic.toImage(w, h);
  pic.dispose();
  final data = await small.toByteData(format: ui.ImageByteFormat.rawRgba);
  small.dispose();
  if (data == null) return const [];
  final b = data.buffer.asUint8List();
  // gruppi per 5 bit a canale
  final somme = <int, List<int>>{};
  for (var i = 0; i + 3 < b.length; i += 4) {
    if (b[i + 3] < 128) continue;
    final k = (b[i] >> 3) << 10 | (b[i + 1] >> 3) << 5 | (b[i + 2] >> 3);
    final e = somme.putIfAbsent(k, () => [0, 0, 0, 0]);
    e[0] += b[i];
    e[1] += b[i + 1];
    e[2] += b[i + 2];
    e[3]++;
  }
  final gruppi = [
    for (final e in somme.values) (e[0] / e[3], e[1] / e[3], e[2] / e[3], e[3]),
  ]..sort((a, b) => b.$4.compareTo(a.$4));
  // si uniscono i gruppi vicini, partendo dai più numerosi
  final scelti = <(double, double, double, int)>[];
  for (final g in gruppi) {
    var unito = false;
    for (var j = 0; j < scelti.length; j++) {
      final c = scelti[j];
      final d = math.sqrt(math.pow(c.$1 - g.$1, 2) + math.pow(c.$2 - g.$2, 2) + math.pow(c.$3 - g.$3, 2));
      if (d < 34) {
        final t = c.$4 + g.$4;
        scelti[j] = ((c.$1 * c.$4 + g.$1 * g.$4) / t, (c.$2 * c.$4 + g.$2 * g.$4) / t, (c.$3 * c.$4 + g.$3 * g.$4) / t, t);
        unito = true;
        break;
      }
    }
    if (!unito) scelti.add(g);
  }
  scelti.sort((a, b) => b.$4.compareTo(a.$4));
  final tot = scelti.fold<int>(0, (a, e) => a + e.$4);
  return [
    for (final c in scelti.where((c) => c.$4 >= tot * 0.004).take(n))
      0xFF000000 | (c.$1.round() << 16) | (c.$2.round() << 8) | c.$3.round(),
  ];
}
