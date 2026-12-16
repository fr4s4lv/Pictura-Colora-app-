import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'editor_controller.dart';
import 'theme.dart';

/// Barra della vista: zoom, rotazione del foglio e vista specchiata.
class ZoomBar extends StatelessWidget {
  final EditorController ctrl;
  final bool compact;
  const ZoomBar({super.key, required this.ctrl, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ctrl.repaint, ctrl]),
      builder: (context, _) {
        final pct = (ctrl.scale * 100).round();
        final gradi = (ctrl.rotation * 180 / math.pi).round();
        final ruotato = gradi != 0;
        return StudioPanel(
          radius: 20,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (!compact) StudioIconButton(icon: Icons.remove_rounded, tooltip: 'Riduci', onPressed: () => ctrl.zoomStep(-1)),
            Tooltip(
              message: 'Zoom al 100 %',
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: ctrl.zoom100,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                  child: Text('$pct %', style: Studio.body.copyWith(fontWeight: FontWeight.w600, fontFeatures: const [FontFeature.tabularFigures()])),
                ),
              ),
            ),
            if (!compact) StudioIconButton(icon: Icons.add_rounded, tooltip: 'Ingrandisci', onPressed: () => ctrl.zoomStep(1)),
            StudioIconButton(icon: Icons.fit_screen_rounded, tooltip: 'Adatta alla finestra (e raddrizza)', onPressed: ctrl.fit),
            if (!compact) ...[
              Container(width: 1, height: 22, margin: const EdgeInsets.symmetric(horizontal: 4), color: Studio.ink(40)),
              StudioIconButton(
                icon: Icons.rotate_left_rounded,
                tooltip: 'Ruota il foglio di 15° a sinistra',
                onPressed: () => ctrl.ruotaVista(-math.pi / 12),
              ),
              StudioIconButton(
                icon: Icons.rotate_right_rounded,
                tooltip: 'Ruota il foglio di 15° a destra',
                onPressed: () => ctrl.ruotaVista(math.pi / 12),
              ),
            ],
            if (ruotato)
              Tooltip(
                message: 'Raddrizza il foglio',
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: ctrl.raddrizza,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Transform.rotate(angle: ctrl.rotation, child: Icon(Icons.crop_portrait_rounded, size: 18, color: Studio.accent)),
                      const SizedBox(width: 3),
                      Text('$gradi°', style: Studio.body.copyWith(color: Studio.accent, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ),
            StudioIconButton(
              icon: Icons.flip_rounded,
              tooltip: ctrl.mirrored ? 'Torna alla vista normale' : 'Vista specchiata (per controllare le proporzioni)',
              active: ctrl.mirrored,
              onPressed: ctrl.specchiaVista,
            ),
          ]),
        );
      },
    );
  }
}
