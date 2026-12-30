// WatchedPlus: lo que SpringBoard cree sobre la compatibilidad entre este iPhone y un Apple Watch.
//
// Cada método se cambia solo si la clase lo implementa y devuelve el tipo esperado; lo que una
// versión de iOS no tenga se omite.
//
// Sin @implementation, @"" ni bloques a propósito: hay compiladores que no firman esos objetos
// para arm64e y SpringBoard se cerraría al usarlos (ver tweaks/BegoneCIA-Supercharged/Tweak.m).

#include <objc/runtime.h>
#include <dlfcn.h>
#include <stdlib.h>
#include <string.h>
#include "hooks.h"
#include "names.h"

@interface WPAnyObject // solo declara los mensajes que se envían
- (id)valueForProperty:(id)property;
- (BOOL)isKindOfClass:(Class)cls;
- (const char *)UTF8String;
@end

static long iosMajor;

#pragma mark - Respuestas fijas

// Los argumentos de los métodos no hacen falta, así que una función sirve para todos
static long long oldestVersion(id self, SEL cmd) { return WP_OLDEST; }
static long long newestVersion(id self, SEL cmd) { return WP_NEWEST; }
static long long supported(id self, SEL cmd) { return 1; }
static BOOL yes(id self, SEL cmd) { return YES; }

static const struct {
	const char *className, *selector;
	const char *types; // tipos de retorno admitidos
	IMP reply;
} fixed[] = {
	// Rango de versiones de emparejamiento que acepta el iPhone
	{ "NRPairingCompatibilityVersionInfo", "maxPairingCompatibilityVersion", "qQ", (IMP)newestVersion },
	{ "NRPairingCompatibilityVersionInfo", "maxPairingCompatibilityVersionForPhoneProductType:", "qQ", (IMP)newestVersion },
	{ "NRPairingCompatibilityVersionInfo", "minPairingCompatibilityVersion", "qQ", (IMP)oldestVersion },
	{ "NRPairingCompatibilityVersionInfo", "minPairingCompatibilityVersionWithChipID", "qQ", (IMP)oldestVersion },
	{ "NRPairingCompatibilityVersionInfo", "minPairingCompatibilityVersionForChipID:", "qQ", (IMP)oldestVersion },
	{ "NRPairingCompatibilityVersionInfo", "minPairingCompatibilityVersionForChipID:name:defaultVersion:", "qQ", (IMP)oldestVersion },
	{ "NRPairingCompatibilityVersionInfo", "minPairingCompatibilityVersionForWatchProductType:", "qQ", (IMP)oldestVersion },
	// Cambio automático entre varios relojes
	{ "NRPairingCompatibilityVersionInfo", "minQuickSwitchCompatibilityVersion", "qQ", (IMP)oldestVersion },
	{ "NRPairingCompatibilityVersionInfo", "minQuickSwitchPairingCompatibilityVersionForChipID:", "qQ", (IMP)oldestVersion },
	// Veredicto sobre el reloj que se anuncia al acercarlo
	{ "NRPairingCompatibilityVersionInfo", "pairingCompatibilitySupportStateForAdvertisingWatchVersion:", "qQ", (IMP)supported },
	// Instalación de apps en el reloj
	{ "ACXRemoteApplication", "isRuntimeCompatibleWithOSVersion:", "Bc", (IMP)yes },
};

#pragma mark - Funciones del reloj

// Propiedad de un NRDevice como número de versión mayor, 0 si no se sabe
static long majorProperty(id device, const char *symbol) {
	id *key = (id *)dlsym(RTLD_DEFAULT, symbol);
	if (!key || !*key) return 0;
	id value = [(WPAnyObject *)device valueForProperty:*key];
	Class string = (Class)objc_getClass("NSString");
	if (!value || !string || ![(WPAnyObject *)value isKindOfClass:string]) return 0;
	const char *text = [(WPAnyObject *)value UTF8String];
	return text ? strtol(text, NULL, 10) : 0;
}

static BOOL watchIsNewer(id device) {
	long major = majorProperty(device, "NRDevicePropertyMarketingVersion");
	if (major <= 0) major = majorProperty(device, "NRDevicePropertySystemVersion");
	return major > 0 && WPMatchingIOS(major) > iosMajor;
}

// Un reloj más nuevo que iOS anuncia funciones que este iOS no reconoce. NRMutableDevice puede
// tener su propia versión del método, por eso hay dos originales.
typedef BOOL (*Supports)(id, SEL, id);
static Supports deviceSupports, mutableDeviceSupports;

static BOOL deviceSupportsHook(id self, SEL cmd, id capability) {
	return deviceSupports(self, cmd, capability) || watchIsNewer(self);
}

static BOOL mutableDeviceSupportsHook(id self, SEL cmd, id capability) {
	return mutableDeviceSupports(self, cmd, capability) || watchIsNewer(self);
}

#pragma mark - Instalación

// Solo los métodos de la propia clase: cambiar uno heredado afectaría a su superclase
static int replace(const char *className, const char *selector, const char *types, IMP reply, Supports *original) {
	Class cls = (Class)objc_getClass(className);
	if (!cls) return 0;
	int done = 0;
	unsigned count = 0;
	Method *methods = class_copyMethodList(cls, &count);
	for (unsigned i = 0; i < count && !done; i++) {
		if (strcmp(sel_getName(method_getName(methods[i])), selector)) continue;
		char type[8] = "";
		method_getReturnType(methods[i], type, sizeof type);
		if (!type[0] || !strchr(types, type[0])) break;
		// El original se guarda antes: otro hilo puede llamar en cuanto se cambia
		if (original) *original = (Supports)method_getImplementation(methods[i]);
		method_setImplementation(methods[i], reply);
		done = 1;
	}
	free(methods);
	return done;
}

int WPInstallHooks(long hostMajor) {
	iosMajor = hostMajor;
	int done = 0;
	for (size_t i = 0; i < sizeof fixed / sizeof *fixed; i++)
		done += replace(fixed[i].className, fixed[i].selector, fixed[i].types, fixed[i].reply, NULL);
	done += replace("NRDevice", "supportsCapability:", "Bc", (IMP)deviceSupportsHook, &deviceSupports);
	done += replace("NRMutableDevice", "supportsCapability:", "Bc", (IMP)mutableDeviceSupportsHook, &mutableDeviceSupports);
	return done;
}
