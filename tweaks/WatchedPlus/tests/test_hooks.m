// Prueba Hooks.m en un Mac con clases falsas, sin iPhone: make test
// No enlaza Foundation, así que NSString también puede ser falsa.
#include <objc/NSObject.h>
#include <objc/runtime.h>
#include <stdio.h>
#include <string.h>
#include "hooks.h"

static int failures;
#define CHECK(c) do { if (!(c)) { printf("FALLA línea %d: %s\n", __LINE__, #c); failures++; } } while (0)

@interface NSString : NSObject { @public const char *text; } @end
@implementation NSString
- (const char *)UTF8String { return text; }
@end

id NRDevicePropertyMarketingVersion, NRDevicePropertySystemVersion;

@interface NRDevice : NSObject { @public id marketing, system; } @end
@implementation NRDevice
- (id)valueForProperty:(id)p { return p == NRDevicePropertyMarketingVersion ? marketing : p == NRDevicePropertySystemVersion ? system : nil; }
- (BOOL)supportsCapability:(id)c { return c != nil; }
@end
@interface NRMutableDevice : NRDevice @end
@implementation NRMutableDevice
- (BOOL)supportsCapability:(id)c { return [super supportsCapability:c]; }
@end

@interface NRPairingCompatibilityVersionInfo : NSObject @end
@implementation NRPairingCompatibilityVersionInfo
- (long long)maxPairingCompatibilityVersion { return 20; }
- (long long)minPairingCompatibilityVersionForChipID:(id)a name:(id)b defaultVersion:(long long)c { return 15; }
- (unsigned long long)pairingCompatibilitySupportStateForAdvertisingWatchVersion:(long long)v { return 2; }
- (id)minPairingCompatibilityVersion { return self; } // otro tipo: no se debe tocar
@end
@interface ACXRemoteApplication : NSObject @end
@implementation ACXRemoteApplication
- (BOOL)isRuntimeCompatibleWithOSVersion:(id)v { return NO; }
@end

static id make(const char *name) { return class_createInstance((Class)objc_getClass(name), 0); }
static id str(const char *t) { NSString *s = make("NSString"); s->text = t; return s; }

int main(void) {
	NRDevicePropertyMarketingVersion = str("m");
	NRDevicePropertySystemVersion = str("s");
	CHECK(WPInstallHooks(18) == 6);

	NRPairingCompatibilityVersionInfo *info = make("NRPairingCompatibilityVersionInfo");
	CHECK([info maxPairingCompatibilityVersion] == 999);
	CHECK([info minPairingCompatibilityVersionForChipID:nil name:nil defaultVersion:7] == 1);
	CHECK([info pairingCompatibilitySupportStateForAdvertisingWatchVersion:30] == 1);
	CHECK([info minPairingCompatibilityVersion] == info);
	CHECK([(ACXRemoteApplication *)make("ACXRemoteApplication") isRuntimeCompatibleWithOSVersion:nil]);

	// En iOS 18: solo un reloj más nuevo que watchOS 11 gana funciones
	static const struct { const char *marketing, *system; BOOL newer; } cases[] = {
		{ "26.0", NULL, YES }, { "11.6", NULL, NO }, { "12.0", NULL, YES }, { "10.1", NULL, NO },
		{ NULL, "26.1", YES }, { NULL, "11.0", NO }, { NULL, NULL, NO }, { "x", NULL, NO },
	};
	const char *classes[] = { "NRDevice", "NRMutableDevice" };
	for (int k = 0; k < 2; k++) for (unsigned i = 0; i < sizeof cases / sizeof *cases; i++) {
		NRDevice *d = make(classes[k]);
		if (cases[i].marketing) d->marketing = str(cases[i].marketing);
		if (cases[i].system) d->system = str(cases[i].system);
		CHECK([d supportsCapability:nil] == cases[i].newer);
		CHECK([d supportsCapability:d]); // lo que ya admitía se mantiene
	}
	puts(failures ? "hay fallos" : "todo correcto");
	return failures != 0;
}
