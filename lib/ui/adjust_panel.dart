import 'package:flutter/material.dart';

import '../engine/adjust.dart';
import 'editor_controller.dart';
import 'theme.dart';

/// Pannello delle regolazioni del colore: l'effetto si vede subito sul livello attivo.
class AdjustPanel extends StatefulWidget {
  final EditorController ctrl;
  const AdjustPanel({super.key, required this.ctrl});
  @override
  State<AdjustPanel> createState() => _AdjustPanelState();
}

class _AdjustPanelState extends State<AdjustPanel> {
  Regolazioni get r => widget.ctrl.regolazioni ?? Regolazioni();

  void _set(VoidCallback f) {
    setState(f);
    widget.ctrl.aggiornaRegolazioni();
  }

  Widget _slider(String label, double v, double min, double max, String show, ValueChanged<double> on) => Row(children: [
        SizedBox(width: 96, child: Text(label, style: Studio.body)),
        Expanded(child: Slider(value: v, min: min, max: max, onChanged: (x) => _set(() => on(x)))),
        SizedBox(width: 48, child: Text(show, textAlign: TextAlign.right, style: Studio.body.copyWith(fontSize: 12.5))),
      ]);

  @override
  Widget build(BuildContext context) {
    final reg = r;
    String pc(double v) => '${v > 0 ? '+' : ''}${(v * 100).round()}';
    return SizedBox(
      width: 340,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.tune_rounded, size: 20, color: Studio.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Regola i colori · ${widget.ctrl.doc.layers[widget.ctrl.doc.active].name}',
                style: Studio.title, overflow: TextOverflow.ellipsis),
          ),
        ]),
        const SizedBox(height: 6),
        _slider('Luminosità', reg.luminosita, -1, 1, pc(reg.luminosita), (x) => reg.luminosita = x),
        _slider('Contrasto', reg.contrasto, -1, 1, pc(reg.contrasto), (x) => reg.contrasto = x),
        _slider('Saturazione', reg.saturazione, -1, 1, pc(reg.saturazione), (x) => reg.saturazione = x),
        _slider('Tonalità', reg.tonalita, -180, 180, '${reg.tonalita.round()}°', (x) => reg.tonalita = x),
        _slider('Temperatura', reg.temperatura, -1, 1, pc(reg.temperatura), (x) => reg.temperatura = x),
        const SizedBox(height: 4),
        Wrap(spacing: 6, runSpacing: 6, children: [
          FilterChip(
            label: const Text('Bianco e nero'),
            selected: reg.biancoNero,
            onSelected: (v) => _set(() {
              reg.biancoNero = v;
              if (v) reg.seppia = false;
            }),
          ),
          FilterChip(
            label: const Text('Seppia'),
            selected: reg.seppia,
            onSelected: (v) => _set(() {
              reg.seppia = v;
              if (v) reg.biancoNero = false;
            }),
          ),
          FilterChip(label: const Text('Negativo'), selected: reg.inverti, onSelected: (v) => _set(() => reg.inverti = v)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          TextButton(onPressed: reg.neutra ? null : () => _set(reg.azzera), child: const Text('Azzera')),
          const Spacer(),
          TextButton(onPressed: widget.ctrl.annullaRegolazioni, child: const Text('Annulla')),
          const SizedBox(width: 6),
          FilledButton(onPressed: widget.ctrl.applicaRegolazioni, child: const Text('Applica')),
        ]),
      ]),
    );
  }
}
