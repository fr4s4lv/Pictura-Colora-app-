import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/machines.dart';
import 'dialogs.dart';
import 'editor_controller.dart';
import 'theme.dart';
import 'tool_glyphs.dart';

// ---------------------------------------------------------------------------
// Anteprima di una macchina: la figura del primo modello, in piccolo.

class MachinePreviewPainter extends CustomPainter {
  final MachineKind kind;
  final Color color;
  final double stroke;
  MachinePreviewPainter(this.kind, this.color, {this.stroke = 1.2});

  static final Map<MachineKind, List<List<Offset>>> _cache = {};

  static List<List<Offset>> curves(MachineKind kind) => _cache.putIfAbsent(kind, () {
        if (kind == MachineKind.pantografo) {
          // una casetta e la sua copia ingrandita
          const casa = [
            Offset(0, 0), Offset(1, 0), Offset(1, -0.8), Offset(0.5, -1.3), Offset(0, -0.8), Offset(0, 0), //
          ];
          return [
            [for (final p in casa) Offset(-1.6, 0.9) + p * 0.55],
            [for (final p in casa) Offset(-0.5, 1.1) + p * 1.5],
          ];
        }
        final m = createMachine(kind);
        m.center = Offset.zero;
        m.unit = 1;
        m.page = Rect.fromCenter(center: Offset.zero, width: 150, height: 150);
        final direct = m.directLines;
        if (direct != null) {
          // motivi: solo la parte centrale, per un'anteprima leggibile
          final out = <List<Offset>>[];
          for (final l in direct) {
            var run = <Offset>[];
            for (final p in l) {
              if (p.dx.abs() <= 75 && p.dy.abs() <= 75) {
                run.add(p);
              } else {
                if (run.length > 1) out.add(run);
                run = <Offset>[];
              }
            }
            if (run.length > 1) out.add(run);
          }
          return out;
        }
        final out = <List<Offset>>[];
        var seg = -1;
        final n = kind == MachineKind.armonografo ? 4000 : (m.total * 16).clamp(2400, 12000).round();
        for (var i = 0; i <= n; i++) {
          final t = m.total * i / n * (1 - 1e-9);
          final s = m.segment(t);
          if (s != seg) {
            out.add(<Offset>[]);
            seg = s;
          }
          out.last.add(m.local(t));
        }
        return out;
      });

  @override
  void paint(Canvas canvas, Size size) {
    final cs = curves(kind);
    var minX = double.infinity, minY = double.infinity, maxX = -double.infinity, maxY = -double.infinity;
    for (final c in cs) {
      for (final p in c) {
        minX = math.min(minX, p.dx);
        maxX = math.max(maxX, p.dx);
        minY = math.min(minY, p.dy);
        maxY = math.max(maxY, p.dy);
      }
    }
    final w = math.max(maxX - minX, 1e-6), h = math.max(maxY - minY, 1e-6);
    final k = math.min(size.width / w, size.height / h) * 0.92;
    final off = Offset(size.width / 2 - (minX + w / 2) * k, size.height / 2 - (minY + h / 2) * k);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..color = color;
    for (var j = 0; j < cs.length; j++) {
      final c = cs[j];
      if (c.length < 2) continue;
      final path = Path()..moveTo(c.first.dx * k + off.dx, c.first.dy * k + off.dy);
      for (final p in c.skip(1)) {
        path.lineTo(p.dx * k + off.dx, p.dy * k + off.dy);
      }
      if (kind == MachineKind.pantografo && j == 0) {
        canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = stroke
              ..color = color.withAlpha(150));
      } else {
        canvas.drawPath(path, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant MachinePreviewPainter old) => old.kind != kind || old.color != color;
}

class MachinePreview extends StatelessWidget {
  final MachineKind kind;
  final double size;
  final Color? color;
  const MachinePreview({super.key, required this.kind, this.size = 28, this.color});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(painter: MachinePreviewPainter(kind, color ?? Studio.accent, stroke: size > 60 ? 1.1 : 0.8)),
      );
}

// ---------------------------------------------------------------------------
// Scelta della macchina (dalla barra degli strumenti)

Future<void> showMachinePicker(BuildContext context, EditorController ctrl) async {
  final scelta = await showDialog<Object>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Studio.panelSolid,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Macchine da disegno', style: Studio.titolo(20)),
              const SizedBox(height: 12),
              _PickerRow(
                leading: const SizedBox(
                    width: 44, height: 44, child: ToolGlyphView(glyph: ToolGlyph.spiro, color: Color(0xFFFFB074), size: 44)),
                title: 'Spirografo',
                subtitle: 'Ruote e anelli dentati',
                selected: ctrl.tool == EditorTool.spiro,
                onTap: () => Navigator.of(ctx).pop('spiro'),
              ),
              for (final f in MachineFamily.values) ...[
                if (f != MachineFamily.macchine) ...[
                  const SizedBox(height: 10),
                  Text(f.label, style: Studio.titolo(17)),
                  const SizedBox(height: 8),
                ],
                for (final k in MachineKind.values.where((k) => k.family == f))
                  _PickerRow(
                    leading: MachinePreview(kind: k, size: 44),
                    title: k.label,
                    subtitle: k.subtitle,
                    selected: ctrl.tool == EditorTool.machine && ctrl.machineKind == k,
                    onTap: () => Navigator.of(ctx).pop(k),
                  ),
              ],
              if (ctrl.tool == EditorTool.machine || ctrl.tool == EditorTool.spiro) ...[
                const SizedBox(height: 6),
                TextButton.icon(
                  onPressed: () => Navigator.of(ctx).pop('pennello'),
                  icon: const Icon(Icons.brush_rounded, size: 18),
                  label: const Text('Torna a disegnare a mano libera'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
  if (scelta is MachineKind) {
    ctrl.selectMachine(scelta);
  } else if (scelta == 'spiro') {
    ctrl.selectTool(EditorTool.spiro);
  } else if (scelta == 'pennello') {
    ctrl.selectTool(EditorTool.brush);
  }
}

class _PickerRow extends StatelessWidget {
  final Widget leading;
  final String title, subtitle;
  final bool selected;
  final VoidCallback onTap;
  const _PickerRow(
      {required this.leading, required this.title, required this.subtitle, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: selected ? Studio.accentSoft : Studio.ink(0x0E),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(children: [
                leading,
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: Studio.title),
                    Text(subtitle, style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
                  ]),
                ),
                if (selected) Icon(Icons.check_rounded, color: Studio.accent),
              ]),
            ),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
// Barra della macchina (una riga, in basso, come quella dello Spirografo)

class MachineBar extends StatelessWidget {
  final EditorController ctrl;
  const MachineBar({super.key, required this.ctrl});

  Widget _chip({required Widget child, required String tooltip}) => Tooltip(
        message: tooltip,
        child: Container(
          height: 38,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: Studio.ink(0x14), borderRadius: BorderRadius.circular(19)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            child,
            const SizedBox(width: 4),
            Icon(Icons.expand_more_rounded, size: 18, color: Studio.textDim),
          ]),
        ),
      );

  Widget _sep() => Container(width: 1, height: 26, margin: const EdgeInsets.symmetric(horizontal: 8), color: Studio.line);

  Future<void> _salva(BuildContext context) async {
    final m = ctrl.machine;
    final name = await askText(context,
        title: 'Salva le impostazioni', initial: m.presetName.isEmpty ? '${m.kind.label} mio' : m.presetName);
    if (name == null || name.trim().isEmpty) return;
    ctrl.saveMachinePreset(name.trim());
    if (context.mounted) showMessage(context, 'Impostazioni salvate: «${name.trim()}»');
  }

  Future<void> _elimina(BuildContext context) async {
    final saved = ctrl.savedMachinePresets();
    if (saved.isEmpty) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final list = ctrl.savedMachinePresets();
          return AlertDialog(
            title: const Text('Impostazioni salvate'),
            content: SizedBox(
              width: 340,
              child: list.isEmpty
                  ? Text('Non ci sono impostazioni salvate.', style: Studio.body)
                  : ListView(shrinkWrap: true, children: [
                      for (final p in list)
                        ListTile(
                          dense: true,
                          title: Text(p.name, style: Studio.body),
                          trailing: IconButton(
                            tooltip: 'Elimina',
                            icon: const Icon(Icons.delete_outline_rounded),
                            onPressed: () {
                              ctrl.deleteMachinePreset(p.name);
                              setState(() {});
                            },
                          ),
                        ),
                    ]),
            ),
            actions: [TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Chiudi'))],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final m = ctrl.machine;
    final saved = ctrl.savedMachinePresets();
    final u0 = math.min(ctrl.doc.width, ctrl.doc.height) * 0.44 / 120;
    final problem = m.problem;
    final pant = m is Pantografo;
    final items = <PopupMenuEntry<Object>>[
      PopupMenuItem<Object>(enabled: false, height: 30, child: Text('MODELLI', style: Studio.label)),
      for (final p in m.presets)
        PopupMenuItem<Object>(
          value: p,
          height: 38,
          child: Row(children: [
            Icon(p.name == m.presetName ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 16, color: p.name == m.presetName ? Studio.accent : Studio.textFaint),
            const SizedBox(width: 10),
            Text(p.name, style: Studio.body),
          ]),
        ),
      if (saved.isNotEmpty) ...[
        const PopupMenuDivider(),
        PopupMenuItem<Object>(enabled: false, height: 30, child: Text('SALVATE', style: Studio.label)),
        for (final p in saved)
          PopupMenuItem<Object>(
            value: p,
            height: 38,
            child: Row(children: [
              Icon(p.name == m.presetName ? Icons.radio_button_checked : Icons.radio_button_off,
                  size: 16, color: p.name == m.presetName ? Studio.accent : Studio.textFaint),
              const SizedBox(width: 10),
              Text(p.name, style: Studio.body),
            ]),
          ),
      ],
      const PopupMenuDivider(),
      PopupMenuItem<Object>(
        value: 'salva',
        height: 40,
        child: Row(children: [
          Icon(Icons.bookmark_add_outlined, size: 18, color: Studio.accent),
          const SizedBox(width: 10),
          Text('Salva le impostazioni attuali…', style: Studio.body),
        ]),
      ),
      if (saved.isNotEmpty)
        PopupMenuItem<Object>(
          value: 'elimina',
          height: 40,
          child: Row(children: [
            Icon(Icons.delete_outline_rounded, size: 18, color: Studio.textDim),
            const SizedBox(width: 10),
            Text('Gestisci le impostazioni salvate…', style: Studio.body),
          ]),
        ),
    ];

    return StudioPanel(
      radius: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: 'Cambia macchina',
              child: InkResponse(
                radius: 20,
                onTap: () => showMachinePicker(context, ctrl),
                child: MachinePreview(kind: m.kind, size: 30, color: Colors.white),
              ),
            ),
            const SizedBox(width: 8),
            PopupMenuButton<Object>(
              tooltip: '',
              position: PopupMenuPosition.over,
              itemBuilder: (_) => items,
              onSelected: (v) {
                if (v is MachinePreset) {
                  ctrl.applyMachinePreset(v);
                } else if (v == 'salva') {
                  _salva(context);
                } else if (v == 'elimina') {
                  _elimina(context);
                }
              },
              child: _chip(
                tooltip: '${m.kind.label}: modelli e impostazioni salvate',
                child: Text(m.presetName.isEmpty ? '${m.kind.label} · personalizzato' : '${m.kind.label} · ${m.presetName}',
                    style: Studio.body),
              ),
            ),
            const SizedBox(width: 6),
            StudioIconButton(
              icon: Icons.tune_rounded,
              tooltip: ctrl.machinePanelOpen ? 'Chiudi le regolazioni' : 'Regolazioni della macchina',
              size: 36,
              active: ctrl.machinePanelOpen,
              onPressed: ctrl.toggleMachinePanel,
            ),
            if (m.touchModes.length > 1) ...[
              const SizedBox(width: 6),
              PopupMenuButton<int>(
                tooltip: '',
                position: PopupMenuPosition.over,
                itemBuilder: (_) => [
                  for (var i = 0; i < m.touchModes.length; i++)
                    PopupMenuItem<int>(
                      value: i,
                      height: 38,
                      child: Row(children: [
                        Icon(i == m.touchMode ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 16, color: i == m.touchMode ? Studio.accent : Studio.textFaint),
                        const SizedBox(width: 10),
                        Text(m.touchModes[i], style: Studio.body),
                      ]),
                    ),
                ],
                onSelected: ctrl.setMachineTouchMode,
                child: _chip(
                  tooltip: 'Cosa fa il dito sul foglio',
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.touch_app_rounded, size: 17, color: m.touchMode > 0 ? Studio.accent : Studio.textDim),
                    const SizedBox(width: 6),
                    Text(m.touchModes[m.touchMode.clamp(0, m.touchModes.length - 1)], style: Studio.body),
                  ]),
                ),
              ),
            ],
            _sep(),
            Icon(Icons.photo_size_select_small_rounded, size: 18, color: Studio.textDim),
            SizedBox(
              width: 110,
              child: Tooltip(
                message: 'Grandezza',
                child: Slider(
                  value: (m.unit / u0).clamp(0.2, 3.0).toDouble(),
                  min: 0.2,
                  max: 3,
                  onChanged: (v) {
                    m.unit = u0 * v;
                    m.changed();
                    ctrl.machineChanged();
                  },
                ),
              ),
            ),
            Icon(Icons.rotate_right_rounded, size: 18, color: Studio.textDim),
            SizedBox(
              width: 96,
              child: Tooltip(
                message: 'Rotazione della macchina',
                child: Slider(
                  value: m.rotation.clamp(0.0, math.pi * 2).toDouble(),
                  min: 0,
                  max: math.pi * 2,
                  onChanged: (v) {
                    m.rotation = v;
                    ctrl.machineChanged();
                  },
                ),
              ),
            ),
            _sep(),
            if (m.painter || m.directInput)
              StudioIconButton(
                icon: m.painter ? Icons.delete_sweep_rounded : Icons.center_focus_weak_rounded,
                tooltip: m.painter
                    ? (m.kind == MachineKind.centrifuga ? 'Pulisci il disco' : 'Svuota la vasca')
                    : 'Riporta la punta al centro',
                size: 36,
                onPressed: ctrl.machineRestart,
              ),
            if (!pant && !m.painter && !m.directInput) ...[
              StudioIconButton(
                icon: Icons.first_page_rounded,
                tooltip: 'Torna all\'inizio (senza disegnare)',
                size: 36,
                onPressed: ctrl.machineRestart,
              ),
              StudioIconButton(
                icon: Icons.chevron_left_rounded,
                tooltip: 'Indietro (senza disegnare)',
                size: 36,
                onPressed: () => ctrl.machineSkip(-1),
              ),
              StudioIconButton(
                icon: Icons.chevron_right_rounded,
                tooltip: 'Avanti (senza disegnare)',
                size: 36,
                onPressed: () => ctrl.machineSkip(1),
              ),
            ],
            Tooltip(
              message: ctrl.machineLocked
                  ? 'Ferma sul foglio: ${m.kind.gesture}. Toccare per poterla spostare'
                  : 'Si sposta: trascinare per spostare la macchina sul foglio. Toccare per fermarla',
              child: GestureDetector(
                onTap: ctrl.toggleMachineLock,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: ctrl.machineLocked ? Studio.ink(0x14) : Studio.accentSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(ctrl.machineLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                        size: 17, color: ctrl.machineLocked ? Studio.text : Studio.accent),
                    const SizedBox(width: 6),
                    Text(ctrl.machineLocked ? 'Ferma' : 'Si sposta',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ctrl.machineLocked ? Studio.text : Studio.accent)),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 4),
            StudioIconButton(
              icon: Icons.center_focus_strong_rounded,
              tooltip: 'Al centro del foglio',
              size: 36,
              onPressed: ctrl.machineCenterOnPage,
            ),
            StudioIconButton(
              icon: ctrl.machineGuideVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
              tooltip: ctrl.machineGuideVisible ? 'Nascondi la macchina' : 'Mostra la macchina',
              size: 36,
              onPressed: () {
                ctrl.machineGuideVisible = !ctrl.machineGuideVisible;
                ctrl.machineChanged();
              },
            ),
            _sep(),
            if (m.autoDraw || pant)
            StudioIconButton(
              icon: Icons.bolt_rounded,
              tooltip: pant ? 'Ricopia in scala all\'istante' : 'Figura completa all\'istante',
              size: 36,
              onPressed: ctrl.machineAnimating || problem != null || (pant && ctrl.tracciati.isEmpty)
                  ? null
                  : () => ctrl.machineDrawAll(instant: true),
            ),
            const SizedBox(width: 4),
            if (m.painter)
              Tooltip(
                message: 'Il colore passa sul foglio, come quando si appoggia la carta',
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Studio.accent,
                    foregroundColor: const Color(0xFF2A1200),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    minimumSize: const Size(0, 38),
                  ),
                  onPressed: ctrl.machineApplyPaint,
                  icon: const Icon(Icons.check_rounded, size: 20),
                  label: const Text('Applica al foglio'),
                ),
              ),
            if (m.autoDraw || pant)
            Tooltip(
              message: pant
                  ? (ctrl.tracciati.isEmpty
                      ? 'Disegna qualcosa a mano libera: il pantografo lo ricopierà in scala'
                      : 'Ricopia in scala i tratti disegnati in questa sessione')
                  : 'Disegna la figura completa',
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Studio.accent,
                  foregroundColor: const Color(0xFF2A1200),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  minimumSize: const Size(0, 38),
                ),
                onPressed: ctrl.machineAnimating
                    ? ctrl.stopMachineAnim
                    : (problem != null || (pant && ctrl.tracciati.isEmpty) ? null : () => ctrl.machineDrawAll()),
                icon: Icon(ctrl.machineAnimating ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
                label: Text(ctrl.machineAnimating ? 'Ferma' : (pant ? 'Ricopia' : 'Disegna')),
              ),
            ),
            const SizedBox(width: 6),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text(problem ?? m.info(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: problem != null ? const Color(0xFFE5533D) : Studio.textFaint, fontSize: 12)),
            ),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pannello delle regolazioni

class MachinePanel extends StatelessWidget {
  final EditorController ctrl;
  final double maxHeight;
  const MachinePanel({super.key, required this.ctrl, this.maxHeight = 460});

  @override
  Widget build(BuildContext context) {
    final m = ctrl.machine;
    final children = <Widget>[];
    if (m.panelActions.isNotEmpty) {
      children.add(Padding(
              padding: const EdgeInsets.only(top: 6, right: 6),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final a in m.panelActions)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                        foregroundColor: Studio.accent,
                        side: BorderSide(color: Studio.ink(0x33)),
                        minimumSize: const Size(0, 34),
                        padding: const EdgeInsets.symmetric(horizontal: 12)),
                    onPressed: () => ctrl.machineAction(a),
                    icon: Icon(_actionIcon(a.icon), size: 18),
                    label: Text(a.label),
                  ),
              ]),
            ));
    }
    String? group;
    for (final p in m.params) {
      final vis = p.visible;
      if (vis != null && !vis(m.v)) continue;
      if (p.group != group) {
        group = p.group;
        final acts = m.groupActions(group);
        children.add(Padding(
          padding: EdgeInsets.fromLTRB(2, acts.isEmpty ? 12 : 6, 2, acts.isEmpty ? 2 : 0),
          child: Row(children: [
            Expanded(child: Text(group.toUpperCase(), style: Studio.label)),
            for (final a in acts)
              StudioIconButton(icon: _actionIcon(a.icon), tooltip: a.label, size: 30, onPressed: () => ctrl.machineAction(a)),
          ]),
        ));
      }
      children.add(_ParamRow(ctrl: ctrl, p: p));
    }
    return StudioPanel(
      radius: 20,
      padding: const EdgeInsets.fromLTRB(14, 8, 8, 10),
      child: SizedBox(
        width: 330,
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            MachinePreview(kind: m.kind, size: 22),
            const SizedBox(width: 8),
            Expanded(child: Text('Regolazioni · ${m.kind.label}', style: Studio.title)),
            StudioIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi', size: 32, onPressed: ctrl.toggleMachinePanel),
          ]),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxHeight),
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(right: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
            ),
          ),
        ]),
      ),
    );
  }
}

IconData _actionIcon(String k) => switch (k) {
      'aggiungi' => Icons.add_circle_outline_rounded,
      'dado' => Icons.casino_outlined,
      'su' => Icons.arrow_upward_rounded,
      'giu' => Icons.arrow_downward_rounded,
      'elimina' => Icons.delete_outline_rounded,
      _ => Icons.circle_outlined,
    };

class _ParamRow extends StatelessWidget {
  final EditorController ctrl;
  final MachineParam p;
  const _ParamRow({required this.ctrl, required this.p});

  @override
  Widget build(BuildContext context) {
    final m = ctrl.machine;
    final value = m.g(p.key);
    if (p.isChoice) {
      final opts = p.options!;
      final labels = p.optionLabels!;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(p.label, style: Studio.body)),
          PopupMenuButton<double>(
            tooltip: '',
            position: PopupMenuPosition.under,
            itemBuilder: (_) => [
              for (var i = 0; i < opts.length; i++)
                PopupMenuItem<double>(
                  value: opts[i],
                  height: 34,
                  child: Text(labels[i],
                      style: TextStyle(
                          color: (opts[i] - value).abs() < 1e-9 ? Studio.accent : Studio.text,
                          fontWeight: (opts[i] - value).abs() < 1e-9 ? FontWeight.w700 : FontWeight.w500)),
                ),
            ],
            onSelected: (v) => ctrl.setMachineParam(p.key, v),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(color: Studio.ink(0x14), borderRadius: BorderRadius.circular(16)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(p.format(value), style: Studio.body),
                Icon(Icons.expand_more_rounded, size: 16, color: Studio.textDim),
              ]),
            ),
          ),
        ]),
      );
    }
    final divisions = p.step > 0 ? ((p.max - p.min) / p.step).round() : null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(p.label, style: Studio.body)),
          if (p.step > 0)
            InkResponse(
              radius: 14,
              onTap: () => ctrl.setMachineParam(p.key, value - p.step),
              child: Icon(Icons.remove_rounded, size: 16, color: Studio.textDim),
            ),
          SizedBox(
            width: 74,
            child: Text(p.format(value),
                textAlign: TextAlign.center, style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
          ),
          if (p.step > 0)
            InkResponse(
              radius: 14,
              onTap: () => ctrl.setMachineParam(p.key, value + p.step),
              child: Icon(Icons.add_rounded, size: 16, color: Studio.textDim),
            ),
        ]),
        SizedBox(
          height: 30,
          child: Slider(
            value: value.clamp(p.min, p.max).toDouble(),
            min: p.min,
            max: p.max,
            divisions: divisions != null && divisions <= 2000 ? divisions : null,
            onChanged: (v) => ctrl.setMachineParam(p.key, v),
          ),
        ),
      ]),
    );
  }
}


/// Suggerimento della prima volta: una mano animata mostra il gesto della macchina.
class MachineHint extends StatefulWidget {
  final EditorController ctrl;
  const MachineHint({super.key, required this.ctrl});

  @override
  State<MachineHint> createState() => _MachineHintState();
}

class _MachineHintState extends State<MachineHint> with SingleTickerProviderStateMixin {
  // il gesto si ripete qualche volta, poi la mano si ferma
  int _giri = 0;
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed && ++_giri < 4 && mounted) _a.forward(from: 0);
    })
    ..forward();
  int _tocchi = -1;
  MachineKind? _kind;

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  void _visto() {
    final st = widget.ctrl.app.settings;
    st.suggerimentiVisti.add('macchina_${widget.ctrl.machineKind.name}');
    st.save();
    if (mounted) setState(() {});
  }

  static String _testo(MachineKind k) => switch (k) {
        MachineKind.armonografo =>
          'Tirare il peso di un pendolo e lasciarlo andare. Poi toccare il pennino verde: i pendoli oscillano e disegnano da soli.',
        MachineKind.dischi || MachineKind.rosetta || MachineKind.ellissografo =>
          'Afferrare il pomello della manovella e girarlo: tutto si muove con la mano. Con uno slancio continua a girare per un po\'. I cerchi arancioni si spostano per regolare la macchina.',
        MachineKind.pantografo =>
          'Ricalcare con il cursore blu: la penna rossa copia in scala. Spostando i cerchi arancioni si cambiano la scala e la lunghezza dei bracci.',
        _ => 'Trascinare in cerchio sul foglio: ${k.gesture}.',
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ctrl,
      builder: (context, _) {
        final c = widget.ctrl;
        final k = c.machineKind;
        if (_kind != k) {
          _kind = k;
          _tocchi = c.machineTouches;
        }
        final visto = c.app.settings.suggerimentiVisti.contains('macchina_${k.name}');
        if (visto || k.family == MachineFamily.tecniche) return const SizedBox.shrink();
        if (c.machineTouches > _tocchi + 2) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _visto());
        }
        final tira = k == MachineKind.armonografo;
        return Container(
          constraints: const BoxConstraints(maxWidth: 460),
          padding: const EdgeInsets.fromLTRB(10, 10, 6, 10),
          decoration: BoxDecoration(
            color: Studio.panelSolid,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Studio.ink(0x22)),
            boxShadow: [BoxShadow(color: Studio.palette.shadow, blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            SizedBox(
              width: 64,
              height: 64,
              child: AnimatedBuilder(
                animation: _a,
                builder: (context, _) => CustomPaint(painter: _ManoPainter(_a.value, tira, Studio.accent)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(_testo(k), style: TextStyle(color: Studio.text, fontSize: 13.5, height: 1.35))),
            IconButton(
              tooltip: 'Ho capito',
              icon: Icon(Icons.close_rounded, size: 18, color: Studio.textDim),
              onPressed: _visto,
            ),
          ]),
        );
      },
    );
  }
}

/// Mano stilizzata: gira una manovella, oppure tira un peso e lo lascia.
class _ManoPainter extends CustomPainter {
  final double v;
  final bool tira;
  final Color accent;
  _ManoPainter(this.v, this.tira, this.accent);

  @override
  void paint(Canvas c, Size size) {
    final ct = Offset(size.width / 2, size.height / 2);
    final linea = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = accent.withValues(alpha: 0.45);
    Offset dito;
    if (!tira) {
      final r = size.width * 0.3;
      c.drawCircle(ct, r, linea);
      c.drawCircle(ct, 3, Paint()..color = const Color(0xFF5A4410));
      final a = v * 2 * math.pi - math.pi / 2;
      dito = ct + Offset(math.cos(a), math.sin(a)) * r;
      c.drawLine(ct, dito, Paint()
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF8A6A2A));
      c.drawCircle(dito, 6, Paint()..color = const Color(0xFFD9A54C));
      // freccia del verso
      final fa = a + 0.9;
      final fp = ct + Offset(math.cos(fa), math.sin(fa)) * r;
      c.drawCircle(fp, 2.4, Paint()..color = accent);
    } else {
      // il peso si tira a sinistra, poi oscilla smorzandosi
      final riposo = ct + const Offset(4, 4);
      double x;
      if (v < 0.35) {
        x = -18 * (v / 0.35);
      } else {
        final tt = (v - 0.35) / 0.65;
        x = -18 * math.exp(-2.2 * tt) * math.cos(tt * 4 * math.pi);
      }
      final peso = riposo + Offset(x, 0);
      c.drawLine(Offset(riposo.dx, 6), peso, linea);
      c.drawCircle(peso, 7, Paint()..color = const Color(0xFFB8913A));
      dito = v < 0.38 ? peso : peso + const Offset(-10, 16);
      if (v >= 0.38) {
        c.drawCircle(Offset(size.width - 10, size.height - 10), 7,
            Paint()..color = const Color(0x552E7D32));
      }
    }
    // la mano (un dito) sopra il pomello
    final mano = Path()
      ..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: dito + const Offset(5, 10), width: 11, height: 18),
          const Radius.circular(5.5)));
    c.drawPath(mano.shift(const Offset(1, 2)), Paint()..color = const Color(0x33000000));
    c.drawPath(mano, Paint()..color = const Color(0xFFFFFFFF));
    c.drawPath(
        mano,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = const Color(0xFF555555));
  }

  @override
  bool shouldRepaint(covariant _ManoPainter old) => old.v != v || old.tira != tira;
}
