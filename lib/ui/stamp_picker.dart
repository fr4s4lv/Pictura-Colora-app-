import 'package:flutter/material.dart';

import '../engine/stamps.dart';
import 'theme.dart';

/// Scelta del timbro: griglia di forme nel colore attivo.
Future<String?> scegliTimbro(BuildContext context, Color colore, String attuale) => showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Timbri'),
        content: SizedBox(
          width: 460,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Toccare il foglio per stampare; trascinando si decidono grandezza e rotazione. '
                'Usano il colore e l\'opacità del pennello.', style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.count(
                shrinkWrap: true,
                crossAxisCount: 5,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                children: [
                  for (final t in kTimbri)
                    Tooltip(
                      message: t.nome,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.pop(ctx, t.id),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Studio.paper,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: t.id == attuale ? Studio.accent : Studio.line, width: t.id == attuale ? 2 : 1),
                          ),
                          padding: const EdgeInsets.all(10),
                          child: CustomPaint(painter: _TimbroPainter(t.id, colore)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla'))],
      ),
    );

class _TimbroPainter extends CustomPainter {
  final String id;
  final Color colore;
  _TimbroPainter(this.id, this.colore);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 2.1);
    canvas.drawPath(formaTimbro(id), Paint()..color = colore);
  }

  @override
  bool shouldRepaint(covariant _TimbroPainter old) => old.id != id || old.colore != colore;
}
