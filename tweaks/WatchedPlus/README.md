# WatchedPlus

Empareja un Apple Watch con un watchOS más nuevo de lo que admite tu versión de iOS. Hace lo mismo que [Watched](https://github.com/34306/watched) 2.0 de Little 34306, con código escrito de nuevo:

- **Emparejamiento**: el iPhone acepta cualquier versión de emparejamiento, también al cambiar entre varios relojes.
- **Funciones del reloj**: si el watchOS es más nuevo que el iOS, se dan por admitidas las funciones que ese iOS no reconoce.
- **Apps**: se pueden instalar en el reloj sin que las frene la versión de watchOS.
- **Sincronización**: más margen de espera para la primera sincronización.

Además, al desinstalarlo se quitan los ajustes de emparejamiento que añade al sistema.

## Instalación

Para jailbreak **rootless** (como Dopamine), iOS 15 o posterior, con ElleKit. Sustituye a Watched (`com.34306.watched`).

1. Haz una copia de seguridad de los datos del reloj. No se sabe si se puede restaurar una copia hecha con un watchOS más nuevo.
2. Instala WatchedPlus desde la fuente y haz un respring.
3. Reinicia el iPhone y el reloj, y vuelve a activar el jailbreak si hace falta.
4. Empareja el reloj desde la app Watch.

`watchedplus status`, en una terminal, muestra si los ajustes están aplicados.

## Límites

- No se ha probado en un iPhone ni con un Apple Watch reales.
- Quita los límites de versión, pero no añade a iOS lo que le falte: algunas funciones nuevas del reloj pueden no ir bien.
- Al desinstalarlo, un reloj emparejado gracias a él puede dejar de ser compatible con el iPhone.
- Los métodos que una versión de iOS no tenga se omiten en vez de cerrar SpringBoard.

## Cómo funciona

Solo se carga en SpringBoard. `Hooks.m` cambia las respuestas de NanoRegistry y AppConduit sobre compatibilidad. `prefs.c` guarda los ajustes que leen los servicios del reloj, que no cargan el tweak; por eso hay que reiniciar.

## Compilar

`make deb` en un Mac o en un iPhone con `theos-dependencies`, o con la acción «Compilar» de GitHub (`ci.sh`). `make test` prueba los cambios con clases falsas en un Mac.

## Licencia

MIT, ver `LICENSE`. La lista de métodos y ajustes del sistema, y sus valores, vienen de Watched (MIT).
