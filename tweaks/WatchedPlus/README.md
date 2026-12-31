# WatchedPlus

Empareja un Apple Watch con un watchOS más nuevo de lo que admite tu versión de iOS. Hace lo mismo que [Watched](https://github.com/34306/watched) 2.0 de Little 34306, con código escrito de nuevo:

- **Emparejamiento**: el iPhone acepta cualquier versión de emparejamiento, también al cambiar entre varios relojes.
- **Funciones del reloj**: si el watchOS es más nuevo que el iOS, se dan por admitidas las funciones que ese iOS no reconoce.
- **Apps**: se pueden instalar en el reloj sin que las frene la versión de watchOS.
- **Sincronización**: más margen de espera para la primera sincronización.

Además, al desinstalarlo se quitan los ajustes de emparejamiento que añade al sistema.

## Antes de usarlo

**No borres ni desvincules un reloj que funciona solo para probarlo.** Si el emparejamiento falla, te quedas sin reloj hasta que lo emparejes con otro iPhone compatible.

WatchedPlus quita los límites de versión, pero no cambia la forma en que se comunican los dos dispositivos. Con watchOS 26 o posterior en iOS 18 o anterior **lo más probable es que no baste**:

- [PairBack](https://github.com/marthabo/apple-pairback) explica que esos relojes usan un emparejamiento nuevo que iOS 18 trae desactivado.
- [RePair](https://github.com/Helveticon/rePair) tuvo que adaptar además el intercambio de emparejamiento, y solo lo ha probado con un iPhone 11 con iOS 18.1.1 y un Series 8.

El **Apple Watch Ultra 3** sale de fábrica con watchOS 26, y Apple pide un iPhone 11 o posterior con iOS 26 ([compatibilidad](https://support.apple.com/118490)). No consta que nadie lo haya emparejado con iOS 18. La vía segura es actualizar el iPhone a iOS 26 o posterior, a costa del jailbreak actual.

## Versiones de iOS

| Paquete | Jailbreak | iOS |
| --- | --- | --- |
| `…_rootless_iphoneos-arm64.deb` | rootless (Dopamine, palera1n rootless) | 15 o posterior |
| `…_roothide_iphoneos-arm64e.deb` | RootHide | 15 o posterior |
| `…_rootful_iphoneos-arm.deb` | rootful (checkra1n, unc0ver, Taurine, palera1n rootful) | 12 o posterior |

Sileo elige el que corresponde. No hay límite superior, pero hace falta un jailbreak para esa versión de iOS.

No funciona en:

- iOS 11 o anterior.
- iOS 12 y 13 en iPhone XS, XR, 11 y posteriores (chips A12 y A13): se instala, pero no se carga, porque Xcode ya no genera código para esa combinación.

## Instalación

1. Instala WatchedPlus desde la fuente y haz un respring. Sustituye a Watched (`com.34306.watched`).
2. Reinicia el iPhone y el reloj, y vuelve a activar el jailbreak si hace falta.
3. Empareja el reloj desde la app Watch.

`watchedplus status`, en una terminal, muestra si los ajustes están aplicados.

## Límites

- No se ha probado en un iPhone ni con un Apple Watch reales.
- Algunas funciones nuevas del reloj pueden no ir bien con un iOS anterior.
- No se sabe si se puede restaurar una copia de seguridad hecha con un watchOS más nuevo.
- Al desinstalarlo, un reloj emparejado gracias a él puede dejar de ser compatible con el iPhone.
- Los métodos que una versión de iOS no tenga se omiten en vez de cerrar SpringBoard.

## Cómo funciona

Solo se carga en SpringBoard. `Hooks.m` cambia las respuestas de NanoRegistry y AppConduit sobre compatibilidad. `prefs.c` guarda los ajustes que leen los servicios del reloj, que no cargan el tweak; por eso hay que reiniciar.

## Compilar

`make all` en un Mac (`make rootless`, `make roothide` o `make rootful` para uno solo) o en un iPhone con `theos-dependencies`, o con la acción «Compilar» de GitHub (`ci.sh`). `make test` prueba los cambios con clases falsas en un Mac.

## Cambios

- **1.1.0** (pendiente de publicar; en la fuente está la 1.0.0 rootless): paquetes para jailbreaks rootful (iOS 12 o posterior) y RootHide.
- **1.0.0**: primera versión.

## Licencia

MIT, ver `LICENSE`. La lista de métodos y ajustes del sistema, y sus valores, vienen de Watched (MIT).
