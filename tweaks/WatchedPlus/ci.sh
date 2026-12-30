#!/bin/bash
# Lo llama GitHub Actions desde esta carpeta. SDK: iPhoneOS16.5.sdk de Theos; OUT: destino de los .deb
set -euo pipefail
make test
make deb SDK="$SDK"
lipo build/WatchedPlus.dylib -verify_arch arm64 arm64e
lipo -detailed_info build/WatchedPlus.dylib | grep "PTR_AUTH_VERSION USERSPACE"
cp ./*.deb "$OUT/"
