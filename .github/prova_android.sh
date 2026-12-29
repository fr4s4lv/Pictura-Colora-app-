#!/bin/bash
P=it.colora.colora; mkdir -p prova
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
        print('toccato', v[:80]); break
else:
    print('non trovato', sys.argv[1], '|', ' / '.join(re.findall(r'(?:text|content-desc)="([^"]+)"', t))[:900])
PY
}
adb shell settings put global hide_error_dialogs 1
adb shell wm size 1280x800; adb shell wm density 160
adb install -r dist/Pictura.apk > prova/installazione.txt 2>&1
adb shell pm grant $P android.permission.ACCESS_COARSE_LOCATION
adb shell appops set $P MANAGE_EXTERNAL_STORAGE allow
adb logcat -c
adb shell am start -W -n $P/.MainActivity > prova/avvio.txt 2>&1
sleep 40; foto 1-home
tocca "Cartella dei disegni" | tee -a prova/tocchi.txt; sleep 4; foto 2-cartella
adb shell input keyevent KEYCODE_BACK; sleep 2
tocca "Nuovo foglio" | tee -a prova/tocchi.txt; sleep 6; foto 3-nuovo
tocca "Crea" | tee -a prova/tocchi.txt; sleep 15; foto 4-foglio
adb shell input swipe 450 300 800 550 700; sleep 1; adb shell input swipe 800 300 450 550 700; sleep 3; foto 5-tratto
adb shell input keyevent KEYCODE_BACK; sleep 12; foto 6-galleria
adb shell pidof $P > prova/pid.txt
adb shell dumpsys meminfo $P > prova/memoria.txt
adb logcat -d | grep -E "flutter|AndroidRuntime|FATAL" | tail -200 > prova/logcat.txt
exit 0
