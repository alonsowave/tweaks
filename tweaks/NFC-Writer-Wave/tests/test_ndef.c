#include "../ndef.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CHECK(c) do { if (!(c)) { printf("FALLO %s:%d %s\n", __FILE__, __LINE__, #c); exit(1); } } while (0)

int main(void) {
	uint8_t b[512];
	CHECK(wave_uri_encode("https://www.example.com", b, sizeof b) == 12 && b[0] == 2 && !memcmp(b + 1, "example.com", 11));
	CHECK(wave_uri_encode("https://a.es", b, sizeof b) == 5 && b[0] == 4);
	CHECK(wave_uri_encode("tel:+34600", b, sizeof b) == 7 && b[0] == 5);
	CHECK(wave_uri_encode("geo:1,2", b, sizeof b) == 8 && b[0] == 0);
	CHECK(wave_uri_encode("urn:epc:id:x", b, sizeof b) == 2 && b[0] == 0x1E);
	CHECK(!wave_uri_encode("", b, sizeof b) && !wave_uri_encode("geo:1,2", b, 7));
	CHECK(!strcmp(wave_uri_prefix(0x23), "urn:nfc:") && !*wave_uri_prefix(0x24) && !*wave_uri_prefix(0xFF));

	size_t at, n;
	bool u16;
	CHECK((n = wave_text_encode("es", "año", b, sizeof b)) == 7 && !memcmp(b, "\x02" "esa\xC3\xB1o", 7));
	CHECK(wave_text_decode(b, n, &at, &u16) && at == 3 && !u16);
	CHECK(!wave_text_decode(b, 0, &at, &u16) && !wave_text_decode((uint8_t[]){0x05, 'e'}, 2, &at, &u16));
	CHECK(wave_text_decode((uint8_t[]){0x82, 'e', 's'}, 3, &at, &u16) && at == 3 && u16);

	const uint8_t *s, *k;
	size_t sl, kl;
	CHECK((n = wave_wifi_encode("Casa", "clave-1234", b, sizeof b)) == 4 + 5 + 8 + 6 + 6 + 14 + 10);
	CHECK(wave_wifi_decode(b, n, &s, &sl, &k, &kl) && sl == 4 && !memcmp(s, "Casa", 4) && kl == 10 && !memcmp(k, "clave-1234", 10));
	for (size_t i = 0; i < n; i++) {  // cortado en cualquier punto; copia exacta para que ASan vea lecturas de más
		uint8_t *c = malloc(i ? i : 1);
		memcpy(c, b, i);
		CHECK(!wave_wifi_decode(c, i, &s, &sl, &k, &kl));
		free(c);
	}
	CHECK((n = wave_wifi_encode("Abierta", NULL, b, sizeof b)) && wave_wifi_decode(b, n, &s, &sl, &k, &kl) && kl == 0);
	CHECK(!wave_wifi_encode("Casa", "corta", b, sizeof b) && !wave_wifi_encode("", NULL, b, sizeof b) && !wave_wifi_encode("Casa", NULL, b, 20));
	CHECK(!wave_wifi_encode("123456789012345678901234567890123", NULL, b, sizeof b));

	CHECK(wave_record_size(0, 0, 0) == 3 && wave_record_size(1, 0, 255) == 259 && wave_record_size(1, 2, 256) == 266);

	const wave_chip *c = wave_chip_from_version((uint8_t[]){0, 4, 4, 2, 1, 0, 0x11, 3}, 8);
	CHECK(c && c->pages == 135 && c->cc[2] * 8 == 496);
	CHECK(wave_cc_check((uint8_t[]){0, 0, 0, 0}, c) == WAVE_CC_WRITE && wave_cc_check(c->cc, c) == WAVE_CC_READY);
	CHECK(wave_cc_check((uint8_t[]){0xE1, 0x10, 0x12, 0}, c) == WAVE_CC_INCOMPATIBLE);
	CHECK(!wave_chip_from_version((uint8_t[]){0, 4, 4}, 3) && !wave_chip_from_version((uint8_t[]){0, 4, 4, 2, 2, 0, 0x13, 3}, 8));

	srand(1);
	for (int i = 0; i < 200000; i++) {  // datos al azar
		size_t len = (size_t)rand() % 40;
		uint8_t *r = malloc(len ? len : 1);
		for (size_t j = 0; j < len; j++) r[j] = (uint8_t)rand();
		if (len > 4 && i % 2) r[0] = 0x10, r[1] = 0x0E, r[2] = 0, r[3] = (uint8_t)(len - 4);
		if (len > 8 && i % 2) r[4] = 0x10, r[5] = 0x45, r[6] = 0;
		if (wave_wifi_decode(r, len, &s, &sl, &k, &kl)) CHECK(s + sl <= r + len && (!kl || k + kl <= r + len));
		if (wave_text_decode(r, len, &at, &u16)) CHECK(at <= len);
		free(r);
	}
	uint8_t hx[8];
	CHECK(wave_hex_parse("04:A2 7B-1c", hx, sizeof hx) == 4 && hx[0] == 4 && hx[1] == 0xA2 && hx[2] == 0x7B && hx[3] == 0x1C);
	CHECK(wave_hex_parse("", hx, sizeof hx) == 0 && wave_hex_parse("  ::  ", hx, sizeof hx) == 0);
	CHECK(wave_hex_parse("0", hx, sizeof hx) == WAVE_HEX_BAD && wave_hex_parse("0g", hx, sizeof hx) == WAVE_HEX_BAD);
	CHECK(wave_hex_parse("A1B2", hx, 1) == WAVE_HEX_BAD && wave_hex_parse("ABCDEF", hx, 2) == WAVE_HEX_BAD);

	puts("Pruebas NDEF: todo correcto");
	return 0;
}
