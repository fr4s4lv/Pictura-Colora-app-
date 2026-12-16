import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:super_drag_and_drop/super_drag_and_drop.dart';

import 'theme.dart';

final bool _inTest = Platform.environment.containsKey('FLUTTER_TEST');

/// File trascinato dentro l'app.
class FileRilasciato {
  final String nome;
  final Uint8List bytes;
  const FileRilasciato(this.nome, this.bytes);
}

/// Formati di file che si accettano quando non arriva il percorso (per esempio dall'app File su iPad).
final _formatiFile = <FileFormat>[
  Formats.png,
  Formats.jpeg,
  Formats.gif,
  Formats.webp,
  Formats.bmp,
  Formats.tiff,
  Formats.heic,
  Formats.heif,
  Formats.ico,
  Formats.svg,
  Formats.pdf,
];

/// Zona in cui si possono trascinare file dal Finder, da Esplora file o dall'app File (iPad).
class ZonaRilascio extends StatefulWidget {
  final Widget child;
  final String messaggio;
  final bool abilitata;
  final Future<void> Function(List<FileRilasciato> file) onFile;
  const ZonaRilascio({super.key, required this.child, required this.messaggio, required this.onFile, this.abilitata = true});

  @override
  State<ZonaRilascio> createState() => _ZonaRilascioState();
}

class _ZonaRilascioState extends State<ZonaRilascio> {
  bool _sopra = false;

  Future<FileRilasciato?> _leggi(DropItem item) async {
    final reader = item.dataReader;
    if (reader == null) return null;
    final suggerito = await reader.getSuggestedName();
    // dal computer arriva il percorso del file: si legge direttamente, qualunque sia il formato
    if (reader.canProvide(Formats.fileUri)) {
      final c = Completer<Uri?>();
      reader.getValue<Uri>(Formats.fileUri, (v) => c.complete(v), onError: (_) => c.complete(null));
      final uri = await c.future;
      if (uri != null) {
        try {
          final f = File(uri.toFilePath());
          if (await f.exists()) return FileRilasciato(f.uri.pathSegments.last, await f.readAsBytes());
        } catch (_) {}
      }
    }
    for (final formato in _formatiFile) {
      if (!reader.canProvide(formato)) continue;
      final c = Completer<FileRilasciato?>();
      reader.getFile(formato, (file) async {
        try {
          final bytes = await file.readAll();
          c.complete(FileRilasciato(file.fileName ?? suggerito ?? 'Immagine', bytes));
        } catch (_) {
          c.complete(null);
        }
      }, onError: (_) => c.complete(null));
      final r = await c.future;
      if (r != null) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    // nei test automatici il trascinamento del sistema non c'è
    if (!widget.abilitata || _inTest) return widget.child;
    return DropRegion(
      formats: [Formats.fileUri, ..._formatiFile],
      hitTestBehavior: HitTestBehavior.translucent,
      onDropOver: (e) => e.session.allowedOperations.contains(DropOperation.copy) ? DropOperation.copy : DropOperation.none,
      onDropEnter: (_) => setState(() => _sopra = true),
      onDropLeave: (_) => setState(() => _sopra = false),
      onDropEnded: (_) {
        if (mounted && _sopra) setState(() => _sopra = false);
      },
      onPerformDrop: (e) async {
        final letti = <FileRilasciato>[];
        for (final item in e.session.items) {
          final f = await _leggi(item);
          if (f != null) letti.add(f);
        }
        if (mounted) setState(() => _sopra = false);
        if (letti.isNotEmpty) unawaited(Future<void>.microtask(() => widget.onFile(letti)));
      },
      child: Stack(children: [
        widget.child,
        if (_sopra)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                margin: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Studio.accent.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Studio.accent, width: 3),
                ),
                child: Center(
                  child: StudioPanel(
                    radius: 18,
                    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(Icons.file_download_outlined, color: Studio.accent, size: 30),
                      const SizedBox(width: 12),
                      Text(widget.messaggio, style: Studio.body.copyWith(fontWeight: FontWeight.w600, fontSize: 16)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}
