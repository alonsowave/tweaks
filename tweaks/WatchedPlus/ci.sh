#!/bin/bash
# Lo llama GitHub Actions desde esta carpeta. SDK: iPhoneOS16.5.sdk de Theos; OUT: destino de los .deb
set -euo pipefail
make test
make all SDK="$SDK"
for b in WatchedPlus rootful; do
  lipo build/$b.dylib -verify_arch arm64 arm64e
  lipo -detailed_info build/$b.dylib | grep "PTR_AUTH_VERSION USERSPACE"
done
[ "$(lipo -archs build/rootful12.dylib)" = arm64 ]
find pkg -name '*.plist' -print0 | xargs -0 plutil -lint
cp ./*.deb "$OUT/"
