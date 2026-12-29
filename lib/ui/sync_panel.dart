import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pictura_nativo/pictura_nativo.dart';

import '../app_services.dart';
import '../engine/sync_folder.dart';
import 'dialogs.dart';
import 'theme.dart';

IconData iconaCartella(CartellaDisegni c) => switch (c.stato) {
      StatoCartella.dispositivo => Icons.cloud_outlined,
      StatoCartella.nonRaggiungibile => Icons.cloud_off_rounded,
      StatoCartella.collegata => c.inArrivo > 0 ? Icons.cloud_sync_rounded : Icons.cloud_done_rounded,
    };

String _ora(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

String _dove(CartellaDisegni c) => c.stato == StatoCartella.collegata ? 'nella cartella «${c.nome}»' : 'su questo dispositivo';

/// Finestra della cartella dei disegni: dove sono, scelta della cartella sincronizzata, aggiornamento.
Future<void> mostraCartellaDisegni(BuildContext context, AppServices app) {
  final c = app.cartella;
  final desktop = Platform.isMacOS || Platform.isWindows || Platform.isLinux;
  return showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: c,
      builder: (ctx, _) {
        final (icona, colore, testo) = switch (c.stato) {
          StatoCartella.dispositivo => (
              Icons.smartphone_rounded,
              Studio.textDim,
              'I disegni sono salvati solo su questo dispositivo.'
            ),
          StatoCartella.collegata => (
              iconaCartella(c),
              Studio.accent,
              'I disegni sono nella cartella «${c.nome}» e il servizio che la gestisce li tiene uguali '
                  'su tutti i dispositivi che la usano.'
            ),
          StatoCartella.nonRaggiungibile => (
              Icons.cloud_off_rounded,
              Colors.redAccent,
              'La cartella «${c.nome}» adesso non è raggiungibile: il drive potrebbe non essere collegato '
                  'o il permesso potrebbe essere scaduto. Nel frattempo si usano i disegni di questo dispositivo.'
            ),
        };
        return AlertDialog(
          title: const Text('Cartella dei disegni'),
          content: SizedBox(
            width: 500,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(icona, color: colore, size: 30),
                  const SizedBox(width: 12),
                  Expanded(child: Text(testo, style: Studio.body)),
                ]),
                if (c.stato == StatoCartella.collegata) ...[
                  const SizedBox(height: 8),
                  Text(
                    [
                      '${app.store.items.length} disegni',
                      if (c.ultimoControllo != null) 'ultimo controllo alle ${_ora(c.ultimoControllo!)}',
                      if (c.inArrivo > 0) '${c.inArrivo} file in arrivo dal drive',
                    ].join(' · '),
                    style: Studio.body.copyWith(color: Studio.textDim, fontSize: 12.5),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Per vedere gli stessi disegni su Mac, Windows, iPad, iPhone e Android, scegliere la stessa cartella '
                  'su tutti: in iCloud Drive (consigliato), OneDrive, Google Drive, Dropbox o MEGA. '
                  'Sul computer deve essere installato il programma del servizio, che tiene la cartella sincronizzata. '
                  '${Platform.isAndroid ? 'Su Android serve un\'app che copi quella cartella nella memoria del dispositivo '
                      '(per esempio MEGA, Autosync o FolderSync): poi si sceglie qui la cartella copiata. ' : ''}'
                  'Dentro la cartella scelta si crea «Pictura».',
                  style: Studio.body.copyWith(color: Studio.textDim, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Text(
                  'Se lo stesso disegno viene modificato su due dispositivi prima che il drive li allinei, '
                  'non si perde niente: le modifiche più vecchie diventano una «copia in conflitto».',
                  style: Studio.body.copyWith(color: Studio.textDim, fontSize: 13),
                ),
                const SizedBox(height: 16),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  FilledButton.icon(
                    onPressed: () => _scegli(ctx, app),
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: Text(c.scelta ? 'Scegli un\'altra cartella…' : 'Scegli la cartella…'),
                  ),
                  if (c.stato == StatoCartella.collegata)
                    OutlinedButton.icon(
                      onPressed: () async {
                        await c.aggiorna();
                        if (ctx.mounted) showMessage(ctx, 'Cartella controllata: ${app.store.items.length} disegni');
                      },
                      icon: const Icon(Icons.sync_rounded),
                      label: const Text('Aggiorna adesso'),
                    ),
                  if (c.stato == StatoCartella.collegata && desktop)
                    OutlinedButton.icon(
                      onPressed: () => PicturaNativo.mostraNelFinder(app.store.root.path),
                      icon: const Icon(Icons.folder_open_rounded),
                      label: Text(etichettaMostraFile),
                    ),
                  if (c.stato == StatoCartella.nonRaggiungibile)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final ok = await c.riprova();
                        if (ctx.mounted) {
                          showMessage(ctx, ok ? 'Cartella di nuovo raggiungibile' : 'La cartella non è ancora raggiungibile');
                        }
                      },
                      icon: const Icon(Icons.refresh_rounded),
                      label: const Text('Riprova'),
                    ),
                  if (c.scelta)
                    TextButton.icon(
                      onPressed: () => _tornaAlDispositivo(ctx, app),
                      icon: const Icon(Icons.smartphone_rounded),
                      label: const Text('Usa solo questo dispositivo'),
                    ),
                ]),
              ]),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Chiudi'))],
        );
      },
    ),
  );
}

Future<void> _scegli(BuildContext context, AppServices app) async {
  final c = app.cartella;
  final CartellaScelta? scelta;
  try {
    scelta = await c.scegli();
  } catch (e) {
    if (context.mounted) {
      final motivo = e is PlatformException ? (e.message ?? e.code) : '$e';
      showMessage(context, 'Non è stato possibile scegliere la cartella: $motivo');
    }
    return;
  }
  if (!context.mounted) return;
  if (scelta == null) {
    showMessage(context, 'Nessuna cartella scelta.');
    return;
  }
  var t = Trasferimento.nessuno;
  final n = app.store.items.length;
  if (n > 0) {
    final r = await showDialog<Trasferimento>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(n == 1 ? 'C\'è un disegno ${_dove(c)}' : 'Ci sono $n disegni ${_dove(c)}'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, Trasferimento.sposta),
            child: const ListTile(
              leading: Icon(Icons.drive_file_move_outline),
              title: Text('Spostali nella nuova cartella'),
              subtitle: Text('Consigliato: così ci sono una volta sola'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, Trasferimento.copia),
            child: const ListTile(
              leading: Icon(Icons.copy_all_rounded),
              title: Text('Copiali'),
              subtitle: Text('Restano anche dove sono adesso'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, Trasferimento.nessuno),
            child: const ListTile(
              leading: Icon(Icons.block_rounded),
              title: Text('Lasciali dove sono'),
              subtitle: Text('Nella nuova cartella si vedono solo i disegni che contiene già'),
            ),
          ),
        ],
      ),
    );
    if (r == null || !context.mounted) return;
    t = r;
  }
  try {
    final copiati = await withBusy(context, c.usa(scelta, t),
        message: t == Trasferimento.nessuno ? 'Apertura della cartella…' : 'Trasferimento dei disegni…');
    if (!context.mounted) return;
    final quanti = app.store.items.length;
    showMessage(
        context,
        'Cartella «${c.nome}» collegata: $quanti disegni'
        '${copiati > 0 ? ' ($copiati ${t == Trasferimento.sposta ? 'spostati' : 'copiati'})' : ''}.');
  } catch (e) {
    if (context.mounted) showMessage(context, 'Non è stato possibile usare la cartella: $e');
  }
}

Future<void> _tornaAlDispositivo(BuildContext context, AppServices app) async {
  final c = app.cartella;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Usare solo questo dispositivo?'),
      content: Text(c.stato == StatoCartella.collegata
          ? 'I disegni restano nella cartella «${c.nome}». Si possono anche copiare su questo dispositivo.'
          : 'La cartella «${c.nome}» non verrà più usata; i disegni che contiene restano lì.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
        if (c.stato == StatoCartella.collegata)
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Copiali e usa il dispositivo')),
        FilledButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Usa il dispositivo')),
      ],
    ),
  );
  if (r == null || !context.mounted) return;
  try {
    final n = await withBusy(context, c.usaDispositivo(copia: r), message: 'Un momento…');
    if (context.mounted) {
      showMessage(context, n > 0 ? '$n disegni copiati su questo dispositivo' : 'Ora si usano i disegni di questo dispositivo');
    }
  } catch (e) {
    if (context.mounted) showMessage(context, 'Operazione non riuscita: $e');
  }
}

/// Avviso nella galleria quando la cartella sincronizzata non è raggiungibile.
class AvvisoCartella extends StatelessWidget {
  final AppServices app;
  const AvvisoCartella({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app.cartella,
      builder: (context, _) {
        if (app.cartella.stato != StatoCartella.nonRaggiungibile) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: StudioPanel(
            radius: 16,
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            child: Row(children: [
              const Icon(Icons.cloud_off_rounded, color: Colors.redAccent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'La cartella «${app.cartella.nome}» non è raggiungibile: ora si vedono i disegni di questo dispositivo.',
                  style: Studio.body,
                ),
              ),
              TextButton(onPressed: () => mostraCartellaDisegni(context, app), child: const Text('Risolvi')),
            ]),
          ),
        );
      },
    );
  }
}
