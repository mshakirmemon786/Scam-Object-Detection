#!/bin/sh
# Copies test_images/ (+ the generated EXIF/size variants if present) into the debug app's private files dir.
ADB="${ADB:-$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe}"
"$ADB" shell rm -rf /data/local/tmp/ti
"$ADB" push test_images /data/local/tmp/ti >/dev/null
"$ADB" shell "run-as com.example.scaim_project mkdir -p files/test_images && run-as com.example.scaim_project sh -c 'cp /data/local/tmp/ti/*.jpg files/test_images/'"
"$ADB" shell run-as com.example.scaim_project ls files/test_images | wc -l
