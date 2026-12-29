import 'dart:io';

import 'package:flutter/services.dart';

/// Cartella scelta da chi usa l'app, con il segnalibro che permette di riaprirla.
class CartellaScelta {
  final String percorso;
  final String nome;
  final String? segnalibro;
  const CartellaScelta(this.percorso, this.nome, this.segnalibro);
}

/// Funzioni native su iPhone, iPad, Mac e Android.
class PicturaNativo {
  static const _c = MethodChannel('pictura_nativo');

  static bool get disponibile => Platform.isIOS || Platform.isMacOS || Platform.isAndroid;

  /// Nome della località attuale (chiede il permesso la prima volta); null se non disponibile.
  static Future<String?> localita() async {
    if (!disponibile) return null;
    try {
      final r = await _c.invokeMethod<String>('localita');
      return (r == null || r.trim().isEmpty) ? null : r.trim();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  /// Fa scegliere una cartella (anche di iCloud Drive o di un altro servizio) e ne crea il segnalibro.
  static Future<CartellaScelta?> scegliCartella() async {
    if (!disponibile) return null;
    final r = await _c.invokeMapMethod<String, Object?>('scegliCartella');
    if (r == null) return null;
    return CartellaScelta(r['path'] as String, (r['nome'] as String?) ?? '', r['segnalibro'] as String?);
  }

  /// Riapre una cartella dal segnalibro; se il segnalibro va rinnovato, lo restituisce nuovo.
  static Future<CartellaScelta?> apriSegnalibro(String segnalibro) async {
    if (!disponibile) return null;
    try {
      final r = await _c.invokeMapMethod<String, Object?>('apriSegnalibro', {'segnalibro': segnalibro});
      if (r == null) return null;
      return CartellaScelta(r['path'] as String, (r['nome'] as String?) ?? '', r['segnalibro'] as String?);
    } on PlatformException {
      return null;
    }
  }

  /// Mostra il file nel Finder (Mac) o in Esplora file (Windows), già selezionato.
  static Future<void> mostraNelFinder(String percorso) async {
    if (Platform.isMacOS) {
      await _c.invokeMethod<void>('mostraNelFinder', {'path': percorso});
    } else if (Platform.isWindows) {
      final p = percorso.replaceAll('/', '\\');
      if (await Directory(p).exists()) {
        await Process.run('explorer.exe', [p]);
      } else {
        await Process.run('explorer.exe', ['/select,', p]);
      }
    } else if (Platform.isLinux) {
      await Process.run('xdg-open', [File(percorso).parent.path]);
    }
  }

  /// Chiede di scaricare i file della cartella non ancora presenti sul dispositivo
  /// (iCloud e altri servizi); restituisce quanti erano ancora da scaricare.
  static Future<int> scaricaCartella(String percorso) async {
    if (!disponibile) return 0;
    try {
      return await _c.invokeMethod<int>('scaricaCartella', {'path': percorso}) ?? 0;
    } on PlatformException {
      return 0;
    }
  }

  /// Avvisa il servizio di sincronizzazione che il contenuto della cartella è cambiato.
  static Future<void> segnalaModifica(String percorso) async {
    if (!disponibile) return;
    try {
      await _c.invokeMethod<void>('segnalaModifica', {'path': percorso});
    } on PlatformException {
      // non indispensabile
    }
  }

  /// Converte in PNG (sRGB, già raddrizzata) un'immagine che solo il sistema sa leggere, come HEIC.
  static Future<Uint8List?> inPng(Uint8List bytes) async {
    if (!disponibile) return null;
    try {
      return await _c.invokeMethod<Uint8List>('inPng', {'bytes': bytes});
    } on PlatformException {
      return null;
    }
  }
}
