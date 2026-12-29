"""Completa il progetto Android creato da «flutter create»: nome, permessi e firma.

La firma dev'essere sempre la stessa, altrimenti Android rifiuta gli aggiornamenti e
costringe a disinstallare l'app (perdendo i disegni). Si usa la chiave di prova in
android_extra, oppure quella propria indicata con le variabili ANDROID_KEYSTORE,
ANDROID_KEYSTORE_PASSWORD, ANDROID_KEY_ALIAS e ANDROID_KEY_PASSWORD.

Uso: python3 prepara_android.py   (dalla cartella del progetto, dopo flutter create)
"""
import json
import os
import re
from urllib.parse import unquote, urlparse

RADICE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(RADICE, 'android', 'app')

PERMESSI = '''
    <uses-permission android:name="android.permission.INTERNET" />
    <uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
    <!-- cartella dei disegni sincronizzata: l'app legge e scrive una cartella scelta da chi la usa -->
    <uses-permission android:name="android.permission.MANAGE_EXTERNAL_STORAGE" tools:ignore="ScopedStorage" />
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" tools:replace="android:maxSdkVersion" />
    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29" tools:replace="android:maxSdkVersion" />
    <uses-feature android:name="android.hardware.location" android:required="false" />
    <uses-feature android:name="android.hardware.touchscreen" android:required="false" />
'''


def manifesto():
    f = os.path.join(APP, 'src', 'main', 'AndroidManifest.xml')
    t = open(f, encoding='utf-8').read()
    if 'MANAGE_EXTERNAL_STORAGE' in t:
        return
    t = re.sub(r'<manifest ([^>]*)>', r'<manifest \1 xmlns:tools="http://schemas.android.com/tools">' + PERMESSI, t, count=1)
    t = re.sub(r'android:label="[^"]*"', 'android:label="Pictura"', t, count=1)
    t = t.replace('<application', '<application\n        android:requestLegacyExternalStorage="true"\n        android:largeHeap="true"', 1)
    # motore grafico Skia: con Impeller il tablet simulato si chiude ai primi fotogrammi
    t = t.replace('</application>', '    <meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="false" />\n    </application>', 1)
    open(f, 'w', encoding='utf-8').write(t)


def gradle():
    f = os.path.join(APP, 'build.gradle.kts')
    t = open(f, encoding='utf-8').read()
    if 'create("pictura")' in t:
        return
    chiave = os.environ.get('ANDROID_KEYSTORE') or os.path.join(RADICE, 'android_extra', 'pictura-prova.jks')
    parola = os.environ.get('ANDROID_KEYSTORE_PASSWORD') or 'pictura-prova'
    alias = os.environ.get('ANDROID_KEY_ALIAS') or 'pictura'
    parola_chiave = os.environ.get('ANDROID_KEY_PASSWORD') or parola

    def k(s):
        return json.dumps(s).replace('$', '\\$')

    firma = f'''signingConfigs {{
        create("pictura") {{
            storeFile = file({k(chiave)})
            storePassword = {k(parola)}
            keyAlias = {k(alias)}
            keyPassword = {k(parola_chiave)}
        }}
    }}

    buildTypes {{'''
    t, n1 = re.subn(r'buildTypes\s*\{', lambda _: firma, t, count=1)
    # niente riduzione del codice: alcune librerie native cercano le loro classi per nome
    t, n2 = re.subn(r'signingConfig = signingConfigs.getByName\("debug"\)',
                    'signingConfig = signingConfigs.getByName("pictura")\n'
                    '            isMinifyEnabled = false\n            isShrinkResources = false', t, count=1)
    if not (n1 and n2):
        raise SystemExit('build.gradle.kts diverso dal previsto:\n' + t)
    open(f, 'w', encoding='utf-8').write(t)


def radice():
    """Alcuni pacchetti dichiarano una versione vecchia dell'SDK, rifiutata dalle librerie recenti."""
    f = os.path.join(os.path.dirname(APP), 'build.gradle.kts')
    t = open(f, encoding='utf-8').read()
    if 'compileSdk minimo' in t:
        return
    t = '''// compileSdk minimo per tutti i pacchetti
subprojects {
    afterEvaluate {
        val android = extensions.findByName("android") ?: return@afterEvaluate
        val leggi = android.javaClass.methods.firstOrNull { it.name == "getCompileSdk" && it.parameterCount == 0 }
        val scrivi = android.javaClass.methods.firstOrNull { it.name == "setCompileSdk" && it.parameterCount == 1 }
        if (leggi != null && scrivi != null && ((leggi.invoke(android) as? Int) ?: 0) < 36) scrivi.invoke(android, 36)
    }
}

''' + t
    open(f, 'w', encoding='utf-8').write(t)



def trascinamento():
    """I pacchetti del trascinamento usano un comando tolto da Gradle 9: si passa a quello nuovo."""
    with open(os.path.join(RADICE, '.dart_tool', 'package_config.json'), encoding='utf-8') as f:
        pacchetti = {p['name']: p['rootUri'] for p in json.load(f)['packages']}
    for nome in ('irondash_engine_context', 'super_native_extensions'):
        f = os.path.join(unquote(urlparse(pacchetti[nome]).path), 'cargokit', 'gradle', 'plugin.gradle')
        t = open(f, encoding='utf-8').read()
        if 'ExecOperations' in t or 'project.exec' not in t:
            continue
        t, n = re.subn(r'(abstract )?class CargoKitBuildTask extends DefaultTask \{',
                       'abstract class CargoKitBuildTask extends DefaultTask {\n\n    @javax.inject.Inject\n'
                       '    abstract org.gradle.process.ExecOperations getEsecuzione()', t, count=1)
        if not n:
            raise SystemExit('cargokit diverso dal previsto: ' + f)
        open(f, 'w', encoding='utf-8').write(t.replace('project.exec {', 'esecuzione.exec {'))
        print('adattato', nome)


manifesto()
gradle()
radice()
trascinamento()
print('progetto Android di Pictura pronto')
