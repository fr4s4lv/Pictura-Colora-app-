#!/bin/bash
# Prepara il progetto Pictura su Mac (iOS/iPadOS + macOS) e, se serve, anche Windows.
# Uso: aprire il Terminale nella cartella del progetto e lanciare:  bash prepara_mac.sh
set -e
cd "$(dirname "$0")"

echo "▶ Creo le cartelle delle piattaforme (iOS, macOS, Windows)…"
flutter create --platforms=ios,macos,windows --org it.colora --project-name colora .

PB=/usr/libexec/PlistBuddy
setbool () { $PB -c "Set :$2 $3" "$1" 2>/dev/null || $PB -c "Add :$2 bool $3" "$1"; }
setstr ()  { $PB -c "Set :$2 $3" "$1" 2>/dev/null || $PB -c "Add :$2 string $3" "$1"; }

echo "▶ Permessi macOS (apertura/salvataggio file e download da internet)…"
for f in macos/Runner/DebugProfile.entitlements macos/Runner/Release.entitlements; do
  setbool "$f" com.apple.security.files.user-selected.read-write true
  setbool "$f" com.apple.security.files.bookmarks.app-scope true
  setbool "$f" com.apple.security.network.client true
  setbool "$f" com.apple.security.personal-information.photos-library true
done
MPL=macos/Runner/Info.plist
setstr "$MPL" NSPhotoLibraryUsageDescription "Pictura salva i disegni nella libreria Foto."
setstr "$MPL" NSPhotoLibraryAddUsageDescription "Pictura salva i disegni nella libreria Foto."
echo "▶ macOS 11 come minimo (salvataggio in Foto)…"
FT="$(dirname "$(dirname "$(command -v flutter)")")/packages/flutter_tools/templates/cocoapods/Podfile-macos"
[ -f macos/Podfile ] || cp "$FT" macos/Podfile
sed -i '' "s/^# *platform :osx.*/platform :osx, '11.0'/; s/^platform :osx.*/platform :osx, '11.0'/" macos/Podfile || true
sed -i '' 's/MACOSX_DEPLOYMENT_TARGET = [0-9.]*;/MACOSX_DEPLOYMENT_TARGET = 11.0;/g' macos/Runner.xcodeproj/project.pbxproj || true

echo "▶ Impostazioni iOS/iPadOS…"
PL=ios/Runner/Info.plist
setstr  "$PL" CFBundleDisplayName "Pictura"
setstr  "$PL" NSPhotoLibraryUsageDescription "Pictura apre le immagini da colorare dalla libreria Foto."
setstr  "$PL" NSPhotoLibraryAddUsageDescription "Pictura salva i disegni nella libreria Foto."
setbool "$PL" UIFileSharingEnabled true
setbool "$PL" LSSupportsOpeningDocumentsInPlace true

echo "▶ Nome dell'app su macOS…"
sed -i '' 's/^PRODUCT_NAME = .*/PRODUCT_NAME = Pictura/' macos/Runner/Configs/AppInfo.xcconfig || true
python3 tipi_documento.py ios/Runner/Info.plist macos/Runner/Info.plist || true

echo "▶ Scarico i pacchetti…"
flutter pub get
dart run flutter_launcher_icons -f icone_apple.yaml

echo ""
echo "✅ Fatto. Ora puoi:"
echo "   • iPad/iPhone collegato:  flutter run -d <dispositivo>   (oppure apri ios/Runner.xcworkspace in Xcode)"
echo "   • Mac:                    flutter run -d macos   oppure   flutter build macos --release"
echo "   • IPA per LiveContainer:  bash make_ipa.sh"
