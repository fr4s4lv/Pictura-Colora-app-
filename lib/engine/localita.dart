import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:geolocator_platform_interface/geolocator_platform_interface.dart';
import 'package:pictura_nativo/pictura_nativo.dart';

/// Nome della località in cui si trova il dispositivo, per il saluto della home.
/// Su iPhone, iPad, Mac e Android lo trova il sistema; su Windows la posizione viene dal
/// sistema e il nome da OpenStreetMap. Restituisce null se non è disponibile.
Future<String?> trovaLocalita() async {
  try {
    if (PicturaNativo.disponibile) {
      return await PicturaNativo.localita().timeout(const Duration(seconds: 25));
    }
    if (Platform.isWindows) return await _windows().timeout(const Duration(seconds: 25));
  } catch (_) {}
  return null;
}

Future<String?> _windows() async {
  final g = GeolocatorPlatform.instance;
  if (!await g.isLocationServiceEnabled()) return null;
  var perm = await g.checkPermission();
  if (perm == LocationPermission.denied) perm = await g.requestPermission();
  if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) return null;
  final pos = await g.getCurrentPosition(
    locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
  );
  final client = HttpClient()..userAgent = 'Pictura/1.0 (app per disegnare)';
  try {
    final uri = Uri.https('nominatim.openstreetmap.org', '/reverse', {
      'format': 'jsonv2',
      'lat': pos.latitude.toStringAsFixed(3),
      'lon': pos.longitude.toStringAsFixed(3),
      'zoom': '10',
      'accept-language': 'it',
    });
    final req = await client.getUrl(uri);
    final res = await req.close();
    if (res.statusCode != 200) return null;
    final j = jsonDecode(await res.transform(utf8.decoder).join());
    if (j is! Map) return null;
    final a = j['address'];
    if (a is! Map) return null;
    for (final k in ['city', 'town', 'village', 'municipality', 'county', 'state']) {
      final v = a[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  } finally {
    client.close(force: true);
  }
}

const _giorni = ['lunedì', 'martedì', 'mercoledì', 'giovedì', 'venerdì', 'sabato', 'domenica'];
const _mesi = [
  'gennaio', 'febbraio', 'marzo', 'aprile', 'maggio', 'giugno',
  'luglio', 'agosto', 'settembre', 'ottobre', 'novembre', 'dicembre',
];

/// «domenica 20 dicembre»
String dataEstesa(DateTime d) => '${_giorni[d.weekday - 1]} ${d.day} ${_mesi[d.month - 1]}';

/// Chiave del giorno, per non cercare la località più di una volta al giorno.
String chiaveGiorno(DateTime d) => '${d.year}-${d.month}-${d.day}';
