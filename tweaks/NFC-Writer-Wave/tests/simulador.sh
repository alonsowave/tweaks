#!/bin/bash
# Comprueba en el simulador (macOS con Xcode) que la app arranca y sigue abierta. El simulador no tiene NFC.
set -euo pipefail
cd "$(dirname "$0")/.."
id=com.alonsowave.writerwave app=build/sim/WriterWave.app
rm -rf "$app" && mkdir -p "$app"
cp pkg/var/jb/Applications/WriterWave.app/{Info.plist,*.png} "$app/"
xcrun -sdk iphonesimulator clang -target "$(uname -m)-apple-ios15.0-simulator" -fobjc-arc -O1 \
	-framework UIKit -framework Foundation -framework CoreNFC -o "$app/WriterWave" ./*.m ndef.c
codesign -s - "$app"
device=$(xcrun simctl list devices available | grep -E '^ +iPhone' | tail -1 | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot "$device"
trap 'xcrun simctl shutdown "$device"' EXIT
xcrun simctl bootstatus "$device" >/dev/null
xcrun simctl install "$device" "$app"
pid=$(xcrun simctl launch "$device" "$id" | awk '{print $2}')
sleep 8
kill -0 "$pid"
xcrun simctl io "$device" screenshot build/sim/captura.png
echo "La app arranca en el simulador"
