# Sirve en macOS y en el propio iPhone (theos-dependencies). En Linux no: SpringBoard necesita arm64e
# y las toolchains de Linux lo generan con la ABI antigua, que iOS 14 y posteriores no cargan.
VERSION = 1.0.0
SDK ?= /var/jb/theos/sdks/iPhoneOS16.5.sdk
CC = clang
LDID ?= ldid
CFLAGS = -isysroot $(SDK) -target arm64-apple-ios15.0 -O2 -Wall -Wextra -Wno-unused-parameter -fno-objc-arc
HOOKS = Hooks.m hooks.h names.h
PREFS = prefs.c prefs.h names.h
J = pkg/var/jb
DEB = WatchedPlus_$(VERSION)_rootless_iphoneos-arm64.deb

deb: build/WatchedPlus.dylib build/watchedplus
	rm -rf pkg && mkdir -p pkg/DEBIAN $(J)/Library/MobileSubstrate/DynamicLibraries $(J)/usr/local/bin $(J)/usr/share/doc/com.alonsowave.watchedplus
	cp build/WatchedPlus.dylib WatchedPlus.plist $(J)/Library/MobileSubstrate/DynamicLibraries/
	cp build/watchedplus $(J)/usr/local/bin/
	cp LICENSE $(J)/usr/share/doc/com.alonsowave.watchedplus/
	sed 's/@VERSION@/$(VERSION)/' control > pkg/DEBIAN/control
	cp prerm pkg/DEBIAN/
	find pkg -type d -exec chmod 755 {} +
	find pkg -type f -exec chmod 644 {} +
	chmod 755 pkg/DEBIAN/prerm $(J)/usr/local/bin/watchedplus $(J)/Library/MobileSubstrate/DynamicLibraries/WatchedPlus.dylib
	dpkg-deb -Zxz --root-owner-group -b pkg $(DEB)

build/WatchedPlus.dylib: Tweak.m $(HOOKS) $(PREFS) Makefile
	mkdir -p build
	$(CC) $(CFLAGS) -arch arm64 -arch arm64e -dynamiclib -install_name /var/jb/Library/MobileSubstrate/DynamicLibraries/WatchedPlus.dylib \
		-framework Foundation -framework CoreFoundation -o $@ Tweak.m Hooks.m prefs.c
	$(LDID) -S $@

build/watchedplus: cli.c $(PREFS) Makefile
	mkdir -p build
	$(CC) $(CFLAGS) -arch arm64 -framework CoreFoundation -o $@ cli.c prefs.c
	$(LDID) -S $@

# Solo en un Mac
test:
	mkdir -p build
	clang -Wall -fno-objc-arc -I. Hooks.m tests/test_hooks.m -lobjc -o build/test_hooks
	build/test_hooks

clean:
	rm -rf build pkg *.deb

.PHONY: deb test clean
