import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/document.dart';
import 'dialogs.dart';
import 'editor_controller.dart';
import 'theme.dart';

/// Pannello dei livelli: elenco dall'alto (il livello più in alto per primo),
/// visibilità, opacità, fusione e azioni.
class LayersPanel extends StatefulWidget {
  final EditorController ctrl;
  final VoidCallback? onClose;
  const LayersPanel({super.key, required this.ctrl, this.onClose});

  @override
  State<LayersPanel> createState() => _LayersPanelState();
}

class _LayersPanelState extends State<LayersPanel> {
  double? _opacityStart;

  EditorController get c => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final d = c.doc;
        final a = d.active;
        final layer = d.layers[a];
        final full = d.layers.length >= CanvasDocument.maxLayers;
        return SizedBox(
          width: 280,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Icon(Icons.layers_rounded, size: 18, color: Studio.accent),
              const SizedBox(width: 8),
              Expanded(child: Text('Livelli', style: Studio.titolo(17))),
              Text('${d.layers.length}/${CanvasDocument.maxLayers}', style: Studio.label),
              if (widget.onClose != null)
                IconButton(
                  tooltip: 'Chiudi',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded, size: 18, color: Studio.textDim),
                  onPressed: widget.onClose,
                ),
            ]),
            const SizedBox(height: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 330),
              child: ListView(shrinkWrap: true, children: [
                for (var i = d.layers.length - 1; i >= 0; i--) _row(d, i),
              ]),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Text('OPACITÀ', style: Studio.label),
              Expanded(
                child: Slider(
                  value: layer.opacity,
                  onChangeStart: (v) => _opacityStart = v,
                  onChanged: (v) => c.setLayerOpacityLive(a, v),
                  onChangeEnd: (v) {
                    final from = _opacityStart ?? v;
                    _opacityStart = null;
                    if (from != v) c.layerAction((d) => d.commitLayerOpacity(a, from));
                  },
                ),
              ),
              SizedBox(
                width: 38,
                child: Text('${(layer.opacity * 100).round()}%',
                    textAlign: TextAlign.right, style: TextStyle(color: Studio.textDim, fontSize: 12)),
              ),
            ]),
            Row(children: [
              Text('FUSIONE', style: Studio.label),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButton<LayerBlend>(
                  value: layer.blend,
                  isExpanded: true,
                  isDense: true,
                  underline: const SizedBox.shrink(),
                  dropdownColor: Studio.panelSolid,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Studio.text, fontSize: 13),
                  items: [
                    for (final b in LayerBlend.values) DropdownMenuItem(value: b, child: Text(b.label)),
                  ],
                  onChanged: (b) {
                    if (b != null) c.layerAction((d) => d.setLayerBlend(a, b));
                  },
                ),
              ),
            ]),
            const SizedBox(height: 6),
            Wrap(spacing: 2, runSpacing: 2, children: [
              _act(Icons.add_rounded, 'Nuovo livello', full ? null : () => c.layerAction((d) => d.addLayer())),
              _act(Icons.copy_rounded, 'Duplica', full ? null : () => c.layerAction((d) => d.duplicateLayer(a))),
              _act(Icons.arrow_upward_rounded, 'Sposta su',
                  a < d.layers.length - 1 ? () => c.layerAction((d) => d.moveLayer(a, 1)) : null),
              _act(Icons.arrow_downward_rounded, 'Sposta giù', a > 0 ? () => c.layerAction((d) => d.moveLayer(a, -1)) : null),
              _act(Icons.merge_rounded, 'Unisci con quello sotto', a > 0 ? () => c.layerAction((d) => d.mergeDown(a)) : null),
              _act(Icons.tune_rounded, 'Regola i colori', () {
                widget.onClose?.call();
                c.iniziaRegolazioni();
              }),
              _act(Icons.drive_file_rename_outline_rounded, 'Rinomina', () async {
                final n = (await askText(context, title: 'Rinomina livello', initial: layer.name))?.trim();
                if (n != null && n.isNotEmpty) c.layerAction((d) => d.renameLayer(a, n));
              }),
              _act(Icons.delete_outline_rounded, 'Elimina livello', d.layers.length > 1 ? () async {
                if (await confirm(context, 'Eliminare «${layer.name}»?', 'Si può annullare con Annulla.', ok: 'Elimina')) {
                  c.layerAction((d) => d.deleteLayer(a));
                }
              } : null),
            ]),
          ]),
        );
      },
    );
  }

  Widget _act(IconData icon, String tip, VoidCallback? onTap) => IconButton(
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 20),
        color: Studio.text,
        disabledColor: Studio.textFaint,
        onPressed: onTap,
      );

  Widget _row(CanvasDocument d, int i) {
    final l = d.layers[i];
    final sel = i == d.active;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: sel ? Studio.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => c.selectLayer(i),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 5, 2, 5),
            child: Row(children: [
              Container(
                width: 52,
                height: 40,
                decoration: BoxDecoration(
                  color: Studio.paper,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: sel ? Studio.accent : Studio.line, width: sel ? 1.6 : 1),
                ),
                clipBehavior: Clip.antiAlias,
                child: CustomPaint(painter: _Miniatura(l.image)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: l.visible ? Studio.text : Studio.textFaint,
                          fontSize: 13.5,
                          fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                  if (l.opacity < 1 || l.blend != LayerBlend.normale)
                    Text(
                        [
                          if (l.opacity < 1) '${(l.opacity * 100).round()}%',
                          if (l.blend != LayerBlend.normale) l.blend.label,
                        ].join(' · '),
                        style: TextStyle(color: Studio.textFaint, fontSize: 11)),
                ]),
              ),
              IconButton(
                tooltip: l.visible ? 'Nascondi' : 'Mostra',
                visualDensity: VisualDensity.compact,
                icon: Icon(l.visible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                    size: 19, color: l.visible ? Studio.textDim : Studio.textFaint),
                onPressed: () => c.layerAction((d) => d.setLayerVisible(i, !l.visible)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Miniatura extends CustomPainter {
  final ui.Image img;
  _Miniatura(this.img);

  @override
  void paint(Canvas canvas, Size size) {
    // scacchiera chiara per la trasparenza
    const q = 6.0;
    final p = Paint()..color = const Color(0x14000000);
    for (var y = 0.0; y < size.height; y += q) {
      for (var x = ((y / q).floor().isEven ? 0.0 : q); x < size.width; x += q * 2) {
        canvas.drawRect(Rect.fromLTWH(x, y, q, q), p);
      }
    }
    final s = size.width / img.width < size.height / img.height ? size.width / img.width : size.height / img.height;
    final w = img.width * s, h = img.height * s;
    canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h),
        Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  bool shouldRepaint(covariant _Miniatura old) => !identical(old.img, img);
}
