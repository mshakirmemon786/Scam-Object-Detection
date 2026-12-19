#!/bin/sh
# usage: tool/eval/run_dump.sh <tag> [ssd|efficientdet]   -> $OUT/<tag>_<model>.jsonl (one JSON object per image)
# Runs the real app engine on the emulator for every image in test_images/ (+ test_images/variants/).
export MSYS_NO_PATHCONV=1
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
TAG=$1; MODEL=${2:-ssd}; OUT=${OUT:-dumps}; mkdir -p "$OUT"
push() {
  "$ADB" shell "rm -rf /data/local/tmp/ti"
  "$ADB" push test_images /data/local/tmp/ti >/dev/null
  "$ADB" shell "cp /data/local/tmp/ti/variants/*.jpg /data/local/tmp/ti/"
  "$ADB" shell "run-as com.example.scaim_project mkdir -p files/test_images; for f in /data/local/tmp/ti/*.jpg; do run-as com.example.scaim_project cp \$f files/test_images/; done"
}
for attempt in 1 2 3; do
  "$ADB" shell pm list packages com.example.scaim_project | grep -q . || "$ADB" install -r build/app/outputs/flutter-apk/app-debug.apk >/dev/null
  push
  flutter test integration_test/detect_dump_test.dart -d emulator-5554 --dart-define=TAG=$TAG --dart-define=MODEL=$MODEL > "$OUT/$TAG.log" 2>&1
  grep '^DUMP ' "$OUT/$TAG.log" | sed 's/^DUMP //' > "$OUT/${TAG}_$MODEL.jsonl"
  [ -s "$OUT/${TAG}_$MODEL.jsonl" ] && break
done
wc -l "$OUT/${TAG}_$MODEL.jsonl"
