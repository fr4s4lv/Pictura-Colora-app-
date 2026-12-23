import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import 'app_services.dart';
import 'ui/home_screen.dart';
import 'engine/plates.dart';
import 'ui/theme.dart';

bool get _isDesktop => !kIsWeb && (Platform.isMacOS || Platform.isWindows || Platform.isLinux);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (_isDesktop) {
    await windowManager.ensureInitialized();
    final options = WindowOptions(
      title: 'Pictura',
      size: Size(1440, 920),
      minimumSize: Size(960, 640),
      center: true,
      backgroundColor: Studio.bgDeep,
    );
    windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.maximize();
      await windowManager.show();
      await windowManager.focus();
    });
  }
  final app = await AppServices.init();
  Studio.apply(app.settings.themeMode, WidgetsBinding.instance.platformDispatcher.platformBrightness);
  runApp(PicturaApp(app: app));
  // le tavole dei corsi servono solo nelle lezioni: si caricano dopo, senza far aspettare
  unawaited(loadPlates());
}

class PicturaApp extends StatefulWidget {
  final AppServices app;
  const PicturaApp({super.key, required this.app});

  @override
  State<PicturaApp> createState() => _PicturaAppState();
}

class _PicturaAppState extends State<PicturaApp> with WidgetsBindingObserver {
  AppServices get app => widget.app;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    app.settings.addListener(_aggiornaTema);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    app.settings.removeListener(_aggiornaTema);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _aggiornaTema();

  /// Applica il tema scelto e ridisegna tutta l'interfaccia, senza perdere la schermata aperta.
  void _aggiornaTema() {
    if (!Studio.apply(app.settings.themeMode, WidgetsBinding.instance.platformDispatcher.platformBrightness)) return;
    setState(() {});
    void visit(Element e) {
      e.markNeedsBuild();
      e.visitChildren(visit);
    }

    WidgetsBinding.instance.rootElement?.visitChildren(visit);
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDesktop) {
      SystemChrome.setSystemUIOverlayStyle(Studio.isLight ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light);
    }
    return MaterialApp(
      title: 'Pictura',
      debugShowCheckedModeBanner: false,
      theme: Studio.theme(),
      home: HomeScreen(app: app),
    );
  }
}
