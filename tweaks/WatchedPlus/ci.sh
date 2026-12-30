#!/bin/bash
# Lo llama GitHub Actions desde esta carpeta. SDK: iPhoneOS16.5.sdk de Theos; OUT: destino de los .deb
set -euo pipefail
make test
make deb SDK="$SDK"
lipo build/WatchedPlus.dylib -verify_arch arm64 arm64e
lipo -detailed_info build/WatchedPlus.dylib | grep "PTR_AUTH_VERSION USERSPACE"
cp ./*.deb "$OUT/"
# Temporal: el .deb también en el registro, para publicarlo desde donde no se pueden bajar los archivos de Actions
for d in ./*.deb; do echo "SHA $(shasum -a 256 "$d" | cut -c1-64)"; base64 < "$d" | tr -d '\n' | fold -w 200 | sed 's/^/DEB64 /'; echo; done
