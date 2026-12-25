import 'package:flutter/material.dart';

import '../engine/named_colors.dart';
import '../engine/ricetta.dart';
import '../engine/settings.dart';
import 'theme.dart';

IconData _icona(String tipo) => switch (tipo) {
      'pennello' => Icons.brush_rounded,
      'gomma' => Icons.auto_fix_normal_rounded,
      'secchiello' => Icons.format_color_fill_rounded,
      'sfumatura' => Icons.gradient_rounded,
      'motivo' => Icons.texture_rounded,
      'spirografo' => Icons.cyclone_rounded,
      'macchina' => Icons.precision_manufacturing_rounded,
      'timbro' => Icons.approval_rounded,
      _ => Icons.tune_rounded,
    };

/// «Come l'ho fatto»: strumenti, regolazioni e colori di un disegno.
/// Con [onRiusa] e [onColore] (dentro il disegno) toccando una voce la si riprende.
Future<void> showRicetta(
  BuildContext context, {
  required String titolo,
  required Ricetta? ricetta,
  required List<int> coloriImmagine,
  required AppSettings settings,
  void Function(VoceRicetta v)? onRiusa,
  void Function(Color c)? onColore,
  VoidCallback? onRivedi,
}) {
  final voci = ricetta?.elenco ?? const <VoceRicetta>[];
  final colori = (ricetta != null && ricetta.colori.isNotEmpty) ? ricetta.coloriUsati.take(24).toList() : coloriImmagine;
  return showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      void aggiungiTutti() {
        final nome = 'Colori di $titolo';
        settings.palettes.removeWhere((p) => p.name == nome);
        settings.palettes.add(UserPalette(nome, [...colori]));
        settings.save();
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text('Tavolozza «$nome» creata')));
        Navigator.pop(ctx);
      }

      return AlertDialog(
        title: Text('Come l\'ho fatto', style: Studio.titolo(22)),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (voci.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Questo disegno è nato prima che l\'app registrasse strumenti e regolazioni: '
                    'qui sotto ci sono i colori ricavati dall\'immagine.'
                    '${onRivedi != null ? ' Con «Rivedi il disegno» lo si vede nascere passo passo.' : ''}',
                    style: TextStyle(color: Studio.textDim, height: 1.4),
                  ),
                ),
              if (voci.isNotEmpty) ...[
                Text('STRUMENTI, NELL\'ORDINE IN CUI SONO STATI USATI', style: Studio.label),
                const SizedBox(height: 6),
                for (final v in voci)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(_icona(v.tipo), color: Studio.accent),
                    title: Text(v.nome),
                    subtitle: Text(
                        '${v.dettagli}${v.dettagli.isEmpty ? '' : ' · '}${v.volte} ${v.volte == 1 ? 'volta' : 'volte'}'),
                    trailing: onRiusa == null
                        ? null
                        : TextButton(
                            onPressed: () {
                              onRiusa(v);
                              Navigator.pop(ctx);
                            },
                            child: const Text('Riusa'),
                          ),
                  ),
                const SizedBox(height: 10),
              ],
              if (colori.isNotEmpty) ...[
                Text(ricetta != null && ricetta.colori.isNotEmpty ? 'COLORI USATI, DAL PIÙ USATO' : 'COLORI DEL DISEGNO',
                    style: Studio.label),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final c in colori)
                    Tooltip(
                      message: coloreVicino(c)?.name ?? '',
                      child: GestureDetector(
                        onTap: onColore == null
                            ? null
                            : () {
                                onColore(Color(c));
                                Navigator.pop(ctx);
                              },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Color(c),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Studio.ink(0x33)),
                          ),
                        ),
                      ),
                    ),
                ]),
                const SizedBox(height: 6),
                Text(onColore == null ? '' : 'Toccare un colore per usarlo.',
                    style: TextStyle(color: Studio.textDim, fontSize: 12)),
              ],
            ]),
          ),
        ),
        actions: [
          if (colori.isNotEmpty) TextButton(onPressed: aggiungiTutti, child: const Text('Tenere i colori in una tavolozza')),
          if (onRivedi != null)
            TextButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  onRivedi();
                },
                child: const Text('Rivedi il disegno')),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi')),
        ],
      );
    }),
  );
}
