import 'dart:convert';
import 'dart:io';

/// «Ricetta» di un disegno: quali strumenti, pennelli, colori e motivi sono stati usati,
/// con le loro regolazioni e quante volte. Serve per ricordarsi come si è fatto e rifarlo.
class VoceRicetta {
  /// pennello, secchiello, motivo, sfumatura, spirografo, macchina, timbro, regolazione
  final String tipo;
  final String nome;

  /// Regolazioni leggibili («dimensione 12 · opacità 80%»).
  String dettagli;
  int volte;

  /// Dati per riusarla: id del pennello o del motivo, dimensione, opacità, macchina…
  final Map<String, dynamic> dati;

  VoceRicetta(this.tipo, this.nome, this.dettagli, this.volte, this.dati);

  Map<String, dynamic> toJson() => {'t': tipo, 'n': nome, 'd': dettagli, 'v': volte, 'x': dati};

  static VoceRicetta fromJson(Map<String, dynamic> j) => VoceRicetta(
        (j['t'] as String?) ?? '',
        (j['n'] as String?) ?? '',
        (j['d'] as String?) ?? '',
        (j['v'] as num?)?.toInt() ?? 1,
        (j['x'] as Map?)?.cast<String, dynamic>() ?? {},
      );
}

class Ricetta {
  /// Chiave → voce (la chiave distingue anche le regolazioni diverse dello stesso pennello).
  final Map<String, VoceRicetta> voci = {};

  /// Colore (ARGB) → quante volte è stato usato.
  final Map<int, int> colori = {};

  /// Ordine in cui le voci sono comparse la prima volta.
  final List<String> ordine = [];

  bool dirty = false;

  bool get vuota => voci.isEmpty && colori.isEmpty;

  void annota(String chiave, String tipo, String nome, String dettagli, Map<String, dynamic> dati, {int? colore}) {
    final v = voci[chiave];
    if (v == null) {
      voci[chiave] = VoceRicetta(tipo, nome, dettagli, 1, dati);
      ordine.add(chiave);
    } else {
      v.volte++;
    }
    if (colore != null) colori[colore] = (colori[colore] ?? 0) + 1;
    dirty = true;
  }

  List<VoceRicetta> get elenco => [for (final k in ordine) if (voci[k] != null) voci[k]!];

  /// Colori dal più usato al meno usato.
  List<int> get coloriUsati => (colori.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => e.key).toList();

  Map<String, dynamic> toJson() => {
        'voci': [for (final k in ordine) if (voci[k] != null) {'k': k, ...voci[k]!.toJson()}],
        'colori': {for (final e in colori.entries) '${e.key}': e.value},
      };

  void fromJson(Map<String, dynamic> j) {
    voci.clear();
    ordine.clear();
    colori.clear();
    for (final e in (j['voci'] as List? ?? const [])) {
      if (e is! Map) continue;
      final m = e.cast<String, dynamic>();
      final k = (m['k'] as String?) ?? '${ordine.length}';
      voci[k] = VoceRicetta.fromJson(m);
      ordine.add(k);
    }
    final c = j['colori'];
    if (c is Map) {
      for (final e in c.entries) {
        final k = int.tryParse(e.key.toString());
        if (k != null) colori[k] = (e.value as num?)?.toInt() ?? 1;
      }
    }
  }

  Future<void> save(File f) async {
    await f.writeAsString(jsonEncode(toJson()), flush: true);
    dirty = false;
  }

  Future<void> load(File f) async {
    try {
      if (await f.exists()) fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {}
  }

  static Future<Ricetta?> leggi(Directory dir) async {
    final f = File('${dir.path}/ricetta.json');
    if (!await f.exists()) return null;
    final r = Ricetta();
    await r.load(f);
    return r;
  }
}
