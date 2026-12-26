import 'dart:io';
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../engine/brushes.dart';
import '../engine/named_colors.dart';
import '../engine/patterns.dart';
import '../engine/spiro.dart';
import '../engine/stroke.dart';
import '../engine/textures.dart';
import '../engine/util.dart';
import 'color_picker.dart';
import 'dialogs.dart';
import 'spiro_custom.dart';
import 'editor_controller.dart';
import 'theme.dart';
import 'tool_glyphs.dart';

ToolGlyph glyphFor(BrushCategory c) => switch (c) {
      BrushCategory.pencils => ToolGlyph.pencil,
      BrushCategory.pens => ToolGlyph.pen,
      BrushCategory.markers => ToolGlyph.marker,
      BrushCategory.brushes => ToolGlyph.brush,
      BrushCategory.effects => ToolGlyph.spray,
      BrushCategory.erasers => ToolGlyph.eraser,
    };

// ---------------------------------------------------------------------------
// Dock degli strumenti

class ToolDock extends StatelessWidget {
  final EditorController ctrl;
  final bool vertical;
  final void Function(BrushCategory cat) onCategory;
  final VoidCallback onFill;
  final VoidCallback onPicker;
  final VoidCallback onSpiro;
  final VoidCallback onMachine;
  final VoidCallback onSelect;

  const ToolDock({
    super.key,
    required this.ctrl,
    required this.vertical,
    required this.onCategory,
    required this.onFill,
    required this.onPicker,
    required this.onSpiro,
    required this.onMachine,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[
      for (final cat in BrushCategory.values)
        _DockTool(
          glyph: glyphFor(cat),
          color: cat == BrushCategory.erasers ? const Color(0xFFF3F1EC) : ctrl.color,
          tooltip: '${cat.label} · ${(ctrl.lastOfCategory[cat] ?? brushesOf(cat).first).name}',
          selected: ctrl.tool == EditorTool.brush && ctrl.brush.category == cat,
          vertical: vertical,
          onTap: () => onCategory(cat),
        ),
      _divider(),
      _DockTool(
        glyph: ToolGlyph.bucket,
        color: ctrl.color,
        tooltip: 'Secchiello',
        selected: ctrl.tool == EditorTool.fill,
        vertical: vertical,
        onTap: onFill,
      ),
      _DockTool(
        glyph: ToolGlyph.picker,
        color: ctrl.color,
        tooltip: 'Contagocce',
        selected: ctrl.tool == EditorTool.picker,
        vertical: vertical,
        onTap: onPicker,
      ),
      _DockTool(
        glyph: ToolGlyph.spiro,
        color: ctrl.color,
        tooltip: 'Spirografo',
        selected: ctrl.tool == EditorTool.spiro,
        vertical: vertical,
        onTap: onSpiro,
      ),
      _DockTool(
        glyph: ToolGlyph.machine,
        color: ctrl.color,
        tooltip: 'Macchine da disegno',
        selected: ctrl.tool == EditorTool.machine,
        vertical: vertical,
        onTap: onMachine,
      ),
      _DockTool(
        glyph: ToolGlyph.select,
        color: ctrl.color,
        tooltip: 'Selezione e trasforma',
        selected: ctrl.tool == EditorTool.select,
        vertical: vertical,
        onTap: onSelect,
      ),
    ];
    if (vertical) {
      return StudioPanel(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        radius: 22,
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: items)),
      );
    }
    return StudioPanel(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      radius: 22,
      child: SizedBox(
        height: 60,
        child: ListView(scrollDirection: Axis.horizontal, children: items),
      ),
    );
  }

  Widget _divider() => vertical
      ? Container(width: 34, height: 1, margin: const EdgeInsets.symmetric(vertical: 6), color: Studio.line)
      : Container(width: 1, height: 34, margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 13), color: Studio.line);
}

class _DockTool extends StatelessWidget {
  final ToolGlyph glyph;
  final Color color;
  final String tooltip;
  final bool selected;
  final bool vertical;
  final VoidCallback onTap;
  const _DockTool({
    required this.glyph,
    required this.color,
    required this.tooltip,
    required this.selected,
    required this.vertical,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final shift = selected ? (vertical ? const Offset(5, 0) : const Offset(0, -4)) : Offset.zero;
    return Tooltip(
      message: tooltip,
      preferBelow: false,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 58,
          height: 56,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: selected ? Studio.accentSoft : Colors.transparent,
            border: Border.all(color: selected ? Studio.accent.withAlpha(140) : Colors.transparent),
          ),
          child: AnimatedSlide(
            duration: const Duration(milliseconds: 180),
            offset: Offset(shift.dx / 58, shift.dy / 56),
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: CustomPaint(painter: ToolGlyphPainter(glyph, color, selected: selected)),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scelta dello strumento con anteprima del tratto su carta

class BrushPopover extends StatelessWidget {
  final EditorController ctrl;
  final BrushCategory category;
  final VoidCallback onClose;
  final double maxWidth;
  const BrushPopover({
    super.key,
    required this.ctrl,
    required this.category,
    required this.onClose,
    this.maxWidth = 700,
  });

  @override
  Widget build(BuildContext context) {
    final list = brushesOf(category);
    final grid = LayoutBuilder(builder: (context, cons) {
      final cols = cons.maxWidth > 300 ? 2 : 1;
      final w = (cons.maxWidth - (cols - 1) * 8) / cols;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final b in list)
            SizedBox(
              width: w,
              child: _BrushTile(
                preset: b,
                ctrl: ctrl,
                selected: ctrl.brush.id == b.id && ctrl.tool != EditorTool.fill,
                onTap: () => ctrl.selectBrush(b),
                onLongPress: b.custom ? () => gestisciPennello(context, ctrl, b) : null,
              ),
            ),
        ],
      );
    });
    final wide = maxWidth >= 640;
    final header = Row(
      children: [
        SizedBox(width: 30, height: 30, child: CustomPaint(painter: ToolGlyphPainter(glyphFor(category), ctrl.color))),
        const SizedBox(width: 8),
        Expanded(child: Text(category.label, style: Studio.title)),
        StudioIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi', size: 32, onPressed: onClose),
      ],
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 600),
      child: StudioPanel(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            header,
            const SizedBox(height: 8),
            Flexible(
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: SingleChildScrollView(child: grid)),
                        Container(width: 1, margin: const EdgeInsets.symmetric(horizontal: 12), color: Studio.line),
                        SizedBox(width: 240, child: SingleChildScrollView(child: BrushSettingsPanel(ctrl: ctrl))),
                      ],
                    )
                  : SingleChildScrollView(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        grid,
                        const SizedBox(height: 14),
                        BrushSettingsPanel(ctrl: ctrl),
                      ]),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Regolazioni dello strumento attivo.
class BrushSettingsPanel extends StatelessWidget {
  final EditorController ctrl;
  const BrushSettingsPanel({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final b = ctrl.effectiveBrush;
    final base = ctrl.brush;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('REGOLAZIONI', style: Studio.label.copyWith(color: Studio.accent)),
        const SizedBox(height: 2),
        Text(base.name, style: Studio.body),
        const SizedBox(height: 8),
        SizedBox(
          height: 46,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: CustomPaint(
              size: const Size(double.infinity, 46),
              painter: BrushPreviewPainter(
                preset: b,
                color: ctrl.color,
                textures: ctrl.app.textures,
                paper: true,
                sizeOverride: math.min(ctrl.size, 18.0),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        MiniSlider(
          label: 'Dimensione',
          value: sizeToSlider(ctrl.size, b.minSize, b.maxSize),
          min: 0,
          max: 1,
          display: formatSize(ctrl.size),
          onChanged: (t) => ctrl.size = sliderToSize(t, b.minSize, b.maxSize),
        ),
        MiniSlider(
          label: 'Opacità',
          value: ctrl.opacity,
          min: 0.02,
          max: 1,
          display: '${(ctrl.opacity * 100).round()}%',
          onChanged: (v) => ctrl.opacity = v,
        ),
        MiniSlider(
          label: 'Pressione → spessore',
          value: b.pressureSize,
          min: 0,
          max: 1,
          display: '${(b.pressureSize * 100).round()}%',
          onChanged: (v) => ctrl.setTweak('pressure', v),
        ),
        if (b.pressureSize > 0)
          MiniSlider(
            label: 'Risposta alla pressione',
            value: b.pressureCurve,
            min: 0.35,
            max: 3,
            display: b.pressureCurve < 0.8
                ? 'leggera'
                : b.pressureCurve > 1.3
                    ? 'decisa'
                    : 'normale',
            onChanged: (v) => ctrl.setTweak('curve', v),
          ),
        if (b.hasAngle)
          MiniSlider(
            label: 'Angolo della punta',
            value: b.angle,
            min: 0,
            max: 180,
            display: '${b.angle.round()}°',
            onChanged: (v) => ctrl.setTweak('angle', v),
          ),
        MiniSlider(
          label: 'Stabilizzatore',
          value: ctrl.app.settings.smoothing,
          min: 0,
          max: 0.85,
          display: '${(ctrl.app.settings.smoothing / 0.85 * 100).round()}%',
          onChanged: (v) {
            ctrl.app.settings.smoothing = v;
            ctrl.saveSettings();
          },
        ),
        const SizedBox(height: 6),
        Text('FORMA DELLA PUNTA', style: Studio.label),
        const SizedBox(height: 6),
        Wrap(spacing: 5, runSpacing: 5, children: [
          for (final e in kStyleNames.entries)
            if (!b.eraser || e.key == BrushStyle.round || e.key == BrushStyle.soft || e.key == BrushStyle.flat)
              _SmallChip(
                label: e.value,
                selected: b.style == e.key,
                onTap: () => ctrl.setTweak('style', e.key.name),
              ),
        ]),
        if (!b.eraser) ...[
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text('MOTIVO AL POSTO DEL COLORE', style: Studio.label)),
            Switch(
              value: ctrl.brushUsesPattern,
              onChanged: base.id == 'motivo' ? null : ctrl.setPatternBrush,
            ),
          ]),
          if (ctrl.brushUsesPattern) PatternPicker(ctrl: ctrl),
          const SizedBox(height: 6),
          Text('GRANA', style: Studio.label),
          const SizedBox(height: 6),
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (final e in kTextureNames.entries)
              _SmallChip(
                label: e.value,
                selected: b.texture == e.key,
                onTap: () => ctrl.setTweak('texture', e.key.name),
              ),
          ]),
          const SizedBox(height: 10),
          Text('STESURA', style: Studio.label),
          const SizedBox(height: 6),
          Wrap(spacing: 5, children: [
            _SmallChip(
              label: 'Coprente',
              selected: b.blend != BlendMode.multiply,
              onTap: () => ctrl.setTweak('multiply', false),
            ),
            _SmallChip(
              label: 'Trasparente (si somma)',
              selected: b.blend == BlendMode.multiply,
              onTap: () => ctrl.setTweak('multiply', true),
            ),
          ]),
        ],
        const SizedBox(height: 8),
        Wrap(spacing: 4, runSpacing: 2, children: [
          TextButton.icon(
            onPressed: ctrl.resetTweaks,
            icon: const Icon(Icons.restart_alt_rounded, size: 18),
            label: Text(base.custom ? 'Come quando l\'ho salvato' : 'Valori originali'),
          ),
          TextButton.icon(
            onPressed: () async {
              final nome = await askText(context,
                  title: 'Salva come pennello mio', initial: '${base.name} mio', label: 'Nome del pennello');
              if (nome != null && nome.trim().isNotEmpty) ctrl.salvaPennello(nome.trim());
            },
            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: const Text('Salva come pennello mio'),
          ),
          if (base.custom)
            TextButton.icon(
              onPressed: () => gestisciPennello(context, ctrl, base),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Rinomina o elimina'),
            ),
        ]),
      ],
    );
  }
}

/// Rinomina o elimina un pennello personale.
Future<void> gestisciPennello(BuildContext context, EditorController ctrl, BrushPreset b) async {
  final scelta = await showDialog<String>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(b.name),
      children: [
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'rinomina'),
          child: const ListTile(leading: Icon(Icons.edit_outlined), title: Text('Rinomina')),
        ),
        SimpleDialogOption(
          onPressed: () => Navigator.pop(ctx, 'elimina'),
          child: const ListTile(leading: Icon(Icons.delete_outline_rounded), title: Text('Elimina il pennello')),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  if (scelta == 'rinomina') {
    final nome = await askText(context, title: 'Rinomina il pennello', initial: b.name, label: 'Nome del pennello');
    if (nome != null && nome.trim().isNotEmpty) ctrl.rinominaPennello(b, nome.trim());
  } else if (scelta == 'elimina') {
    final ok = await confirm(context, 'Eliminare «${b.name}»?', 'I disegni già fatti con questo pennello non cambiano.',
        ok: 'Elimina');
    if (ok) ctrl.eliminaPennello(b);
  }
}

class _SmallChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _SmallChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? Studio.accentSoft : Studio.ink(0x0F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? Studio.accent : Studio.line),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w600, color: selected ? Studio.accent : Studio.textDim)),
      ),
    );
  }
}

class _BrushTile extends StatelessWidget {
  final BrushPreset preset;
  final EditorController ctrl;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const _BrushTile(
      {required this.preset, required this.ctrl, required this.selected, required this.onTap, this.onLongPress});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      onSecondaryTap: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: Studio.raised,
          border: Border.all(color: selected ? Studio.accent : Studio.line, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 64,
              child: CustomPaint(
                painter: BrushPreviewPainter(
                  preset: preset,
                  color: ctrl.color,
                  textures: ctrl.app.textures,
                  paper: true,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 7, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      preset.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: selected ? Studio.accent : Studio.text,
                      ),
                    ),
                  ),
                  if (preset.custom)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(Icons.person_rounded, size: 14, color: Studio.textDim),
                    ),
                  if (selected) Icon(Icons.check_circle_rounded, size: 16, color: Studio.accent),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class BrushPreviewPainter extends CustomPainter {
  final BrushPreset preset;
  final Color color;
  final BrushTextures textures;
  final double? sizeOverride;
  final bool paper;
  BrushPreviewPainter({
    required this.preset,
    required this.color,
    required this.textures,
    this.sizeOverride,
    this.paper = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (paper) {
      canvas.drawRect(r, Paint()..color = Studio.paper);
      textures.overlay(canvas, r, TextureKind.paper, const Color(0xFF6B5A40), 0.10);
    }
    // Disegnato a doppia risoluzione e ridotto: la grana appare come sul foglio.
    const k = 2.0;
    final sz = (sizeOverride ?? math.min(preset.size, size.height * 0.42).toDouble()) * k;
    canvas.saveLayer(r, Paint());
    canvas.scale(1 / k);
    if (preset.eraser) {
      canvas.drawRect(Rect.fromLTWH(0, size.height * 0.22 * k, size.width * k, size.height * 0.56 * k),
          Paint()..color = HSLColor.fromColor(color).withLightness(0.62).toColor());
    }
    final s = Stroke(
      brush: preset,
      color: color,
      size: math.max(1.0, sz),
      opacity: preset.opacity,
      seed: 42,
    );
    const n = 90;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      final x = (14 + t * (size.width - 28)) * k;
      final y = (size.height / 2 + math.sin(t * math.pi * 2) * size.height * 0.2) * k;
      final p = (0.25 + 0.75 * math.sin(t * math.pi)).clamp(0.15, 1.0);
      s.add(StrokePoint(x, y, p));
    }
    drawStroke(canvas, s, textures);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant BrushPreviewPainter old) =>
      !identical(old.preset, preset) || old.color != color || old.sizeOverride != sizeOverride || old.paper != paper;
}

// ---------------------------------------------------------------------------
// Cursori verticali per dimensione e opacità (stile app da disegno)

class VerticalValueSlider extends StatefulWidget {
  final double value; // 0..1
  final ValueChanged<double> onChanged;
  final String tooltip;
  final String Function(double v) format;
  final Widget Function(double v)? preview;
  final double height;
  const VerticalValueSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.tooltip,
    required this.format,
    this.preview,
    this.height = 150,
  });

  @override
  State<VerticalValueSlider> createState() => _VerticalValueSliderState();
}

class _VerticalValueSliderState extends State<VerticalValueSlider> {
  bool dragging = false;

  void _set(double dy) {
    final v = 1 - (dy / widget.height).clamp(0.0, 1.0);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.value.clamp(0.0, 1.0);
    return Tooltip(
      message: widget.tooltip,
      preferBelow: false,
      child: GestureDetector(
        onVerticalDragStart: (d) {
          setState(() => dragging = true);
          _set(d.localPosition.dy);
        },
        onVerticalDragUpdate: (d) => _set(d.localPosition.dy),
        onVerticalDragEnd: (_) => setState(() => dragging = false),
        onTapDown: (d) => _set(d.localPosition.dy),
        child: SizedBox(
          width: 40,
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                width: 30,
                decoration: BoxDecoration(
                  color: Studio.ink(0x14),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: Studio.line),
                ),
              ),
              Container(
                width: 30,
                height: math.max(30.0, widget.height * v),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [Color(0x55FF8A3D), Color(0x22FF8A3D)],
                  ),
                  borderRadius: BorderRadius.circular(15),
                ),
              ),
              Positioned(
                bottom: (widget.height - 30) * v,
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                  alignment: Alignment.center,
                  child: widget.preview?.call(v),
                ),
              ),
              if (dragging)
                Positioned(
                  left: 46,
                  bottom: (widget.height - 30) * v + 2,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(8)),
                    child: Text(widget.format(v),
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

double sizeToSlider(double v, double mn, double mx) => (math.log(v / mn) / math.log(mx / mn)).clamp(0.0, 1.0);
double sliderToSize(double t, double mn, double mx) => (mn * math.pow(mx / mn, t)).toDouble();

String formatSize(double s) => s >= 10 ? '${s.round()} px' : '${s.toStringAsFixed(1)} px';

/// Coppia di cursori verticali (dimensione, opacità).
class SliderPod extends StatelessWidget {
  final EditorController ctrl;
  const SliderPod({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final b = ctrl.brush;
    return StudioPanel(
      radius: 22,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VerticalValueSlider(
            value: sizeToSlider(ctrl.size, b.minSize, b.maxSize),
            tooltip: 'Dimensione',
            format: (_) => formatSize(ctrl.size),
            onChanged: (t) => ctrl.size = sliderToSize(t, b.minSize, b.maxSize),
            preview: (t) => Container(
              width: 4 + 16 * t,
              height: 4 + 16 * t,
              decoration: BoxDecoration(color: ctrl.color, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(height: 6),
          Icon(Icons.line_weight_rounded, size: 16, color: Studio.textFaint),
          const SizedBox(height: 12),
          VerticalValueSlider(
            value: ctrl.opacity,
            tooltip: 'Opacità',
            height: 120,
            format: (v) => '${(ctrl.opacity * 100).round()}%',
            onChanged: (v) => ctrl.opacity = v.clamp(0.02, 1.0),
            preview: (v) => Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(color: ctrl.color.withAlpha((v * 255).round()), shape: BoxShape.circle),
            ),
          ),
          const SizedBox(height: 6),
          Icon(Icons.opacity_rounded, size: 16, color: Studio.textFaint),
        ],
      ),
    );
  }
}

/// Versione orizzontale compatta per il telefono.
class CompactSliders extends StatelessWidget {
  final EditorController ctrl;
  const CompactSliders({super.key, required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final b = ctrl.brush;
    return Row(
      children: [
        Icon(Icons.line_weight_rounded, size: 18, color: Studio.textDim),
        Expanded(
          child: Slider(
            value: sizeToSlider(ctrl.size, b.minSize, b.maxSize),
            onChanged: (t) => ctrl.size = sliderToSize(t, b.minSize, b.maxSize),
          ),
        ),
        Icon(Icons.opacity_rounded, size: 18, color: Studio.textDim),
        Expanded(
          child: Slider(
            value: ctrl.opacity.clamp(0.02, 1.0),
            min: 0.02,
            max: 1,
            onChanged: (v) => ctrl.opacity = v,
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Pannello del colore (a destra)

class ColorDock extends StatelessWidget {
  final EditorController ctrl;
  final VoidCallback onCollapse;
  const ColorDock({super.key, required this.ctrl, required this.onCollapse});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: MediaQuery.sizeOf(context).width >= 700 ? 304 : 262,
      child: StudioPanel(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 12),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text('COLORE', style: Studio.label),
                  const Spacer(),
                  StudioIconButton(
                    icon: Icons.colorize_rounded,
                    tooltip: 'Prendere un colore dal disegno',
                    size: 30,
                    active: ctrl.tool == EditorTool.picker,
                    onPressed: ctrl.contagocceAlVolo,
                  ),
                  StudioIconButton(
                    icon: Icons.keyboard_double_arrow_right_rounded,
                    tooltip: 'Riduci',
                    size: 30,
                    onPressed: onCollapse,
                  ),
                ],
              ),
              _NomeColore(ctrl: ctrl),
              ColorPanel(
                color: ctrl.color,
                recent: ctrl.recent,
                onPick: ctrl.setColor,
                settings: ctrl.app.settings,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ColorButton extends StatelessWidget {
  final Color color;
  final VoidCallback onTap;
  final double size;
  const ColorButton({super.key, required this.color, required this.onTap, this.size = 46});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Colore',
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const SweepGradient(colors: [
              Color(0xFFFF4D4D), Color(0xFFFFD23F), Color(0xFF3DDC84), Color(0xFF3DA5FF),
              Color(0xFFB26BFF), Color(0xFFFF4D4D),
            ]),
            boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 10, offset: Offset(0, 3))],
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color,
              border: Border.all(color: Studio.panelSolid, width: 2.5),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Opzioni del secchiello

class FillPopover extends StatelessWidget {
  final EditorController ctrl;
  final VoidCallback onClose;
  const FillPopover({super.key, required this.ctrl, required this.onClose});

  @override
  Widget build(BuildContext context) {
    final st = ctrl.app.settings;
    final hasLines = ctrl.doc.hasLineRegions;
    final fillTex = TextureKind.values.firstWhere((k) => k.name == st.fillTexture, orElse: () => TextureKind.crayon);
    Widget styleTile(FillStyle s, String label) {
      final sel = ctrl.fillStyle == s;
      return Expanded(
        child: GestureDetector(
          onTap: () => ctrl.setFillStyle(s),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: sel ? Studio.accent : Studio.line, width: sel ? 2 : 1),
              color: Studio.raised,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                SizedBox(
                  height: 42,
                  width: double.infinity,
                  child: s == FillStyle.pattern
                      ? CustomPaint(
                          painter: PatternSwatchPainter(ctrl.patternSpec.id, ctrl.color, ctrl.patternSpec.second, 0))
                      : CustomPaint(painter: _FillSample(s, ctrl.color, ctrl.app.textures, fillTex)),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 11.5, fontWeight: FontWeight.w600, color: sel ? Studio.accent : Studio.text)),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final byColor = st.fillMode == 2 || (st.fillMode == 0 && !hasLines);
    return SizedBox(
      width: 360,
      child: StudioPanel(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: math.min(640, MediaQuery.sizeOf(context).height - 120)),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  const SizedBox(
                      width: 30, height: 30, child: ToolGlyphView(glyph: ToolGlyph.bucket, color: Colors.white, size: 30)),
                  const SizedBox(width: 8),
                  Expanded(child: Text('Secchiello', style: Studio.title)),
                  StudioIconButton(icon: Icons.close_rounded, tooltip: 'Chiudi', size: 32, onPressed: onClose),
                ]),
                const SizedBox(height: 10),
                Text('RIEMPIMENTO', style: Studio.label),
                const SizedBox(height: 6),
                Row(children: [
                  styleTile(FillStyle.solid, 'Pieno'),
                  styleTile(FillStyle.texture, 'Con grana'),
                  styleTile(FillStyle.gradient, 'Sfumatura'),
                  styleTile(FillStyle.pattern, 'Motivo'),
                ]),
                if (ctrl.fillStyle == FillStyle.pattern) PatternPicker(ctrl: ctrl),
                if (ctrl.fillStyle == FillStyle.gradient) _SfumaturaOptions(ctrl: ctrl),
                if (ctrl.fillStyle != FillStyle.solid && ctrl.fillStyle != FillStyle.pattern) ...[
                  const SizedBox(height: 10),
                  Text('GRANA', style: Studio.label),
                  const SizedBox(height: 6),
                  Wrap(spacing: 5, runSpacing: 5, children: [
                    for (final e in kTextureNames.entries)
                      if (e.key != TextureKind.none || ctrl.fillStyle != FillStyle.texture)
                        _SmallChip(
                          label: e.value,
                          selected: (ctrl.fillStyle == FillStyle.texture && e.key == TextureKind.none)
                              ? false
                              : fillTex == e.key,
                          onTap: () {
                            st.fillTexture = e.key.name;
                            ctrl.saveSettings();
                          },
                        ),
                  ]),
                ],
                const SizedBox(height: 8),
                MiniSlider(
                  label: 'Opacità',
                  value: st.fillOpacity,
                  min: 0.05,
                  max: 1,
                  display: '${(st.fillOpacity * 100).round()}%',
                  onChanged: (v) {
                    st.fillOpacity = v;
                    ctrl.saveSettings();
                  },
                ),
                const SizedBox(height: 6),
                Text('COSA RIEMPIRE', style: Studio.label),
                const SizedBox(height: 6),
                Wrap(spacing: 5, runSpacing: 5, children: [
                  _SmallChip(
                    label: 'Automatico',
                    selected: st.fillMode == 0,
                    onTap: () {
                      st.fillMode = 0;
                      ctrl.saveSettings();
                    },
                  ),
                  _SmallChip(
                    label: 'Zona tra le linee',
                    selected: st.fillMode == 1,
                    onTap: () {
                      st.fillMode = 1;
                      ctrl.saveSettings();
                    },
                  ),
                  _SmallChip(
                    label: 'Area dello stesso colore',
                    selected: st.fillMode == 2,
                    onTap: () {
                      st.fillMode = 2;
                      ctrl.saveSettings();
                    },
                  ),
                ]),
                const SizedBox(height: 6),
                if (byColor) ...[
                  Wrap(spacing: 5, runSpacing: 5, children: [
                    _SmallChip(
                      label: 'Guardando tutto il disegno',
                      selected: !st.fillSoloLivello,
                      onTap: () {
                        st.fillSoloLivello = false;
                        ctrl.saveSettings();
                      },
                    ),
                    _SmallChip(
                      label: 'Solo il livello attivo',
                      selected: st.fillSoloLivello,
                      onTap: () {
                        st.fillSoloLivello = true;
                        ctrl.saveSettings();
                      },
                    ),
                  ]),
                  const SizedBox(height: 6),
                ],
                if (!byColor) ...[
                  MiniSlider(
                    label: 'Rilevamento linee',
                    value: st.lineThreshold.toDouble(),
                    min: 60,
                    max: 240,
                    display: '${((st.lineThreshold - 60) / 180 * 100).round()}%',
                    onChanged: (v) {
                      st.lineThreshold = v.round();
                      ctrl.settingsChanged();
                    },
                    onChangeEnd: (_) => st.save(),
                  ),
                  MiniSlider(
                    label: 'Chiusura varchi',
                    value: st.gapClose.toDouble(),
                    min: 0,
                    max: 6,
                    divisions: 6,
                    display: '${st.gapClose} px',
                    onChanged: (v) {
                      st.gapClose = v.round();
                      ctrl.settingsChanged();
                    },
                    onChangeEnd: (_) => st.save(),
                  ),
                  MiniSlider(
                    label: 'Sotto le linee',
                    value: st.fillGrow.toDouble(),
                    min: 0,
                    max: 6,
                    divisions: 6,
                    display: '${st.fillGrow} px',
                    onChanged: (v) {
                      st.fillGrow = v.round();
                      ctrl.saveSettings();
                    },
                  ),
                ] else
                  MiniSlider(
                    label: 'Tolleranza',
                    value: st.fillTolerance.toDouble(),
                    min: 0,
                    max: 160,
                    display: '${(st.fillTolerance / 1.6).round()}%',
                    onChanged: (v) {
                      st.fillTolerance = v.round();
                      ctrl.settingsChanged();
                    },
                    onChangeEnd: (_) => st.save(),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FillSample extends CustomPainter {
  final FillStyle style;
  final Color color;
  final BrushTextures tex;
  final TextureKind grain;
  _FillSample(this.style, this.color, this.tex, this.grain);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(r, Paint()..color = Studio.paper);
    canvas.saveLayer(r, Paint());
    final hsl = HSLColor.fromColor(color);
    final light = hsl.withLightness((hsl.lightness + 0.28).clamp(0.0, 1.0)).toColor();
    final dark = hsl.withLightness((hsl.lightness - 0.18).clamp(0.0, 1.0)).toColor();
    switch (style) {
      case FillStyle.solid:
      case FillStyle.texture:
      case FillStyle.pattern:
        canvas.drawRect(r, Paint()..color = color);
        break;
      case FillStyle.gradient:
        canvas.drawRect(
            r,
            Paint()
              ..shader = LinearGradient(colors: [light, color, dark, const Color(0xFF2A9D8F)]).createShader(r));
        break;
      case FillStyle.linear:
        canvas.drawRect(
            r,
            Paint()
              ..shader = LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [light, color, dark],
              ).createShader(r));
        break;
    }
    if (style == FillStyle.texture) canvas.drawRect(r, tex.maskPaint(grain == TextureKind.none ? TextureKind.crayon : grain));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _FillSample old) => old.style != style || old.color != color || old.grain != grain;
}

class MiniSlider extends StatelessWidget {
  final String label;
  final String display;
  final double value, min, max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  const MiniSlider({
    super.key,
    required this.label,
    required this.display,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.divisions,
    this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Expanded(child: Text(label.toUpperCase(), style: Studio.label, overflow: TextOverflow.ellipsis)),
            Text(display, style: TextStyle(color: Studio.text, fontSize: 12, fontWeight: FontWeight.w600)),
            const SizedBox(width: 6),
          ]),
          SizedBox(
            height: 30,
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Barra dello Spirografo (una riga, in basso; scompare mentre si disegna)

class SpiroBar extends StatelessWidget {
  final EditorController ctrl;
  const SpiroBar({super.key, required this.ctrl});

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

  @override
  Widget build(BuildContext context) {
    final rig = ctrl.spiro;
    final holes = rig.holes;
    final hole = rig.hole.clamp(0, holes.length - 1).toInt();
    String? lastGroup;
    final pieceItems = <PopupMenuEntry<int>>[];
    for (var i = 0; i < rig.pieces.length; i++) {
      final p = rig.pieces[i];
      if (p.group != lastGroup) {
        if (lastGroup != null) pieceItems.add(const PopupMenuDivider());
        pieceItems.add(PopupMenuItem<int>(
          enabled: false,
          height: 30,
          child: Text(p.group.toUpperCase(), style: Studio.label),
        ));
        lastGroup = p.group;
      }
      pieceItems.add(PopupMenuItem<int>(
        value: i,
        height: 38,
        child: Row(children: [
          Icon(i == rig.fixedIndex ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 16, color: i == rig.fixedIndex ? Studio.accent : Studio.textFaint),
          const SizedBox(width: 10),
          Text(p.name, style: Studio.body),
        ]),
      ));
    }
    PopupMenuItem<int> manage() => PopupMenuItem<int>(
          value: -1,
          height: 40,
          child: Row(children: [
            Icon(Icons.tune_rounded, size: 18, color: Studio.accent),
            SizedBox(width: 10),
            Text('Ruote e anelli personalizzati…', style: Studio.body),
          ]),
        );
    pieceItems
      ..add(const PopupMenuDivider())
      ..add(manage());
    final customWheels = ctrl.customWheels;

    return StudioPanel(
      radius: 26,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 28, height: 28, child: ToolGlyphView(glyph: ToolGlyph.spiro, color: Colors.white, size: 28)),
            const SizedBox(width: 8),
            PopupMenuButton<int>(
              tooltip: '',
              position: PopupMenuPosition.over,
              itemBuilder: (_) => pieceItems,
              onSelected: (v) {
                if (v < 0) {
                  showSpiroCustomDialog(context, ctrl);
                  return;
                }
                ctrl.stopSpiroAnim();
                rig.fixedIndex = v;
                rig.s = 0;
                ctrl.spiroChanged();
              },
              child: _chip(
                tooltip: 'Pezzo fisso',
                child: Text(rig.fixed.name, style: Studio.body),
              ),
            ),
            const SizedBox(width: 6),
            PopupMenuButton<int>(
              tooltip: '',
              position: PopupMenuPosition.over,
              itemBuilder: (_) => [
                PopupMenuItem<int>(enabled: false, height: 30, child: Text('RUOTA MOBILE', style: Studio.label)),
                for (final t in kWheelTeeth)
                  PopupMenuItem<int>(
                    value: t,
                    enabled: rig.wheelFits(t),
                    height: 36,
                    child: Row(children: [
                      Icon(t == rig.wheelTeeth && rig.wheelName == null ? Icons.radio_button_checked : Icons.radio_button_off,
                          size: 16, color: t == rig.wheelTeeth && rig.wheelName == null ? Studio.accent : Studio.textFaint),
                      const SizedBox(width: 10),
                      Text('Ruota $t denti', style: Studio.body),
                    ]),
                  ),
                if (customWheels.isNotEmpty) ...[
                  const PopupMenuDivider(),
                  PopupMenuItem<int>(enabled: false, height: 30, child: Text('PERSONALIZZATE', style: Studio.label)),
                  for (var i = 0; i < customWheels.length; i++)
                    PopupMenuItem<int>(
                      value: 10000 + i,
                      enabled: rig.wheelFits(customWheels[i].teeth),
                      height: 36,
                      child: Row(children: [
                        Icon(rig.wheelName == customWheels[i].name ? Icons.radio_button_checked : Icons.radio_button_off,
                            size: 16, color: rig.wheelName == customWheels[i].name ? Studio.accent : Studio.textFaint),
                        const SizedBox(width: 10),
                        Text('${customWheels[i].name} · ${customWheels[i].teeth} denti', style: Studio.body),
                      ]),
                    ),
                ],
                const PopupMenuDivider(),
                manage(),
              ],
              onSelected: (t) {
                if (t < 0) {
                  showSpiroCustomDialog(context, ctrl);
                  return;
                }
                if (t >= 10000) {
                  ctrl.useCustomWheel(customWheels[t - 10000]);
                  return;
                }
                ctrl.stopSpiroAnim();
                rig.wheelTeeth = t;
                rig.wheelName = null;
                rig.wheelHoles = null;
                ctrl.spiroChanged();
              },
              child: _chip(
                  tooltip: 'Ruota mobile',
                  child: Text(rig.wheelName ?? 'Ruota ${rig.wheelTeeth}', style: Studio.body)),
            ),
            _sep(),
            Text('FORO', style: Studio.label),
            StudioIconButton(
              icon: Icons.remove_rounded,
              tooltip: 'Foro più vicino al bordo',
              size: 32,
              onPressed: hole > 0
                  ? () {
                      rig.hole = hole - 1;
                      ctrl.spiroChanged();
                    }
                  : null,
            ),
            SizedBox(
              width: 44,
              child: Text('${hole + 1}/${holes.length}', textAlign: TextAlign.center, style: Studio.body),
            ),
            StudioIconButton(
              icon: Icons.add_rounded,
              tooltip: 'Foro più vicino al centro',
              size: 32,
              onPressed: hole < holes.length - 1
                  ? () {
                      rig.hole = hole + 1;
                      ctrl.spiroChanged();
                    }
                  : null,
            ),
            _sep(),
            Icon(Icons.photo_size_select_small_rounded, size: 18, color: Studio.textDim),
            SizedBox(
              width: 120,
              child: Tooltip(
                message: 'Grandezza',
                child: Slider(
                  value: rig.pitch.clamp(4.0, 80.0),
                  min: 4,
                  max: 80,
                  onChanged: (v) {
                    rig.pitch = v;
                    ctrl.spiroChanged();
                  },
                ),
              ),
            ),
            if (rig.fixed.shape != SpiroShape.circle) ...[
              Icon(Icons.rotate_right_rounded, size: 18, color: Studio.textDim),
              SizedBox(
                width: 100,
                child: Tooltip(
                  message: 'Rotazione del pezzo',
                  child: Slider(
                    value: rig.rotation,
                    min: 0,
                    max: math.pi * 2,
                    onChanged: (v) {
                      rig.rotation = v;
                      ctrl.spiroChanged();
                    },
                  ),
                ),
              ),
            ],
            _sep(),
            StudioIconButton(
              icon: Icons.chevron_left_rounded,
              tooltip: 'Indietro di un dente (senza disegnare)',
              size: 36,
              onPressed: () => ctrl.spiroSkipTeeth(-1),
            ),
            StudioIconButton(
              icon: Icons.chevron_right_rounded,
              tooltip: 'Avanti di un dente (senza disegnare)',
              size: 36,
              onPressed: () => ctrl.spiroSkipTeeth(1),
            ),
            Tooltip(
              message: ctrl.spiroLocked
                  ? 'Bloccato: trascinando si disegna'
                  : 'Sbloccato: trascina la ruota per farla scorrere, l\'anello per spostarlo',
              child: GestureDetector(
                onTap: ctrl.toggleSpiroLock,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: ctrl.spiroLocked ? Studio.ink(0x14) : Studio.accentSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(ctrl.spiroLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                        size: 17, color: ctrl.spiroLocked ? Studio.text : Studio.accent),
                    const SizedBox(width: 6),
                    Text(ctrl.spiroLocked ? 'Bloccato' : 'Sbloccato',
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: ctrl.spiroLocked ? Studio.text : Studio.accent)),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 4),
            StudioIconButton(
              icon: Icons.center_focus_strong_rounded,
              tooltip: 'Al centro del foglio',
              size: 36,
              onPressed: ctrl.spiroCenterOnPage,
            ),
            StudioIconButton(
              icon: ctrl.spiroGuideVisible ? Icons.visibility_rounded : Icons.visibility_off_rounded,
              tooltip: ctrl.spiroGuideVisible ? 'Nascondi ruote' : 'Mostra ruote',
              size: 36,
              onPressed: () {
                ctrl.spiroGuideVisible = !ctrl.spiroGuideVisible;
                ctrl.spiroChanged();
              },
            ),
            _sep(),
            StudioIconButton(
              icon: Icons.bolt_rounded,
              tooltip: 'Figura completa all\'istante',
              size: 36,
              onPressed: ctrl.spiroAnimating ? null : () => ctrl.spiroDrawAll(instant: true),
            ),
            const SizedBox(width: 4),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Studio.accent,
                foregroundColor: const Color(0xFF2A1200),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: const Size(0, 38),
              ),
              onPressed: ctrl.spiroAnimating ? ctrl.stopSpiroAnim : () => ctrl.spiroDrawAll(),
              icon: Icon(ctrl.spiroAnimating ? Icons.stop_rounded : Icons.play_arrow_rounded, size: 20),
              label: Text(ctrl.spiroAnimating ? 'Ferma' : 'Disegna'),
            ),
            const SizedBox(width: 6),
            Text('Dente ${rig.toothAt(rig.s)}/${rig.fixed.teeth} · ${rig.lobes} petali',
                style: TextStyle(color: Studio.textFaint, fontSize: 12)),
            const SizedBox(width: 6),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Scelta del motivo (secchiello e pennelli)

/// Sceglie una o più foto e ne fa motivi nuovi (lista vuota se si rinuncia).
Future<List<PatternDef>> motiviDaFoto(BuildContext context) async {
  final res = await FilePicker.platform.pickFiles(type: FileType.image, withData: true, allowMultiple: true);
  if (res == null || res.files.isEmpty || !context.mounted) return const [];
  final tante = res.files.length > 1;
  final mirror = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(tante ? 'Come usare le ${res.files.length} foto?' : 'Come usare la foto?'),
      content: const Text(
          'Se l\'immagine è già una fantasia che si ripete (carta da parati, stoffa, tessuto scaricato come motivo), '
          'conviene usarla così com\'è. Se è una foto qualsiasi, l\'app la rende ripetibile ribaltandola a specchio.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tante ? 'Rendile ripetibili' : 'Rendila ripetibile')),
        FilledButton(onPressed: () => Navigator.pop(c, false), child: Text(tante ? 'Usale così' : 'Usala così')),
      ],
    ),
  );
  if (mirror == null) return const [];
  final fatti = <PatternDef>[];
  var errori = 0;
  for (final f in res.files) {
    try {
      var bytes = f.bytes;
      if (bytes == null && f.path != null) bytes = await File(f.path!).readAsBytes();
      if (bytes == null) {
        errori++;
        continue;
      }
      final img = await decodeImageBytes(bytes);
      final d = await PatternLibrary.instance.addFromImage(img, mirror: mirror);
      img.dispose();
      if (d != null) fatti.add(d);
      // nomi di file diversi anche aggiungendo più foto nello stesso istante
      await Future<void>.delayed(const Duration(milliseconds: 2));
    } catch (_) {
      errori++;
    }
  }
  if (errori > 0 && context.mounted) {
    showMessage(context, errori == 1 ? 'Un\'immagine non si è potuta aprire.' : '$errori immagini non si sono potute aprire.');
  }
  return fatti;
}

/// Riquadro vuoto con il «+» per aggiungere motivi da foto.
class RiquadroAggiungi extends StatelessWidget {
  final VoidCallback onTap;
  final double raggio;
  final double icona;
  const RiquadroAggiungi({super.key, required this.onTap, this.raggio = 14, this.icona = 30});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Aggiungere motivi da foto',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(raggio),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(raggio),
            border: Border.all(color: Studio.line, width: 1.5),
            color: Studio.ink(0x0A),
          ),
          alignment: Alignment.center,
          child: Icon(Icons.add_rounded, size: icona, color: Studio.textDim),
        ),
      ),
    );
  }
}

class PatternPicker extends StatefulWidget {
  final EditorController ctrl;
  const PatternPicker({super.key, required this.ctrl});

  @override
  State<PatternPicker> createState() => _PatternPickerState();
}

class _PatternPickerState extends State<PatternPicker> {
  EditorController get ctrl => widget.ctrl;

  /// Riquadro del motivo scelto: quando il pannello si apre lo si porta in vista.
  final _scelto = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _scelto.currentContext;
      if (c != null && mounted) {
        Scrollable.ensureVisible(c, alignment: 0.3, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _fromPhoto(BuildContext context) async {
    final fatti = await motiviDaFoto(context);
    if (fatti.isNotEmpty) ctrl.setPattern(id: fatti.last.id, scale: 1, angle: 0);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final lib = PatternLibrary.instance;
    final st = ctrl.app.settings;
    final spec = ctrl.patternSpec;
    final sel = lib.def(spec.id);
    Widget swatch(PatternDef d) {
      final on = d.id == spec.id;
      return Tooltip(
        key: on ? _scelto : null,
        message: d.name,
        child: GestureDetector(
          onTap: () => ctrl.setPattern(id: d.id),
          onLongPress: d.file != null
              ? () async {
                  final scelta = await showDialog<String>(
                    context: context,
                    builder: (c) => AlertDialog(
                      title: Text(d.name),
                      content: const Text('Motivo creato da una foto.'),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, 'rinomina'), child: const Text('Rinomina')),
                        TextButton(onPressed: () => Navigator.pop(c, 'elimina'), child: const Text('Elimina')),
                        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Annulla')),
                      ],
                    ),
                  );
                  if (!context.mounted) return;
                  if (scelta == 'rinomina') {
                    final n = await askText(context, title: 'Rinomina il motivo', initial: d.name);
                    if (n != null && n.trim().isNotEmpty) {
                      await lib.rename(d.id, n);
                      ctrl.setPattern(id: d.id);
                    }
                  } else if (scelta == 'elimina') {
                    final ok = await confirm(context, 'Eliminare il motivo?', '«${d.name}» verrà tolto dai motivi da foto.',
                        ok: 'Elimina');
                    if (ok) {
                      await lib.remove(d.id);
                      ctrl.setPattern(id: 'pois');
                    }
                  }
                }
              : null,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: on ? Studio.accent : Studio.line, width: on ? 2.5 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: CustomPaint(
                painter: PatternSwatchPainter(d.id, ctrl.color, spec.second, spec.angle, lib.originale(d.id))),
          ),
        ),
      );
    }

    final families = PatternFamily.values;
    final piu = SizedBox(width: 46, height: 46, child: RiquadroAggiungi(onTap: () => _fromPhoto(context), raggio: 9, icona: 24));
    final orig = lib.originale(spec.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        ...[
          const SizedBox(height: 4),
          Text('MOSTRA I MOTIVI', style: Studio.label),
          const SizedBox(height: 5),
          Wrap(spacing: 5, runSpacing: 5, children: [
            _SmallChip(label: 'Adattati al colore', selected: !orig, onTap: () => ctrl.setPatternOriginale(false)),
            _SmallChip(label: 'Colori originali', selected: orig, onTap: () => ctrl.setPatternOriginale(true)),
            _SmallChip(
                label: 'Raggruppa',
                selected: st.motiviRaggruppati,
                onTap: () => setState(() {
                      st.motiviRaggruppati = !st.motiviRaggruppati;
                      st.save();
                    })),
          ]),
        ],
        if (st.motiviRaggruppati)
          for (final fam in families) ...[
            const SizedBox(height: 6),
            Text(fam.label.toUpperCase(), style: Studio.label),
            const SizedBox(height: 5),
            Wrap(spacing: 5, runSpacing: 5, children: [
              for (final d in lib.all.where((d) => d.family == fam)) swatch(d),
              if (fam == PatternFamily.personali) piu,
            ]),
          ]
        else ...[
          const SizedBox(height: 6),
          Text('TUTTI I MOTIVI', style: Studio.label),
          const SizedBox(height: 5),
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (final d in lib.all.where((d) => d.family != PatternFamily.personali)) swatch(d),
          ]),
          const SizedBox(height: 6),
          Text(PatternFamily.personali.label.toUpperCase(), style: Studio.label),
          const SizedBox(height: 5),
          Wrap(spacing: 5, runSpacing: 5, children: [for (final d in lib.custom) swatch(d), piu]),
        ],
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _fromPhoto(context),
          icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
          label: const Text('Motivi da foto…'),
        ),
        const SizedBox(height: 8),
        MiniSlider(
          label: 'Scala',
          value: spec.scale,
          min: 0.25,
          max: 4,
          display: '${(spec.scale * 100).round()}%',
          onChanged: (v) => ctrl.setPattern(scale: v),
        ),
        MiniSlider(
          label: 'Rotazione',
          value: spec.angle,
          min: 0,
          max: 180,
          display: '${spec.angle.round()}°',
          onChanged: (v) => ctrl.setPattern(angle: v),
        ),
        if (sel != null && !sel.colored && !orig) ...[
          const SizedBox(height: 4),
          Text('SECONDO COLORE', style: Studio.label),
          const SizedBox(height: 5),
          Wrap(spacing: 5, runSpacing: 5, children: [
            for (final s in PatternSecond.values)
              _SmallChip(label: s.label, selected: spec.second == s, onTap: () => ctrl.setPattern(second: s)),
          ]),
        ],
      ],
    );
  }
}

class PatternSwatchPainter extends CustomPainter {
  final String id;
  final Color color;
  final PatternSecond second;
  final double angle;
  final bool? originale;
  PatternSwatchPainter(this.id, this.color, this.second, this.angle, [this.originale]);

  @override
  void paint(Canvas canvas, Size size) {
    final lib = PatternLibrary.instance;
    final d = lib.def(id);
    canvas.drawRect(Offset.zero & size, Paint()..color = Studio.paper);
    if (d == null) return;
    // Anteprima: la mattonella occupa circa metà del riquadro (un quarto per i motivi grandi).
    final scale = (d.file != null ? size.width * 1.2 : size.width * (d.multi != null ? 0.9 : 0.75)) / d.size;
    final p = lib.paint(PatternSpec(id, scale: scale, angle: angle, second: second, originale: originale), color);
    if (p != null) canvas.drawRect(Offset.zero & size, p);
  }

  @override
  bool shouldRepaint(covariant PatternSwatchPainter old) =>
      old.id != id || old.color != color || old.second != second || old.angle != angle || old.originale != originale;
}


/// Opzioni della sfumatura: forma, colori e come si traccia.
class _SfumaturaOptions extends StatelessWidget {
  final EditorController ctrl;
  const _SfumaturaOptions({required this.ctrl});

  @override
  Widget build(BuildContext context) {
    final cols = ctrl.coloriSfumatura() ?? [ctrl.color];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 10),
      Text('FORMA', style: Studio.label),
      const SizedBox(height: 6),
      Wrap(spacing: 5, runSpacing: 5, children: [
        for (final t in TipoSfumatura.values)
          _SmallChip(label: t.label, selected: ctrl.sfTipo == t, onTap: () => ctrl.setSfumatura(tipo: t)),
      ]),
      const SizedBox(height: 10),
      Text('COLORI', style: Studio.label),
      const SizedBox(height: 6),
      Wrap(spacing: 5, runSpacing: 5, children: [
        _SmallChip(label: 'Toni del colore', selected: ctrl.sfModo == 0, onTap: () => ctrl.setSfumatura(modo: 0)),
        _SmallChip(label: 'Verso il bianco', selected: ctrl.sfModo == 1, onTap: () => ctrl.setSfumatura(modo: 1)),
        _SmallChip(label: 'Verso il trasparente', selected: ctrl.sfModo == 2, onTap: () => ctrl.setSfumatura(modo: 2)),
        _SmallChip(label: 'Colori scelti', selected: ctrl.sfModo == 3, onTap: () => ctrl.setSfumatura(modo: 3)),
      ]),
      const SizedBox(height: 8),
      Container(
        height: 22,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Studio.line),
          gradient: LinearGradient(colors: cols.length >= 2 ? cols : [cols.first, cols.first]),
        ),
      ),
      if (ctrl.sfModo == 3) ...[
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (var i = 0; i < ctrl.sfColori.length; i++)
            GestureDetector(
              onTap: () => showColorSheet(context, ctrl.sfColori[i], ctrl.recent, ctrl.app.settings, (c) {
                final l = List<Color>.of(ctrl.sfColori);
                l[i] = c;
                ctrl.setSfumatura(colori: l);
              }),
              onLongPress: ctrl.sfColori.length > 2
                  ? () => ctrl.setSfumatura(colori: List<Color>.of(ctrl.sfColori)..removeAt(i))
                  : null,
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(color: ctrl.sfColori[i], shape: BoxShape.circle, border: Border.all(color: Studio.line, width: 1.5)),
              ),
            ),
          if (ctrl.sfColori.length < 6)
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => ctrl.setSfumatura(colori: [...ctrl.sfColori, ctrl.color]),
              child: Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Studio.line, width: 1.5)),
                child: Icon(Icons.add_rounded, size: 18, color: Studio.textDim),
              ),
            ),
          IconButton(
            tooltip: 'Inverti l\'ordine',
            icon: const Icon(Icons.swap_horiz_rounded, size: 20),
            onPressed: () => ctrl.setSfumatura(colori: ctrl.sfColori.reversed.toList()),
          ),
        ]),
        Text('Toccare un colore per cambiarlo, tenerlo premuto per toglierlo; «+» aggiunge il colore attivo.',
            style: TextStyle(color: Studio.textDim, fontSize: 11.5)),
      ],
      const SizedBox(height: 6),
      Text('Toccare una zona per riempirla; oppure trascinare dentro la zona per decidere direzione e lunghezza della sfumatura.',
          style: TextStyle(color: Studio.textDim, fontSize: 11.5)),
    ]);
  }
}


/// Sotto il titolo del pannello dei colori: il nome del colore più vicino e il pulsante
/// per tenerlo nella propria tavolozza.
class _NomeColore extends StatelessWidget {
  final EditorController ctrl;
  const _NomeColore({required this.ctrl});

  static int? _ultimo;
  static NamedColor? _nome;

  @override
  Widget build(BuildContext context) {
    final v = ctrl.color.toARGB32();
    if (_ultimo != v) {
      _ultimo = v;
      _nome = coloreVicino(v);
    }
    final n = _nome;
    final hex = '#${(v & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
    final tenuto = ctrl.app.settings.palettes.any((p) => p.name == 'I miei colori' && p.colors.contains(v));
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 2, 4, 8),
      child: Row(children: [
        Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: ctrl.color,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Studio.ink(0x30)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(n == null ? hex : 'Simile a: ${n.name}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Studio.text, fontSize: 12.5)),
            Text(n == null ? '' : '${n.code.isEmpty ? '' : '${n.code} · '}$hex',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Studio.textDim, fontSize: 11)),
          ]),
        ),
        StudioIconButton(
          icon: tenuto ? Icons.bookmark_added_rounded : Icons.bookmark_add_outlined,
          tooltip: tenuto ? 'Già nella tavolozza «I miei colori»' : 'Aggiungere alla tavolozza «I miei colori»',
          size: 30,
          onPressed: tenuto
              ? null
              : () {
                  ctrl.aggiungiAllaTavolozza();
                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(content: Text('Aggiunto alla tavolozza «I miei colori»'), duration: Duration(seconds: 2)),
                  );
                },
        ),
      ]),
    );
  }
}
