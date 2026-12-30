# BegoneCIA Supercharged

Botón del Centro de Control que bloquea el micrófono, la cámara y la ubicación en todo el sistema, con panel de ajustes:

- **Apps excluidas**: elige las apps que no se bloquean.
- **Forzar**: mantén pulsado el módulo del Centro de Control (o púlsalo con fuerza) y se abre con dos botones redondos, BegoneCIA y Forzar. Con Forzar activado también se bloquean las apps excluidas y no hay pausa en las llamadas. Forzar se recuerda al desactivar BegoneCIA y vuelve a contar al activarlo. El módulo se ve rojo con BegoneCIA activado y morado con Forzar.
- **Pausar en llamadas**: un interruptor para Teléfono y apps de llamadas (WhatsApp y similares) y otro para FaceTime. El bloqueo se detiene mientras suena o dura la llamada y se reanuda después. Ambos vienen desactivados.

Basado en [BegoneCIA Reworked](https://github.com/supremeinspirit/BegoneCIA-Reworked) 1.2.0 de supremeinspirit, que parte de BegoneCIA de Nepeta y de su versión rootless de John d_ie. El bloqueo del micrófono es el mismo; el de la cámara y la ubicación se ha rehecho para iOS 17 y 18.

## Instalación

Añade la fuente `https://alonsowave.github.io/tweaks/` en Sileo o Zebra, instala BegoneCIA Supercharged y haz un respring.

| Archivo | Para | Necesita |
| --- | --- | --- |
| `BegoneCIASupercharged_…_rootless_iphoneos-arm64.deb` | rootless, iOS 15 o posterior (arm64 y arm64e) | ElleKit, CCSupport, PreferenceLoader, AltList |
| `BegoneCIASupercharged_…_legacy-rootful_iphoneos-arm.deb` | rootful, iOS 13 y 14 (dispositivos arm64) | un inyector compatible con Substrate, CCSupport, PreferenceLoader, AltList |

Sustituye a `com.supremeinspirit.begonecia`, `com.johndie.begonecia` y `me.nepeta.begonecia`, y copia sus ajustes en el primer respring. El módulo tiene un identificador nuevo, así que hay que añadirlo una vez: hasta iOS 17 en Ajustes → Centro de Control, y desde iOS 18 manteniendo pulsado el Centro de Control → Añadir un control. En iOS 18, CCSupport puede perder el botón tras un modo seguro o un reinicio; en ese caso, añádelo de nuevo. Las opciones están en Ajustes → BegoneCIA Supercharged.

## Versiones de iOS

El paquete rootless está pensado para iOS 15 hasta 27 y posteriores: no tiene límite superior y comprueba que las clases y los métodos privados existan antes de usarlos. Si una versión no tiene alguno, esa parte se omite (su bloqueo, un botón o la pausa en llamadas) en vez de cerrar el proceso.

Esto no garantiza que todo funcione. BegoneCIA Supercharged se ha probado en un iPhone 11 con iOS 18.5 y Dopamine; en otras versiones no, y necesita un jailbreak con ElleKit, CCSupport, PreferenceLoader y AltList para esa versión de iOS. Al instalarlo en una versión nueva, comprueba micrófono, cámara y ubicación uno por uno antes de confiar en él.

## Cambios

- **1.0.2**: la cámara y el GPS ya no llegan a arrancar con el bloqueo activado, y se detienen si estaban en marcha. Antes, las apps que preparaban la cámara de otra forma o usaban la ubicación en directo de iOS 17 se saltaban el bloqueo.
- **1.0.1**: las apps y los widgets que piden la ubicación una sola vez ya no se cierran con el bloqueo activado; reciben un aviso de que no está disponible. El interruptor de Ajustes pasa a llamarse «Activar BegoneCIA Supercharged».
- **1.0.0**: primera versión.

## Límites

- El micrófono se silencia, no se apaga: el punto naranja puede seguir apareciendo, pero la app solo recibe silencio.
- Los procesos del sistema que no son apps (por ejemplo, Buscar o el vídeo de FaceTime) pueden usar la cámara o la ubicación por su cuenta.
- En una app excluida, la cámara y la ubicación siempre están libres. El micrófono se silencia de forma central en los procesos de audio, así que solo se libera mientras una app excluida está en primer plano, y entonces para todas las apps.
- Al pausar por una llamada se liberan micrófono, cámara y ubicación para todo hasta que termina.
- Forzar solo se cambia desde el Centro de Control.
- `begonecia on|off|toggle|status` hace lo mismo que el botón desde una terminal.

## Cómo funciona

Solo SpringBoard lee las preferencias (dominio `com.begonecia.supercharged`). Publica el resultado como estado de notify, que las apps con sandbox pueden leer; los demás procesos solo siguen ese estado. Los nombres están en `names.h` y el resto se explica al principio de `Tweak.m`.

## Panel de ajustes

Por debajo de iOS 17 el panel es un plist de PreferenceLoader (`prefs/BegoneCIASupercharged.plist`). Desde iOS 17 se usa un bundle que enlaza AltList (`prefs/BCPrefs.m`, `prefs/Root.plist`), porque Ajustes no cargaba AltList con el plist. Un filtro de versión muestra solo el que corresponde. Cualquier cambio en las opciones hay que hacerlo en los dos plist.

## Compilar

En un iPhone rootless con `theos-dependencies`: `sh compilar-iphone.sh`. En macOS, con GitHub Actions: `ci.sh`.

También se puede en el dispositivo, con clang de Procursus y los SDK de Theos: `make deb` (rootless) y `make legacy-deb` (rootful). El código crea sus clases en tiempo de ejecución y no usa literales `@""`, porque ese compilador no los firma para arm64e; mantenlo así salvo que uses las herramientas de Apple.

## Licencia

MIT, ver `LICENSE`.
