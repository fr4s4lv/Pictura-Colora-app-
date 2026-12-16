import 'package:flutter/material.dart';

import '../engine/guides.dart';
import 'editor_controller.dart';
import 'theme.dart';

/// Pannello delle guide: griglie, prospettiva e aggancio dei tratti.
class GuidePanel extends StatelessWidget {
  final EditorController ctrl;
  final VoidCallback onClose;
  const GuidePanel({super.key, required this.ctrl, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final g = ctrl.guide;
    return SizedBox(
      width: 330,
      child: Material(
        type: MaterialType.transparency,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.grid_4x4_rounded, size: 20, color: Studio.accent),
          const SizedBox(width: 8),
          Expanded(child: Text('Guide e prospettiva', style: Studio.title)),
          StudioIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi', size: 32, onPressed: onClose),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final t in TipoGuida.values)
            ChoiceChip(
              label: Text(t.label),
              selected: g.tipo == t,
              showCheckmark: false,
              onSelected: (_) => ctrl.setGuida(t),
            ),
        ]),
        if (g.tipo != TipoGuida.nessuna) ...[
          const SizedBox(height: 8),
          Row(children: [
            SizedBox(width: 90, child: Text(g.tipo.prospettiva ? 'Verticali' : 'Passo', style: Studio.body)),
            Expanded(
              child: Slider(
                value: g.passo.clamp(20, 600),
                min: 20,
                max: 600,
                onChanged: (v) => ctrl.aggiornaGuida((g) => g.passo = v),
              ),
            ),
          ]),
          if (g.tipo.prospettiva)
            Row(children: [
              SizedBox(width: 90, child: Text('Raggi', style: Studio.body)),
              Expanded(
                child: Slider(
                  value: g.raggi.toDouble(),
                  min: 8,
                  max: 72,
                  divisions: 16,
                  onChanged: (v) => ctrl.aggiornaGuida((g) => g.raggi = v.round()),
                ),
              ),
            ]),
          Row(children: [
            SizedBox(width: 90, child: Text('Visibilità', style: Studio.body)),
            Expanded(
              child: Slider(value: g.opacita, min: 0.1, max: 1, onChanged: (v) => ctrl.aggiornaGuida((g) => g.opacita = v)),
            ),
          ]),
          SwitchListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            value: g.aggancio,
            title: const Text('Agganciare i tratti alle guide'),
            subtitle: const Text('Il tratto segue diritto la linea più vicina alla direzione in cui si muove.'),
            onChanged: (v) => ctrl.aggiornaGuida((g) => g.aggancio = v),
          ),
          if (g.tipo.prospettiva)
            SwitchListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: ctrl.modificaPunti,
              title: const Text('Spostare i punti di fuga'),
              subtitle: const Text('Trascinare i cerchietti blu; se sono fuori dal foglio, ridurre lo zoom.'),
              onChanged: ctrl.setModificaPunti,
            ),
        ],
        Text('Le guide non vengono salvate nell\'immagine esportata.', style: TextStyle(color: Studio.textDim, fontSize: 11.5)),
      ]),
      ),
    );
  }
}
