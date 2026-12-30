#!/var/jb/bin/sh
# Compila el .deb rootless en el propio iPhone (Dopamine). Se ejecuta como mobile, sin sudo.
set -eu
export PATH="/var/jb/usr/bin:/var/jb/bin:/var/jb/usr/sbin:/var/jb/sbin:$PATH"
cd "$(dirname "$0")"

for t in clang ldid make dpkg-deb curl tar xz sed; do
	command -v "$t" >/dev/null || falta="${falta:-} $t"
done
if [ -n "${falta:-}" ]; then
	echo "Faltan herramientas:$falta. Instala theos-dependencies desde Sileo."
	exit 1
fi

SDKS="${SDKS:-$HOME/sdks}"
SDK="$SDKS/iPhoneOS16.5.sdk"
if [ ! -d "$SDK/usr/include" ]; then
	echo "Descargando el SDK de iOS 16.5 de Theos (17 MB)"
	mkdir -p "$SDKS"
	curl -fL --retry 3 -o "$SDKS/sdk.tar.xz" https://github.com/theos/sdks/releases/download/master-146e41f/iPhoneOS16.5.sdk.tar.xz
	tar -xJf "$SDKS/sdk.tar.xz" -C "$SDKS"
	rm "$SDKS/sdk.tar.xz"
fi

make deb SDK="$SDK" ALTLIST=ci/AltList.tbd
for d in *_rootless_*.deb; do dpkg-deb -I "$d"; dpkg-deb -c "$d"; done
