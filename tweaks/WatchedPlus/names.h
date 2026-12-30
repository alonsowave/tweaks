// Límites de versión de emparejamiento: tan amplios que ningún reloj queda fuera
#define WP_OLDEST 1
#define WP_NEWEST 999

// iOS que acompaña a una versión de watchOS: 11 va con 18; desde 26 los números coinciden
static inline long WPMatchingIOS(long watchOS) {
	return watchOS < 26 ? watchOS + 7 : watchOS;
}
