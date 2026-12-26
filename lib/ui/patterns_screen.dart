import 'package:flutter/material.dart';

import '../app_services.dart';
import '../engine/patterns.dart';
import 'dialogs.dart';
import 'theme.dart';
import 'tool_panels.dart';

/// Galleria dei motivi: si sfogliano per famiglia, nel colore scelto,
/// e si sceglie quello da usare con secchiello e pennelli.
class PatternsScreen extends StatefulWidget {
  final AppServices app;
  const PatternsScreen({super.key, required this.app});

  @override
  State<PatternsScreen> createState() => _PatternsScreenState();
}

class _PatternsScreenState extends State<PatternsScreen> {
  late Color color = Color(widget.app.settings.lastColor);

  static const _quick = [
    Color(0xFFC8102E), Color(0xFFE65100), Color(0xFFF2C12E), Color(0xFF2E7D32),
    Color(0xFF1E88E5), Color(0xFF1E3A8A), Color(0xFF8E24AA), Color(0xFFF48FB1),
    Color(0xFF6D4C41), Color(0xFF9E9E8E), Color(0xFF212121), Color(0xFFF2E6C9),
  ];

  /// Rinomina, sposta o elimina un motivo creato da una foto.
  Future<void> _gestisci(PatternDef d) async {
    final lib = PatternLibrary.instance;
    final i = lib.custom.indexWhere((e) => e.id == d.id);
    final scelta = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Studio.panelSolid,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text(d.name, style: TextStyle(color: Studio.text, fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          ListTile(
              leading: const Icon(Icons.drive_file_rename_outline_rounded),
              title: const Text('Rinomina'),
              onTap: () => Navigator.pop(c, 'rinomina')),
          if (i > 0)
            ListTile(
                leading: const Icon(Icons.arrow_back_rounded),
                title: const Text('Sposta prima'),
                onTap: () => Navigator.pop(c, 'prima')),
          if (i >= 0 && i < lib.custom.length - 1)
            ListTile(
                leading: const Icon(Icons.arrow_forward_rounded),
                title: const Text('Sposta dopo'),
                onTap: () => Navigator.pop(c, 'dopo')),
          ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Elimina'),
              onTap: () => Navigator.pop(c, 'elimina')),
        ]),
      ),
    );
    if (!mounted || scelta == null) return;
    switch (scelta) {
      case 'rinomina':
        final n = await askText(context, title: 'Rinomina il motivo', initial: d.name);
        if (n != null && n.trim().isNotEmpty) await lib.rename(d.id, n);
      case 'prima':
        await lib.sposta(d.id, -1);
      case 'dopo':
        await lib.sposta(d.id, 1);
      case 'elimina':
        if (!await confirm(context, 'Eliminare il motivo?', '«${d.name}» verrà tolto dai motivi da foto.', ok: 'Elimina')) {
          return;
        }
        await lib.remove(d.id);
        final st = widget.app.settings;
        if (st.patternId == d.id) {
          st.patternId = 'pois';
          st.save();
        }
    }
    if (mounted) setState(() {});
  }

  /// Sezioni della galleria: una per famiglia, oppure tutti insieme (null) e poi i motivi da foto.
  List<(PatternFamily?, List<PatternDef>)> _gruppi(PatternLibrary lib) {
    if (widget.app.settings.motiviRaggruppati) {
      return [
        for (final f in PatternFamily.values)
          if (f == PatternFamily.personali || lib.all.any((d) => d.family == f))
            (f, lib.all.where((d) => d.family == f).toList()),
      ];
    }
    return [
      (null, lib.all.where((d) => d.family != PatternFamily.personali).toList()),
      (PatternFamily.personali, lib.custom.toList()),
    ];
  }

  Future<void> _aggiungi() async {
    final fatti = await motiviDaFoto(context);
    if (fatti.isEmpty || !mounted) return;
    if (fatti.length == 1) {
      final d = fatti.first;
      final n = await askText(context, title: 'Nome del nuovo motivo', initial: d.name);
      if (n != null && n.trim().isNotEmpty && n.trim() != d.name) await PatternLibrary.instance.rename(d.id, n);
    } else {
      showMessage(context, '${fatti.length} motivi aggiunti. Tenere premuto un motivo per dargli un nome.');
    }
    if (mounted) setState(() {});
  }

  void _open(PatternDef d) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Studio.panelSolid,
        title: Text(d.name),
        content: SizedBox(
          width: 420,
          height: 420,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CustomPaint(painter: _BigPatternPainter(d.id, color, widget.app.settings.motiviOriginali)),
          ),
        ),
        actions: [
          if (d.file != null)
            TextButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                _gestisci(d);
              },
              icon: const Icon(Icons.more_horiz_rounded),
              label: const Text('Rinomina, sposta, elimina'),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi')),
          FilledButton.icon(
            onPressed: () {
              final st = widget.app.settings;
              st.patternId = d.id;
              st.lastColor = color.toARGB32();
              st.save();
              Navigator.pop(ctx);
              showMessage(context, '«${d.name}» è il motivo attivo: nel secchiello scegli «Motivo».');
              setState(() {});
            },
            icon: const Icon(Icons.format_color_fill_rounded),
            label: const Text('Usa questo motivo'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lib = PatternLibrary.instance;
    final active = widget.app.settings.patternId;
    return Scaffold(
      backgroundColor: Studio.bgDeep,
      body: SafeArea(
        child: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 24, 4),
              child: Row(children: [
                StudioIconButton(
                  icon: Icons.arrow_back_ios_new_rounded,
                  tooltip: 'Indietro',
                  onPressed: () => Navigator.pop(context),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Motivi', style: Studio.titolo(26)),
                    Text('${lib.all.length} fantasie per secchiello e pennelli',
                        style: TextStyle(color: Studio.textDim, fontSize: 13.5)),
                  ]),
                ),
                FilledButton.tonalIcon(
                  onPressed: _aggiungi,
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Aggiungi da una foto'),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 10, 28, 4),
              child: Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final (orig, nome) in [(true, 'Colori originali'), (false, 'Adattati al colore')])
                  ChoiceChip(
                    label: Text(nome),
                    selected: widget.app.settings.motiviOriginali == orig,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      widget.app.settings.motiviOriginali = orig;
                      PatternLibrary.instance.originali = orig;
                      widget.app.settings.save();
                    }),
                  ),
                FilterChip(
                  label: const Text('Raggruppa'),
                  selected: widget.app.settings.motiviRaggruppati,
                  onSelected: (v) => setState(() {
                    widget.app.settings.motiviRaggruppati = v;
                    widget.app.settings.save();
                  }),
                ),
                if (!widget.app.settings.motiviOriginali) Text('COLORE', style: Studio.label),
                if (!widget.app.settings.motiviOriginali)
                for (final c in _quick)
                  GestureDetector(
                    onTap: () => setState(() => color = c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(color: c == color ? Colors.white : Studio.ink(0x33), width: c == color ? 3 : 1),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
          for (final (fam, elenco) in _gruppi(lib)) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 22, 28, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(fam?.label ?? 'Tutti i motivi',
                      style: TextStyle(color: Studio.text, fontSize: 17, fontWeight: FontWeight.w700)),
                  if (fam == PatternFamily.personali)
                    Text('Tenere premuto un motivo per rinominarlo, spostarlo o eliminarlo.',
                        style: TextStyle(color: Studio.textDim, fontSize: 12.5)),
                ]),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 150,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.82,
                ),
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) {
                    if (i == elenco.length) {
                      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(child: RiquadroAggiungi(onTap: _aggiungi)),
                        const SizedBox(height: 6),
                        Text('Aggiungi', style: TextStyle(color: Studio.textDim, fontSize: 12)),
                      ]);
                    }
                    final d = elenco[i];
                    final on = d.id == active;
                    return GestureDetector(
                      onTap: () => _open(d),
                      onLongPress: d.file != null ? () => _gestisci(d) : null,
                      onSecondaryTap: d.file != null ? () => _gestisci(d) : null,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: on ? Studio.accent : Studio.line, width: on ? 2.5 : 1),
                              boxShadow: [BoxShadow(color: Studio.palette.shadow, blurRadius: 8, offset: const Offset(0, 3))],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: CustomPaint(
                                painter: PatternSwatchPainter(
                                    d.id, color, PatternSecond.auto, 0, widget.app.settings.motiviOriginali)),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(d.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Studio.textDim, fontSize: 12)),
                      ]),
                    );
                  },
                  childCount: elenco.length + (fam == PatternFamily.personali ? 1 : 0),
                ),
              ),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ]),
      ),
    );
  }
}

class _BigPatternPainter extends CustomPainter {
  final String id;
  final Color color;
  final bool originale;
  _BigPatternPainter(this.id, this.color, this.originale);

  @override
  void paint(Canvas canvas, Size size) {
    final lib = PatternLibrary.instance;
    final d = lib.def(id);
    canvas.drawRect(Offset.zero & size, Paint()..color = Studio.paper);
    if (d == null) return;
    // circa due ripetizioni e mezza in larghezza
    final p = lib.paint(PatternSpec(id, scale: size.width / 2.5 / d.size, originale: originale), color);
    if (p != null) canvas.drawRect(Offset.zero & size, p);
  }

  @override
  bool shouldRepaint(covariant _BigPatternPainter old) => old.id != id || old.color != color || old.originale != originale;
}
