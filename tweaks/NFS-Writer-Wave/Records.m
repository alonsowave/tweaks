#import "Wave.h"

static NSData *Encoded(size_t (^encode)(uint8_t *out, size_t cap), size_t cap) {
	NSMutableData *d = [NSMutableData dataWithLength:cap];
	size_t n = encode(d.mutableBytes, cap);
	if (!n) return nil;
	d.length = n;
	return d;
}

WaveRecord *WaveMakeRecord(NFCTypeNameFormat tnf, NSString *type, NSData *payload) {
	if (!payload) return nil;
	return @{@"tnf": @(tnf), @"type": [type dataUsingEncoding:NSUTF8StringEncoding], @"id": NSData.data, @"payload": payload};
}

WaveRecord *WaveURIRecord(NSString *uri) {
	const char *s = uri.UTF8String;
	return WaveMakeRecord(NFCTypeNameFormatNFCWellKnown, @"U", Encoded(^(uint8_t *o, size_t c) { return wave_uri_encode(s, o, c); }, strlen(s) + 1));
}

WaveRecord *WaveTextRecord(NSString *text) {
	const char *s = text.UTF8String;
	return WaveMakeRecord(NFCTypeNameFormatNFCWellKnown, @"T", Encoded(^(uint8_t *o, size_t c) { return wave_text_encode("es", s, o, c); }, strlen(s) + 3));
}

WaveRecord *WaveWiFiRecord(NSString *ssid, NSString *pass) {
	const char *s = ssid.UTF8String, *p = pass.UTF8String;
	return WaveMakeRecord(NFCTypeNameFormatMedia, @"application/vnd.wfa.wsc", Encoded(^(uint8_t *o, size_t c) { return wave_wifi_encode(s, p, o, c); }, 256));
}

static NSString *VCardEscape(NSString *s) {
	for (NSArray *r in @[@[@"\\", @"\\\\"], @[@"\n", @"\\n"], @[@",", @"\\,"], @[@";", @"\\;"]])
		s = [s stringByReplacingOccurrencesOfString:r[0] withString:r[1]];
	return s;
}

WaveRecord *WaveContactRecord(NSString *name, NSString *phone, NSString *mail, NSString *org) {
	NSMutableString *v = [NSMutableString stringWithFormat:@"BEGIN:VCARD\r\nVERSION:3.0\r\nN:;%@;;;\r\nFN:%@\r\n", VCardEscape(name), VCardEscape(name)];
	if (phone.length) [v appendFormat:@"TEL:%@\r\n", VCardEscape(phone)];
	if (mail.length) [v appendFormat:@"EMAIL:%@\r\n", VCardEscape(mail)];
	if (org.length) [v appendFormat:@"ORG:%@\r\n", VCardEscape(org)];
	[v appendString:@"END:VCARD\r\n"];
	return WaveMakeRecord(NFCTypeNameFormatMedia, @"text/vcard", [v dataUsingEncoding:NSUTF8StringEncoding]);
}

NSUInteger WaveMessageSize(NSArray<WaveRecord *> *records) {
	NSUInteger n = 0;
	for (WaveRecord *r in records) n += wave_record_size([r[@"type"] length], [r[@"id"] length], [r[@"payload"] length]);
	return n;
}

NFCNDEFMessage *WaveMessage(NSArray<WaveRecord *> *records) {
	NSMutableArray *a = [NSMutableArray array];
	for (WaveRecord *r in records)
		[a addObject:[[NFCNDEFPayload alloc] initWithFormat:[r[@"tnf"] unsignedCharValue] type:r[@"type"] identifier:r[@"id"] payload:r[@"payload"]]];
	if (!a.count)  // mensaje vacío: un único registro vacío
		[a addObject:[[NFCNDEFPayload alloc] initWithFormat:NFCTypeNameFormatEmpty type:NSData.data identifier:NSData.data payload:NSData.data]];
	return [[NFCNDEFMessage alloc] initWithNDEFRecords:a];
}

NSArray<WaveRecord *> *WaveRecordsFromMessage(NFCNDEFMessage *message) {
	NSMutableArray *a = [NSMutableArray array];
	for (NFCNDEFPayload *p in message.records)
		if (p.typeNameFormat != NFCTypeNameFormatEmpty)
			[a addObject:@{@"tnf": @(p.typeNameFormat), @"type": p.type ?: NSData.data, @"id": p.identifier ?: NSData.data, @"payload": p.payload ?: NSData.data}];
	return a;
}

NSString *WaveHex(NSData *data, NSString *separator) {
	NSMutableArray *a = [NSMutableArray array];
	const uint8_t *b = data.bytes;
	for (NSUInteger i = 0; i < data.length; i++) [a addObject:[NSString stringWithFormat:@"%02X", b[i]]];
	return [a componentsJoinedByString:separator];
}

@implementation WaveDescription
@end

static NSString *UTF8(const void *bytes, size_t n) {
	return [[NSString alloc] initWithBytes:bytes length:n encoding:NSUTF8StringEncoding];
}

// Devuelve NO si el contenido no se entiende; entonces se enseña en hexadecimal
static BOOL Fill(WaveDescription *d, NSInteger tnf, NSString *type, NSData *payload) {
	const uint8_t *p = payload.bytes;
	size_t n = payload.length;
	BOOL wellKnown = tnf == NFCTypeNameFormatNFCWellKnown, media = tnf == NFCTypeNameFormatMedia;
	if ((wellKnown && [type isEqual:@"U"] && n) || tnf == NFCTypeNameFormatAbsoluteURI) {
		NSString *rest = wellKnown ? UTF8(p + 1, n - 1) : type;
		if (!rest) return NO;
		NSString *uri = wellKnown ? [@(wave_uri_prefix(p[0])) stringByAppendingString:rest] : rest;
		NSString *scheme = [uri componentsSeparatedByString:@":"].firstObject.lowercaseString;
		NSArray *kind = @{@"tel": @[@"Teléfono", @"phone"], @"sms": @[@"SMS", @"message"], @"mailto": @[@"Correo", @"envelope"],
			@"geo": @[@"Ubicación", @"mappin.and.ellipse"]}[scheme] ?: @[@"Enlace", @"link"];
		d.title = kind[0], d.symbol = kind[1], d.text = uri;
		if ([scheme isEqual:@"geo"]) {
			NSString *at = [[uri substringFromIndex:4] componentsSeparatedByCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@";?"]].firstObject;
			NSURLComponents *maps = [NSURLComponents componentsWithString:@"https://maps.apple.com/"];
			maps.queryItems = @[[NSURLQueryItem queryItemWithName:@"q" value:at]];
			d.url = maps.URL;
		} else {
			NSURL *url = [NSURL URLWithString:uri];
			d.url = url.scheme.length ? url : nil;
		}
		return YES;
	}
	if (wellKnown && [type isEqual:@"T"]) {
		size_t at;
		bool utf16;
		if (!wave_text_decode(p, n, &at, &utf16)) return NO;
		d.title = @"Texto", d.symbol = @"text.alignleft";
		// Sin marca de orden de bytes, UTF-16 es big endian
		BOOL bom = utf16 && n - at >= 2 && ((p[at] == 0xFF && p[at + 1] == 0xFE) || (p[at] == 0xFE && p[at + 1] == 0xFF));
		d.text = [[NSString alloc] initWithBytes:p + at length:n - at
			encoding:!utf16 ? NSUTF8StringEncoding : bom ? NSUTF16StringEncoding : NSUTF16BigEndianStringEncoding];
		return d.text != nil;
	}
	if (media && [type.lowercaseString isEqual:@"application/vnd.wfa.wsc"]) {
		const uint8_t *ssid, *key;
		size_t sl, kl;
		if (!wave_wifi_decode(p, n, &ssid, &sl, &key, &kl)) return NO;
		NSString *name = UTF8(ssid, sl), *pass = kl ? UTF8(key, kl) : @"";
		if (!name || !pass) return NO;
		d.title = @"Red Wi-Fi", d.symbol = @"wifi", d.password = pass;
		d.text = pass.length ? [NSString stringWithFormat:@"%@\nContraseña: %@", name, pass] : [name stringByAppendingString:@"\nRed abierta"];
		return YES;
	}
	if (media && [@[@"text/vcard", @"text/x-vcard"] containsObject:type.lowercaseString]) {
		NSString *card = UTF8(p, n);
		if (!card) return NO;
		d.title = @"Contacto", d.symbol = @"person.crop.circle", d.vcard = payload, d.text = card;
		return YES;
	}
	if (media && [type.lowercaseString hasPrefix:@"text/"]) {
		d.title = type, d.symbol = @"doc.text", d.text = UTF8(p, n);
		return d.text != nil;
	}
	return NO;
}

WaveDescription *WaveDescribe(WaveRecord *record) {
	WaveDescription *d = [WaveDescription new];
	NSString *type = UTF8([record[@"type"] bytes], [record[@"type"] length]) ?: WaveHex(record[@"type"], @"");
	if (!Fill(d, [record[@"tnf"] integerValue], type, record[@"payload"])) {
		d = [WaveDescription new];
		d.title = type.length ? type : @"Registro sin tipo", d.symbol = @"doc", d.text = WaveHex(record[@"payload"], @" ");
	}
	return d;
}
