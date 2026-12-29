#!/bin/bash
# avvio dell'app su un tablet simulato, con qualche schermata
mkdir -p prova
adb install -r dist/Pictura.apk > prova/installazione.txt 2>&1
adb logcat -c
adb shell monkey -p it.colora.colora -c android.intent.category.LAUNCHER 1
sleep 40
adb exec-out screencap -p > prova/1-avvio.png
adb shell input keyevent KEYCODE_BACK
sleep 1
adb shell monkey -p it.colora.colora -c android.intent.category.LAUNCHER 1
adb shell appops set it.colora.colora MANAGE_EXTERNAL_STORAGE allow
sleep 12
adb exec-out screencap -p > prova/2-home.png
adb shell uiautomator dump /sdcard/ui.xml && adb pull /sdcard/ui.xml prova/ui.xml
adb shell pidof it.colora.colora > prova/pid.txt
adb logcat -d | grep -E "flutter|AndroidRuntime|FATAL|pictura|colora|super_native" | tail -300 > prova/logcat.txt
exit 0
