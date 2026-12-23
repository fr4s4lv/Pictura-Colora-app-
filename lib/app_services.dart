import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'engine/settings.dart';
import 'engine/patterns.dart';
import 'engine/store.dart';
import 'engine/sync_folder.dart';
import 'engine/textures.dart';

class AppServices {
  final BrushTextures textures;
  final AppSettings settings;
  final ArtworkStore store;

  /// Cartella dei disegni (sul dispositivo o sincronizzata).
  final CartellaDisegni cartella;

  AppServices._(this.textures, this.settings, this.store, this.cartella);

  static Future<AppServices> init() async {
    final dir = await _dataDir();
    if (!await dir.exists()) await dir.create(recursive: true);
    final settings = await AppSettings.load(dir);
    final textures = await BrushTextures.create();
    await PatternLibrary.instance.init(dataDir: dir);
    PatternLibrary.instance.modi = settings.motiviModi;
    final locale = Directory('${dir.path}/opere');
    final store = ArtworkStore(locale);
    final cartella = CartellaDisegni(settings, store, locale);
    await cartella.avvia();
    return AppServices._(textures, settings, store, cartella);
  }

  /// Servizi su una cartella qualsiasi (usato dai test e dalle anteprime).
  static Future<AppServices> inDirectory(Directory dir) async {
    if (!await dir.exists()) await dir.create(recursive: true);
    final settings = await AppSettings.load(dir);
    final textures = await BrushTextures.create();
    await PatternLibrary.instance.init(dataDir: dir);
    PatternLibrary.instance.modi = settings.motiviModi;
    final locale = Directory('${dir.path}/opere');
    final store = ArtworkStore(locale);
    await store.init();
    return AppServices._(textures, settings, store, CartellaDisegni(settings, store, locale));
  }

  /// Versione portatile per Windows: se accanto a colora.exe c'è il file
  /// «portable», i disegni e le impostazioni stanno nella cartella «Dati»
  /// accanto al programma (così tutto viaggia insieme, anche su chiavetta).
  static Future<Directory> _dataDir() async {
    if (Platform.isWindows) {
      final exeDir = File(Platform.resolvedExecutable).parent.path;
      if (await File('$exeDir\\portable').exists()) {
        return Directory('$exeDir\\Dati');
      }
    }
    return getApplicationSupportDirectory();
  }
}
