// WatchedPlus: empareja un Apple Watch con un watchOS más nuevo de lo que admite este iOS.
// Solo se carga en SpringBoard. Los cambios están en Hooks.m y los ajustes en prefs.c.

#import <Foundation/Foundation.h>
#include <dlfcn.h>
#include <unistd.h>
#include "hooks.h"
#include "prefs.h"

__attribute__((constructor)) static void start(void) {
	@autoreleasepool {
		// Por si SpringBoard aún no los ha cargado
		dlopen("/System/Library/PrivateFrameworks/NanoRegistry.framework/NanoRegistry", RTLD_LAZY | RTLD_GLOBAL);
		dlopen("/System/Library/PrivateFrameworks/AppConduit.framework/AppConduit", RTLD_LAZY | RTLD_GLOBAL);

		int done = WPInstallHooks([NSProcessInfo processInfo].operatingSystemVersion.majorVersion);
		bool saved = geteuid() == 501 && WPApplyPrefs(); // 501: mobile
		// printf y no NSLog, que necesita una cadena constante
		fprintf(stderr, "[WatchedPlus] métodos cambiados: %d, ajustes guardados: %s\n", done, saved ? "sí" : "no");
	}
}
