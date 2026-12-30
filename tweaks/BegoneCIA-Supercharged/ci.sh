#!/bin/bash
# Lo llama GitHub Actions desde esta carpeta. SDK: iPhoneOS16.5.sdk de Theos; OUT: destino de los .deb
set -euo pipefail
args=(SHELL=/bin/bash SDK="$SDK" ALTLIST=ci/AltList.tbd)
make deb "${args[@]}"
make legacy-deb "${args[@]}"
for b in BegoneCIASupercharged.dylib BegoneCIASuperchargedModule BegoneCIASuperchargedPrefs; do
  lipo "build/rootless/$b" -verify_arch arm64 arm64e
done
otool -L build/rootless/BegoneCIASuperchargedPrefs | grep AltList
find pkg legacy-pkg -name '*.plist' -path '*Preference*' -print0 | xargs -0 plutil -lint
cp ./*.deb "$OUT/"
