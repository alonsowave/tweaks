// watchedplus status|reset. prerm usa reset para dejar el sistema como estaba al desinstalar.

#include <stdio.h>
#include <string.h>
#include "prefs.h"

int main(int argc, char **argv) {
	if (argc == 2 && !strcmp(argv[1], "status")) {
		WPPrintPrefs();
		return 0;
	}
	if (argc == 2 && !strcmp(argv[1], "reset")) {
		if (WPClearPrefs()) return 0;
		fprintf(stderr, "watchedplus: no se pudieron borrar los ajustes\n");
		return 1;
	}
	fprintf(stderr, "uso: watchedplus status|reset\n");
	return 2;
}
