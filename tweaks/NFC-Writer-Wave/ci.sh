#!/bin/bash
# Lo llama GitHub Actions desde esta carpeta. SDK: iPhoneOS16.5.sdk de Theos; OUT: destino de los .deb
set -euo pipefail
make test
make deb SDK="$SDK"
plutil -lint pkg/var/jb/Applications/WriterWave.app/Info.plist
bash tests/simulador.sh
cp ./*.deb "$OUT/"
