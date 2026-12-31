#include <stdbool.h>
// Ajustes del sistema que leen los servicios del reloj (nanoregistryd, pairedsyncd).
// Devuelven false si no se pudieron guardar.
bool WPApplyPrefs(void);
bool WPClearPrefs(void);
void WPPrintPrefs(void);
