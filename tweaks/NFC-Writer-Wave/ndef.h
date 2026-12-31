// Codificación y lectura de registros NDEF. C puro, sin dependencias, para poder probarlo en
// cualquier equipo (make test). Los datos de una etiqueta no son de confianza: ninguna función
// lee fuera de la longitud que recibe.
#pragma once
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// Las que codifican devuelven los bytes escritos, o 0 si no caben o la entrada no es válida

// Registro «U»: prefijo abreviado + resto
size_t wave_uri_encode(const char *uri, uint8_t *out, size_t cap);
// Prefijo que corresponde al primer byte; "" si no hay ninguno
const char *wave_uri_prefix(uint8_t code);

// Registro «T» en UTF-8
size_t wave_text_encode(const char *lang, const char *text, uint8_t *out, size_t cap);
// Posición del texto dentro del registro; false si está mal formado
bool wave_text_decode(const uint8_t *p, size_t n, size_t *offset, bool *utf16);

// Wi-Fi (application/vnd.wfa.wsc). pass NULL o vacía: red abierta
size_t wave_wifi_encode(const char *ssid, const char *pass, uint8_t *out, size_t cap);
// Punteros dentro de p; key_len 0 si la red es abierta
bool wave_wifi_decode(const uint8_t *p, size_t n, const uint8_t **ssid, size_t *ssid_len, const uint8_t **key, size_t *key_len);

// Bytes que ocupa un registro dentro de un mensaje
size_t wave_record_size(size_t type_len, size_t id_len, size_t payload_len);

typedef struct {
	const char *name;
	int pages;      // total de páginas de 4 bytes
	uint8_t cc[4];  // contenedor de capacidad que lleva en la página 3
} wave_chip;
// Chip según la respuesta a GET_VERSION; NULL si no se conoce
const wave_chip *wave_chip_from_version(const uint8_t *v, size_t n);

// Lee bytes en hexadecimal. Ignora espacios, dos puntos y guiones. Devuelve cuántos bytes,
// o WAVE_HEX_BAD si hay un carácter inválido, un número impar de dígitos o no caben.
#define WAVE_HEX_BAD ((size_t)-1)
size_t wave_hex_parse(const char *s, uint8_t *out, size_t cap);

typedef enum { WAVE_CC_WRITE, WAVE_CC_READY, WAVE_CC_INCOMPATIBLE } wave_cc_action;
// La página 3 solo permite pasar bits de 0 a 1 y no se puede deshacer
wave_cc_action wave_cc_check(const uint8_t current[4], const wave_chip *chip);
