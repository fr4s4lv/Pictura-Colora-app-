# Pictura – v1

App per colorare e disegnare su **iPhone, iPad, Mac, Windows e Android**, scritta in Flutter (un solo codice, compilato in modo nativo su ogni piattaforma).

## Cosa fa

- **Disegnare da zero** su 12 carte: bianco liscio, avorio, carta da disegno, carta per acquerello, tela, kraft, cartoncino nero, lavagna, quadretti, righe, puntinata, trasparente. Formati A4 verticale/orizzontale, quadrato, 4:3, 16:9, 9:16.
- **Picturare disegni importati**: immagini (PNG, JPEG, HEIC, WebP…) e PDF (con scelta della pagina), dalle Foto, dai File o scaricati da un indirizzo internet. Opzione «Pulisci le linee» per i disegni scansionati o scaricati.
- **12 disegni da colorare inclusi**: mandala, rosone, farfalla, fiore, pesce, casetta, paesaggio, vetrata, cuori, esagoni, stelle e lune.
- **37 strumenti** in 6 famiglie, con anteprima del tratto:
  - Matite: HB, morbida 4B, colorata, acquerellabile, pastello a cera, pastello a olio, gessetto, carboncino
  - Penne: sfera, gel, fineliner, pennino a china, calligrafica, tecnica, stilografica
  - Pennarelli: classico, punta fine, a scalpello, marker ad alcool, a pennello, evidenziatore, coprente
  - Pennelli: tondo, piatto, acquerello, acrilico, olio, tempera, rullo
  - Effetti: aerografo, spray, glitter, neon, velatura morbida
  - Gomme: gomma, gomma morbida, gomma pane
- **Secchiello** (pieno, effetto pastello, sfumato), **contagocce**.
- **Modalità libera** e **modalità guidata**: in guidata il tratto non esce dalla zona in cui è iniziato e un tocco veloce colora l'intera zona con lo strumento scelto.
- **Apple Pencil e penne** (Surface Pen ecc.): pressione, palm rejection automatica (quando si usa la penna, il dito sposta e ingrandisce il foglio), il lato gomma della penna cancella.
- **Spirografo**: le 18 ruote del set originale (24–84 denti), gli anelli 144/96 e 150/105 (dentro e fuori), le barre 144 e 150, ogni ruota anche come pezzo fisso, più triangolo, quadrato e ovale stile Super Spirograph. Si fa girare la ruota trascinando il dito/penna attorno al pezzo, oppure «Disegna tutto». «±1 dente» sposta la ruota senza disegnare.
- Annulla/ripeti (anche tocco con due dita), zoom e spostamento (due dita, rotella, trackpad), salvataggio automatico, galleria, esportazione PNG e condivisione.

## Preparazione su Mac (iPhone, iPad, Mac)

Serve Flutter installato (https://docs.flutter.dev/get-started/install/macos) più Xcode e CocoaPods.

```bash
cd percorso/della/cartella/colora
bash prepara_mac.sh          # una volta sola: crea i progetti iOS/macOS/Windows e scarica i pacchetti
flutter run -d macos         # prova sul Mac
flutter run                  # prova su iPad/iPhone collegato (sceglie il dispositivo)
bash make_ipa.sh             # crea Pictura.ipa per LiveContainer
```

## Windows: installer e versione portatile

**Strada 1 – sul PC (Surface):** servono Flutter, Visual Studio 2022 con «Sviluppo di applicazioni desktop con C++», la **Modalità sviluppatore** attiva (Impostazioni → Sistema → Per sviluppatori) e, per l'installer, Inno Setup 6. Doppio clic su `prepara_windows.bat`: nella cartella `dist` compaiono `Pictura-Setup.exe` e `Pictura-portatile.zip`.

**Strada 2 – automatica con GitHub:** caricando il progetto in un repository GitHub, il flusso `.github/workflows/windows.yml` compila tutto sui server di GitHub (senza installare nulla) e mette a disposizione `Pictura-Setup.exe` e `Pictura-portatile.zip` nella scheda *Actions* → ultima esecuzione → *Artifacts*.

La versione portatile contiene il file `portable`: in quel caso disegni e impostazioni vengono salvati nella cartella `Dati` accanto a `colora.exe`, quindi tutto si può copiare su una chiavetta.

## iPhone, iPad e Mac senza Xcode

Il flusso `.github/workflows/apple.yml` compila su un Mac di GitHub `Pictura.ipa` (per LiveContainer) e `Pictura-Mac.zip` (app per Mac, anche Intel). Si scaricano dalla scheda *Actions* → ultima esecuzione → *Artifacts*. L'app per Mac non è firmata: la prima volta clic destro → Apri (oppure Impostazioni di Sistema → Privacy e sicurezza → Apri comunque).

## Android

Il flusso `.github/workflows/android.yml` compila `Pictura.apk` (scheda *Actions* → ultima esecuzione → *Artifacts*). Si apre sul telefono o tablet consentendo l'installazione da quella fonte. Il progetto Android viene creato al momento e completato da `prepara_android.py` (nome, permessi, firma).

L'APK è firmato con la chiave di prova `android_extra/pictura-prova.jks`, sempre la stessa, così gli aggiornamenti si installano sopra la versione precedente. Per una chiave propria: segreti del repository `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` (cambiandola, la versione già installata va prima disinstallata).

## Struttura

```
lib/
  main.dart, app_services.dart
  engine/   motore: pennelli, texture, tratti, riempimenti, zone, documento, archivio, spirografo, carte, disegni inclusi
  ui/       interfaccia: galleria, editor, area di disegno, pannelli strumenti, colori, importazione, finestre
```

Se la compilazione segnala errori, basta copiare il messaggio e mandarlo.
