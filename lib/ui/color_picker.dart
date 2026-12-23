import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/named_colors.dart';
import '../engine/settings.dart';
import 'theme.dart';

/// Tavolozze predefinite.
class PaletteGroup {
  final String name;
  final List<int> colors;
  const PaletteGroup(this.name, this.colors);
}

List<int> _shades(double hue, {double sat = 0.85}) {
  // dal chiaro allo scuro
  const lights = [0.88, 0.76, 0.64, 0.52, 0.42, 0.32, 0.22];
  return [for (final l in lights) HSLColor.fromAHSL(1, hue, sat, l).toColor().toARGB32()];
}

final List<PaletteGroup> kPalettes = [
  PaletteGroup('Arcobaleno', [
    for (final h in [0.0, 15, 28, 40, 52, 65, 85, 120, 150, 175, 195, 210, 230, 255, 275, 295, 320, 340])
      HSLColor.fromAHSL(1, h.toDouble(), 0.85, 0.52).toColor().toARGB32(),
  ]),
  PaletteGroup('Rossi e rosa', [..._shades(355), ..._shades(330, sat: 0.7)]),
  PaletteGroup('Arancioni e gialli', [..._shades(25), ..._shades(48, sat: 0.95)]),
  PaletteGroup('Verdi', [..._shades(100, sat: 0.6), ..._shades(150, sat: 0.6)]),
  PaletteGroup('Azzurri e blu', [..._shades(195, sat: 0.8), ..._shades(225, sat: 0.75)]),
  PaletteGroup('Viola', [..._shades(270, sat: 0.6), ..._shades(295, sat: 0.55)]),
  const PaletteGroup('Pelle', [
    0xFFFFE0CC, 0xFFF9D2B4, 0xFFF1C27D, 0xFFE0AC69, 0xFFD39B6A, 0xFFC68642,
    0xFFA9714B, 0xFF8D5524, 0xFF6F4625, 0xFF5A3A22, 0xFF3F2A1D, 0xFF2D1E16,
  ]),
  const PaletteGroup('Terre e legni', [
    0xFFF5DEB3, 0xFFDEB887, 0xFFD2B48C, 0xFFC19A6B, 0xFFA0522D, 0xFF8B4513,
    0xFF6B4226, 0xFF7B3F00, 0xFF5C4033, 0xFF826644, 0xFF996515, 0xFF483C32,
  ]),
  const PaletteGroup('Pastello', [
    0xFFFFD1DC, 0xFFFFE4B5, 0xFFFFFACD, 0xFFE0FFD1, 0xFFC1F0E5, 0xFFC9E4FF,
    0xFFD7CCFF, 0xFFF3D1FF, 0xFFFFDAC1, 0xFFE2F0CB, 0xFFB5EAD7, 0xFFC7CEEA,
  ]),
  const PaletteGroup('Neon', [
    0xFFFF073A, 0xFFFF5F1F, 0xFFFFF01F, 0xFF39FF14, 0xFF0FF0FC, 0xFF1F51FF,
    0xFFBC13FE, 0xFFFF10F0, 0xFFCCFF00, 0xFF00FF9F,
  ]),
  const PaletteGroup('Metallici', [
    0xFFD4AF37, 0xFFFFD700, 0xFFC0C0C0, 0xFFB87333, 0xFFCD7F32, 0xFFE5E4E2, 0xFF8C7853, 0xFF71706E,
  ]),
  const PaletteGroup('Grigi', [
    0xFFFFFFFF, 0xFFF2F2F2, 0xFFDDDDDD, 0xFFC4C4C4, 0xFFA8A8A8, 0xFF8C8C8C,
    0xFF707070, 0xFF555555, 0xFF3A3A3A, 0xFF242424, 0xFF111111, 0xFF000000,
  ]),
];

// ---------------------------------------------------------------------------
// Ruota dei colori: anello delle tinte + quadrato saturazione/luminosità.

class ColorWheel extends StatefulWidget {
  final Color color;
  final ValueChanged<Color> onChanged;
  final double size;
  const ColorWheel({super.key, required this.color, required this.onChanged, this.size = 210});

  @override
  State<ColorWheel> createState() => _ColorWheelState();
}

class _ColorWheelState extends State<ColorWheel> {
  late HSVColor hsv;
  int? _lastOut;
  bool _dragRing = false;

  @override
  void initState() {
    super.initState();
    hsv = HSVColor.fromColor(widget.color);
  }

  @override
  void didUpdateWidget(covariant ColorWheel old) {
    super.didUpdateWidget(old);
    final v = widget.color.toARGB32();
    if (v != _lastOut && v != hsv.toColor().toARGB32()) {
      final n = HSVColor.fromColor(widget.color);
      // conserva la tinta per grigi/neri
      hsv = (n.saturation < 0.01 || n.value < 0.01) ? hsv.withSaturation(n.saturation).withValue(n.value) : n;
    }
  }

  double get _ringW => widget.size * 0.085;
  double get _inner => widget.size / 2 - _ringW - 8;
  double get _half => _inner / math.sqrt2;

  void _emit(HSVColor h) {
    setState(() => hsv = h);
    final c = h.toColor();
    _lastOut = c.toARGB32();
    widget.onChanged(c);
  }

  void _handle(Offset p, {required bool start}) {
    final cen = Offset(widget.size / 2, widget.size / 2);
    final d = p - cen;
    if (start) _dragRing = d.distance > _inner + 2;
    if (_dragRing) {
      var deg = math.atan2(d.dy, d.dx) * 180 / math.pi;
      if (deg < 0) deg += 360;
      _emit(hsv.withHue(deg));
    } else {
      final sat = ((d.dx + _half) / (2 * _half)).clamp(0.0, 1.0);
      final val = 1 - ((d.dy + _half) / (2 * _half)).clamp(0.0, 1.0);
      _emit(hsv.withSaturation(sat).withValue(val));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanDown: (e) => _handle(e.localPosition, start: true),
      onPanUpdate: (e) => _handle(e.localPosition, start: false),
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _WheelPainter(hsv, _ringW, _half),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final HSVColor hsv;
  final double ringW, half;
  _WheelPainter(this.hsv, this.ringW, this.half);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - ringW / 2 - 1;
    final hues = [for (var i = 0; i <= 12; i++) HSVColor.fromAHSV(1, (i * 30.0) % 360, 1, 1).toColor()];
    hues[12] = hues[0];
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringW
        ..shader = SweepGradient(colors: hues).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    // indicatore della tinta
    final a = hsv.hue * math.pi / 180;
    final hp = c + Offset(math.cos(a), math.sin(a)) * r;
    canvas.drawCircle(hp, ringW * 0.62, Paint()..color = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor());
    canvas.drawCircle(
        hp,
        ringW * 0.62,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white);
    // quadrato S/V
    final sq = Rect.fromCenter(center: c, width: half * 2, height: half * 2);
    final rr = RRect.fromRectAndRadius(sq, const Radius.circular(6));
    canvas.save();
    canvas.clipRRect(rr);
    final pure = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor();
    canvas.drawRect(sq, Paint()..shader = LinearGradient(colors: [Colors.white, pure]).createShader(sq));
    canvas.drawRect(
      sq,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00000000), Color(0xFF000000)],
        ).createShader(sq),
    );
    canvas.restore();
    final p = Offset(sq.left + hsv.saturation * sq.width, sq.top + (1 - hsv.value) * sq.height);
    canvas.drawCircle(p, 8, Paint()..color = hsv.toColor());
    canvas.drawCircle(
        p,
        8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = Colors.white);
    canvas.drawCircle(
        p,
        9.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x66000000));
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) => old.hsv != hsv;
}

// ---------------------------------------------------------------------------
// Campioni di colore

class ColorDot extends StatelessWidget {
  final Color color;
  final bool selected;
  final double size;
  final VoidCallback onTap;
  const ColorDot({super.key, required this.color, required this.onTap, this.selected = false, this.size = 26});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: size,
        height: size,
        margin: const EdgeInsets.all(2.6),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(size * 0.28),
          border: Border.all(
            color: selected ? Colors.white : Studio.ink(0x30),
            width: selected ? 3 : 1,
          ),
          boxShadow: selected
              ? [const BoxShadow(color: Color(0x99000000), blurRadius: 6), BoxShadow(color: Studio.accent, spreadRadius: 2)]
              : null,
        ),
      ),
    );
  }
}

/// Spettro completo: 12 tinte × 9 luminosità, più i grigi.
/// Una riga per tinta, dal chiaro allo scuro: così i quadretti stanno in 9 colonne e sono grandi.
final PaletteGroup kSpectrum = PaletteGroup('Spettro', [
  for (var h = 0; h < 12; h++)
    for (final l in [0.90, 0.80, 0.70, 0.60, 0.50, 0.40, 0.30, 0.22, 0.14])
      HSLColor.fromAHSL(1, h * 30.0, l > 0.85 ? 0.7 : 0.82, l).toColor().toARGB32(),
  for (var g = 0; g < 9; g++) HSLColor.fromAHSL(1, 0, 0, 1 - g / 8).toColor().toARGB32(),
]);

/// Tavolozze con schede (spettro, gruppi predefiniti, tavolozze personali) e colori recenti.
class PaletteTabs extends StatefulWidget {
  final Color current;
  final List<Color> recent;
  final ValueChanged<Color> onPick;
  final double swatch;
  final AppSettings? settings;
  const PaletteTabs({
    super.key,
    required this.current,
    required this.recent,
    required this.onPick,
    this.swatch = 26,
    this.settings,
  });

  @override
  State<PaletteTabs> createState() => _PaletteTabsState();
}

class _PaletteTabsState extends State<PaletteTabs> {
  int group = 0;

  @override
  Widget build(BuildContext context) {
    final cur = widget.current.toARGB32();
    final st = widget.settings;
    final user = st?.palettes ?? const <UserPalette>[];
    final groups = <PaletteGroup>[
      kSpectrum,
      ...kPalettes,
      for (final p in user) PaletteGroup(p.name, p.colors),
    ];
    if (group >= groups.length) group = 0;
    final g = groups[group];
    final userIndex = group - 1 - kPalettes.length;
    final isUser = userIndex >= 0 && userIndex < user.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.recent.isNotEmpty) ...[
          Text('RECENTI', style: Studio.label),
          const SizedBox(height: 4),
          SizedBox(
            height: widget.swatch + 6,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in widget.recent)
                  ColorDot(
                      color: c, size: widget.swatch, selected: c.toARGB32() == cur, onTap: () => widget.onPick(c)),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        SizedBox(
          height: 30,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: groups.length + (st != null ? 1 : 0),
            separatorBuilder: (_, __) => const SizedBox(width: 4),
            itemBuilder: (_, i) {
              if (i == groups.length) {
                return _TabChip(
                  label: '+ Nuova',
                  selected: false,
                  onTap: () async {
                    final name = await _askName(context, 'Nuova tavolozza');
                    if (name == null || name.isEmpty || st == null) return;
                    st.palettes.add(UserPalette(name, [cur]));
                    await st.save();
                    setState(() => group = 1 + kPalettes.length + st.palettes.length - 1);
                  },
                );
              }
              return _TabChip(label: groups[i].name, selected: i == group, onTap: () => setState(() => group = i));
            },
          ),
        ),
        const SizedBox(height: 8),
        if (identical(g, kSpectrum))
          LayoutBuilder(builder: (context, cons) {
            final sw = (cons.maxWidth / 9 - 5.2).clamp(14.0, 44.0);
            return Wrap(children: [
              for (final v in g.colors)
                ColorDot(color: Color(v), size: sw, selected: v == cur, onTap: () => widget.onPick(Color(v))),
            ]);
          })
        else
        Wrap(
          children: [
            for (final v in g.colors)
              GestureDetector(
                onLongPress: isUser
                    ? () async {
                        user[userIndex].colors.remove(v);
                        await st!.save();
                        setState(() {});
                      }
                    : null,
                child: ColorDot(
                    color: Color(v), size: widget.swatch, selected: v == cur, onTap: () => widget.onPick(Color(v))),
              ),
            if (isUser)
              Tooltip(
                message: 'Aggiungi il colore attuale',
                child: GestureDetector(
                  onTap: () async {
                    if (!user[userIndex].colors.contains(cur)) user[userIndex].colors.add(cur);
                    await st!.save();
                    setState(() {});
                  },
                  child: Container(
                    width: widget.swatch,
                    height: widget.swatch,
                    margin: const EdgeInsets.all(2.5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(widget.swatch * 0.3),
                      border: Border.all(color: Studio.ink(0x55)),
                    ),
                    child: Icon(Icons.add_rounded, size: widget.swatch * 0.7, color: Studio.textDim),
                  ),
                ),
              ),
          ],
        ),
        if (isUser)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(
                child: Text('Tieni premuto un colore per toglierlo.',
                    style: TextStyle(color: Studio.textFaint, fontSize: 11)),
              ),
              TextButton(
                onPressed: () async {
                  st!.palettes.removeAt(userIndex);
                  await st.save();
                  setState(() => group = 0);
                },
                child: const Text('Elimina tavolozza'),
              ),
            ]),
          ),
      ],
    );
  }
}

Future<String?> _askName(BuildContext context, String title) {
  final c = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: const InputDecoration(labelText: 'Nome'),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
        FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Crea')),
      ],
    ),
  );
}

class _TabChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TabChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? Studio.accentSoft : Studio.ink(0x10),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: selected ? Studio.accent : Studio.textDim,
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Colori con nome (RAL, artisti, web)

class NamedColorPicker extends StatefulWidget {
  final Color current;
  final ValueChanged<Color> onPick;
  final bool large;
  const NamedColorPicker({super.key, required this.current, required this.onPick, this.large = false});

  @override
  State<NamedColorPicker> createState() => _NamedColorPickerState();
}

class _NamedColorPickerState extends State<NamedColorPicker> {
  int catalog = 0;
  String? family;
  String query = '';

  @override
  Widget build(BuildContext context) {
    final cat = kCatalogs[catalog];
    final q = query.trim().toLowerCase();
    final list = cat.colors.where((c) {
      if (family != null && c.family != family) return false;
      if (q.isEmpty) return true;
      return c.name.toLowerCase().contains(q) ||
          c.code.toLowerCase().contains(q) ||
          c.family.toLowerCase().contains(q);
    }).toList();
    final cur = widget.current.toARGB32();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 30,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: kCatalogs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 4),
            itemBuilder: (_, i) => _TabChip(
              label: kCatalogs[i].title,
              selected: i == catalog,
              onTap: () => setState(() {
                catalog = i;
                family = null;
              }),
            ),
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 26,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: cat.families.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 4),
            itemBuilder: (_, i) {
              final f = i == 0 ? null : cat.families[i - 1];
              final sel = f == family;
              return GestureDetector(
                onTap: () => setState(() => family = f),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: sel ? Studio.accent : Studio.line),
                  ),
                  child: Text(f ?? 'Tutti',
                      style: TextStyle(fontSize: 11, color: sel ? Studio.accent : Studio.textDim)),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: TextField(
            style: TextStyle(color: Studio.text, fontSize: 13),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Cerca per nome o codice',
              hintStyle: TextStyle(color: Studio.textFaint, fontSize: 13),
              prefixIcon: Icon(Icons.search_rounded, size: 18, color: Studio.textFaint),
              filled: true,
              fillColor: Studio.ink(0x12),
              contentPadding: const EdgeInsets.symmetric(vertical: 8),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
            ),
            onChanged: (v) => setState(() => query = v),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: list.isEmpty
              ? Center(child: Text('Nessun colore trovato', style: TextStyle(color: Studio.textFaint)))
              : widget.large
                  ? GridView.builder(
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 180,
                        mainAxisExtent: 112,
                        mainAxisSpacing: 10,
                        crossAxisSpacing: 10,
                      ),
                      itemCount: list.length,
                      itemBuilder: (_, i) => _NamedCard(c: list[i], selected: list[i].argb == cur, onTap: widget.onPick),
                    )
                  : ListView.builder(
                      itemCount: list.length,
                      itemExtent: 40,
                      itemBuilder: (_, i) {
                        final c = list[i];
                        final sel = c.argb == cur;
                        return InkWell(
                          onTap: () => widget.onPick(Color(c.argb)),
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Row(children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Color(c.argb),
                                  borderRadius: BorderRadius.circular(7),
                                  border: Border.all(color: sel ? Colors.white : Studio.ink(0x26), width: sel ? 2 : 1),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(c.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                            color: sel ? Studio.accent : Studio.text,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600)),
                                    Text(c.code, style: TextStyle(color: Studio.textFaint, fontSize: 10.5)),
                                  ],
                                ),
                              ),
                            ]),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class _NamedCard extends StatelessWidget {
  final NamedColor c;
  final bool selected;
  final ValueChanged<Color> onTap;
  const _NamedCard({required this.c, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => onTap(Color(c.argb)),
      child: Container(
        decoration: BoxDecoration(
          color: Studio.raised,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? Studio.accent : Studio.line, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: Container(color: Color(c.argb))),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 6, 9, 7),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: Studio.text, fontSize: 12.5, fontWeight: FontWeight.w600)),
                Text(c.code, style: TextStyle(color: Studio.textFaint, fontSize: 11)),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Pannello colore completo: ruota, campioni, nomi

class ColorPanel extends StatefulWidget {
  final Color color;
  final List<Color> recent;
  final ValueChanged<Color> onPick;
  final AppSettings settings;
  final double wheelSize;
  final double listHeight;
  const ColorPanel({
    super.key,
    required this.color,
    required this.recent,
    required this.onPick,
    required this.settings,
    this.wheelSize = 216,
    this.listHeight = 330,
  });

  @override
  State<ColorPanel> createState() => _ColorPanelState();
}

class _ColorPanelState extends State<ColorPanel> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    Widget body;
    switch (tab) {
      case 0:
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          Center(child: ColorWheel(color: widget.color, size: widget.wheelSize, onChanged: widget.onPick)),
          const SizedBox(height: 10),
          Row(children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: widget.color,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Studio.ink(0x40)),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: HexField(color: widget.color, onChanged: widget.onPick)),
          ]),
          if (widget.recent.isNotEmpty) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(children: [
                for (final c in widget.recent.take(14))
                  ColorDot(
                    color: c,
                    size: 24,
                    selected: c.toARGB32() == widget.color.toARGB32(),
                    onTap: () => widget.onPick(c),
                  ),
              ]),
            ),
          ],
        ]);
        break;
      case 1:
        body = PaletteTabs(
          current: widget.color,
          recent: const [],
          onPick: widget.onPick,
          swatch: 34,
          settings: widget.settings,
        );
        break;
      default:
        body = SizedBox(
          height: widget.listHeight,
          child: NamedColorPicker(current: widget.color, onPick: widget.onPick),
        );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          for (final (i, label) in const [(0, 'Ruota'), (1, 'Campioni'), (2, 'Nomi')])
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => tab = i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  decoration: BoxDecoration(
                    color: tab == i ? Studio.accentSoft : Studio.ink(0x0D),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(label,
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: tab == i ? Studio.accent : Studio.textDim)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 12),
        body,
      ],
    );
  }
}

/// Finestra colore (telefono): ruota, campioni e nomi.
Future<void> showColorSheet(
    BuildContext context, Color initial, List<Color> recent, AppSettings settings, ValueChanged<Color> onPick) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Studio.panelSolid,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) {
      var current = initial;
      return StatefulBuilder(builder: (ctx, setState) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: ColorPanel(
              color: current,
              recent: recent,
              settings: settings,
              wheelSize: 250,
              listHeight: 380,
              onPick: (c) {
                setState(() => current = c);
                onPick(c);
              },
            ),
          ),
        );
      });
    },
  );
}

class HexField extends StatefulWidget {
  final Color color;
  final ValueChanged<Color> onChanged;
  const HexField({super.key, required this.color, required this.onChanged});

  @override
  State<HexField> createState() => _HexFieldState();
}

class _HexFieldState extends State<HexField> {
  late final TextEditingController ctl;
  final FocusNode focus = FocusNode();

  static String hexOf(Color c) => (c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();

  @override
  void initState() {
    super.initState();
    ctl = TextEditingController(text: hexOf(widget.color));
  }

  @override
  void didUpdateWidget(covariant HexField old) {
    super.didUpdateWidget(old);
    if (!focus.hasFocus) ctl.text = hexOf(widget.color);
  }

  @override
  void dispose() {
    ctl.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: TextField(
        controller: ctl,
        focusNode: focus,
        style: TextStyle(color: Studio.text, fontSize: 13),
        decoration: InputDecoration(
          isDense: true,
          prefixText: '#  ',
          prefixStyle: TextStyle(color: Studio.textFaint),
          filled: true,
          fillColor: Studio.ink(0x12),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
        ),
        onSubmitted: (t) {
          final v = int.tryParse(t.replaceAll('#', '').trim(), radix: 16);
          if (v != null && t.replaceAll('#', '').trim().length == 6) widget.onChanged(Color(0xFF000000 | v));
        },
      ),
    );
  }
}
