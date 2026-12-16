import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'theme.dart';

/// Scorciatoia da tastiera dell'editor.
class Scorciatoia {
  final String tasti; // come si mostra
  final String cosa;
  final List<SingleActivator> attivatori;
  final VoidCallback azione;
  final bool ancheScrivendo;
  const Scorciatoia(this.tasti, this.cosa, this.attivatori, this.azione, {this.ancheScrivendo = false});
}

bool get _mac => Platform.isMacOS || Platform.isIOS;
String get modTasto => _mac ? '⌘' : 'Ctrl';

/// Ctrl su Windows, Cmd su Mac/iPad (con tastiera).
SingleActivator mod(LogicalKeyboardKey k, {bool shift = false}) =>
    _mac ? SingleActivator(k, meta: true, shift: shift) : SingleActivator(k, control: true, shift: shift);

bool _staScrivendo() {
  final f = FocusManager.instance.primaryFocus;
  final w = f?.context?.widget;
  return w is EditableText || f?.context?.findAncestorWidgetOfExactType<EditableText>() != null;
}

/// Avvolge l'editor con le scorciatoie; le lettere semplici non scattano mentre si scrive in un campo.
class ScorciatoieEditor extends StatelessWidget {
  final List<Scorciatoia> scorciatoie;
  final Widget child;
  const ScorciatoieEditor({super.key, required this.scorciatoie, required this.child});

  @override
  Widget build(BuildContext context) {
    final mappa = <ShortcutActivator, VoidCallback>{};
    for (final s in scorciatoie) {
      for (final a in s.attivatori) {
        mappa[a] = () {
          final semplice = !a.control && !a.meta && !a.alt;
          if (semplice && !s.ancheScrivendo && _staScrivendo()) return;
          s.azione();
        };
      }
    }
    return CallbackShortcuts(bindings: mappa, child: Focus(autofocus: true, child: child));
  }
}

Future<void> mostraScorciatoie(BuildContext context, List<Scorciatoia> elenco) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Scorciatoie da tastiera'),
        content: SizedBox(
          width: 520,
          height: math.min(560, MediaQuery.sizeOf(ctx).height - 200),
          child: ListView(children: [
            for (final s in elenco)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(children: [
                  SizedBox(
                    width: 170,
                    child: Wrap(spacing: 4, runSpacing: 4, children: [
                      for (final t in s.tasti.split(' / '))
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Studio.raised,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Studio.line),
                          ),
                          child: Text(t, style: Studio.body.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600)),
                        ),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(s.cosa, style: Studio.body)),
                ]),
              ),
            const SizedBox(height: 8),
            Text('Inoltre: tenere premuto lo spazio e trascinare col mouse per spostare il foglio; rotellina per lo zoom, '
                'Maiusc + rotellina per scorrere.', style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
          ]),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi'))],
      ),
    );
