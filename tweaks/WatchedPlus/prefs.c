// Los servicios del reloj no cargan el tweak, pero estos ajustes les hacen aceptar las mismas
// versiones. Pertenecen a mobile, también cuando esto se ejecuta como root.

#include <CoreFoundation/CoreFoundation.h>
#include <stdio.h>
#include "names.h"
#include "prefs.h"

#define REGISTRY "com.apple.NanoRegistry"
#define SYNC "com.apple.pairedsync"

static const struct {
	const char *domain, *key;
	int number; // -1: texto vacío
} settings[] = {
	{ REGISTRY, "maxPairingCompatibilityVersion", WP_NEWEST },
	{ REGISTRY, "minPairingCompatibilityVersion", WP_OLDEST },
	{ REGISTRY, "minPairingCompatibilityVersionWithChipID", WP_OLDEST },
	{ REGISTRY, "minQuickSwitchCompatibilityVersion", WP_OLDEST },
	{ REGISTRY, "IOS_PAIRING_EOL_MIN_PAIRING_COMPATIBILITY_VERSION_CHIPIDS", -1 }, // ningún chip retirado
	{ SYNC, "activityTimeout", 30 }, // más margen para la primera sincronización
};
#define COUNT (sizeof settings / sizeof *settings)

// CFSTR no: ver Hooks.m
static CFStringRef string(const char *text) {
	return CFStringCreateWithCString(NULL, text, kCFStringEncodingUTF8);
}

static bool synchronize(void) {
	CFStringRef user = string("mobile"), registry = string(REGISTRY), sync = string(SYNC);
	bool ok = CFPreferencesSynchronize(registry, user, kCFPreferencesAnyHost);
	ok = CFPreferencesSynchronize(sync, user, kCFPreferencesAnyHost) && ok;
	CFRelease(user); CFRelease(registry); CFRelease(sync);
	return ok;
}

static bool store(bool apply) {
	CFStringRef user = string("mobile");
	for (size_t i = 0; i < COUNT; i++) {
		CFStringRef domain = string(settings[i].domain), key = string(settings[i].key);
		CFTypeRef value = NULL; // NULL borra la clave
		if (apply) value = settings[i].number < 0 ? (CFTypeRef)string("")
			: (CFTypeRef)CFNumberCreate(NULL, kCFNumberIntType, &settings[i].number);
		CFPropertyListRef now = CFPreferencesCopyValue(key, domain, user, kCFPreferencesAnyHost);
		if (value ? !now || !CFEqual(now, value) : now != NULL)
			CFPreferencesSetValue(key, value, domain, user, kCFPreferencesAnyHost);
		if (now) CFRelease(now);
		if (value) CFRelease(value);
		CFRelease(domain); CFRelease(key);
	}
	CFRelease(user);
	return synchronize();
}

bool WPApplyPrefs(void) { return store(true); }
bool WPClearPrefs(void) { return store(false); }

void WPPrintPrefs(void) {
	CFStringRef user = string("mobile");
	for (size_t i = 0; i < COUNT; i++) {
		CFStringRef domain = string(settings[i].domain), key = string(settings[i].key);
		CFPropertyListRef now = CFPreferencesCopyValue(key, domain, user, kCFPreferencesAnyHost);
		int number;
		printf("%s: ", settings[i].key);
		if (!now) puts("sin aplicar");
		else if (CFGetTypeID(now) == CFNumberGetTypeID() && CFNumberGetValue(now, kCFNumberIntType, &number)) printf("%d\n", number);
		else puts("aplicado");
		if (now) CFRelease(now);
		CFRelease(domain); CFRelease(key);
	}
	CFRelease(user);
}
