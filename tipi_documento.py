"""Aggiunge agli Info.plist di iOS e macOS il tipo di documento di Pictura.
Su iPhone e iPad, insieme a «Supporta l'apertura sul posto», permette alla finestra
di scelta di File di consegnare all'app intere cartelle (come in Musicalia)."""
import plistlib
import sys

TIPO = 'it.colora.pictura.disegno'


def aggiorna(percorso, mac):
    with open(percorso, 'rb') as f:
        p = plistlib.load(f)
    p['UTExportedTypeDeclarations'] = [{
        'UTTypeIdentifier': TIPO,
        'UTTypeDescription': 'Disegno di Pictura',
        'UTTypeConformsTo': ['public.data', 'public.content'],
        'UTTypeTagSpecification': {'public.filename-extension': ['pictura']},
    }]
    p['CFBundleDocumentTypes'] = [{
        'CFBundleTypeName': 'Disegno di Pictura',
        'CFBundleTypeRole': 'Editor',
        'LSHandlerRank': 'Owner',
        'LSItemContentTypes': [TIPO],
    }]
    if not mac:
        p['UIFileSharingEnabled'] = True
        p['LSSupportsOpeningDocumentsInPlace'] = True
    with open(percorso, 'wb') as f:
        plistlib.dump(p, f)
    print('tipo di documento aggiunto a', percorso)


if __name__ == '__main__':
    aggiorna(sys.argv[1], False)
    aggiorna(sys.argv[2], True)
