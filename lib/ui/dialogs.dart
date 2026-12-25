import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:pictura_nativo/pictura_nativo.dart';

import '../app_services.dart';
import '../engine/paper.dart';
import '../engine/settings.dart';
import '../engine/textures.dart';

/// Mostra un indicatore di attesa mentre [work] è in corso.
/// Mostra un'attesa finché [work] non finisce; con [avanzamento] anche la barra e la percentuale.
Future<T> withBusy<T>(BuildContext context, Future<T> work,
    {String message = 'Un momento…', ValueListenable<double>? avanzamento}) async {
  final nav = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: Dialog(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: avanzamento == null
              ? Row(mainAxisSize: MainAxisSize.min, children: [
                  const CircularProgressIndicator(),
                  const SizedBox(width: 20),
                  Text(message),
                ])
              : SizedBox(
                  width: 320,
                  child: ValueListenableBuilder<double>(
                    valueListenable: avanzamento,
                    builder: (_, v, __) => Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('$message ${(v * 100).round()} %'),
                      const SizedBox(height: 12),
                      LinearProgressIndicator(value: v, minHeight: 6),
                    ]),
                  ),
                ),
        ),
      ),
    ),
  );
  try {
    return await work;
  } finally {
    nav.pop();
  }
}

void showMessage(BuildContext context, String text) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Nome del comando che apre la cartella di un file salvato.
String get etichettaMostraFile => Platform.isMacOS ? 'Mostra nel Finder' : 'Mostra nella cartella';

/// Avvisa che il file è stato salvato e, su Mac e Windows, offre di mostrarlo nella sua cartella.
void mostraSalvato(BuildContext context, String percorso, String testo) {
  final desktop = Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(testo),
    duration: const Duration(seconds: 8),
    action: desktop && percorso.isNotEmpty
        ? SnackBarAction(label: etichettaMostraFile, onPressed: () => PicturaNativo.mostraNelFinder(percorso))
        : null,
  ));
}

Future<String?> askText(BuildContext context, {required String title, String initial = '', String label = 'Nome'}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('OK')),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, String title, String text, {String ok = 'Conferma'}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(text),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

/// Campione di carta disegnato con le texture reali.
class PaperSwatch extends StatelessWidget {
  final PaperType paper;
  final BrushTextures textures;
  final bool selected;
  final VoidCallback onTap;
  const PaperSwatch({
    super.key,
    required this.paper,
    required this.textures,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 104,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? cs.primary : Colors.transparent, width: 3),
        ),
        child: Column(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: CustomPaint(
                size: const Size(90, 64),
                painter: _PaperPainter(paper, textures),
              ),
            ),
            const SizedBox(height: 4),
            Text(paper.label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11), maxLines: 2),
          ],
        ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  final PaperType paper;
  final BrushTextures textures;
  _PaperPainter(this.paper, this.textures);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // Anteprima ingrandita come sul foglio reale.
    canvas.scale(0.5);
    paintPaper(canvas, Rect.fromLTWH(0, 0, size.width * 2, size.height * 2), paper, textures);
    canvas.restore();
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = Colors.black12);
  }

  @override
  bool shouldRepaint(covariant _PaperPainter old) => old.paper != paper;
}

Future<PaperType?> pickPaper(BuildContext context, BrushTextures tex, PaperType current) {
  return showDialog<PaperType>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Carta'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Wrap(
            children: [
              for (final p in PaperType.values)
                PaperSwatch(
                  paper: p,
                  textures: tex,
                  selected: p == current,
                  onTap: () => Navigator.pop(ctx, p),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class NewDrawingSpec {
  final PaperType paper;
  final int width, height;
  final String name;
  NewDrawingSpec(this.paper, this.width, this.height, this.name);
}

class _Format {
  final String label;
  final double ratio; // larghezza / altezza
  /// Moltiplicatore della risoluzione (A3 = doppia superficie di A4).
  final double scale;
  const _Format(this.label, this.ratio, {this.scale = 1});
}

const _formats = [
  _Format('A4 verticale', 210 / 297),
  _Format('A4 orizzontale', 297 / 210),
  _Format('A3 verticale', 297 / 420, scale: 1.4142),
  _Format('A3 orizzontale', 420 / 297, scale: 1.4142),
  _Format('Quadrato', 1),
  _Format('4:3', 4 / 3),
  _Format('16:9', 16 / 9),
  _Format('9:16 (telefono)', 9 / 16),
];

Future<NewDrawingSpec?> showNewDrawingDialog(BuildContext context, AppServices app,
    {PaperType initialPaper = PaperType.drawing, int initialFormat = 0}) {
  var paper = initialPaper;
  var format = initialFormat;
  return showDialog<NewDrawingSpec>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      return AlertDialog(
        title: const Text('Nuovo foglio'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Formato'),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (var i = 0; i < _formats.length; i++)
                    ChoiceChip(
                      label: Text(_formats[i].label),
                      selected: format == i,
                      onSelected: (_) => setState(() => format = i),
                    ),
                ]),
                const SizedBox(height: 14),
                const Text('Carta'),
                const SizedBox(height: 6),
                Wrap(children: [
                  for (final p in PaperType.values)
                    PaperSwatch(
                      paper: p,
                      textures: app.textures,
                      selected: p == paper,
                      onTap: () => setState(() => paper = p),
                    ),
                ]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          FilledButton(
            onPressed: () {
              final f = _formats[format];
              final maxSide = (app.settings.maxSide * f.scale).round();
              int w, h;
              if (f.ratio >= 1) {
                w = maxSide;
                h = (maxSide / f.ratio).round();
              } else {
                h = maxSide;
                w = (maxSide * f.ratio).round();
              }
              Navigator.pop(ctx, NewDrawingSpec(paper, w, h, 'Disegno su ${paper.label.toLowerCase()}'));
            },
            child: const Text('Crea'),
          ),
        ],
      );
    }),
  );
}

Future<void> showSettingsDialog(BuildContext context, AppSettings st) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      void upd(void Function() f) {
        setState(f);
        st.save();
      }

      final labelStyle = Theme.of(ctx).textTheme.labelLarge;
      return AlertDialog(
        title: const Text('Impostazioni'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Aspetto', style: labelStyle),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'auto', label: Text('Automatico'), icon: Icon(Icons.brightness_auto_rounded)),
                    ButtonSegment(value: 'chiaro', label: Text('Chiaro'), icon: Icon(Icons.light_mode_rounded)),
                    ButtonSegment(value: 'scuro', label: Text('Scuro'), icon: Icon(Icons.dark_mode_rounded)),
                  ],
                  selected: {st.themeMode},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) => upd(() => st.themeMode = v.first),
                ),
                const SizedBox(height: 4),
                const Divider(),
                Text('Tempi di avvio', style: labelStyle),
                Text(
                  AppServices.tempiAvvio.isEmpty
                      ? 'Non disponibili'
                      : AppServices.tempiAvvio.map((e) => '${e.$1}: ${(e.$2 / 1000).toStringAsFixed(1)} s').join('\n'),
                  style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13, height: 1.4),
                ),
                const SizedBox(height: 8),
                const Divider(),
                Text('Saluto', style: labelStyle),
                SwitchListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Usare la posizione per mostrare la località'),
                  subtitle: const Text('Il sistema chiede il permesso la prima volta'),
                  value: st.localitaAuto,
                  onChanged: (v) => upd(() => st.localitaAuto = v),
                ),
                TextFormField(
                  initialValue: st.citta,
                  decoration: const InputDecoration(
                    labelText: 'Città',
                    helperText: 'Usata se la posizione non è disponibile o è spenta',
                    isDense: true,
                  ),
                  textCapitalization: TextCapitalization.words,
                  onChanged: (v) {
                    st.citta = v.trim();
                    st.save();
                  },
                ),
                const SizedBox(height: 8),
                const Divider(),
                Text('Penna e dita', style: labelStyle),
                for (final m in PenMode.values)
                  RadioListTile<PenMode>(
                    dense: true,
                    value: m,
                    groupValue: st.penMode,
                    title: Text(m.label),
                    onChanged: (v) => upd(() => st.penMode = v ?? PenMode.auto),
                  ),
                SwitchListTile(
                  dense: true,
                  value: st.rotateWithFingers,
                  title: const Text('Ruotare il foglio girando due dita'),
                  subtitle: const Text('Si aggancia da solo agli angoli retti; «Raddrizza» lo rimette dritto.'),
                  onChanged: (v) => upd(() => st.rotateWithFingers = v),
                ),
                SwitchListTile(
                  dense: true,
                  value: st.twoFingerUndo,
                  title: const Text('Tocco con due dita = annulla'),
                  onChanged: (v) => upd(() => st.twoFingerUndo = v),
                ),
                const Divider(),
                Text('Sensibilità alla pressione', style: labelStyle),
                Slider(
                  value: st.pressureCurve,
                  min: 0.4,
                  max: 2.2,
                  label: st.pressureCurve < 0.9
                      ? 'morbida'
                      : st.pressureCurve > 1.2
                          ? 'dura'
                          : 'normale',
                  divisions: 18,
                  onChanged: (v) => upd(() => st.pressureCurve = v),
                ),
                Text('Stabilizzatore del tratto: ${(st.smoothing * 100).round()}%', style: labelStyle),
                Slider(
                  value: st.smoothing,
                  min: 0,
                  max: 0.85,
                  onChanged: (v) => upd(() => st.smoothing = v),
                ),
                const Divider(),
                SwitchListTile(
                  dense: true,
                  value: st.tapToFill,
                  title: const Text('Modalità guidata: un tocco colora tutta la zona'),
                  onChanged: (v) => upd(() => st.tapToFill = v),
                ),
                const Divider(),
                Text('Risoluzione dei nuovi disegni (lato lungo)', style: labelStyle),
                Wrap(spacing: 6, children: [
                  for (final v in [1536, 2048, 2732, 3072])
                    ChoiceChip(
                      label: Text('$v px'),
                      selected: st.maxSide == v,
                      onSelected: (_) => upd(() => st.maxSide = v),
                    ),
                ]),
                const SizedBox(height: 4),
                Text(
                  'Risoluzioni più alte danno disegni più nitidi ma usano più memoria.',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        actions: [
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi')),
        ],
      );
    }),
  );
}
