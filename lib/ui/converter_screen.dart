import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../engine/image_formats.dart';
import 'dialogs.dart';
import 'drop_zone.dart';
import 'export_sheet.dart';
import 'theme.dart';

class _Voce {
  final String nome; // senza estensione
  final String formato;
  final Uint8List bytes;
  final ui.Image anteprima;
  final int w, h;
  Uint8List? uscita;
  String? errore;
  bool inCorso = false;
  double avanzamento = 0;
  _Voce(this.nome, this.formato, this.bytes, this.anteprima, this.w, this.h);
}

String _peso(int b) => b < 1024
    ? '$b byte'
    : b < 1024 * 1024
        ? '${(b / 1024).toStringAsFixed(0)} kB'
        : '${(b / 1024 / 1024).toStringAsFixed(1)} MB';

/// Convertitore: apre immagini di molti formati e le salva in un altro, anche più d'una alla volta.
class ConverterScreen extends StatefulWidget {
  const ConverterScreen({super.key});
  @override
  State<ConverterScreen> createState() => _ConverterScreenState();
}

class _ConverterScreenState extends State<ConverterScreen> {
  final voci = <_Voce>[];
  var formato = FormatoImmagine.png;
  var profilo = ProfiloVettoriale.illustrazione;
  var qualita = 90, colori = ProfiloVettoriale.illustrazione.colori, scala = 100;
  var dettaglio = ProfiloVettoriale.illustrazione.dettaglio;
  bool lavoro = false;
  int fatti = 0;

  @override
  void dispose() {
    for (final v in voci) {
      v.anteprima.dispose();
    }
    super.dispose();
  }

  Future<void> _aggiungi() async {
    final res = await FilePicker.platform.pickFiles(
      type: Platform.isAndroid ? FileType.any : FileType.custom,
      allowedExtensions: Platform.isAndroid ? null : kEstensioniLeggibili,
      allowMultiple: true,
      withData: true,
    );
    if (res == null) return;
    final file = <FileRilasciato>[];
    for (final f in res.files) {
      var bytes = f.bytes;
      if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
      if (bytes != null) file.add(FileRilasciato(f.name, bytes));
    }
    await _aggiungiFile(file);
  }

  Future<void> _aggiungiFile(List<FileRilasciato> file) async {
    if (lavoro) return;
    var errori = 0;
    for (final f in file) {
      final bytes = f.bytes;
      try {
        final img = await apriImmagine(bytes);
        final nome = f.nome.contains('.') ? f.nome.substring(0, f.nome.lastIndexOf('.')) : f.nome;
        voci.add(_Voce(nome, nomeFormato(bytes, f.nome), bytes, img, img.width, img.height));
      } catch (_) {
        errori++;
      }
    }
    if (mounted) {
      setState(() {
        for (final v in voci) {
          v.uscita = null;
        }
      });
      if (errori > 0) showMessage(context, errori == 1 ? 'Un file non è stato riconosciuto.' : '$errori file non sono stati riconosciuti.');
    }
  }

  (int, int) _misura(_Voce v) {
    if (formato == FormatoImmagine.pdf || formato == FormatoImmagine.pdfA3) return (v.w, v.h);
    if (scala <= 100) return ((v.w * scala / 100).round(), (v.h * scala / 100).round());
    final s = math.min(1.0, scala / math.max(v.w, v.h));
    return ((v.w * s).round(), (v.h * s).round());
  }

  OpzioniUscita _opzioni(String titolo) =>
      OpzioniUscita(formato, qualita: qualita, colori: colori, dettaglio: dettaglio, titolo: titolo, profilo: profilo);

  void _azzera() {
    for (final v in voci) {
      v.uscita = null;
    }
  }

  Future<void> _anteprima(_Voce v) async {
    final Pixel px;
    try {
      px = await withBusy(context, leggiPixel(v.bytes, latoSvg: math.max(v.w, v.h)), message: 'Apertura…');
    } catch (e) {
      if (mounted) showMessage(context, 'Immagine non leggibile: $e');
      return;
    }
    if (!mounted) return;
    await mostraAnteprimaVettoriale(context, px, _opzioni(v.nome));
  }

  Future<void> _converti() async {
    setState(() {
      lavoro = true;
      fatti = 0;
      for (final v in voci) {
        v.uscita = null;
        v.errore = null;
      }
    });
    for (final v in voci) {
      if (!mounted) return;
      setState(() => v.inCorso = true);
      // si lascia il tempo di disegnare l'avanzamento prima del lavoro pesante
      await Future<void>.delayed(const Duration(milliseconds: 30));
      try {
        final (w, h) = _misura(v);
        // gli SVG si ridisegnano direttamente alla grandezza voluta, così restano nitidi
        final px = await leggiPixel(v.bytes, latoSvg: math.max(w, h));
        if (px.vuota) throw const ImmagineVuota();
        v.avanzamento = 0;
        v.uscita = await codificaPixel(px, _opzioni(v.nome), w: w, h: h,
            avanzamento: formato == FormatoImmagine.svgVettoriale
                ? (a) {
                    if (mounted) setState(() => v.avanzamento = a);
                  }
                : null);
      } catch (e) {
        v.errore = e is ImmagineVuota ? 'l\'immagine letta è vuota, il file non è stato creato' : '$e';
        v.uscita = null;
      }
      if (mounted) {
        setState(() {
          v.inCorso = false;
          fatti++;
        });
      }
    }
    if (!mounted) return;
    setState(() => lavoro = false);
    final ok = voci.where((v) => v.uscita != null).length;
    final ko = voci.length - ok;
    showMessage(
        context,
        ko == 0
            ? (ok == 1 ? 'Conversione completata: il file è pronto da salvare.' : 'Conversione completata: $ok file pronti da salvare.')
            : 'Conversione completata: $ok pronti, $ko non riusciti (il motivo è scritto nell\'elenco).');
  }

  List<(Uint8List, String, FormatoImmagine)> get _pronti {
    final usati = <String>{};
    return [
      for (final v in voci)
        if (v.uscita != null)
          () {
            var n = '${v.nome}.${formato.ext}';
            for (var i = 2; !usati.add(n.toLowerCase()); i++) {
              n = '${v.nome} ($i).${formato.ext}';
            }
            return (v.uscita!, n, formato);
          }(),
    ];
  }

  Future<void> _salva(String dove, BuildContext b) async {
    final files = _pronti;
    if (files.isEmpty) return;
    final box = b.findRenderObject() as RenderBox?;
    final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
    try {
      switch (dove) {
        case 'cartella':
          final dir = await FilePicker.platform.getDirectoryPath(dialogTitle: 'Cartella in cui salvare');
          if (dir == null) return;
          String? primo;
          for (final (bytes, name, _) in files) {
            var path = '$dir${Platform.pathSeparator}$name';
            final dot = name.lastIndexOf('.');
            for (var i = 2; await File(path).exists(); i++) {
              path = '$dir${Platform.pathSeparator}${name.substring(0, dot)} ($i)${name.substring(dot)}';
            }
            await File(path).writeAsBytes(bytes, flush: true);
            primo ??= path;
          }
          if (mounted) mostraSalvato(context, primo ?? dir, files.length == 1 ? 'File salvato' : '${files.length} file salvati');
        case 'file':
          final (bytes, name, f) = files.first;
          final path = await salvaFile(bytes, name, f);
          if (path != null && mounted) mostraSalvato(context, path, 'File salvato');
        case 'foto':
          String msg = '';
          for (final (bytes, name, _) in files) {
            msg = await saveToGallery(bytes, name);
          }
          if (mounted) mostraSalvato(context, ultimoFileImmagini ?? '', msg);
        default:
          await condividiFile(files, origin);
      }
    } catch (e) {
      if (mounted) showMessage(context, 'Salvataggio non riuscito: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    final desktop = Platform.isMacOS || Platform.isWindows || Platform.isLinux;
    final pronti = voci.where((v) => v.uscita != null).length;
    final elenco = voci.isEmpty
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.swap_horiz_rounded, size: 56, color: Studio.textDim),
                const SizedBox(height: 12),
                Text('Converti le tue immagini', style: Studio.titolo(22)),
                const SizedBox(height: 8),
                Text(
                  'Si aprono PNG, JPEG, GIF, WebP, BMP, TIFF, TGA, ICO, PSD, HEIC e SVG, '
                  'anche molti file insieme, e si salvano nel formato scelto. '
                  'Si possono anche trascinare qui.',
                  textAlign: TextAlign.center,
                  style: Studio.body.copyWith(color: Studio.textDim),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(onPressed: _aggiungi, icon: const Icon(Icons.add_photo_alternate_outlined), label: const Text('Scegli le immagini')),
              ]),
            ),
          )
        : ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: voci.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, i) {
              final v = voci[i];
              final (w, h) = _misura(v);
              return StudioPanel(
                radius: 14,
                padding: const EdgeInsets.all(8),
                child: Row(children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
                    clipBehavior: Clip.antiAlias,
                    child: RawImage(image: v.anteprima, fit: BoxFit.contain),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(v.nome, maxLines: 1, overflow: TextOverflow.ellipsis, style: Studio.body.copyWith(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text('${v.formato} · ${v.w}×${v.h} · ${_peso(v.bytes.length)}',
                          style: Studio.body.copyWith(fontSize: 12, color: Studio.textDim)),
                      Text(
                        v.errore != null
                            ? 'Errore: ${v.errore}'
                            : v.uscita != null
                                ? '→ ${formato.label} · $w×$h · ${_peso(v.uscita!.length)}'
                                : '→ ${formato.label} · $w×$h',
                        style: Studio.body.copyWith(
                            fontSize: 12, color: v.errore != null ? Colors.redAccent : (v.uscita != null ? Studio.accent : Studio.textDim)),
                      ),
                    ]),
                  ),
                  if (formato == FormatoImmagine.svgVettoriale && !lavoro)
                    StudioIconButton(
                      icon: Icons.compare_rounded,
                      tooltip: 'Anteprima del ricalco',
                      onPressed: () => _anteprima(v),
                    ),
                  SizedBox(
                    width: 28,
                    child: v.inCorso
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                value: formato == FormatoImmagine.svgVettoriale && v.avanzamento > 0 ? v.avanzamento : null))
                        : v.errore != null
                            ? const Icon(Icons.error_outline_rounded, color: Colors.redAccent)
                            : v.uscita != null
                                ? Icon(Icons.check_circle_rounded, color: Studio.accent)
                                : const SizedBox.shrink(),
                  ),
                  StudioIconButton(
                    icon: Icons.close_rounded,
                    tooltip: 'Togli dall\'elenco',
                    onPressed: lavoro
                        ? null
                        : () => setState(() {
                              voci.removeAt(i).anteprima.dispose();
                            }),
                  ),
                ]),
              );
            },
          );
    final opzioni = StudioPanel(
      radius: 18,
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          OpzioniUscitaPanel(
            formato: formato,
            qualita: qualita,
            colori: colori,
            dettaglio: dettaglio,
            scala: scala,
            scale: const [100, 75, 50, 25, 4096, 2048, 1024, 512],
            onFormato: (f) => setState(() {
              formato = f;
              for (final v in voci) {
                v.uscita = null;
              }
            }),
            onQualita: (v) => setState(() => qualita = v),
            onColori: (v) => setState(() {
              colori = v;
              _azzera();
            }),
            onDettaglio: (v) => setState(() {
              dettaglio = v;
              _azzera();
            }),
            profilo: profilo,
            onProfilo: (p) => setState(() {
              profilo = p;
              colori = p.colori;
              dettaglio = p.dettaglio;
              _azzera();
            }),
            onAnteprima: voci.isEmpty || lavoro ? null : () => _anteprima(voci.first),
            onScala: (v) => setState(() {
              scala = v;
              for (final x in voci) {
                x.uscita = null;
              }
            }),
          ),
          Text('I valori in px indicano il lato più lungo; le immagini più piccole non vengono ingrandite.',
              style: TextStyle(color: Studio.textDim, fontSize: 12)),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: voci.isEmpty || lavoro ? null : _converti,
              icon: lavoro
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.swap_horiz_rounded),
              label: Text(lavoro ? 'Conversione ${fatti + 1} di ${voci.length}…' : 'Converti'),
            ),
          ),
          if (pronti > 0 && !lavoro) ...[
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              if (desktop)
                OutlinedButton.icon(
                  onPressed: () => _salva(pronti > 1 ? 'cartella' : 'file', context),
                  icon: const Icon(Icons.folder_open_rounded),
                  label: Text(pronti > 1 ? 'Salva in una cartella…' : 'Salva su file…'),
                ),
              if (!desktop && pronti == 1)
                OutlinedButton.icon(
                  onPressed: () => _salva('file', context),
                  icon: const Icon(Icons.save_alt_rounded),
                  label: const Text('Salva su file…'),
                ),
              if (formato.perFoto && !Platform.isLinux)
                OutlinedButton.icon(
                  onPressed: () => _salva('foto', context),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(photosLabel),
                ),
              Builder(
                builder: (b) => OutlinedButton.icon(
                  onPressed: () => _salva('condividi', b),
                  icon: const Icon(Icons.ios_share_rounded),
                  label: const Text('Condividi…'),
                ),
              ),
            ]),
          ],
        ]),
      ),
    );
    final elencoConAvanzamento = Column(children: [
      if (lavoro || pronti > 0)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              lavoro
                  ? 'Conversione in corso: ${math.min(fatti + 1, voci.length)} di ${voci.length}…'
                  : 'Convertiti $pronti di ${voci.length}: scegliere dove salvarli.',
              style: Studio.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: voci.isEmpty
                    ? 0
                    : (lavoro
                        ? (fatti + voci.where((v) => v.inCorso).fold(0.0, (a, v) => a + v.avanzamento)) / voci.length
                        : 1),
                minHeight: 6,
              ),
            ),
          ]),
        ),
      Expanded(child: elenco),
    ]);
    return Scaffold(
      backgroundColor: Studio.fondoPagina.last,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Studio.text,
        title: Text('Convertitore di immagini', style: Studio.titolo(22)),
        actions: [
          if (voci.isNotEmpty)
            IconButton(tooltip: 'Aggiungi immagini', icon: const Icon(Icons.add_photo_alternate_outlined), onPressed: lavoro ? null : _aggiungi),
          const SizedBox(width: 6),
        ],
      ),
      body: ZonaRilascio(
        messaggio: 'Rilascia qui le immagini da convertire',
        onFile: _aggiungiFile,
        child: SafeArea(
        child: wide
            ? Row(children: [
                Expanded(child: elencoConAvanzamento),
                SizedBox(width: 420, child: Padding(padding: const EdgeInsets.fromLTRB(0, 12, 12, 12), child: opzioni)),
              ])
            : Column(children: [
                Expanded(flex: 4, child: elencoConAvanzamento),
                Expanded(flex: 5, child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: opzioni)),
              ]),
      ),
      ),
    );
  }
}
