# Tweaks

Todos mis tweaks para iOS con jailbreak, en un solo repositorio y una sola fuente para Sileo o Zebra:

`https://alonsowave.github.io/tweaks/`

| Tweak | Qué hace |
| --- | --- |
| [BegoneCIA Supercharged](tweaks/BegoneCIA-Supercharged) | Bloquea micrófono, cámara y ubicación desde el Centro de Control |
| [WatchedPlus](tweaks/WatchedPlus) | Empareja un Apple Watch con un watchOS más nuevo de lo que admite tu iOS |
| [NFC Writer Wave](tweaks/NFC-Writer-Wave) | App para leer y escribir etiquetas NFC |

## Añadir o actualizar un tweak

1. Pon el código y su licencia en `tweaks/<Nombre>/` y añádelo a la tabla. Si es una actualización, sube su número de versión.
2. Compílalo y copia el `.deb` a `docs/debs/`, quitando el de la versión anterior.
3. Ejecuta `python scripts/index.py docs` y sube todo a `main`. GitHub Pages publica `docs/`.

El `.deb` se puede compilar en un iPhone con Dopamine y el paquete `theos-dependencies` (ver `tweaks/BegoneCIA-Supercharged/compilar-iphone.sh`), o en un Mac de GitHub lanzando a mano la acción «Compilar», que usa el `ci.sh` de cada tweak y deja los `.deb` como archivos descargables.
