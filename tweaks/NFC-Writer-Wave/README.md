# NFC Writer Wave

App para leer y escribir etiquetas NFC, para iPhone con jailbreak rootless.

- **Leer**: tipo, identificador, espacio y registros de la etiqueta. Si hay un enlace, teléfono o contacto, pregunta antes de abrirlo. También puede leer varias etiquetas seguidas.
- **Escribir**: enlaces, texto, redes Wi-Fi, contactos, teléfonos, SMS, correos y ubicaciones, uno o varios a la vez. Después de escribir vuelve a leer la etiqueta para comprobarla.
- **Guardadas**: las últimas 200 etiquetas leídas o escritas, para verlas o volver a usar sus registros.
- **Herramientas**: ver la memoria, borrar, dar formato, bloquear y, en **Avanzado**, leer y escribir una página o bloque suelto y enviar comandos crudos. Es la parte de «reprogramador»: sirve para programar y reprogramar las etiquetas que administras.

## Instalación

Paquete `NFCWriterWave_…_rootless_iphoneos-arm64.deb`: rootless, iOS 15 o posterior, iPhone 7 o posterior. No necesita respring.

## Etiquetas

| | Leer y escribir NDEF | Ver memoria | Dar formato |
| --- | --- | --- | --- |
| NTAG213, 215 y 216 | sí | sí | sí |
| MIFARE Ultralight EV1 | sí | sí | sí |
| MIFARE Ultralight antiguas | sí | sí | no |
| ISO 15693 | sí | sí | no |
| Tipo 4 y FeliCa con NDEF | sí | no | no |

MIFARE Classic no aparece, porque iOS no permite que las apps la lean.

## Límites

- **MIFARE Classic no se puede leer ni escribir desde el iPhone.** iOS no da acceso a su cifrado Crypto1, ni con jailbreak, porque el límite está en el chip NFC. Para sistemas basados en Classic hace falta un lector aparte (por ejemplo un Proxmark o un ACR122).
- **Emular una tarjeta no es posible.** iOS no deja que una app se haga pasar por una tarjeta (HCE). Esta app lee y graba etiquetas, pero no las imita. Puedes programar etiquetas nuevas para tu sistema de accesos, no suplantar una credencial existente.
- No lee tarjetas bancarias ni pasaportes, no cambia ni copia identificadores de fábrica y no retransmite a otro teléfono. Es a propósito.
- Dar formato solo actúa en los chips de la tabla, y no toca una etiqueta con otra configuración permanente.
- Las etiquetas guardadas están en `/var/mobile/Library/Application Support/com.alonsowave.writerwave`, cifradas mientras el iPhone está bloqueado.

## Cómo funciona

Usa CoreNFC, la interfaz pública de Apple, y no inyecta código en ningún proceso. `ndef.c` codifica y lee los registros y tiene pruebas (`make test`); `Reader.m` habla con las etiquetas; `Screens.m` son las pantallas. El nombre visible se cambia en `NAME`, en el `Makefile`.

## Compilar

Necesita clang, ldid, dpkg y el SDK de iOS 16.5 de Theos:

- En macOS o en el iPhone: `make deb SDK=…/iPhoneOS16.5.sdk`
- En Linux, además con lld: `make deb SDK=…/iPhoneOS16.5.sdk LDFLAGS=-fuse-ld=lld`

## Cambios

- **1.0.1**: la lectura ya no falla con «se perdió la etiqueta». Ahora reintenta la conexión varias veces y lee el NDEF directamente, sin depender de una consulta previa que fallaba en iOS 17 y 18. Si acercas una **MIFARE Classic**, lo dice con claridad en vez de dar un error genérico (el iPhone no puede leerla).
- **1.0.0**: primera versión.

## Licencia

MIT, ver `LICENSE`.
