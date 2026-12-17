import 'dart:math' as math;
import 'dart:typed_data';

/// Tipo di immagine da ricalcare: decide colori, pulizia e precisione predefiniti.
enum ProfiloVettoriale {
  disegno('Disegno o logo', 'Tinte piatte e contorni netti: loghi, fumetti, disegni da colorare.', 8, 0.7),
  illustrazione('Illustrazione', 'Disegni colorati con sfumature semplici.', 16, 0.6),
  foto('Foto (effetto poster)', 'Fotografie e dipinti semplificati a macchie di colore, come un manifesto.', 32, 0.6),
  fotoFedele('Foto fedele', 'Foto e modelli riprodotti il più possibile uguali: tanti colori e dettagli fini, file più pesanti.',
      64, 0.8);

  final String label, hint;
  final int colori;
  final double dettaglio;
  const ProfiloVettoriale(this.label, this.hint, this.colori, this.dettaglio);
}

/// Lato lungo a cui si ricalca: abbastanza per i dettagli, in tempi ragionevoli.
/// Le immagini piccole si ingrandiscono, così le curve vengono morbide.
int latoDiLavoro(ProfiloVettoriale p, double dettaglio, int w, int h) {
  final base = switch (p) {
    ProfiloVettoriale.disegno => 2400,
    ProfiloVettoriale.illustrazione => 2000,
    ProfiloVettoriale.foto => 1600,
    ProfiloVettoriale.fotoFedele => 1800,
  };
  final lato = math.max(w, h);
  final massimo = (base * (0.55 + 0.75 * dettaglio)).round();
  if (lato < 800) return math.min(800, lato * 3);
  return math.min(lato, massimo);
}

class VectorizeJob {
  final Uint8List rgba;
  final int width, height;
  final int colors; // numero di colori (2-64)
  final double detail; // 0 = molto semplificato, 1 = fedele
  final ProfiloVettoriale profilo;
  final bool keepTransparent;

  /// Misure da scrivere nell'SVG (quelle dell'immagine originale); null = quelle di lavoro.
  final int? outW, outH;

  /// Avanzamento da 0 a 1 (chiamato dall'isolate che ricalca).
  final void Function(double)? avanzamento;
  VectorizeJob(this.rgba, this.width, this.height,
      {this.colors = 16,
      this.detail = 0.6,
      this.profilo = ProfiloVettoriale.illustrazione,
      this.keepTransparent = true,
      this.outW,
      this.outH,
      this.avanzamento});
}

// ---------------------------------------------------------------------------
// Ricalco a forme sovrapposte («stacked»): ogni colore è una forma che si allarga
// un poco sotto i colori che verranno disegnati sopra; così tra due zone non resta
// mai una fessura e si vede un solo contorno, quello del colore che sta sopra.

String vectorizeToSvg(VectorizeJob j) {
  final w = j.width, h = j.height, n = w * h;
  final outW = j.outW ?? w, outH = j.outH ?? h;
  final detail = j.detail.clamp(0.0, 1.0);
  var ultimo = -1.0;
  void avanza(double v) {
    if (j.avanzamento == null || v - ultimo < 0.01) return;
    ultimo = v;
    j.avanzamento!(v.clamp(0.0, 1.0));
  }

  final foto = j.profilo == ProfiloVettoriale.foto || j.profilo == ProfiloVettoriale.fotoFedele;
  final px = foto ? _sfoca(j.rgba, w, h) : j.rgba;
  avanza(0.02);

  // --- 1. colori: k-medie (k-means++) su un campione, poi tabella 32×32×32
  final k = j.colors.clamp(2, 128);
  final trasparente = Uint8List(n);
  var trasparenti = 0;
  for (var i = 0; i < n; i++) {
    if (j.keepTransparent && px[i * 4 + 3] < 128) {
      trasparente[i] = 1;
      trasparenti++;
    }
  }
  if (trasparenti == n) {
    return '<svg xmlns="http://www.w3.org/2000/svg" width="$outW" height="$outH" viewBox="0 0 $w $h"/>';
  }
  final centri = <double>[];
  final pal = _kMedie(px, n, trasparente, k, centri);
  final lut = Int16List(32768);
  final tmp = Float64List(3);
  for (var r = 0; r < 32; r++) {
    for (var g = 0; g < 32; g++) {
      for (var b = 0; b < 32; b++) {
        _oklab(r * 8 + 4, g * 8 + 4, b * 8 + 4, tmp, 0);
        lut[(r << 10) | (g << 5) | b] = _vicino(centri, tmp, 0);
      }
    }
  }
  avanza(0.2);
  final lab = Int16List(n);
  for (var i = 0; i < n; i++) {
    if (trasparente[i] == 1) {
      lab[i] = -1;
    } else {
      final o = i * 4;
      lab[i] = lut[((px[o] >> 3) << 10) | ((px[o + 1] >> 3) << 5) | (px[o + 2] >> 3)];
    }
  }

  // --- 2. pulizia: le zone minuscole prendono il colore della zona vicina più presente
  final scala = math.max(w, h) / 1000.0;
  final areaBase = switch (j.profilo) {
    ProfiloVettoriale.disegno => 6.0,
    ProfiloVettoriale.illustrazione => 10.0,
    ProfiloVettoriale.foto => 16.0,
    ProfiloVettoriale.fotoFedele => 2.5,
  };
  final minArea = math.max(2, (areaBase * (1.4 - detail) * scala * scala).round());
  _togliBriciole(lab, w, h, pal.length ~/ 3, minArea);
  avanza(0.3);

  // --- 3. ordine: prima i colori più estesi (sotto), poi gli altri (sopra)
  final kk = pal.length ~/ 3;
  final conta = List<int>.filled(kk, 0);
  for (var i = 0; i < n; i++) {
    if (lab[i] >= 0) conta[lab[i]]++;
  }
  final ordine = [for (var c = 0; c < kk; c++) if (conta[c] > 0) c]..sort((a, b) => conta[b].compareTo(conta[a]));
  final rango = List<int>.filled(kk, 0);
  for (var r = 0; r < ordine.length; r++) {
    rango[ordine[r]] = r;
  }
  final rk = Int16List(n);
  for (var i = 0; i < n; i++) {
    rk[i] = lab[i] < 0 ? -1 : rango[lab[i]];
  }

  // --- 4. contorni di ogni forma, semplificati e arrotondati
  final tol = 0.45 + (1 - detail) * 0.6;
  final minLoop = math.max(1.5, minArea * 0.35);
  final sb = StringBuffer()
    ..write('<svg xmlns="http://www.w3.org/2000/svg" width="$outW" height="$outH" viewBox="0 0 $w $h">\n');
  for (var r = 0; r < ordine.length; r++) {
    avanza(0.3 + 0.7 * r / ordine.length);
    final c = ordine[r];
    final col = _hex(pal[c * 3], pal[c * 3 + 1], pal[c * 3 + 2]);
    if (r == 0 && trasparenti == 0) {
      sb.write('<rect width="$w" height="$h" fill="$col"/>\n');
      continue;
    }
    final forma = _formaDelLivello(rk, w, h, r);
    if (forma == null) continue;
    final d = StringBuffer();
    for (final anello in _contorni(forma)) {
      final pts = _puntiMedi(anello);
      if (pts.length < 6) continue;
      // le forme si tengono tutte, anche le più piccole: scartarle lascerebbe scoperto
      // il fondo («neve»); si chiudono solo i buchi minuscoli
      final a = _area(pts);
      if (a < 0 && -a < minLoop) continue;
      var semplice = _semplificaChiuso(pts, tol);
      if (semplice.length < 6) semplice = pts;
      _percorso(d, semplice, forma.x0.toDouble(), forma.y0.toDouble());
    }
    if (d.isNotEmpty) sb.write('<path fill="$col" d="$d"/>\n');
  }
  sb.write('</svg>\n');
  avanza(1);
  return sb.toString();
}

/// Leggera sfocatura 3×3 (per le foto: toglie la grana senza perdere i contorni principali).
Uint8List _sfoca(Uint8List src, int w, int h) {
  final out = Uint8List.fromList(src);
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final o = (y * w + x) * 4;
      for (var ch = 0; ch < 3; ch++) {
        final c = o + ch;
        final s = src[c] * 4 +
            (src[c - 4] + src[c + 4] + src[c - w * 4] + src[c + w * 4]) * 2 +
            src[c - w * 4 - 4] +
            src[c - w * 4 + 4] +
            src[c + w * 4 - 4] +
            src[c + w * 4 + 4];
        out[c] = (s + 8) >> 4;
      }
    }
  }
  return out;
}

// ---------------------------------------------------------------------------
// Colori: le distanze si misurano in OKLab (lo spazio dei colori «come li vede l'occhio»),
// con il peso della tinta raddoppiato: così i verdi delle mele non finiscono nei beige.

final Float64List _lineare = Float64List.fromList([
  for (var i = 0; i < 256; i++)
    i / 255 <= 0.04045 ? i / 255 / 12.92 : math.pow((i / 255 + 0.055) / 1.055, 2.4).toDouble()
]);

const _pesoTinta = 2.0;

/// OKLab (con la tinta pesata) di un colore sRGB 0-255, scritto in [out] a partire da [o].
void _oklab(int r, int g, int b, Float64List out, int o) {
  final lr = _lineare[r], lg = _lineare[g], lb = _lineare[b];
  final l = _cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb);
  final m = _cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb);
  final s = _cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb);
  out[o] = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  out[o + 1] = (1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s) * _pesoTinta;
  out[o + 2] = (0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s) * _pesoTinta;
}

double _cbrt(double v) => v <= 0 ? 0 : math.pow(v, 1 / 3).toDouble();

/// Palette con k-means++ in OKLab: restituisce i colori medi in sRGB [r0,g0,b0, …]
/// e, in [centri], i centri in OKLab per assegnare i pixel.
List<double> _kMedie(Uint8List px, int n, Uint8List trasparente, int k, List<double> centri) {
  final rnd = math.Random(7);
  final camp = <int>[];
  final passo = math.max(1, n ~/ 40000);
  for (var i = rnd.nextInt(passo); i < n; i += passo) {
    if (trasparente[i] == 0) camp.add(i);
  }
  final m = camp.length;
  final lab = Float64List(m * 3);
  for (var s = 0; s < m; s++) {
    final o = camp[s] * 4;
    _oklab(px[o], px[o + 1], px[o + 2], lab, s * 3);
  }
  double d2(int s, List<double> c, int ci) {
    final a = lab[s * 3] - c[ci * 3], b = lab[s * 3 + 1] - c[ci * 3 + 1], e = lab[s * 3 + 2] - c[ci * 3 + 2];
    return a * a + b * b + e * e;
  }

  final cen = <double>[];
  final dist = Float64List(m)..fillRange(0, m, double.infinity);
  var scelto = rnd.nextInt(m);
  for (var c = 0; c < k; c++) {
    cen
      ..add(lab[scelto * 3])
      ..add(lab[scelto * 3 + 1])
      ..add(lab[scelto * 3 + 2]);
    var tot = 0.0;
    for (var s = 0; s < m; s++) {
      final d = d2(s, cen, c);
      if (d < dist[s]) dist[s] = d;
      tot += dist[s];
    }
    if (tot <= 1e-12) break;
    var t = rnd.nextDouble() * tot;
    scelto = m - 1;
    for (var s = 0; s < m; s++) {
      t -= dist[s];
      if (t <= 0) {
        scelto = s;
        break;
      }
    }
  }
  final kk = cen.length ~/ 3;
  final assegna = Int32List(m)..fillRange(0, m, -1);
  var rgb = Float64List(kk * 3);
  for (var it = 0; it < 14; it++) {
    final somma = Float64List(kk * 3), sommaRgb = Float64List(kk * 3), conta = Int32List(kk);
    var cambiati = 0;
    for (var s = 0; s < m; s++) {
      var best = 0;
      var bd = double.infinity;
      for (var c = 0; c < kk; c++) {
        final d = d2(s, cen, c);
        if (d < bd) {
          bd = d;
          best = c;
        }
      }
      if (assegna[s] != best) cambiati++;
      assegna[s] = best;
      somma[best * 3] += lab[s * 3];
      somma[best * 3 + 1] += lab[s * 3 + 1];
      somma[best * 3 + 2] += lab[s * 3 + 2];
      final o = camp[s] * 4;
      sommaRgb[best * 3] += px[o];
      sommaRgb[best * 3 + 1] += px[o + 1];
      sommaRgb[best * 3 + 2] += px[o + 2];
      conta[best]++;
    }
    for (var c = 0; c < kk; c++) {
      if (conta[c] == 0) continue;
      for (var ch = 0; ch < 3; ch++) {
        cen[c * 3 + ch] = somma[c * 3 + ch] / conta[c];
        rgb[c * 3 + ch] = sommaRgb[c * 3 + ch] / conta[c];
      }
    }
    if (it > 2 && cambiati < m ~/ 500) break;
  }
  centri
    ..clear()
    ..addAll(cen);
  return rgb;
}

/// Indice del centro più vicino al colore (OKLab già calcolato in [lab] da [o]).
int _vicino(List<double> centri, Float64List lab, int o) {
  var best = 0;
  var bd = double.infinity;
  for (var c = 0; c < centri.length ~/ 3; c++) {
    final a = lab[o] - centri[c * 3], b = lab[o + 1] - centri[c * 3 + 1], e = lab[o + 2] - centri[c * 3 + 2];
    final d = a * a + b * b + e * e;
    if (d < bd) {
      bd = d;
      best = c;
    }
  }
  return best;
}

/// Unisce le zone più piccole di [minArea] alla zona vicina più presente lungo il bordo.
void _togliBriciole(Int16List lab, int w, int h, int k, int minArea) {
  final n = w * h;
  final comp = Int32List(n);
  final coda = Int32List(n);
  final voti = Int32List(k);
  for (var passata = 0; passata < 2; passata++) {
    comp.fillRange(0, n, 0);
    var id = 0;
    var cambiati = 0;
    for (var s = 0; s < n; s++) {
      if (comp[s] != 0 || lab[s] < 0) continue;
      id++;
      final c = lab[s];
      var testa = 0, fine = 0;
      coda[fine++] = s;
      comp[s] = id;
      while (testa < fine) {
        final p = coda[testa++];
        final x = p % w, y = p ~/ w;
        if (x > 0 && comp[p - 1] == 0 && lab[p - 1] == c) {
          comp[p - 1] = id;
          coda[fine++] = p - 1;
        }
        if (x < w - 1 && comp[p + 1] == 0 && lab[p + 1] == c) {
          comp[p + 1] = id;
          coda[fine++] = p + 1;
        }
        if (y > 0 && comp[p - w] == 0 && lab[p - w] == c) {
          comp[p - w] = id;
          coda[fine++] = p - w;
        }
        if (y < h - 1 && comp[p + w] == 0 && lab[p + w] == c) {
          comp[p + w] = id;
          coda[fine++] = p + w;
        }
      }
      if (fine >= minArea) continue;
      // zona piccola: si guarda chi c'è intorno
      voti.fillRange(0, k, 0);
      for (var q = 0; q < fine; q++) {
        final p = coda[q];
        final x = p % w, y = p ~/ w;
        void vota(int v) {
          final l = lab[v];
          if (l >= 0 && l != c) voti[l]++;
        }

        if (x > 0) vota(p - 1);
        if (x < w - 1) vota(p + 1);
        if (y > 0) vota(p - w);
        if (y < h - 1) vota(p + w);
      }
      var best = -1, bv = 0;
      for (var l = 0; l < k; l++) {
        if (voti[l] > bv) {
          bv = voti[l];
          best = l;
        }
      }
      if (best < 0) continue;
      for (var q = 0; q < fine; q++) {
        lab[coda[q]] = best;
      }
      cambiati++;
    }
    if (cambiati == 0) break;
  }
}

/// Maschera di un livello, ritagliata sul suo riquadro (con un bordo vuoto di 1 pixel).
class _Forma {
  final Uint8List m;
  final int x0, y0, w, h; // w, h comprendono il bordo
  _Forma(this.m, this.x0, this.y0, this.w, this.h);
  bool at(int x, int y) => x >= 0 && y >= 0 && x < w && y < h && m[y * w + x] == 1;
}

/// Pixel del colore di rango [r], allargati di 2 pixel sotto i colori che vanno sopra,
/// con i buchi riempiti quando contengono solo colori che vanno sopra.
_Forma? _formaDelLivello(Int16List rk, int w, int h, int r) {
  var minX = w, minY = h, maxX = -1, maxY = -1;
  for (var y = 0; y < h; y++) {
    final riga = y * w;
    for (var x = 0; x < w; x++) {
      if (rk[riga + x] == r) {
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
  }
  if (maxX < 0) return null;
  const allarga = 2;
  final x0 = math.max(0, minX - allarga), y0 = math.max(0, minY - allarga);
  final x1 = math.min(w - 1, maxX + allarga), y1 = math.min(h - 1, maxY + allarga);
  final fw = x1 - x0 + 3, fh = y1 - y0 + 3; // +1 di bordo per lato
  final ox = x0 - 1, oy = y0 - 1; // coordinate del disegno del pixel (0,0) della forma
  final m = Uint8List(fw * fh);
  int rkAt(int fx, int fy) {
    final x = fx + ox, y = fy + oy;
    if (x < 0 || y < 0 || x >= w || y >= h) return -2;
    return rk[y * w + x];
  }

  for (var fy = 1; fy < fh - 1; fy++) {
    for (var fx = 1; fx < fw - 1; fx++) {
      if (rkAt(fx, fy) == r) m[fy * fw + fx] = 1;
    }
  }
  // allargamento sotto i colori che stanno sopra (che lo copriranno)
  for (var passo = 0; passo < allarga; passo++) {
    final prima = Uint8List.fromList(m);
    for (var fy = 1; fy < fh - 1; fy++) {
      for (var fx = 1; fx < fw - 1; fx++) {
        final i = fy * fw + fx;
        if (prima[i] == 1 || rkAt(fx, fy) <= r) continue;
        if (prima[i - 1] == 1 || prima[i + 1] == 1 || prima[i - fw] == 1 || prima[i + fw] == 1) m[i] = 1;
      }
    }
  }
  // buchi: zone vuote che non toccano il bordo; si riempiono se contengono solo colori di sopra
  final visto = Uint8List(fw * fh);
  final coda = Int32List(fw * fh);
  for (var s = 0; s < fw * fh; s++) {
    if (m[s] == 1 || visto[s] == 1) continue;
    var testa = 0, fine = 0;
    coda[fine++] = s;
    visto[s] = 1;
    var bordo = false, sotto = false;
    while (testa < fine) {
      final p = coda[testa++];
      final fx = p % fw, fy = p ~/ fw;
      if (fx == 0 || fy == 0 || fx == fw - 1 || fy == fh - 1) {
        bordo = true;
      } else if (rkAt(fx, fy) < r) {
        sotto = true;
      }
      if (fx > 0 && m[p - 1] == 0 && visto[p - 1] == 0) {
        visto[p - 1] = 1;
        coda[fine++] = p - 1;
      }
      if (fx < fw - 1 && m[p + 1] == 0 && visto[p + 1] == 0) {
        visto[p + 1] = 1;
        coda[fine++] = p + 1;
      }
      if (fy > 0 && m[p - fw] == 0 && visto[p - fw] == 0) {
        visto[p - fw] = 1;
        coda[fine++] = p - fw;
      }
      if (fy < fh - 1 && m[p + fw] == 0 && visto[p + fw] == 0) {
        visto[p + fw] = 1;
        coda[fine++] = p + fw;
      }
    }
    if (!bordo && !sotto) {
      for (var q = 0; q < fine; q++) {
        m[coda[q]] = 1;
      }
    }
  }
  return _Forma(m, ox, oy, fw, fh);
}

/// Contorni della forma sui lati dei pixel, con l'interno sempre a destra
/// (esterni in senso orario, buchi in senso antiorario). Ogni anello è una lista
/// di vertici [x0,y0, x1,y1, …] nelle coordinate della forma.
List<Int32List> _contorni(_Forma f) {
  final w = f.w, h = f.h;
  // lati visitati: 0 = alto (E), 1 = destra (S), 2 = basso (O), 3 = sinistra (N), per pixel
  final visti = List.generate(4, (_) => Uint8List(w * h));
  bool dentro(int x, int y) => f.at(x, y);
  // esiste il lato uscente dal vertice (x,y) nella direzione d?
  bool lato(int x, int y, int d) => switch (d) {
        0 => dentro(x, y) && !dentro(x, y - 1),
        1 => dentro(x - 1, y) && !dentro(x, y),
        2 => dentro(x - 1, y - 1) && !dentro(x - 1, y),
        _ => dentro(x, y - 1) && !dentro(x - 1, y - 1),
      };
  int pixelDelLato(int x, int y, int d) => switch (d) {
        0 => y * w + x,
        1 => y * w + (x - 1),
        2 => (y - 1) * w + (x - 1),
        _ => (y - 1) * w + x,
      };
  const dx = [1, 0, -1, 0], dy = [0, 1, 0, -1];
  final anelli = <Int32List>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (visti[0][i] == 1 || !lato(x, y, 0)) continue;
      final v = <int>[];
      var cx = x, cy = y, d = 0;
      while (true) {
        visti[d][pixelDelLato(cx, cy, d)] = 1;
        v
          ..add(cx)
          ..add(cy);
        cx += dx[d];
        cy += dy[d];
        if (cx == x && cy == y) break;
        // a destra, dritto o a sinistra
        final destra = (d + 1) & 3, sinistra = (d + 3) & 3;
        if (lato(cx, cy, destra) && visti[destra][pixelDelLato(cx, cy, destra)] == 0) {
          d = destra;
        } else if (lato(cx, cy, d) && visti[d][pixelDelLato(cx, cy, d)] == 0) {
          // dritto
        } else if (lato(cx, cy, sinistra) && visti[sinistra][pixelDelLato(cx, cy, sinistra)] == 0) {
          d = sinistra;
        } else {
          break;
        }
      }
      anelli.add(Int32List.fromList(v));
    }
  }
  return anelli;
}

/// Punti medi dei lati, tenendo solo quelli dove la direzione cambia:
/// le scalette dei pixel diventano già linee quasi dritte.
List<double> _puntiMedi(Int32List v) {
  final n = v.length ~/ 2;
  final mx = Float64List(n), my = Float64List(n);
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    mx[i] = (v[i * 2] + v[j * 2]) / 2;
    my[i] = (v[i * 2 + 1] + v[j * 2 + 1]) / 2;
  }
  final out = <double>[];
  for (var i = 0; i < n; i++) {
    final a = (i + n - 1) % n, c = (i + 1) % n;
    final cross = (mx[i] - mx[a]) * (my[c] - my[i]) - (my[i] - my[a]) * (mx[c] - mx[i]);
    if (cross.abs() > 1e-9) {
      out
        ..add(mx[i])
        ..add(my[i]);
    }
  }
  return out;
}

double _area(List<double> p) {
  var s = 0.0;
  final n = p.length ~/ 2;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    s += p[i * 2] * p[j * 2 + 1] - p[j * 2] * p[i * 2 + 1];
  }
  return s / 2;
}

/// Douglas-Peucker su un anello chiuso (senza ricorsione).
List<double> _semplificaChiuso(List<double> p, double tol) {
  final n = p.length ~/ 2;
  if (n < 4) return p;
  // si divide l'anello nel punto più lontano dal primo
  var far = 0;
  var fd = -1.0;
  for (var i = 1; i < n; i++) {
    final dx = p[i * 2] - p[0], dy = p[i * 2 + 1] - p[1];
    final d = dx * dx + dy * dy;
    if (d > fd) {
      fd = d;
      far = i;
    }
  }
  final tieni = Uint8List(n + 1);
  tieni[0] = 1;
  tieni[far] = 1;
  tieni[n] = 1;
  double px(int i) => p[(i % n) * 2];
  double py(int i) => p[(i % n) * 2 + 1];
  final pila = <int>[0, far, far, n];
  final t2 = tol * tol;
  while (pila.isNotEmpty) {
    final b = pila.removeLast(), a = pila.removeLast();
    if (b - a < 2) continue;
    final ax = px(a), ay = py(a), bx = px(b), by = py(b);
    final abx = bx - ax, aby = by - ay;
    final l2 = abx * abx + aby * aby;
    var best = -1;
    var bd = -1.0;
    for (var i = a + 1; i < b; i++) {
      final qx = px(i) - ax, qy = py(i) - ay;
      double d;
      if (l2 == 0) {
        d = qx * qx + qy * qy;
      } else {
        final c = abx * qy - aby * qx;
        d = c * c / l2;
      }
      if (d > bd) {
        bd = d;
        best = i;
      }
    }
    if (bd > t2) {
      tieni[best] = 1;
      pila
        ..add(a)
        ..add(best)
        ..add(best)
        ..add(b);
    }
  }
  final out = <double>[];
  for (var i = 0; i < n; i++) {
    if (tieni[i] == 1) {
      out
        ..add(p[i * 2])
        ..add(p[i * 2 + 1]);
    }
  }
  return out;
}

/// Tracciato SVG in coordinate relative: curve morbide tra i punti medi dei lati,
/// spigoli vivi dove l'angolo è netto e i lati abbastanza lunghi.
void _percorso(StringBuffer d, List<double> p, double ox, double oy) {
  final n = p.length ~/ 2;
  double x(int i) => p[(i % n) * 2] + ox;
  double y(int i) => p[(i % n) * 2 + 1] + oy;
  // posizione corrente arrotondata al decimo (per non accumulare errori nei relativi)
  var cx = 0, cy = 0; // in decimi
  int dec(double v) => (v * 10).round();
  String num(int decimi) {
    if (decimi % 10 == 0) return '${decimi ~/ 10}';
    final neg = decimi < 0;
    final a = decimi.abs();
    return '${neg ? '-' : ''}${a ~/ 10}.${a % 10}';
  }

  String coppia(int ax, int ay) {
    final sx = num(ax), sy = num(ay);
    return sy.startsWith('-') ? '$sx$sy' : '$sx $sy';
  }

  void sposta(String cmd, List<double> coord) {
    final parti = StringBuffer(cmd);
    for (var i = 0; i < coord.length; i += 2) {
      final ax = dec(coord[i]) - cx, ay = dec(coord[i + 1]) - cy;
      if (i > 0 && !coppia(ax, ay).startsWith('-')) parti.write(' ');
      parti.write(coppia(ax, ay));
    }
    d.write(parti);
    // la posizione di arrivo è l'ultima coppia
    cx = dec(coord[coord.length - 2]);
    cy = dec(coord[coord.length - 1]);
  }

  bool spigolo(int i) {
    final ux = x(i) - x(i - 1 + n), uy = y(i) - y(i - 1 + n);
    final vx = x(i + 1) - x(i), vy = y(i + 1) - y(i);
    final lu = math.sqrt(ux * ux + uy * uy), lv = math.sqrt(vx * vx + vy * vy);
    if (lu == 0 || lv == 0) return true;
    final cos = (ux * vx + uy * vy) / (lu * lv);
    return cos < 0.1 && math.min(lu, lv) > 2.2;
  }

  double mx(int i) => (x(i) + x(i + 1)) / 2;
  double my(int i) => (y(i) + y(i + 1)) / 2;

  final sx = dec(mx(n - 1)), sy = dec(my(n - 1));
  d.write('M${coppia(sx, sy)}');
  cx = sx;
  cy = sy;
  for (var i = 0; i < n; i++) {
    if (spigolo(i)) {
      sposta('l', [x(i), y(i)]);
      sposta('l', [mx(i), my(i)]);
    } else {
      // il controllo è relativo al punto di partenza della curva, come l'arrivo
      final ax = dec(x(i)) - cx, ay = dec(y(i)) - cy;
      final bx = dec(mx(i)) - cx, by = dec(my(i)) - cy;
      final b = coppia(bx, by);
      d.write('q${coppia(ax, ay)}${b.startsWith('-') ? '' : ' '}$b');
      cx += bx;
      cy += by;
    }
  }
  d.write('z');
}

String _hex(double r, double g, double b) {
  String h(double v) => v.round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
  return '#${h(r)}${h(g)}${h(b)}';
}
