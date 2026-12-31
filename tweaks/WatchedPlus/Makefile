# Sirve en macOS y en el propio iPhone (theos-dependencies). En Linux no: SpringBoard necesita arm64e
# y las toolchains de Linux lo generan con la ABI antigua, que iOS 14 y posteriores no cargan.
VERSION = 1.1.0
SDK ?= /var/jb/theos/sdks/iPhoneOS16.5.sdk
CC = clang
LDID ?= ldid
CFLAGS = -isysroot $(SDK) -O2 -Wall -Wextra -Wno-unused-parameter -fno-objc-arc
SOURCES = Tweak.m Hooks.m hooks.h prefs.c prefs.h names.h cli.c Makefile
ID = com.alonsowave.watchedplus

# $(call dylib,<salida>,<iOS mínimo>,<arquitecturas>)
define dylib
	$(CC) $(CFLAGS) -target arm64-apple-ios$(2) $(3) -dynamiclib -install_name @rpath/$(notdir $(1)) \
		-framework Foundation -framework CoreFoundation -o $(1) Tweak.m Hooks.m prefs.c
	$(LDID) -S $(1)
endef

# $(call package,<carpeta>,<prefijo>,<arquitectura del paquete>,<dependencias>,<nombre>)
define package
	mkdir -p $(1)/DEBIAN $(1)$(2)/usr/local/bin $(1)$(2)/usr/share/doc/$(ID)
	cp build/watchedplus $(1)$(2)/usr/local/bin/
	cp LICENSE $(1)$(2)/usr/share/doc/$(ID)/
	sed -e 's/@VERSION@/$(VERSION)/' -e 's/@ARCH@/$(3)/' -e 's/@DEPENDS@/$(4)/' control > $(1)/DEBIAN/control
	sed 's|@PREFIX@|$(2)|' prerm > $(1)/DEBIAN/prerm
	find $(1) -type d -exec chmod 755 {} +
	find $(1) -type f -exec chmod 644 {} +
	chmod 755 $(1)/DEBIAN/prerm $(1)$(2)/usr/local/bin/watchedplus $(1)$(2)/$(DYLIBS)/*.dylib
	dpkg-deb -Zxz --root-owner-group -b $(1) WatchedPlus_$(VERSION)_$(5)_$(3).deb
endef

DYLIBS = Library/MobileSubstrate/DynamicLibraries

all: rootless roothide rootful

build/done: $(SOURCES)
	rm -rf build && mkdir -p build
	$(call dylib,build/WatchedPlus.dylib,15.0,-arch arm64 -arch arm64e)
	$(call dylib,build/rootful.dylib,14.0,-arch arm64 -arch arm64e)
	$(call dylib,build/rootful12.dylib,12.0,-arch arm64)
	$(CC) $(CFLAGS) -target arm64-apple-ios12.0 -arch arm64 -framework CoreFoundation -o build/watchedplus cli.c prefs.c
	$(LDID) -S build/watchedplus
	touch $@

# Dopamine, palera1n rootless y similares
rootless: build/done
	rm -rf pkg/rootless && mkdir -p pkg/rootless/var/jb/$(DYLIBS)
	cp build/WatchedPlus.dylib WatchedPlus.plist pkg/rootless/var/jb/$(DYLIBS)/
	$(call package,pkg/rootless,/var/jb,iphoneos-arm64,ellekit$(COMMA) firmware (>= 15.0),rootless)

# RootHide guarda los archivos sin prefijo y elige él la carpeta
roothide: build/done
	rm -rf pkg/roothide && mkdir -p pkg/roothide/$(DYLIBS)
	cp build/WatchedPlus.dylib WatchedPlus.plist pkg/roothide/$(DYLIBS)/
	$(call package,pkg/roothide,,iphoneos-arm64e,mobilesubstrate$(COMMA) firmware (>= 15.0),roothide)

# checkra1n, unc0ver, Taurine, palera1n rootful... Lleva dos dylib y el filtro de versión carga la
# que toca: Xcode ya no genera el arm64e de iOS 12 y 13, y cargar allí el actual cerraría SpringBoard
rootful: build/done
	rm -rf pkg/rootful && mkdir -p pkg/rootful/$(DYLIBS)
	cp build/rootful.dylib pkg/rootful/$(DYLIBS)/WatchedPlus.dylib
	cp build/rootful12.dylib pkg/rootful/$(DYLIBS)/WatchedPlus12.dylib
	sed 's|Bundles|CoreFoundationVersion = ($(CF_IOS14)); &|' WatchedPlus.plist > pkg/rootful/$(DYLIBS)/WatchedPlus.plist
	sed 's|Bundles|CoreFoundationVersion = (0.0, $(CF_IOS14)); &|' WatchedPlus.plist > pkg/rootful/$(DYLIBS)/WatchedPlus12.plist
	$(call package,pkg/rootful,,iphoneos-arm,mobilesubstrate$(COMMA) firmware (>= 12.0),rootful)

COMMA := ,
CF_IOS14 = 1740.0

# Solo en un Mac
test:
	mkdir -p build
	clang -Wall -fno-objc-arc -I. Hooks.m tests/test_hooks.m -lobjc -o build/test_hooks
	build/test_hooks

clean:
	rm -rf build pkg *.deb

.PHONY: all rootless roothide rootful test clean
