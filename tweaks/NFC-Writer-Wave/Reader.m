#import "Wave.h"

typedef id<NFCTag, NFCNDEFTag> AnyTag;

@implementation WaveReader {
	NFCTagReaderSession *_session;
	WaveMode _mode;
	NSArray<WaveRecord *> *_records;
	void (^_done)(WaveTag *, NSString *);
}

+ (WaveReader *)shared {
	static WaveReader *s;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ s = [WaveReader new]; });
	return s;
}

- (void)start:(WaveMode)mode records:(NSArray<WaveRecord *> *)records done:(void (^)(WaveTag *, NSString *))done {
	if (_session) return;
	if (!NFCTagReaderSession.readingAvailable) return done(nil, @"Este iPhone no permite leer NFC ahora mismo.");
	_session = [[NFCTagReaderSession alloc] initWithPollingOption:NFCPollingISO14443 | NFCPollingISO15693 | NFCPollingISO18092
		delegate:self queue:dispatch_get_main_queue()];
	if (!_session) return done(nil, @"iOS no ha permitido abrir el lector NFC.");
	_mode = mode, _records = [records copy], _done = [done copy];
	_session.alertMessage = @"Acerca la parte de arriba del iPhone a la etiqueta.";
	[_session beginSession];
}

#pragma mark - Final de la sesión

- (void)fail:(NSString *)message {
	void (^done)(WaveTag *, NSString *) = _done;
	NFCTagReaderSession *session = _session;
	_session = nil, _done = nil;
	[session invalidateSessionWithErrorMessage:message];
	if (done) done(nil, message);
}

- (void)finish:(WaveTag *)tag message:(NSString *)message {
	NFCTagReaderSession *session = _session;
	if (!session) return;
	void (^done)(WaveTag *, NSString *) = _done;
	session.alertMessage = message;
	if (_mode == WaveModeRead && [NSUserDefaults.standardUserDefaults boolForKey:WAVE_CONTINUOUS]) {
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{
			if (self->_session != session) return;
			session.alertMessage = @"Acerca la siguiente etiqueta.";
			[session restartPolling];
		});
	} else {
		_session = nil, _done = nil;
		[session invalidateSession];
	}
	done(tag, nil);
}

- (void)tagReaderSession:(NFCTagReaderSession *)session didInvalidateWithError:(NSError *)error {
	if (session != _session) return;  // la hemos cerrado nosotros
	void (^done)(WaveTag *, NSString *) = _done;
	_session = nil, _done = nil;
	BOOL ours = [error.domain isEqual:NFCErrorDomain];
	if (ours && error.code == NFCReaderSessionInvalidationErrorUserCanceled) return;
	if (ours && error.code == NFCReaderSessionInvalidationErrorSessionTimeout)
		return done(nil, _mode == WaveModeRead && [NSUserDefaults.standardUserDefaults boolForKey:WAVE_CONTINUOUS] ? @"Se acabó el tiempo de lectura (60 segundos)." : @"No se ha detectado ninguna etiqueta.");
	if (ours && error.code == NFCReaderSessionInvalidationErrorSystemIsBusy) return done(nil, @"El NFC está ocupado. Espera unos segundos y prueba otra vez.");
	done(nil, error.localizedDescription);
}

#pragma mark - Etiqueta detectada

- (void)tagReaderSession:(NFCTagReaderSession *)session didDetectTags:(NSArray<__kindof id<NFCTag>> *)tags {
	if (session != _session) return;
	if (tags.count != 1) {
		session.alertMessage = @"Hay más de una etiqueta. Deja solo una.";
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, NSEC_PER_SEC), dispatch_get_main_queue(), ^{
			if (self->_session == session) [session restartPolling];
		});
		return;
	}
	AnyTag tag = tags.firstObject;
	NSMutableDictionary *info = [self describe:tag];
	[self connect:tag info:info tries:4];
}

// iOS a veces pierde la conexión en el primer intento aunque la etiqueta esté bien puesta: reintenta.
static BOOL Retryable(NSError *error) {
	return [error.domain isEqual:NFCErrorDomain] &&
		(error.code == NFCReaderTransceiveErrorTagConnectionLost || error.code == NFCReaderTransceiveErrorRetryExceeded || error.code == NFCReaderTransceiveErrorTagNotConnected);
}

- (void)connect:(AnyTag)tag info:(NSMutableDictionary *)info tries:(int)tries {
	NFCTagReaderSession *session = _session;
	[session connectToTag:tag completionHandler:^(NSError *error) {
		if (session != self->_session) return;
		if (error) {
			if (tries > 0) {
				dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
					if (session == self->_session) [self connect:tag info:info tries:tries - 1];
				});
				return;
			}
			return [self fail:@"No se pudo conectar con la etiqueta. Mantenla pegada a la parte de arriba del iPhone, sin moverla."];
		}
		[self afterConnect:tag info:info];
	}];
}

// Vuelve a conectar con la misma etiqueta (tras una operación o una pérdida de conexión)
- (void)reconnect:(AnyTag)tag then:(void (^)(BOOL ok))then {
	NFCTagReaderSession *session = _session;
	[session connectToTag:tag completionHandler:^(NSError *error) {
		if (session == self->_session) then(error == nil);
	}];
}

- (void)afterConnect:(AnyTag)tag info:(NSMutableDictionary *)info {
	switch (_mode) {
		case WaveModeFormat: return [self format:tag info:info];
		case WaveModeReadRaw:
		case WaveModeWriteRaw:
		case WaveModeCommand: return [self advanced:tag info:info];
		case WaveModeRead:
		case WaveModeDump: return [self readNDEF:tag tries:4 info:info];
		default: return [self writeFlow:tag info:info tries:4];
	}
}

- (NSMutableDictionary *)describe:(AnyTag)tag {
	NSString *kind = @"Etiqueta NFC";
	NSData *uid = NSData.data;
	switch (tag.type) {
		case NFCTagTypeMiFare: {
			id<NFCMiFareTag> t = [tag asNFCMiFareTag];
			uid = t.identifier;
			kind = t.mifareFamily == NFCMiFareUltralight ? @"NTAG / MIFARE Ultralight" : t.mifareFamily == NFCMiFarePlus ? @"MIFARE Plus"
				: t.mifareFamily == NFCMiFareDESFire ? @"MIFARE DESFire" : @"ISO 14443 tipo A";
			break;
		}
		case NFCTagTypeISO15693: {  // CoreNFC da el UID ya en orden de lectura (E0…)
			uid = [tag asNFCISO15693Tag].identifier, kind = @"ISO 15693";
			break;
		}
		case NFCTagTypeFeliCa: uid = [tag asNFCFeliCaTag].currentIDm, kind = @"FeliCa"; break;
		case NFCTagTypeISO7816Compatible: uid = [tag asNFCISO7816Tag].identifier, kind = @"ISO 7816 (tipo 4)"; break;
	}
	return [@{@"kind": kind, @"uid": WaveHex(uid ?: NSData.data, @":"), @"date": NSDate.date, @"records": @[]} mutableCopy];
}

// Lee el mensaje NDEF, reconectando si se pierde la conexión. Para «ver memoria» sigue adelante aunque no haya NDEF.
- (void)readNDEF:(AnyTag)tag tries:(int)tries info:(NSMutableDictionary *)info {
	NFCTagReaderSession *session = _session;
	[tag readNDEFWithCompletionHandler:^(NFCNDEFMessage *message, NSError *error) {
		if (session != self->_session) return;
		BOOL empty = [error.domain isEqual:NFCErrorDomain] && error.code == NFCNdefReaderSessionErrorZeroLengthMessage;
		if (!error || empty) {
			info[@"records"] = message ? WaveRecordsFromMessage(message) : @[];
			return [self afterRead:tag info:info];
		}
		if (Retryable(error) && tries > 0)
			return [self reconnect:tag then:^(BOOL ok) {
				if (ok) [self readNDEF:tag tries:tries - 1 info:info];
				else [self readFailed:tag];
			}];
		if (self->_mode == WaveModeDump) {  // sin NDEF legible, se intenta volcar la memoria igualmente
			info[@"records"] = @[];
			return [self afterRead:tag info:info];
		}
		[self readFailed:tag];
	}];
}

- (void)readFailed:(AnyTag)tag {
	if (tag.type == NFCTagTypeMiFare && [tag asNFCMiFareTag].mifareFamily == NFCMiFareUnknown)
		return [self fail:@"Parece una tarjeta MIFARE Classic. El iPhone no puede leerla: iOS no da acceso a su cifrado. Para estas necesitas un lector aparte."];
	[self fail:@"No se pudo leer. Mantén la etiqueta pegada a la parte de arriba del iPhone, sin moverla, hasta que termine."];
}

// Tras leer: reconecta y, solo para enriquecer, pregunta el estado NDEF (sin que un fallo aquí estropee la lectura)
- (void)afterRead:(AnyTag)tag info:(NSMutableDictionary *)info {
	NFCTagReaderSession *session = _session;
	NSString *message = [info[@"records"] count] ? @"Etiqueta leída" : @"Etiqueta leída, sin registros";
	[self reconnect:tag then:^(BOOL ok) {
		if (session != self->_session) return;
		if (self->_mode == WaveModeDump) {
			if (ok) [self dump:tag info:info];
			else [self fail:@"No se pudo leer la memoria. No muevas la etiqueta y prueba otra vez."];
			return;
		}
		if (!ok) return [self finish:info message:message];
		[tag queryNDEFStatusWithCompletionHandler:^(NFCNDEFStatus status, NSUInteger capacity, NSError *e) {
			if (session != self->_session) return;
			if (!e) {
				info[@"capacity"] = @(capacity);
				info[@"writable"] = @(status == NFCNDEFStatusReadWrite);
				info[@"state"] = status == NFCNDEFStatusReadWrite ? @"Se puede escribir" : status == NFCNDEFStatusReadOnly ? @"Solo lectura" : @"Sin formato NDEF";
			}
			[self finish:info message:message];
		}];
	}];
}

// Escribir, borrar y bloquear necesitan saber si la etiqueta admite NDEF; esa consulta también se reintenta
- (void)writeFlow:(AnyTag)tag info:(NSMutableDictionary *)info tries:(int)tries {
	NFCTagReaderSession *session = _session;
	[tag queryNDEFStatusWithCompletionHandler:^(NFCNDEFStatus status, NSUInteger capacity, NSError *e) {
		if (session != self->_session) return;
		if (e) {
			if (Retryable(e) && tries > 0)
				return [self reconnect:tag then:^(BOOL ok) {
					if (ok) [self writeFlow:tag info:info tries:tries - 1];
					else [self writeFailed:tag];
				}];
			return [self writeFailed:tag];
		}
		info[@"capacity"] = @(capacity);
		info[@"writable"] = @(status == NFCNDEFStatusReadWrite);
		info[@"state"] = status == NFCNDEFStatusReadWrite ? @"Se puede escribir" : status == NFCNDEFStatusReadOnly ? @"Solo lectura" : @"Sin formato NDEF";
		[self runWrite:tag status:status capacity:capacity info:info];
	}];
}

- (void)writeFailed:(AnyTag)tag {
	if (tag.type == NFCTagTypeMiFare && [tag asNFCMiFareTag].mifareFamily == NFCMiFareUnknown)
		return [self fail:@"Parece una tarjeta MIFARE Classic. El iPhone no puede escribir en ella: iOS no da acceso a su cifrado."];
	[self fail:@"No se pudo preparar la escritura. Mantén la etiqueta pegada al iPhone, sin moverla, y prueba otra vez."];
}

- (void)runWrite:(AnyTag)tag status:(NFCNDEFStatus)status capacity:(NSUInteger)capacity info:(NSMutableDictionary *)info {
	switch (_mode) {
		case WaveModeWrite:
		case WaveModeErase: {
			if (status == NFCNDEFStatusReadOnly) return [self fail:@"La etiqueta es de solo lectura."];
			if (status != NFCNDEFStatusReadWrite) return [self fail:@"La etiqueta no tiene formato NDEF. Prueba con Herramientas → Dar formato."];
			NSArray *records = _mode == WaveModeErase ? @[] : _records;
			NFCNDEFMessage *message = WaveMessage(records);
			if (message.length > capacity)
				return [self fail:[NSString stringWithFormat:@"No cabe: son %lu bytes y la etiqueta admite %lu.", (unsigned long)message.length, (unsigned long)capacity]];
			[self write:message to:tag records:records info:info];
			return;
		}
		case WaveModeLock: {
			if (status == NFCNDEFStatusReadOnly) return [self fail:@"La etiqueta ya era de solo lectura."];
			if (status != NFCNDEFStatusReadWrite) return [self fail:@"Solo se pueden bloquear etiquetas con formato NDEF."];
			NFCTagReaderSession *session = _session;
			[tag writeLockWithCompletionHandler:^(NSError *error) {
				if (session != self->_session) return;
				if (error) return [self fail:@"No se pudo confirmar el bloqueo. Lee la etiqueta para ver cómo ha quedado."];
				info[@"writable"] = @NO, info[@"state"] = @"Solo lectura";
				[self finish:info message:@"Etiqueta bloqueada"];
			}];
			return;
		}
		default: return;
	}
}

// Escribe y vuelve a leer para comprobar lo escrito
- (void)write:(NFCNDEFMessage *)message to:(AnyTag)tag records:(NSArray *)records info:(NSMutableDictionary *)info {
	NFCTagReaderSession *session = _session;
	[tag writeNDEF:message completionHandler:^(NSError *error) {
		if (session != self->_session) return;
		if (error) return [self fail:@"No se pudo escribir. La etiqueta puede haber quedado a medias: escríbela otra vez."];
		[tag readNDEFWithCompletionHandler:^(NFCNDEFMessage *back, NSError *e) {
			if (session != self->_session) return;
			BOOL same = back ? [WaveRecordsFromMessage(back) isEqual:records] : !records.count && e.code == NFCNdefReaderSessionErrorZeroLengthMessage;
			if (!same) return [self fail:@"Se escribió, pero no se pudo comprobar. Lee la etiqueta para confirmarlo."];
			info[@"records"] = records;
			[self finish:info message:records.count ? @"Escrita y comprobada" : @"Etiqueta borrada"];
		}];
	}];
}

#pragma mark - NTAG y Ultralight

static NSData *Bytes(const uint8_t *b, NSUInteger n) { return [NSData dataWithBytes:b length:n]; }

- (void)command:(NSData *)command to:(id<NFCMiFareTag>)tag done:(void (^)(NSData *response))done {
	NFCTagReaderSession *session = _session;
	[tag sendMiFareCommand:command completionHandler:^(NSData *response, NSError *error) {
		if (session == self->_session) done(error ? nil : response);
	}];
}

// Prepara una etiqueta en blanco para NDEF. Solo chips reconocidos, y sin tocar una página 3 con otro
// contenido, porque sus bits no se pueden volver a poner a 0.
- (void)format:(AnyTag)any info:(NSMutableDictionary *)info {
	id<NFCMiFareTag> tag = any.type == NFCTagTypeMiFare ? [any asNFCMiFareTag] : nil;
	if (tag.mifareFamily != NFCMiFareUltralight) return [self fail:@"Solo se puede dar formato a NTAG213/215/216 y Ultralight EV1."];
	[self command:Bytes((uint8_t[]){0x60}, 1) to:tag done:^(NSData *version) {
		const wave_chip *chip = version ? wave_chip_from_version(version.bytes, version.length) : NULL;
		if (!chip) return [self fail:@"No reconozco este chip, así que no lo he modificado."];
		info[@"kind"] = @(chip->name);
		[self command:Bytes((uint8_t[]){0x30, 3}, 2) to:tag done:^(NSData *page) {
			if (page.length != 16) return [self fail:@"No se pudo leer la etiqueta. No la he modificado."];
			wave_cc_action action = wave_cc_check(page.bytes, chip);
			if (action == WAVE_CC_INCOMPATIBLE) return [self fail:@"La etiqueta ya tiene otra configuración permanente. No la he modificado."];
			// Primero el mensaje vacío (página 4), que se puede repetir; la página 3, al final
			[self command:Bytes((uint8_t[]){0xA2, 4, 0x03, 0x00, 0xFE, 0x00}, 6) to:tag done:^(NSData *ack) {
				void (^verify)(void) = ^{
					[self command:Bytes((uint8_t[]){0x30, 3}, 2) to:tag done:^(NSData *after) {
						const uint8_t *b = after.bytes;
						if (after.length != 16 || wave_cc_check(b, chip) != WAVE_CC_READY || memcmp(b + 4, "\x03\x00\xFE\x00", 4))
							return [self fail:@"No se pudo dar formato. La etiqueta puede estar protegida."];
						info[@"capacity"] = @(chip->cc[2] * 8), info[@"writable"] = @YES, info[@"state"] = @"Se puede escribir";
						[self finish:info message:@"Etiqueta lista para escribir"];
					}];
				};
				if (![self acknowledged:ack]) return [self fail:@"La etiqueta está protegida contra escritura."];
				if (action == WAVE_CC_READY) return verify();
				[self command:Bytes((uint8_t[]){0xA2, 3, chip->cc[0], chip->cc[1], chip->cc[2], chip->cc[3]}, 6) to:tag done:^(NSData *ack2) { verify(); }];
			}];
		}];
	}];
}

- (BOOL)acknowledged:(NSData *)response {
	return response.length == 1 && (*(const uint8_t *)response.bytes & 0x0F) == 0x0A;
}

#pragma mark - Bloques y comandos crudos (reprogramador)

// Lee o escribe un bloque suelto, o envía un comando. Solo con los chips que iOS deja manejar por
// CoreNFC: NTAG, Ultralight e ISO 15693. iOS no da acceso a MIFARE Classic (Crypto1) ni permite emular.
- (void)advanced:(AnyTag)any info:(NSMutableDictionary *)info {
	NSDictionary *op = self.advancedOp;
	id<NFCMiFareTag> mifare = any.type == NFCTagTypeMiFare ? [any asNFCMiFareTag] : nil;
	id<NFCISO15693Tag> iso = any.type == NFCTagTypeISO15693 ? [any asNFCISO15693Tag] : nil;

	if (_mode == WaveModeCommand) {
		NSData *cmd = op[@"command"];
		if (!mifare) return [self fail:@"Enviar comandos solo funciona con etiquetas tipo A (NTAG, Ultralight, DESFire…)."];
		[self command:cmd to:mifare done:^(NSData *response) {
			if (!response) return [self fail:@"La etiqueta no respondió o rechazó el comando."];
			info[@"result"] = [NSString stringWithFormat:@"Enviado:\n%@\n\nRespuesta (%lu bytes):\n%@",
				WaveHex(cmd, @" "), (unsigned long)response.length, response.length ? WaveHex(response, @" ") : @"(vacía)"];
			[self finish:info message:@"Comando enviado"];
		}];
		return;
	}

	NSUInteger block = [op[@"page"] unsignedIntegerValue];
	if (_mode == WaveModeReadRaw) {
		if (mifare) {
			// READ (0x30) devuelve 16 bytes: el bloque pedido y los tres siguientes
			[self command:Bytes((uint8_t[]){0x30, (uint8_t)block}, 2) to:mifare done:^(NSData *data) {
				if (data.length < 4) return [self fail:@"No se pudo leer. ¿Existe esa página en este chip?"];
				info[@"result"] = [NSString stringWithFormat:@"Página %lu:\n%@", (unsigned long)block, WaveHex([data subdataWithRange:NSMakeRange(0, 4)], @" ")];
				[self finish:info message:@"Página leída"];
			}];
		} else if (iso) {
			NFCTagReaderSession *session = _session;
			[iso readSingleBlockWithRequestFlags:NFCISO15693RequestFlagHighDataRate blockNumber:(uint8_t)block completionHandler:^(NSData *data, NSError *error) {
				if (session != self->_session) return;
				if (error || !data.length) return [self fail:@"No se pudo leer. ¿Existe ese bloque en esta etiqueta?"];
				info[@"result"] = [NSString stringWithFormat:@"Bloque %lu:\n%@", (unsigned long)block, WaveHex(data, @" ")];
				[self finish:info message:@"Bloque leído"];
			}];
		} else {
			[self fail:@"Leer bloques solo funciona con NTAG, Ultralight e ISO 15693."];
		}
		return;
	}

	// WaveModeWriteRaw: escribe y vuelve a leer para comprobar
	NSData *data = op[@"data"];
	if (mifare) {
		if (data.length != 4) return [self fail:@"Una página de NTAG/Ultralight son 4 bytes (8 dígitos)."];
		const uint8_t *d = data.bytes;
		[self command:Bytes((uint8_t[]){0xA2, (uint8_t)block, d[0], d[1], d[2], d[3]}, 6) to:mifare done:^(NSData *ack) {
			if (![self acknowledged:ack]) return [self fail:@"La etiqueta rechazó la escritura (página protegida o bloqueada)."];
			[self command:Bytes((uint8_t[]){0x30, (uint8_t)block}, 2) to:mifare done:^(NSData *back) {
				if (back.length < 4 || memcmp(back.bytes, d, 4)) return [self fail:@"Se escribió, pero no coincide al releer. Comprueba la página."];
				info[@"result"] = [NSString stringWithFormat:@"Página %lu escrita:\n%@", (unsigned long)block, WaveHex(data, @" ")];
				[self finish:info message:@"Página escrita y comprobada"];
			}];
		}];
	} else if (iso) {
		NFCTagReaderSession *session = _session;
		[iso writeSingleBlockWithRequestFlags:NFCISO15693RequestFlagHighDataRate blockNumber:(uint8_t)block dataBlock:data completionHandler:^(NSError *error) {
			if (session != self->_session) return;
			if (error) return [self fail:@"La etiqueta rechazó la escritura (bloqueada o el bloque no mide lo mismo)."];
			info[@"result"] = [NSString stringWithFormat:@"Bloque %lu escrito:\n%@", (unsigned long)block, WaveHex(data, @" ")];
			[self finish:info message:@"Bloque escrito"];
		}];
	} else {
		[self fail:@"Escribir bloques solo funciona con NTAG, Ultralight e ISO 15693."];
	}
}

#pragma mark - Memoria

- (void)dump:(AnyTag)any info:(NSMutableDictionary *)info {
	_session.alertMessage = @"Leyendo la memoria, no muevas la etiqueta.";
	if (any.type == NFCTagTypeISO15693) {
		id<NFCISO15693Tag> tag = [any asNFCISO15693Tag];
		NFCTagReaderSession *session = _session;
		[tag getSystemInfoAndUIDWithRequestFlag:NFCISO15693RequestFlagHighDataRate completionHandler:^(NSData *uid, NSInteger dsfid, NSInteger afi, NSInteger size, NSInteger count, NSInteger ic, NSError *error) {
			if (session != self->_session) return;
			if (error || count < 1) return [self fail:@"La etiqueta no indica el tamaño de su memoria."];
			[self readBlock:0 of:MIN(count, 256) from:tag into:[NSMutableString string] info:info];
		}];
		return;
	}
	id<NFCMiFareTag> tag = any.type == NFCTagTypeMiFare ? [any asNFCMiFareTag] : nil;
	if (tag.mifareFamily != NFCMiFareUltralight) return [self fail:@"Solo se puede leer la memoria de NTAG, Ultralight e ISO 15693."];
	[self command:Bytes((uint8_t[]){0x60}, 1) to:tag done:^(NSData *version) {
		const wave_chip *chip = version ? wave_chip_from_version(version.bytes, version.length) : NULL;
		if (chip) {
			info[@"kind"] = @(chip->name);
			return [self readPage:0 of:chip->pages from:tag into:[NSMutableString string] info:info];
		}
		// Los Ultralight antiguos no conocen GET_VERSION y se desconectan: 16 páginas
		NFCTagReaderSession *session = self->_session;
		[session connectToTag:any completionHandler:^(NSError *error) {
			if (session != self->_session) return;
			if (error) return [self fail:@"Se perdió la etiqueta. Prueba otra vez."];
			[self readPage:0 of:16 from:tag into:[NSMutableString string] info:info];
		}];
	}];
}

- (void)readPage:(int)page of:(int)total from:(id<NFCMiFareTag>)tag into:(NSMutableString *)text info:(NSMutableDictionary *)info {
	if (page >= total) return [self finishDump:text stopped:NO info:info];
	[self command:Bytes((uint8_t[]){0x30, (uint8_t)page}, 2) to:tag done:^(NSData *data) {
		if (data.length != 16) return [self finishDump:text stopped:YES info:info];
		for (int i = 0; i < 4 && page + i < total; i++)
			[text appendFormat:@"%3d  %@\n", page + i, WaveHex([data subdataWithRange:NSMakeRange((NSUInteger)i * 4, 4)], @" ")];
		[self readPage:page + 4 of:total from:tag into:text info:info];
	}];
}

- (void)readBlock:(NSInteger)block of:(NSInteger)total from:(id<NFCISO15693Tag>)tag into:(NSMutableString *)text info:(NSMutableDictionary *)info {
	if (block >= total) return [self finishDump:text stopped:NO info:info];
	NFCTagReaderSession *session = _session;
	[tag readSingleBlockWithRequestFlags:NFCISO15693RequestFlagHighDataRate blockNumber:(uint8_t)block completionHandler:^(NSData *data, NSError *error) {
		if (session != self->_session) return;
		if (error) return [self finishDump:text stopped:YES info:info];
		[text appendFormat:@"%3ld  %@\n", (long)block, WaveHex(data, @" ")];
		[self readBlock:block + 1 of:total from:tag into:text info:info];
	}];
}

- (void)finishDump:(NSMutableString *)text stopped:(BOOL)stopped info:(NSMutableDictionary *)info {
	if (!text.length) return [self fail:@"No se pudo leer la memoria."];
	if (stopped) [text appendString:@"\nLa lectura se detuvo aquí: el resto está protegido o se perdió la etiqueta.\n"];
	info[@"dump"] = [text copy];
	[self finish:info message:stopped ? @"Memoria leída en parte" : @"Memoria leída"];
}
@end
