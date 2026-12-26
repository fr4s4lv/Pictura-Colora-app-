import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'brushes.dart';

enum PenMode { auto, penOnly, any }

extension PenModeInfo on PenMode {
  String get label => switch (this) {
        PenMode.auto => 'Automatico (se uso la penna, il dito sposta il foglio)',
        PenMode.penOnly => 'Disegna solo la penna, il dito sposta e ingrandisce',
        PenMode.any => 'Disegnano dito e penna (due dita per spostare)',
      };
}

class AppSettings extends ChangeNotifier {
  final File _file;

  PenMode penMode = PenMode.auto;

  /// Esponente della curva di pressione (0.4 = morbida, 2 = dura).
  double pressureCurve = 1.0;

  /// Stabilizzatore del tratto (0 = nessuno, 0.85 = molto).
  double smoothing = 0.3;

  /// Soglia di luminosità sotto la quale un pixel è considerato linea.
  int lineThreshold = 170;

  /// Pixel di chiusura delle piccole aperture nelle linee.
  int gapClose = 1;

  /// Tolleranza del secchiello sui disegni senza linee (0–255).
  int fillTolerance = 40;

  /// Secchiello «per colore» che guarda solo il livello attivo.
  bool fillSoloLivello = false;

  /// In modalità guidata un tocco veloce colora tutta la zona.
  bool tapToFill = true;

  /// Lato massimo dei disegni (pixel).
  int maxSide = 2048;

  /// Tocco con due dita = annulla.
  bool twoFingerUndo = true;

  /// Secchiello: 0 automatico, 1 zone delimitate, 2 colore simile.
  int fillMode = 0;
  String fillTexture = 'crayon';
  double fillOpacity = 1.0;

  /// Pixel di cui il riempimento si allarga sotto le linee.
  int fillGrow = 2;

  /// Ultimo colore scelto (condiviso fra sezione Colori ed editor).
  int lastColor = 0xFF1E88E5;

  /// Tavolozze create dall'utente.
  List<UserPalette> palettes = [];

  /// Regolazioni personalizzate degli strumenti (per id).
  Map<String, Map<String, dynamic>> brushTweaks = {};

  /// Motivo scelto per secchiello e pennelli.
  String patternId = 'pois';
  double patternScale = 1.0;
  double patternAngle = 0;
  String patternSecond = 'auto';

  /// Ruote e anelli dello Spirografo creati dall'utente.
  List<Map<String, dynamic>> spiroWheels = [];
  List<Map<String, dynamic>> spiroRings = [];

  /// Impostazioni salvate delle macchine da disegno: per macchina, elenco di {name, v}.
  Map<String, List<Map<String, dynamic>>> machinePresets = {};

  /// I pennelli dipingono con il motivo invece che a tinta unita.
  bool patternBrush = false;

  /// Tema dell'interfaccia: 'auto' (segue il sistema), 'chiaro' o 'scuro'.
  String themeMode = 'auto';

  /// Girando due dita sul foglio si ruota la vista.
  bool rotateWithFingers = true;

  /// Cartella dei disegni sincronizzata (iCloud Drive, OneDrive, Google Drive, Dropbox, MEGA…):
  /// percorso, segnalibro per riaprirla (iPhone, iPad e Mac) e nome da mostrare.
  String? cartellaPercorso;
  String? cartellaSegnalibro;
  String? cartellaNome;

  /// Saluto della home: località dalla posizione del dispositivo, città scritta
  /// a mano (usata se la posizione non è disponibile) e ultima località trovata.
  bool localitaAuto = true;
  String citta = '';
  String? localitaTrovata;
  String? localitaGiorno;

  /// Motivi con i colori originali (true) o con il colore scelto (false).
  bool motiviOriginali = true;

  /// Galleria dei motivi divisa per famiglie (altrimenti tutti insieme, tranne quelli da foto).
  bool motiviRaggruppati = true;

  /// Suggerimenti già mostrati (per esempio il gesto di ogni macchina).
  Set<String> suggerimentiVisti = {};

  /// Lezioni del corso segnate come completate (per id).
  Set<String> completedLessons = {};

  AppSettings(this._file);

  static Future<AppSettings> load(Directory dir) async {
    final s = AppSettings(File('${dir.path}/impostazioni.json'));
    try {
      if (await s._file.exists()) {
        final j = jsonDecode(await s._file.readAsString()) as Map<String, dynamic>;
        s.penMode = PenMode.values.firstWhere((m) => m.name == j['penMode'], orElse: () => PenMode.auto);
        s.pressureCurve = (j['pressureCurve'] as num?)?.toDouble() ?? 1.0;
        s.smoothing = (j['smoothing'] as num?)?.toDouble() ?? 0.3;
        s.lineThreshold = (j['lineThreshold'] as num?)?.toInt() ?? 170;
        s.gapClose = (j['gapClose'] as num?)?.toInt() ?? 1;
        s.fillTolerance = (j['fillTolerance'] as num?)?.toInt() ?? 40;
        s.fillSoloLivello = (j['fillSoloLivello'] as bool?) ?? false;
        s.tapToFill = (j['tapToFill'] as bool?) ?? true;
        s.maxSide = (j['maxSide'] as num?)?.toInt() ?? 2048;
        s.twoFingerUndo = (j['twoFingerUndo'] as bool?) ?? true;
        s.fillMode = (j['fillMode'] as num?)?.toInt() ?? 0;
        s.fillTexture = (j['fillTexture'] as String?) ?? 'crayon';
        s.fillOpacity = (j['fillOpacity'] as num?)?.toDouble() ?? 1.0;
        s.fillGrow = (j['fillGrow'] as num?)?.toInt() ?? 2;
        s.lastColor = (j['lastColor'] as num?)?.toInt() ?? 0xFF1E88E5;
        final pals = j['palettes'];
        if (pals is List) {
          s.palettes = [
            for (final p in pals)
              if (p is Map) UserPalette.fromJson(Map<String, dynamic>.from(p)),
          ];
        }
        s.patternId = (j['patternId'] as String?) ?? 'pois';
        s.patternScale = (j['patternScale'] as num?)?.toDouble() ?? 1.0;
        s.patternAngle = (j['patternAngle'] as num?)?.toDouble() ?? 0;
        s.patternSecond = (j['patternSecond'] as String?) ?? 'auto';
        s.patternBrush = (j['patternBrush'] as bool?) ?? false;
        s.themeMode = (j['themeMode'] as String?) ?? 'auto';
        s.rotateWithFingers = (j['rotateWithFingers'] as bool?) ?? true;
        s.cartellaPercorso = j['cartellaPercorso'] as String?;
        s.cartellaSegnalibro = j['cartellaSegnalibro'] as String?;
        s.cartellaNome = j['cartellaNome'] as String?;
        s.localitaAuto = (j['localitaAuto'] as bool?) ?? true;
        s.citta = (j['citta'] as String?) ?? '';
        s.localitaTrovata = j['localitaTrovata'] as String?;
        s.localitaGiorno = j['localitaGiorno'] as String?;
        s.motiviOriginali = (j['motiviOriginali'] as bool?) ?? true;
        s.motiviRaggruppati = (j['motiviRaggruppati'] as bool?) ?? true;
        final sv = j['suggerimentiVisti'];
        if (sv is List) s.suggerimentiVisti = {for (final x in sv) x.toString()};
        final sw = j['spiroWheels'], sr = j['spiroRings'];
        if (sw is List) s.spiroWheels = [for (final e in sw) if (e is Map) Map<String, dynamic>.from(e)];
        if (sr is List) s.spiroRings = [for (final e in sr) if (e is Map) Map<String, dynamic>.from(e)];
        final mp = j['machinePresets'];
        if (mp is Map) {
          s.machinePresets = {
            for (final e in mp.entries)
              if (e.value is List)
                e.key.toString(): [for (final x in e.value as List) if (x is Map) Map<String, dynamic>.from(x)],
          };
        }
        final done = j['completedLessons'];
        if (done is List) s.completedLessons = {for (final d in done) d.toString()};
        final cb = j['customBrushes'];
        kPennelliUtente.clear();
        if (cb is List) {
          for (final e in cb) {
            if (e is Map) {
              final b = BrushPreset.fromJson(Map<String, dynamic>.from(e));
              if (b != null) kPennelliUtente.add(b);
            }
          }
        }
        final tw = j['brushTweaks'];
        if (tw is Map) {
          s.brushTweaks = {
            for (final e in tw.entries)
              if (e.value is Map) e.key.toString(): Map<String, dynamic>.from(e.value as Map),
          };
        }
      }
    } catch (_) {}
    return s;
  }

  Future<void> save() async {
    notifyListeners();
    try {
      await _file.writeAsString(jsonEncode({
        'penMode': penMode.name,
        'pressureCurve': pressureCurve,
        'smoothing': smoothing,
        'lineThreshold': lineThreshold,
        'gapClose': gapClose,
        'fillTolerance': fillTolerance,
        'fillSoloLivello': fillSoloLivello,
        'tapToFill': tapToFill,
        'maxSide': maxSide,
        'twoFingerUndo': twoFingerUndo,
        'fillMode': fillMode,
        'fillTexture': fillTexture,
        'fillOpacity': fillOpacity,
        'fillGrow': fillGrow,
        'lastColor': lastColor,
        'palettes': [for (final p in palettes) p.toJson()],
        'brushTweaks': brushTweaks,
        'customBrushes': [for (final b in kPennelliUtente) b.toJson()],
        'completedLessons': completedLessons.toList(),
        'patternId': patternId,
        'patternScale': patternScale,
        'patternAngle': patternAngle,
        'patternSecond': patternSecond,
        'patternBrush': patternBrush,
        'themeMode': themeMode,
        'rotateWithFingers': rotateWithFingers,
        if (cartellaPercorso != null) 'cartellaPercorso': cartellaPercorso,
        if (cartellaSegnalibro != null) 'cartellaSegnalibro': cartellaSegnalibro,
        if (cartellaNome != null) 'cartellaNome': cartellaNome,
        'localitaAuto': localitaAuto,
        'citta': citta,
        if (localitaTrovata != null) 'localitaTrovata': localitaTrovata,
        if (localitaGiorno != null) 'localitaGiorno': localitaGiorno,
        'suggerimentiVisti': suggerimentiVisti.toList(),
        'motiviOriginali': motiviOriginali,
        'motiviRaggruppati': motiviRaggruppati,
        'spiroWheels': spiroWheels,
        'spiroRings': spiroRings,
        'machinePresets': machinePresets,
      }));
    } catch (_) {}
  }
}

class UserPalette {
  String name;
  List<int> colors;
  UserPalette(this.name, this.colors);

  Map<String, dynamic> toJson() => {'name': name, 'colors': colors};

  static UserPalette fromJson(Map<String, dynamic> j) => UserPalette(
        (j['name'] as String?) ?? 'Tavolozza',
        [for (final v in (j['colors'] as List? ?? const [])) (v as num).toInt()],
      );
}
