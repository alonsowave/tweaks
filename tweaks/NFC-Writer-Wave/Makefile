# Sirve en macOS, en Linux (clang y lld) y en el propio iPhone (theos-dependencies)
NAME = NFC Writer Wave
VERSION = 1.0.0
SDK ?= /var/jb/theos/sdks/iPhoneOS16.5.sdk
CC = clang
LDID ?= ldid
HOSTCC ?= cc
LDFLAGS ?=
CFLAGS = -target arm64-apple-ios15.0 -isysroot $(SDK) -O2 -Wall -Wextra -Wno-unused-parameter -Wno-sign-compare
SOURCES = main.m Screens.m Reader.m Store.m Records.m ndef.c
APP = pkg/var/jb/Applications/WriterWave.app
DEB = NFCWriterWave_$(VERSION)_rootless_iphoneos-arm64.deb
FILL = sed -e 's/@NAME@/$(NAME)/' -e 's/@VERSION@/$(VERSION)/'

deb: build/WriterWave
	rm -rf pkg && mkdir -p pkg/DEBIAN $(APP)
	cp build/WriterWave res/*.png $(APP)/
	$(FILL) res/Info.plist > $(APP)/Info.plist
	$(LDID) -Sres/entitlements.plist $(APP)/WriterWave
	$(FILL) control > pkg/DEBIAN/control
	cp postinst prerm pkg/DEBIAN/
	find pkg -type d -exec chmod 755 {} +
	find pkg -type f -exec chmod 644 {} +
	chmod 755 $(APP)/WriterWave pkg/DEBIAN/postinst pkg/DEBIAN/prerm
	dpkg-deb -Zxz --root-owner-group -b pkg $(DEB)

build/WriterWave: $(SOURCES) Wave.h ndef.h Makefile
	mkdir -p build
	$(CC) $(CFLAGS) -fobjc-arc $(LDFLAGS) -framework UIKit -framework Foundation -framework CoreNFC -o $@ $(SOURCES)

test:
	mkdir -p build
	$(HOSTCC) -Wall -Wextra -fsanitize=address,undefined ndef.c tests/test_ndef.c -o build/test_ndef
	build/test_ndef

clean:
	rm -rf build pkg *.deb

.PHONY: deb test clean
