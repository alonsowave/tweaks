#include "ndef.h"
#include <string.h>

static const char *const prefixes[] = {
	"", "http://www.", "https://www.", "http://", "https://", "tel:", "mailto:",
	"ftp://anonymous:anonymous@", "ftp://ftp.", "ftps://", "sftp://", "smb://", "nfs://", "ftp://",
	"dav://", "news:", "telnet://", "imap:", "rtsp://", "urn:", "pop:", "sip:", "sips:", "tftp:",
	"btspp://", "btl2cap://", "btgoep://", "tcpobex://", "irdaobex://", "file://", "urn:epc:id:",
	"urn:epc:tag:", "urn:epc:pat:", "urn:epc:raw:", "urn:epc:", "urn:nfc:",
};
#define PREFIXES (sizeof(prefixes) / sizeof(*prefixes))

const char *wave_uri_prefix(uint8_t code) {
	return code < PREFIXES ? prefixes[code] : "";
}

size_t wave_uri_encode(const char *uri, uint8_t *out, size_t cap) {
	size_t best = 0, skip = 0;
	for (size_t i = 1; i < PREFIXES; i++) {
		size_t n = strlen(prefixes[i]);
		if (n > skip && !strncmp(uri, prefixes[i], n)) best = i, skip = n;
	}
	size_t rest = strlen(uri) - skip;
	if (!*uri || cap < rest + 1) return 0;
	out[0] = (uint8_t)best;
	memcpy(out + 1, uri + skip, rest);
	return rest + 1;
}

size_t wave_text_encode(const char *lang, const char *text, uint8_t *out, size_t cap) {
	size_t l = strlen(lang), t = strlen(text);
	if (!l || l > 63 || cap < 1 + l + t) return 0;
	out[0] = (uint8_t)l;
	memcpy(out + 1, lang, l);
	memcpy(out + 1 + l, text, t);
	return 1 + l + t;
}

bool wave_text_decode(const uint8_t *p, size_t n, size_t *offset, bool *utf16) {
	if (!n) return false;
	size_t at = 1 + (size_t)(p[0] & 0x3F);
	if (at > n) return false;
	*offset = at;
	*utf16 = p[0] & 0x80;
	return true;
}

enum { WSC_AUTH = 0x1003, WSC_CREDENTIAL = 0x100E, WSC_ENCRYPTION = 0x100F, WSC_MAC = 0x1020,
	WSC_INDEX = 0x1026, WSC_KEY = 0x1027, WSC_SSID = 0x1045 };

static uint8_t *put(uint8_t *at, uint16_t tag, const void *data, size_t n) {
	at[0] = tag >> 8, at[1] = tag & 0xFF, at[2] = (uint8_t)(n >> 8), at[3] = n & 0xFF;
	memcpy(at + 4, data, n);
	return at + 4 + n;
}

size_t wave_wifi_encode(const char *ssid, const char *pass, uint8_t *out, size_t cap) {
	size_t s = strlen(ssid), k = pass ? strlen(pass) : 0;
	if (!s || s > 32 || k > 64 || (k && k < 8)) return 0;
	size_t inner = (4 + 1) + (4 + s) + (4 + 2) + (4 + 2) + (4 + k) + (4 + 6);
	if (cap < 4 + inner) return 0;
	out[0] = WSC_CREDENTIAL >> 8, out[1] = WSC_CREDENTIAL & 0xFF;
	out[2] = (uint8_t)(inner >> 8), out[3] = inner & 0xFF;
	uint8_t *at = put(out + 4, WSC_INDEX, "\x01", 1);
	at = put(at, WSC_SSID, ssid, s);
	at = put(at, WSC_AUTH, k ? "\x00\x20" : "\x00\x01", 2);        // WPA2-PSK / abierta
	at = put(at, WSC_ENCRYPTION, k ? "\x00\x08" : "\x00\x01", 2);  // AES / ninguno
	at = put(at, WSC_KEY, k ? pass : "", k);
	at = put(at, WSC_MAC, "\xFF\xFF\xFF\xFF\xFF\xFF", 6);
	return (size_t)(at - out);
}

static const uint8_t *find(const uint8_t *p, size_t n, uint16_t tag, size_t *len) {
	while (n >= 4) {
		size_t l = (size_t)p[2] << 8 | p[3];
		if (l > n - 4) return NULL;
		if ((p[0] << 8 | p[1]) == tag) {
			*len = l;
			return p + 4;
		}
		p += 4 + l, n -= 4 + l;
	}
	return NULL;
}

bool wave_wifi_decode(const uint8_t *p, size_t n, const uint8_t **ssid, size_t *ssid_len, const uint8_t **key, size_t *key_len) {
	size_t inner;
	const uint8_t *c = find(p, n, WSC_CREDENTIAL, &inner);
	if (!c || !(*ssid = find(c, inner, WSC_SSID, ssid_len)) || !*ssid_len || *ssid_len > 32) return false;
	if (!(*key = find(c, inner, WSC_KEY, key_len))) *key_len = 0;
	return *key_len <= 64;
}

size_t wave_record_size(size_t type_len, size_t id_len, size_t payload_len) {
	return 2 + (payload_len < 256 ? 1 : 4) + (id_len ? 1 : 0) + type_len + id_len + payload_len;
}

const wave_chip *wave_chip_from_version(const uint8_t *v, size_t n) {
	static const wave_chip ntag213 = {"NTAG213", 45, {0xE1, 0x10, 0x12, 0}}, ntag215 = {"NTAG215", 135, {0xE1, 0x10, 0x3E, 0}},
		ntag216 = {"NTAG216", 231, {0xE1, 0x10, 0x6D, 0}}, ev1_48 = {"MIFARE Ultralight EV1 (48 bytes)", 20, {0xE1, 0x10, 0x06, 0}},
		ev1_128 = {"MIFARE Ultralight EV1 (128 bytes)", 41, {0xE1, 0x10, 0x10, 0}};
	if (n != 8 || v[0] != 0 || v[1] != 0x04) return NULL;
	if (v[2] == 0x04 && v[4] == 0x01) switch (v[6]) {
		case 0x0F: return &ntag213;
		case 0x11: return &ntag215;
		case 0x13: return &ntag216;
	}
	if (v[2] == 0x03 && v[4] == 0x01) switch (v[6]) {
		case 0x0B: return &ev1_48;
		case 0x0E: return &ev1_128;
	}
	return NULL;
}

wave_cc_action wave_cc_check(const uint8_t current[4], const wave_chip *chip) {
	if (!memcmp(current, chip->cc, 4)) return WAVE_CC_READY;
	return memcmp(current, "\0\0\0\0", 4) ? WAVE_CC_INCOMPATIBLE : WAVE_CC_WRITE;
}

static int hexval(char ch) {
	if (ch >= '0' && ch <= '9') return ch - '0';
	if (ch >= 'a' && ch <= 'f') return ch - 'a' + 10;
	if (ch >= 'A' && ch <= 'F') return ch - 'A' + 10;
	return -1;
}

size_t wave_hex_parse(const char *s, uint8_t *out, size_t cap) {
	size_t n = 0;
	int hi = -1;
	for (; *s; s++) {
		if (*s == ' ' || *s == ':' || *s == '-' || *s == '\n' || *s == '\t' || *s == '\r') continue;
		int v = hexval(*s);
		if (v < 0) return WAVE_HEX_BAD;
		if (hi < 0) hi = v;
		else {
			if (n >= cap) return WAVE_HEX_BAD;
			out[n++] = (uint8_t)(hi << 4 | v);
			hi = -1;
		}
	}
	return hi < 0 ? n : WAVE_HEX_BAD;  // sin medio byte suelto
}
