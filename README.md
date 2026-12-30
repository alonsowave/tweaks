# Tweaks

Todos mis tweaks para iOS con jailbreak, en un solo repositorio y una sola fuente para Sileo o Zebra:

`https://alonsoqramos99.github.io/tweaks/`

| Tweak | Qué hace |
| --- | --- |
| [BegoneCIA Supercharged](tweaks/BegoneCIA-Supercharged) | Bloquea micrófono, cámara y ubicación desde el Centro de Control |

## Añadir un tweak

1. Crea `tweaks/<Nombre>/` con el código y su licencia.
2. Añade un `ci.sh` que compile el tweak y copie los `.deb` a `$OUT`. Recibe en `$SDK` la ruta del SDK de iOS 16.5 de Theos.
3. Añádelo a la tabla y sube el cambio a `main`: GitHub Actions compila todo y actualiza la fuente.

Para que Sileo ofrezca una actualización hay que subir el número de versión del tweak. La fuente solo guarda la última versión de cada uno. Si un tweak no compila, no se publica nada y la fuente se queda como estaba.
