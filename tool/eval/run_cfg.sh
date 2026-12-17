#!/bin/sh
# usage: tool/eval/run_cfg.sh <tag> <model> <threads> <xnn:true|false>  -> dumps/<tag>.jsonl
# (app must already be installed: run tool/eval/run_dump.sh once first)
export MSYS_NO_PATHCONV=1
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
"$ADB" shell pm list packages com.example.scaim_project | grep -q . || "$ADB" install -r build/app/outputs/flutter-apk/app-debug.apk >/dev/null
"$ADB" shell "rm -rf /data/local/tmp/ti"; "$ADB" push test_images /data/local/tmp/ti >/dev/null
"$ADB" shell "cp /data/local/tmp/ti/variants/*.jpg /data/local/tmp/ti/; run-as com.example.scaim_project mkdir -p files/test_images; for f in /data/local/tmp/ti/*.jpg; do run-as com.example.scaim_project cp \$f files/test_images/; done"
flutter test integration_test/detect_dump_test.dart -d emulator-5554 --dart-define=TAG=$1 --dart-define=MODEL=$2 --dart-define=THREADS=$3 --dart-define=XNN=$4 > dumps/$1.log 2>&1
grep '^DUMP ' dumps/$1.log | sed 's/^DUMP //' > dumps/$1.jsonl; wc -l dumps/$1.jsonl
