#!/bin/bash
# avvio dell'app su un tablet simulato, con qualche schermata
P=it.colora.colora
mkdir -p prova
adb(){ timeout 60 "$(which adb)" "$@"; }
foto(){ adb exec-out screencap -p > "prova/$1.png"; }
tocca(){
  adb shell uiautomator dump /sdcard/ui.xml > /dev/null 2>&1; adb pull /sdcard/ui.xml prova/ui.xml > /dev/null 2>&1
  python3 - "$1" <<'PY'
import re, subprocess, sys
t = open('prova/ui.xml', encoding='utf-8').read()
for n in re.findall(r'<node [^>]*>', t):
    v = ' '.join(re.findall(r'(?:text|content-desc)="([^"]*)"', n))
    if sys.argv[1] in v:
        x0, y0, x1, y1 = map(int, re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', n).groups())
        subprocess.call(['adb', 'shell', 'input', 'tap', str((x0 + x1) // 2), str((y0 + y1) // 2)])
        print('toccato', v); break
else:
    print('non trovato', sys.argv[1])
PY
}
adb shell wm size 1280x800; adb shell wm density 160
adb install -r dist/Pictura.apk > prova/installazione.txt 2>&1
adb shell pm grant $P android.permission.ACCESS_COARSE_LOCATION
adb shell appops set $P MANAGE_EXTERNAL_STORAGE allow
adb logcat -c
(timeout 600 "$(which adb)" logcat > prova/tutto.txt &)
adb shell am start -W -n $P/.MainActivity $EXTRA > prova/avvio.txt 2>&1
sleep 40; foto 1-home
tocca "Nuovo foglio" | tee -a prova/tocchi.txt; sleep 6; foto 2-nuovo
tocca "Crea" | tee -a prova/tocchi.txt; sleep 15; foto 3-foglio
adb shell input swipe 500 300 800 550 600; sleep 3; foto 4-tratto
adb shell pidof $P > prova/pid.txt
grep -E "flutter|AndroidRuntime|FATAL|DEBUG|pictura|colora|super_native|libc" prova/tutto.txt | tail -400 > prova/logcat.txt; rm -f prova/tutto.txt
exit 0
