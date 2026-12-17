#!/bin/sh
# usage: tool/eval/run_it.sh "<plain test name>"  - installs the debug app, pushes test images, grants CAMERA, runs the integration test
export MSYS_NO_PATHCONV=1
ADB="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"
"$ADB" shell pm list packages com.example.scaim_project | grep -q . || "$ADB" install -r build/app/outputs/flutter-apk/app-debug.apk >/dev/null
"$ADB" shell "rm -rf /data/local/tmp/ti"; "$ADB" push test_images /data/local/tmp/ti >/dev/null
"$ADB" shell "cp /data/local/tmp/ti/variants/*.jpg /data/local/tmp/ti/; run-as com.example.scaim_project mkdir -p files/test_images; for f in /data/local/tmp/ti/*.jpg; do run-as com.example.scaim_project cp \$f files/test_images/; done"
"$ADB" shell pm grant com.example.scaim_project android.permission.CAMERA
flutter test integration_test/app_test.dart -d emulator-5554 --plain-name "$1" 2>&1
