import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/widgets.dart';
import 'package:pictura_nativo/pictura_nativo.dart';

import 'patterns.dart';
import 'settings.dart';
import 'store.dart';
import 'tempi.dart';

enum StatoCartella { dispositivo, collegata, nonRaggiungibile }

/// Cosa fare dei disegni che ci sono già quando si cambia cartella.
enum Trasferimento { sposta, copia, nessuno }

/// Cartella dei disegni: quella dell'app sul dispositivo oppure una cartella scelta
/// in un servizio di sincronizzazione (iCloud Drive, OneDrive, Google Drive, Dropbox, MEGA…).
/// La sincronizzazione vera la fa il servizio; qui si tiene d'occhio la cartella,
/// si chiede di scaricare i file mancanti e si evitano le sovrascritture.
class CartellaDisegni extends ChangeNotifier with WidgetsBindingObserver {
  final AppSettings settings;
  final ArtworkStore store;
  final Directory locale;

  CartellaDisegni(this.settings, this.store, this.locale);

  StatoCartella stato = StatoCartella.dispositivo;
  DateTime? ultimoControllo;
  int inArrivo = 0;
  bool _controllo = false;
  Timer? _timer, _rinvio;
  StreamSubscription<FileSystemEvent>? _osserva;

  String get nome => settings.cartellaNome ?? '';
  bool get scelta => settings.cartellaPercorso != null;

  /// Sottocartella «Pictura» dentro la cartella scelta (o la cartella stessa, se si chiama già così).
  static Directory radiceIn(String scelta) {
    final pulito = scelta.replaceAll(RegExp(r'[\\/]+$'), '');
    final ultimo = pulito.split(RegExp(r'[\\/]')).last;
    return ultimo.toLowerCase() == 'pictura' ? Directory(pulito) : Directory('$pulito${Platform.pathSeparator}Pictura');
  }

  /// All'avvio: si apre la cartella scelta, se c'è; altrimenti quella del dispositivo.
  Future<void> avvia() async {
    WidgetsBinding.instance.addObserver(this);
    store.dopoSalvataggio = (dir) {
      if (stato == StatoCartella.collegata) PicturaNativo.segnalaModifica(dir.path);
    };
    store.seMancanoFile = (dir) async {
      if (stato == StatoCartella.collegata) await PicturaNativo.scaricaCartella(dir.path);
    };
    if (scelta) {
      // dentro alcuni contenitori la cartella può non rispondere: non si aspetta all'infinito
      final r = await _apri().timeout(const Duration(seconds: 6), onTimeout: () => null);
      if (r != null) {
        // i disegni si leggono in sottofondo: la home compare subito e si riempie appena pronti
        stato = StatoCartella.collegata;
        store.root = r;
        unawaited(() async {
          final sw = Stopwatch()..start();
          await store.usaRadice(r);
          kTempiAvvio.add(('Lettura dei disegni (in sottofondo)', sw.elapsedMilliseconds));
          await PatternLibrary.instance.sincronizza(r);
          _avviaControllo();
          notifyListeners();
          unawaited(aggiorna());
        }());
        return;
      }
      stato = StatoCartella.nonRaggiungibile;
    }
    await store.usaRadice(locale);
  }

  /// Riapre la cartella scelta e controlla di poterci scrivere.
  Future<Directory?> _apri() async {
    var p = settings.cartellaPercorso;
    final sl = settings.cartellaSegnalibro;
    if (PicturaNativo.disponibile && sl != null) {
      final c = await PicturaNativo.apriSegnalibro(sl);
      if (c == null) return null;
      if (c.segnalibro != null || c.percorso != p) {
        settings.cartellaSegnalibro = c.segnalibro ?? sl;
        settings.cartellaPercorso = c.percorso;
        await settings.save();
      }
      p = c.percorso;
    }
    if (p == null || !await Directory(p).exists()) return null;
    final r = radiceIn(p);
    try {
      if (!await r.exists()) await r.create(recursive: true);
      final prova = File('${r.path}${Platform.pathSeparator}.pictura_prova');
      await prova.writeAsString('ok', flush: true);
      await prova.delete();
      return r;
    } catch (_) {
      return null;
    }
  }

  /// Fa scegliere la cartella (non la usa ancora).
  Future<CartellaScelta?> scegli() async {
    if (PicturaNativo.disponibile) return PicturaNativo.scegliCartella();
    final p = await FilePicker.platform.getDirectoryPath(dialogTitle: 'Cartella dei disegni');
    if (p == null) return null;
    final nome = p.replaceAll(RegExp(r'[\\/]+$'), '').split(RegExp(r'[\\/]')).last;
    return CartellaScelta(p, nome, null);
  }

  /// Passa alla cartella scelta, portando con sé i disegni come richiesto.
  /// Restituisce quanti disegni sono stati copiati o spostati.
  Future<int> usa(CartellaScelta c, Trasferimento t) async {
    final r = radiceIn(c.percorso);
    if (!await r.exists()) await r.create(recursive: true);
    final da = store.root;
    var n = 0;
    if (t != Trasferimento.nessuno && da.path != r.path) {
      n = await copiaArchivio(da, r, eliminaOrigine: t == Trasferimento.sposta);
    }
    settings.cartellaPercorso = c.percorso;
    settings.cartellaSegnalibro = c.segnalibro;
    settings.cartellaNome = c.nome.isEmpty ? 'Pictura' : c.nome;
    await settings.save();
    await store.usaRadice(r);
    stato = StatoCartella.collegata;
    await PatternLibrary.instance.sincronizza(r);
    _avviaControllo();
    notifyListeners();
    unawaited(aggiorna());
    return n;
  }

  /// Torna alla cartella del dispositivo, copiando eventualmente i disegni della cartella sincronizzata.
  Future<int> usaDispositivo({bool copia = false}) async {
    var n = 0;
    if (copia && stato == StatoCartella.collegata && store.root.path != locale.path) {
      n = await copiaArchivio(store.root, locale);
    }
    _fermaControllo();
    settings.cartellaPercorso = null;
    settings.cartellaSegnalibro = null;
    settings.cartellaNome = null;
    await settings.save();
    PatternLibrary.instance.scollega();
    await store.usaRadice(locale);
    stato = StatoCartella.dispositivo;
    inArrivo = 0;
    notifyListeners();
    return n;
  }

  /// Riprova ad aprire la cartella scelta (dopo che non era raggiungibile).
  Future<bool> riprova() async {
    final r = await _apri();
    if (r == null) {
      stato = StatoCartella.nonRaggiungibile;
      notifyListeners();
      return false;
    }
    await store.usaRadice(r);
    stato = StatoCartella.collegata;
    await PatternLibrary.instance.sincronizza(r);
    _avviaControllo();
    notifyListeners();
    unawaited(aggiorna());
    return true;
  }

  /// Controlla la cartella: chiede di scaricare ciò che manca e ricarica la galleria se è cambiata.
  Future<void> aggiorna() async {
    if (stato != StatoCartella.collegata || _controllo) return;
    _controllo = true;
    try {
      if (!await store.root.exists()) {
        stato = StatoCartella.nonRaggiungibile;
        _fermaControllo();
        return;
      }
      inArrivo = await PicturaNativo.scaricaCartella(store.root.path);
      await store.aggiornaSeCambiato();
      await PatternLibrary.instance.sincronizza(store.root);
      ultimoControllo = DateTime.now();
    } catch (_) {
      // si riproverà al prossimo controllo
    } finally {
      _controllo = false;
      notifyListeners();
    }
  }

  void _avviaControllo() {
    _fermaControllo();
    _timer = Timer.periodic(const Duration(seconds: 20), (_) => aggiorna());
    if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      try {
        _osserva = store.root.watch(recursive: true).listen((_) {
          _rinvio?.cancel();
          _rinvio = Timer(const Duration(milliseconds: 1500), () => aggiorna());
        }, onError: (_) {});
      } catch (_) {}
    }
  }

  void _fermaControllo() {
    _timer?.cancel();
    _timer = null;
    _rinvio?.cancel();
    _osserva?.cancel();
    _osserva = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      if (stato == StatoCartella.collegata) {
        aggiorna();
      } else if (stato == StatoCartella.nonRaggiungibile) {
        riprova();
      }
    }
  }

  @override
  void dispose() {
    _fermaControllo();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Copia i disegni da una cartella all'altra senza perdere niente: se lo stesso disegno
  /// c'è già, vince il più recente; cartelle della galleria e diario si uniscono.
  static Future<int> copiaArchivio(Directory da, Directory a, {bool eliminaOrigine = false}) async {
    if (!await a.exists()) await a.create(recursive: true);
    var n = 0;
    final copiati = <Directory>[];
    await for (final e in da.list()) {
      if (e is! Directory) continue;
      final meta = File('${e.path}${Platform.pathSeparator}meta.json');
      if (!await meta.exists()) continue;
      final id = e.uri.pathSegments.where((x) => x.isNotEmpty).last;
      final dest = Directory('${a.path}${Platform.pathSeparator}$id');
      if (await dest.exists()) {
        final mio = await _modificato(meta);
        final loro = await _modificato(File('${dest.path}${Platform.pathSeparator}meta.json'));
        if (loro != null && mio != null && !mio.isAfter(loro)) {
          copiati.add(e);
          continue;
        }
      }
      await _copiaCartella(e, dest);
      copiati.add(e);
      n++;
    }
    for (final nome in const ['cartelle.json', 'giorni.json']) {
      await _unisciElenco(File('${da.path}${Platform.pathSeparator}$nome'), File('${a.path}${Platform.pathSeparator}$nome'));
    }
    if (eliminaOrigine) {
      for (final d in copiati) {
        try {
          await d.delete(recursive: true);
        } catch (_) {}
      }
    }
    return n;
  }

  static Future<DateTime?> _modificato(File meta) async {
    try {
      final j = jsonDecode(await meta.readAsString()) as Map<String, dynamic>;
      return DateTime.tryParse((j['modified'] as String?) ?? '');
    } catch (_) {
      return null;
    }
  }

  static Future<void> _copiaCartella(Directory da, Directory a) async {
    if (!await a.exists()) await a.create(recursive: true);
    // meta.json per ultimo: finché non c'è, il disegno non compare (né qui né sugli altri dispositivi)
    File? meta;
    await for (final e in da.list()) {
      if (e is! File) continue;
      final nome = e.uri.pathSegments.last;
      if (nome == 'meta.json') {
        meta = e;
        continue;
      }
      await e.copy('${a.path}${Platform.pathSeparator}$nome');
    }
    if (meta != null) await meta.copy('${a.path}${Platform.pathSeparator}meta.json');
  }

  static Future<void> _unisciElenco(File da, File a) async {
    try {
      if (!await da.exists()) return;
      final mio = (jsonDecode(await da.readAsString()) as List).map((e) => e.toString()).toList();
      final loro = await a.exists()
          ? (jsonDecode(await a.readAsString()) as List).map((e) => e.toString()).toList()
          : <String>[];
      for (final x in mio) {
        if (!loro.contains(x)) loro.add(x);
      }
      await a.writeAsString(jsonEncode(loro), flush: true);
    } catch (_) {}
  }
}
