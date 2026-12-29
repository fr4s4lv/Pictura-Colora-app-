#!/bin/bash
# quando e perché si chiude il tablet simulato
P=it.colora.colora; mkdir -p prova
adb(){ timeout 40 "$(which adb)" "$@"; }
adb shell wm size 1280x800; adb shell wm density 160
adb install -r dist/Pictura.apk > prova/installazione.txt 2>&1
adb shell pm grant $P android.permission.ACCESS_COARSE_LOCATION
(timeout 300 "$(which adb)" logcat -T 1 > prova/tutto.txt &)
adb shell am start -W -n $P/.MainActivity > prova/avvio.txt 2>&1
for i in $(seq 1 30); do
  echo "$(date +%T) $(free -m | awk 'NR==2{print "liberi " $7}') emu $(ps -eo rss,comm | grep -i qemu | awk '{print int($1/1024)}' | tr '\n' ' ') app $(adb shell dumpsys meminfo $P 2>/dev/null | grep -E 'TOTAL PSS|Graphics:' | tr -s ' ' | tr '\n' ' ')" >> prova/memoria.txt
  [ $((i % 3)) = 0 ] && adb exec-out screencap -p > prova/s$(printf %02d $i).png
  adb get-state > /dev/null 2>&1 || break
  sleep 1
done
sudo dmesg | tail -40 > prova/dmesg.txt
tail -300 prova/tutto.txt > prova/coda.txt; grep -E "flutter|FATAL|DEBUG|lmkd|lowmem" prova/tutto.txt | tail -100 > prova/logcat.txt; rm prova/tutto.txt
exit 0
