import 'package:flutter/material.dart';

import 'textures.dart';

enum BrushStyle { round, flat, bristle, soft, spray, glitter, watercolor, neon }

enum BrushCategory { pencils, pens, markers, brushes, effects, erasers }

extension BrushCategoryInfo on BrushCategory {
  String get label => switch (this) {
        BrushCategory.pencils => 'Matite',
        BrushCategory.pens => 'Penne',
        BrushCategory.markers => 'Pennarelli',
        BrushCategory.brushes => 'Pennelli',
        BrushCategory.effects => 'Effetti',
        BrushCategory.erasers => 'Gomme',
      };

  IconData get icon => switch (this) {
        BrushCategory.pencils => Icons.edit,
        BrushCategory.pens => Icons.create_outlined,
        BrushCategory.markers => Icons.border_color,
        BrushCategory.brushes => Icons.brush,
        BrushCategory.effects => Icons.auto_awesome,
        BrushCategory.erasers => Icons.auto_fix_normal,
      };
}

class BrushPreset {
  final String id;
  final String name;
  final BrushCategory category;
  final BrushStyle style;

  /// Dimensione predefinita, minima e massima (pixel del disegno).
  final double size;
  final double minSize;
  final double maxSize;

  /// Opacità predefinita (0–1).
  final double opacity;

  /// Quanto la pressione della penna influisce sullo spessore (0–1).
  final double pressureSize;

  /// Angolo della punta per gli strumenti a scalpello (gradi).
  final double angle;

  final TextureKind texture;
  final BlendMode blend;
  final bool eraser;

  /// Risposta alla pressione: esponente della curva (meno di 1 = basta poca forza, più di 1 = serve premere).
  final double pressureCurve;

  /// Pennello creato da chi disegna.
  final bool custom;

  const BrushPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.style,
    required this.size,
    this.minSize = 1,
    this.maxSize = 120,
    this.opacity = 1,
    this.pressureSize = 0.5,
    this.angle = 45,
    this.texture = TextureKind.none,
    this.blend = BlendMode.srcOver,
    this.eraser = false,
    this.pressureCurve = 1,
    this.custom = false,
  });

  BrushPreset copyWith({
    String? id,
    String? name,
    BrushStyle? style,
    double? size,
    double? opacity,
    double? pressureSize,
    double? pressureCurve,
    double? angle,
    TextureKind? texture,
    BlendMode? blend,
    bool? custom,
  }) =>
      BrushPreset(
        id: id ?? this.id,
        name: name ?? this.name,
        category: category,
        style: style ?? this.style,
        size: size ?? this.size,
        minSize: minSize,
        maxSize: maxSize,
        opacity: opacity ?? this.opacity,
        pressureSize: pressureSize ?? this.pressureSize,
        pressureCurve: pressureCurve ?? this.pressureCurve,
        angle: angle ?? this.angle,
        texture: texture ?? this.texture,
        blend: blend ?? this.blend,
        eraser: eraser,
        custom: custom ?? this.custom,
      );

  bool get hasAngle => style == BrushStyle.flat;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category.name,
        'style': style.name,
        'size': size,
        'minSize': minSize,
        'maxSize': maxSize,
        'opacity': opacity,
        'pressureSize': pressureSize,
        'pressureCurve': pressureCurve,
        'angle': angle,
        'texture': texture.name,
        'multiply': blend == BlendMode.multiply,
        'eraser': eraser,
      };

  static BrushPreset? fromJson(Map<String, dynamic> j) {
    try {
      T pick<T extends Enum>(List<T> v, Object? n, T d) => v.firstWhere((e) => e.name == n, orElse: () => d);
      double n(String k, double d) => (j[k] as num?)?.toDouble() ?? d;
      return BrushPreset(
        id: j['id'] as String,
        name: (j['name'] as String?) ?? 'Pennello',
        category: pick(BrushCategory.values, j['category'], BrushCategory.brushes),
        style: pick(BrushStyle.values, j['style'], BrushStyle.round),
        size: n('size', 10),
        minSize: n('minSize', 1),
        maxSize: n('maxSize', 120),
        opacity: n('opacity', 1),
        pressureSize: n('pressureSize', 0.5),
        pressureCurve: n('pressureCurve', 1),
        angle: n('angle', 45),
        texture: pick(TextureKind.values, j['texture'], TextureKind.none),
        blend: (j['multiply'] as bool? ?? false) ? BlendMode.multiply : BlendMode.srcOver,
        eraser: (j['eraser'] as bool?) ?? false,
        custom: true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Nomi delle forme della punta.
const Map<BrushStyle, String> kStyleNames = {
  BrushStyle.round: 'Tonda',
  BrushStyle.flat: 'Piatta',
  BrushStyle.bristle: 'Setole',
  BrushStyle.soft: 'Sfumata',
  BrushStyle.watercolor: 'Acquerello',
  BrushStyle.spray: 'Spruzzo',
  BrushStyle.glitter: 'Brillantini',
  BrushStyle.neon: 'Luminosa',
};

/// Pennelli creati da chi disegna (caricati dalle impostazioni).
final List<BrushPreset> kPennelliUtente = [];

/// Nomi delle grane per le regolazioni.
const Map<TextureKind, String> kTextureNames = {
  TextureKind.none: 'Liscia',
  TextureKind.pencil: 'Matita',
  TextureKind.crayon: 'Cera',
  TextureKind.chalk: 'Gesso',
  TextureKind.charcoal: 'Carboncino',
  TextureKind.canvas: 'Tela',
  TextureKind.watercolor: 'Acquerello',
  TextureKind.oil: 'Olio',
};

const List<BrushPreset> kBrushes = [
  // ---------------- Matite
  BrushPreset(
      id: 'matita_hb', name: 'Matita HB', category: BrushCategory.pencils, style: BrushStyle.round,
      size: 5, minSize: 1, maxSize: 30, opacity: 0.9, pressureSize: 0.6, texture: TextureKind.pencil),
  BrushPreset(
      id: 'matita_4b', name: 'Matita morbida 4B', category: BrushCategory.pencils, style: BrushStyle.round,
      size: 7, minSize: 1, maxSize: 40, opacity: 0.95, pressureSize: 0.7, texture: TextureKind.charcoal),
  BrushPreset(
      id: 'matita_colorata', name: 'Matita colorata', category: BrushCategory.pencils, style: BrushStyle.round,
      size: 8, minSize: 1, maxSize: 40, opacity: 0.9, pressureSize: 0.5, texture: TextureKind.pencil),
  BrushPreset(
      id: 'matita_acquerellabile', name: 'Matita acquerellabile', category: BrushCategory.pencils,
      style: BrushStyle.round, size: 9, maxSize: 40, opacity: 0.75, pressureSize: 0.5,
      texture: TextureKind.watercolor, blend: BlendMode.multiply),
  BrushPreset(
      id: 'pastello_cera', name: 'Pastello a cera', category: BrushCategory.pencils, style: BrushStyle.round,
      size: 18, minSize: 3, maxSize: 80, opacity: 1, pressureSize: 0.3, texture: TextureKind.crayon),
  BrushPreset(
      id: 'pastello_olio', name: 'Pastello a olio', category: BrushCategory.pencils, style: BrushStyle.round,
      size: 20, minSize: 3, maxSize: 80, opacity: 1, pressureSize: 0.35, texture: TextureKind.oil),
  BrushPreset(
      id: 'gessetto', name: 'Gessetto', category: BrushCategory.pencils, style: BrushStyle.round,
      size: 24, minSize: 4, maxSize: 100, opacity: 0.9, pressureSize: 0.3, texture: TextureKind.chalk),
  BrushPreset(
      id: 'carboncino', name: 'Carboncino', category: BrushCategory.pencils, style: BrushStyle.flat,
      size: 18, minSize: 3, maxSize: 80, opacity: 0.95, pressureSize: 0.4, angle: 70, texture: TextureKind.charcoal),

  // ---------------- Penne
  BrushPreset(
      id: 'sfera', name: 'Penna a sfera', category: BrushCategory.pens, style: BrushStyle.round,
      size: 3, minSize: 1, maxSize: 12, opacity: 0.95, pressureSize: 0.35),
  BrushPreset(
      id: 'gel', name: 'Penna gel', category: BrushCategory.pens, style: BrushStyle.round,
      size: 5, minSize: 1, maxSize: 16, opacity: 1, pressureSize: 0.25),
  BrushPreset(
      id: 'fineliner', name: 'Fineliner', category: BrushCategory.pens, style: BrushStyle.round,
      size: 2, minSize: 0.5, maxSize: 10, opacity: 1, pressureSize: 0),
  BrushPreset(
      id: 'china', name: 'Pennino a china', category: BrushCategory.pens, style: BrushStyle.round,
      size: 6, minSize: 1, maxSize: 30, opacity: 1, pressureSize: 0.95),
  BrushPreset(
      id: 'calligrafica', name: 'Penna calligrafica', category: BrushCategory.pens, style: BrushStyle.flat,
      size: 14, minSize: 2, maxSize: 60, opacity: 1, pressureSize: 0.4, angle: 45),
  BrushPreset(
      id: 'tecnica', name: 'Penna tecnica', category: BrushCategory.pens, style: BrushStyle.round,
      size: 1.5, minSize: 0.5, maxSize: 8, opacity: 1, pressureSize: 0),
  BrushPreset(
      id: 'stilografica', name: 'Stilografica', category: BrushCategory.pens, style: BrushStyle.flat,
      size: 5, minSize: 1, maxSize: 20, opacity: 1, pressureSize: 0.5, angle: 30),

  // ---------------- Pennarelli
  BrushPreset(
      id: 'pennarello', name: 'Pennarello', category: BrushCategory.markers, style: BrushStyle.round,
      size: 14, minSize: 2, maxSize: 60, opacity: 0.9, pressureSize: 0.15, blend: BlendMode.multiply),
  BrushPreset(
      id: 'pennarello_fine', name: 'Pennarello punta fine', category: BrushCategory.markers,
      style: BrushStyle.round, size: 6, minSize: 1, maxSize: 20, opacity: 0.95, pressureSize: 0.1,
      blend: BlendMode.multiply),
  BrushPreset(
      id: 'scalpello', name: 'Pennarello a scalpello', category: BrushCategory.markers, style: BrushStyle.flat,
      size: 22, minSize: 4, maxSize: 80, opacity: 0.85, pressureSize: 0.1, angle: 30, blend: BlendMode.multiply),
  BrushPreset(
      id: 'alcool', name: 'Marker ad alcool', category: BrushCategory.markers, style: BrushStyle.round,
      size: 26, minSize: 4, maxSize: 100, opacity: 0.6, pressureSize: 0.2, blend: BlendMode.multiply),
  BrushPreset(
      id: 'brushpen', name: 'Pennarello a pennello', category: BrushCategory.markers, style: BrushStyle.round,
      size: 16, minSize: 2, maxSize: 60, opacity: 0.95, pressureSize: 0.9, blend: BlendMode.multiply),
  BrushPreset(
      id: 'evidenziatore', name: 'Evidenziatore', category: BrushCategory.markers, style: BrushStyle.flat,
      size: 30, minSize: 6, maxSize: 90, opacity: 0.4, pressureSize: 0, angle: 90, blend: BlendMode.multiply),
  BrushPreset(
      id: 'marker_coprente', name: 'Marker coprente', category: BrushCategory.markers, style: BrushStyle.round,
      size: 18, minSize: 2, maxSize: 80, opacity: 1, pressureSize: 0.1),

  // ---------------- Pennelli
  BrushPreset(
      id: 'pennello_tondo', name: 'Pennello tondo', category: BrushCategory.brushes, style: BrushStyle.bristle,
      size: 26, minSize: 4, maxSize: 120, opacity: 1, pressureSize: 0.7),
  BrushPreset(
      id: 'pennello_piatto', name: 'Pennello piatto', category: BrushCategory.brushes, style: BrushStyle.flat,
      size: 34, minSize: 6, maxSize: 140, opacity: 0.95, pressureSize: 0.3, angle: 80, texture: TextureKind.oil),
  BrushPreset(
      id: 'acquerello', name: 'Acquerello', category: BrushCategory.brushes, style: BrushStyle.watercolor,
      size: 40, minSize: 6, maxSize: 160, opacity: 0.55, pressureSize: 0.5, texture: TextureKind.watercolor,
      blend: BlendMode.multiply),
  BrushPreset(
      id: 'acrilico', name: 'Acrilico', category: BrushCategory.brushes, style: BrushStyle.bristle,
      size: 30, minSize: 4, maxSize: 140, opacity: 1, pressureSize: 0.5, texture: TextureKind.canvas),
  BrushPreset(
      id: 'olio', name: 'Pittura a olio', category: BrushCategory.brushes, style: BrushStyle.bristle,
      size: 36, minSize: 6, maxSize: 160, opacity: 1, pressureSize: 0.6, texture: TextureKind.oil),
  BrushPreset(
      id: 'tempera', name: 'Tempera', category: BrushCategory.brushes, style: BrushStyle.round,
      size: 28, minSize: 4, maxSize: 140, opacity: 0.95, pressureSize: 0.5, texture: TextureKind.watercolor),
  BrushPreset(
      id: 'rullo', name: 'Rullo', category: BrushCategory.brushes, style: BrushStyle.flat,
      size: 70, minSize: 20, maxSize: 240, opacity: 1, pressureSize: 0, angle: 90, texture: TextureKind.crayon),
  BrushPreset(
      id: 'motivo', name: 'Pennello a motivo', category: BrushCategory.brushes, style: BrushStyle.round,
      size: 44, minSize: 4, maxSize: 240, opacity: 1, pressureSize: 0.3),

  // ---------------- Effetti
  BrushPreset(
      id: 'aerografo', name: 'Aerografo', category: BrushCategory.effects, style: BrushStyle.soft,
      size: 60, minSize: 8, maxSize: 260, opacity: 0.5, pressureSize: 0.4),
  BrushPreset(
      id: 'spray', name: 'Bomboletta spray', category: BrushCategory.effects, style: BrushStyle.spray,
      size: 60, minSize: 10, maxSize: 240, opacity: 1, pressureSize: 0.3),
  BrushPreset(
      id: 'glitter', name: 'Glitter', category: BrushCategory.effects, style: BrushStyle.glitter,
      size: 36, minSize: 8, maxSize: 160, opacity: 1, pressureSize: 0.3),
  BrushPreset(
      id: 'neon', name: 'Neon', category: BrushCategory.effects, style: BrushStyle.neon,
      size: 12, minSize: 3, maxSize: 50, opacity: 1, pressureSize: 0.2),
  BrushPreset(
      id: 'sfumino', name: 'Velatura morbida', category: BrushCategory.effects, style: BrushStyle.soft,
      size: 90, minSize: 10, maxSize: 300, opacity: 0.35, pressureSize: 0.2, blend: BlendMode.multiply),

  // ---------------- Gomme
  BrushPreset(
      id: 'gomma', name: 'Gomma', category: BrushCategory.erasers, style: BrushStyle.round,
      size: 30, minSize: 2, maxSize: 200, opacity: 1, pressureSize: 0.2, eraser: true),
  BrushPreset(
      id: 'gomma_morbida', name: 'Gomma morbida', category: BrushCategory.erasers, style: BrushStyle.soft,
      size: 70, minSize: 6, maxSize: 300, opacity: 0.7, pressureSize: 0.2, eraser: true),
  BrushPreset(
      id: 'gomma_pane', name: 'Gomma pane', category: BrushCategory.erasers, style: BrushStyle.round,
      size: 40, minSize: 4, maxSize: 200, opacity: 0.5, pressureSize: 0.3, texture: TextureKind.chalk,
      eraser: true),
];

BrushPreset brushById(String id) {
  for (final b in kPennelliUtente) {
    if (b.id == id) return b;
  }
  return kBrushes.firstWhere((b) => b.id == id, orElse: () => kBrushes.first);
}

List<BrushPreset> brushesOf(BrushCategory c) =>
    [...kBrushes.where((b) => b.category == c), ...kPennelliUtente.where((b) => b.category == c)];
