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
# Temporal: los .deb también en el registro
for d in ./*.deb; do echo "SHA $(shasum -a 256 "$d")"; echo "DEB64 $d BEGIN"; base64 < "$d" | tr -d '\n' | fold -w 200 | sed "s|^|DEB64 $d |"; echo; done
