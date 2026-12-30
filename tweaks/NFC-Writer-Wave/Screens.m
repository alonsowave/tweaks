#import "Wave.h"

#pragma mark - Utilidades

static UIBarButtonItem *BarButton(NSString *symbol, NSString *label, id target, SEL action) {
	UIBarButtonItem *b = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:symbol] style:UIBarButtonItemStylePlain target:target action:action];
	b.accessibilityLabel = label;
	return b;
}

static void ShowAlert(UIViewController *on, NSString *title, NSString *message) {
	UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:@"Aceptar" style:UIAlertActionStyleDefault handler:nil]];
	[on presentViewController:a animated:YES completion:nil];
}

static void Confirm(UIViewController *on, NSString *title, NSString *message, NSString *button, void (^yes)(void)) {
	UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:button style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) { yes(); }]];
	[on presentViewController:a animated:YES completion:nil];
}

static void Share(UIViewController *on, UIView *from, NSArray *items) {
	UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
	a.popoverPresentationController.sourceView = from;
	a.popoverPresentationController.sourceRect = from.bounds;
	[on presentViewController:a animated:YES completion:nil];
}

static NSString *DateText(NSDate *date) {
	return [NSDateFormatter localizedStringFromDate:date dateStyle:NSDateFormatterMediumStyle timeStyle:NSDateFormatterShortStyle];
}

// Lee bytes en hexadecimal escritos por la persona; nil si hay algo que no es hexadecimal
static NSData *HexData(NSString *text) {
	const char *c = text.UTF8String ?: "";
	NSMutableData *d = [NSMutableData dataWithLength:strlen(c) / 2 + 1];
	size_t n = wave_hex_parse(c, d.mutableBytes, d.length);
	if (n == WAVE_HEX_BAD) return nil;
	d.length = n;
	return d;
}

@interface WaveTable : UITableViewController
- (UITableViewCell *)cell:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol;
- (UITableViewCell *)button:(NSString *)title symbol:(NSString *)symbol;
@end

@implementation WaveTable
- (instancetype)init { return [super initWithStyle:UITableViewStyleInsetGrouped]; }

- (UITableViewCell *)cell:(NSString *)title detail:(NSString *)detail symbol:(NSString *)symbol {
	UITableViewCell *c = [self.tableView dequeueReusableCellWithIdentifier:@"c"] ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"c"];
	c.textLabel.text = title;
	c.textLabel.textColor = UIColor.labelColor;
	c.detailTextLabel.text = detail;
	c.detailTextLabel.textColor = UIColor.secondaryLabelColor;
	c.detailTextLabel.numberOfLines = 3;
	c.imageView.image = symbol ? [UIImage systemImageNamed:symbol] : nil;
	c.accessoryType = UITableViewCellAccessoryNone;
	c.accessoryView = nil;
	c.selectionStyle = UITableViewCellSelectionStyleDefault;
	return c;
}

- (UITableViewCell *)button:(NSString *)title symbol:(NSString *)symbol {
	UITableViewCell *c = [self cell:title detail:nil symbol:symbol];
	c.textLabel.textColor = self.view.tintColor;
	return c;
}

- (UITableViewCell *)record:(WaveRecord *)record {
	WaveDescription *d = WaveDescribe(record);
	return [self cell:d.title detail:d.text symbol:d.symbol];
}
@end

#pragma mark - Acciones de un registro

static void OpenRecord(UIViewController *on, UIView *from, WaveDescription *d) {
	if (d.vcard) {
		NSURL *file = [[NSURL fileURLWithPath:NSTemporaryDirectory()] URLByAppendingPathComponent:@"Contacto.vcf"];
		if ([d.vcard writeToURL:file atomically:YES]) Share(on, from, @[file]);
		return;
	}
	[UIApplication.sharedApplication openURL:d.url options:@{} completionHandler:^(BOOL ok) {
		if (!ok) ShowAlert(on, @"No se pudo abrir", @"No hay ninguna app para este enlace.");
	}];
}

static void RecordMenu(UIViewController *on, UIView *from, WaveRecord *record) {
	WaveDescription *d = WaveDescribe(record);
	UIAlertController *a = [UIAlertController alertControllerWithTitle:d.title message:d.text preferredStyle:UIAlertControllerStyleActionSheet];
	void (^add)(NSString *, void (^)(void)) = ^(NSString *title, void (^run)(void)) {
		[a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { run(); }]];
	};
	if (d.url) add(@"Abrir", ^{ OpenRecord(on, from, d); });
	if (d.vcard) add(@"Compartir o añadir contacto", ^{ OpenRecord(on, from, d); });
	if (d.password.length) add(@"Copiar contraseña", ^{ UIPasteboard.generalPasteboard.string = d.password; });
	add(@"Copiar", ^{ UIPasteboard.generalPasteboard.string = d.text; });
	add(@"Añadir a Escribir", ^{ WaveStore.shared.draft = [WaveStore.shared.draft arrayByAddingObject:record]; });
	[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
	a.popoverPresentationController.sourceView = from;
	a.popoverPresentationController.sourceRect = from.bounds;
	[on presentViewController:a animated:YES completion:nil];
}

#pragma mark - Memoria

@interface WaveDump : UIViewController
@property (nonatomic, copy) NSString *text;
@end

@implementation WaveDump
- (void)viewDidLoad {
	[super viewDidLoad];
	if (!self.title) self.title = @"Memoria";
	UITextView *v = [[UITextView alloc] initWithFrame:self.view.bounds];
	v.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
	v.editable = NO;
	v.alwaysBounceVertical = YES;
	v.font = [UIFont monospacedSystemFontOfSize:15 weight:UIFontWeightRegular];
	v.textContainerInset = UIEdgeInsetsMake(16, 12, 16, 12);
	v.text = self.text;
	[self.view addSubview:v];
	self.navigationItem.rightBarButtonItem = BarButton(@"square.and.arrow.up", @"Compartir", self, @selector(share));
}
- (void)share { Share(self, self.view, @[self.text]); }
@end

#pragma mark - Detalle de una etiqueta (también es la pestaña Leer)

@interface WaveTagScreen : WaveTable
@property (nonatomic, copy) WaveTag *tag;
@property (nonatomic) BOOL reader;
@end

@implementation WaveTagScreen
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = self.reader ? @"Leer" : @"Etiqueta";
}

- (NSArray<NSArray *> *)rows {
	NSMutableArray *rows = [@[@[@"Tipo", self.tag[@"kind"]], @[@"Identificador", [self.tag[@"uid"] length] ? self.tag[@"uid"] : @"No disponible"], @[@"Leída", DateText(self.tag[@"date"])]] mutableCopy];
	if (self.tag[@"state"]) [rows addObject:@[@"Estado", self.tag[@"state"]]];
	if ([self.tag[@"capacity"] integerValue])
		[rows addObject:@[@"Espacio", [NSString stringWithFormat:@"%lu de %@ bytes usados", (unsigned long)WaveMessageSize(self.tag[@"records"]), self.tag[@"capacity"]]]];
	if (self.tag[@"dump"]) [rows addObject:@[@"Memoria", @"Ver contenido"]];
	return rows;
}

// Secciones: 0 botón de leer, 1 datos, 2 registros, 3 usar para escribir
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return self.tag ? 4 : 1; }

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
	NSInteger n = [self.tag[@"records"] count];
	return s == 0 ? self.reader : s == 1 ? self.rows.count : s == 2 ? MAX(n, 1) : n > 0;
}

- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
	return s == 1 ? @"Etiqueta" : s == 2 ? @"Registros" : nil;
}

- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
	return s == 0 && !self.tag ? @"Pulsa el botón y acerca la parte de arriba del iPhone a la etiqueta." : nil;
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	if (i.section == 0) return [self button:@"Leer etiqueta" symbol:@"wave.3.right"];
	if (i.section == 3) return [self button:@"Usar estos registros en Escribir" symbol:@"square.and.pencil"];
	UITableViewCell *c;
	if (i.section == 1) {
		NSArray *r = self.rows[i.row];
		c = [self cell:r[0] detail:r[1] symbol:nil];
		if ([r[0] isEqual:@"Memoria"]) c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
		else if (![r[0] isEqual:@"Identificador"]) c.selectionStyle = UITableViewCellSelectionStyleNone;
		return c;
	}
	if ([self.tag[@"records"] count]) return [self record:self.tag[@"records"][i.row]];
	c = [self cell:@"Sin registros" detail:nil symbol:nil];
	c.selectionStyle = UITableViewCellSelectionStyleNone;
	return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
	[t deselectRowAtIndexPath:i animated:YES];
	if (i.section == 0) return [self read];
	if (i.section == 1) {
		NSString *row = self.rows[i.row][0];
		if ([row isEqual:@"Memoria"]) {
			WaveDump *d = [WaveDump new];
			d.text = self.tag[@"dump"];
			[self.navigationController pushViewController:d animated:YES];
		} else if ([row isEqual:@"Identificador"] && [self.tag[@"uid"] length]) {
			UIPasteboard.generalPasteboard.string = self.tag[@"uid"];
			ShowAlert(self, @"Identificador copiado", nil);
		}
	} else if (i.section == 2 && [self.tag[@"records"] count]) {
		RecordMenu(self, [t cellForRowAtIndexPath:i], self.tag[@"records"][i.row]);
	} else if (i.section == 3) {
		void (^use)(void) = ^{
			WaveStore.shared.draft = self.tag[@"records"];
			self.tabBarController.selectedIndex = 1;
		};
		if (WaveStore.shared.draft.count) Confirm(self, @"¿Sustituir lo preparado?", @"Se quitarán los registros que tienes en Escribir.", @"Sustituir", use);
		else use();
	}
}

- (void)read {
	[WaveReader.shared start:WaveModeRead records:nil done:^(WaveTag *tag, NSString *error) {
		if (!tag) return ShowAlert(self, @"No se pudo leer", error);
		self.tag = tag;
		[self.tableView reloadData];
		NSUserDefaults *u = NSUserDefaults.standardUserDefaults;
		if ([u boolForKey:WAVE_AUTOSAVE]) [WaveStore.shared saveTag:tag];
		if ([u boolForKey:WAVE_ACTIONS] && ![u boolForKey:WAVE_CONTINUOUS]) [self offerAction];
	}];
}

// Nunca se abre nada sin preguntar: el contenido lo decide quien escribió la etiqueta
- (void)offerAction {
	for (WaveRecord *r in self.tag[@"records"]) {
		WaveDescription *d = WaveDescribe(r);
		if (!d.url && !d.vcard) continue;
		UIAlertController *a = [UIAlertController alertControllerWithTitle:d.title message:d.vcard ? @"La etiqueta contiene un contacto." : d.text preferredStyle:UIAlertControllerStyleAlert];
		[a addAction:[UIAlertAction actionWithTitle:@"Ahora no" style:UIAlertActionStyleCancel handler:nil]];
		[a addAction:[UIAlertAction actionWithTitle:@"Abrir" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { OpenRecord(self, self.view, d); }]];
		[self presentViewController:a animated:YES completion:nil];
		return;
	}
}
@end

#pragma mark - Formulario para crear un registro

// Campo: título, ejemplo, tipo de teclado, obligatorio
#define FIELD(title, example, keyboard, required) @[title, example, @(keyboard), @(required)]

@interface WaveForm : WaveTable <UITextFieldDelegate>
@property (nonatomic, copy) NSArray<NSArray *> *fields;
@property (nonatomic, copy) NSString *note;
@property (nonatomic, copy) WaveRecord *(^build)(NSArray<NSString *> *values);
@end

@implementation WaveForm {
	NSMutableArray<UITextField *> *_inputs;
}

- (void)viewDidLoad {
	[super viewDidLoad];
	_inputs = [NSMutableArray array];
	for (NSArray *f in self.fields) {
		UITextField *t = [[UITextField alloc] init];
		t.placeholder = f[1];
		t.accessibilityLabel = f[0];
		t.keyboardType = [f[2] integerValue];
		BOOL prose = t.keyboardType == UIKeyboardTypeDefault;
		t.autocapitalizationType = prose ? UITextAutocapitalizationTypeSentences : UITextAutocapitalizationTypeNone;
		t.autocorrectionType = prose ? UITextAutocorrectionTypeDefault : UITextAutocorrectionTypeNo;
		t.clearButtonMode = UITextFieldViewModeWhileEditing;
		t.returnKeyType = f == self.fields.lastObject ? UIReturnKeyDone : UIReturnKeyNext;
		t.delegate = self;
		t.translatesAutoresizingMaskIntoConstraints = NO;
		[_inputs addObject:t];
	}
	self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Añadir" style:UIBarButtonItemStyleDone target:self action:@selector(add)];
}

- (void)viewDidAppear:(BOOL)animated {
	[super viewDidAppear:animated];
	[_inputs.firstObject becomeFirstResponder];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return self.fields.count; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return 1; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return self.fields[s][0]; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s { return s + 1 == (NSInteger)self.fields.count ? self.note : nil; }

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	UITableViewCell *c = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
	c.selectionStyle = UITableViewCellSelectionStyleNone;
	UITextField *f = _inputs[i.section];
	[c.contentView addSubview:f];
	[NSLayoutConstraint activateConstraints:@[
		[f.leadingAnchor constraintEqualToAnchor:c.contentView.layoutMarginsGuide.leadingAnchor],
		[f.trailingAnchor constraintEqualToAnchor:c.contentView.layoutMarginsGuide.trailingAnchor],
		[f.topAnchor constraintEqualToAnchor:c.contentView.topAnchor],
		[f.bottomAnchor constraintEqualToAnchor:c.contentView.bottomAnchor],
		[f.heightAnchor constraintGreaterThanOrEqualToConstant:44],
	]];
	return c;
}

- (BOOL)textFieldShouldReturn:(UITextField *)field {
	NSUInteger next = [_inputs indexOfObject:field] + 1;
	if (next < _inputs.count) [_inputs[next] becomeFirstResponder];
	else [self add];
	return NO;
}

- (void)add {
	NSMutableArray *values = [NSMutableArray array];
	for (NSUInteger i = 0; i < _inputs.count; i++) {
		// Una contraseña puede empezar o acabar en espacio: solo se recorta lo demás
		BOOL exact = [self.fields[i][0] isEqual:@"Contraseña"] || [self.fields[i][0] isEqual:@"Nombre de la red"];
		NSString *v = _inputs[i].text ?: @"";
		if (!exact) v = [v stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
		if (!v.length && [self.fields[i][3] boolValue]) return ShowAlert(self, @"Falta un dato", [NSString stringWithFormat:@"Rellena «%@».", self.fields[i][0]]);
		[values addObject:v];
	}
	WaveRecord *r = self.build(values);
	if (!r) return ShowAlert(self, @"Revisa los datos", self.note ?: @"El contenido no es válido.");
	WaveStore.shared.draft = [WaveStore.shared.draft arrayByAddingObject:r];
	[self.navigationController popToRootViewControllerAnimated:YES];
}
@end

static NSString *Escaped(NSString *s) {
	NSMutableCharacterSet *ok = [NSCharacterSet.alphanumericCharacterSet mutableCopy];
	[ok addCharactersInString:@"-._~"];
	return [s stringByAddingPercentEncodingWithAllowedCharacters:ok];
}

static NSString *PhoneNumber(NSString *s) {
	NSCharacterSet *drop = [NSCharacterSet characterSetWithCharactersInString:@"+0123456789*#,"].invertedSet;
	NSString *n = [[s componentsSeparatedByCharactersInSet:drop] componentsJoinedByString:@""];
	return n.length ? n : nil;
}

static NSString *Coordinate(NSString *s, double limit) {
	NSScanner *scan = [NSScanner scannerWithString:[s stringByReplacingOccurrencesOfString:@"," withString:@"."]];
	double v;
	return [scan scanDouble:&v] && scan.atEnd && fabs(v) <= limit ? [NSString stringWithFormat:@"%.6f", v] : nil;
}

static NSArray<NSArray *> *RecordKinds(void) {
	return @[
		@[@"Enlace", @"link", @[FIELD(@"Dirección", @"https://ejemplo.com", UIKeyboardTypeURL, YES)], @"Si no pones http:// o https://, se añade https://.", ^WaveRecord *(NSArray *v) {
			NSString *s = v[0];
			if (![NSURL URLWithString:s].scheme.length || [s rangeOfString:@"^[^/:]+:[0-9]" options:NSRegularExpressionSearch].length) s = [@"https://" stringByAppendingString:s];
			return [NSURL URLWithString:s] ? WaveURIRecord(s) : nil;
		}],
		@[@"Texto", @"text.alignleft", @[FIELD(@"Texto", @"Escribe aquí", UIKeyboardTypeDefault, YES)], @"", ^WaveRecord *(NSArray *v) { return WaveTextRecord(v[0]); }],
		@[@"Red Wi-Fi", @"wifi", @[FIELD(@"Nombre de la red", @"Mi Wi-Fi", UIKeyboardTypeASCIICapable, YES), FIELD(@"Contraseña", @"Vacía si es abierta", UIKeyboardTypeASCIICapable, NO)],
			@"La contraseña tiene entre 8 y 64 caracteres y cualquiera que lea la etiqueta podrá verla. Android se conecta al tocarla; en iPhone se copia la contraseña.",
			^WaveRecord *(NSArray *v) { return WaveWiFiRecord(v[0], v[1]); }],
		@[@"Contacto", @"person.crop.circle", @[FIELD(@"Nombre", @"Nombre y apellidos", UIKeyboardTypeDefault, YES), FIELD(@"Teléfono", @"+34 600 000 000", UIKeyboardTypePhonePad, NO),
			FIELD(@"Correo", @"nombre@ejemplo.com", UIKeyboardTypeEmailAddress, NO), FIELD(@"Empresa", @"Opcional", UIKeyboardTypeDefault, NO)], @"", ^WaveRecord *(NSArray *v) { return WaveContactRecord(v[0], v[1], v[2], v[3]); }],
		@[@"Teléfono", @"phone", @[FIELD(@"Número", @"+34 600 000 000", UIKeyboardTypePhonePad, YES)], @"Usa el prefijo del país para que funcione en cualquier sitio.", ^WaveRecord *(NSArray *v) {
			NSString *n = PhoneNumber(v[0]);
			return n ? WaveURIRecord([@"tel:" stringByAppendingString:[n stringByReplacingOccurrencesOfString:@"#" withString:@"%23"]]) : nil;
		}],
		@[@"SMS", @"message", @[FIELD(@"Número", @"+34 600 000 000", UIKeyboardTypePhonePad, YES), FIELD(@"Mensaje", @"Opcional", UIKeyboardTypeDefault, NO)], @"El mensaje se prepara, pero no se envía solo.", ^WaveRecord *(NSArray *v) {
			NSString *n = [PhoneNumber(v[0]) stringByReplacingOccurrencesOfString:@"#" withString:@"%23"];
			return n ? WaveURIRecord([NSString stringWithFormat:[v[1] length] ? @"sms:%@?body=%@" : @"sms:%@", n, Escaped(v[1])]) : nil;
		}],
		@[@"Correo", @"envelope", @[FIELD(@"Para", @"nombre@ejemplo.com", UIKeyboardTypeEmailAddress, YES), FIELD(@"Asunto", @"Opcional", UIKeyboardTypeDefault, NO), FIELD(@"Mensaje", @"Opcional", UIKeyboardTypeDefault, NO)], @"", ^WaveRecord *(NSArray *v) {
			NSArray *parts = [v[0] componentsSeparatedByString:@"@"];
			if (parts.count != 2 || ![parts[0] length] || ![parts[1] length]) return nil;
			NSMutableArray *q = [NSMutableArray array];
			if ([v[1] length]) [q addObject:[@"subject=" stringByAppendingString:Escaped(v[1])]];
			if ([v[2] length]) [q addObject:[@"body=" stringByAppendingString:Escaped(v[2])]];
			NSString *to = [NSString stringWithFormat:@"mailto:%@@%@", Escaped(parts[0]), Escaped(parts[1])];
			return WaveURIRecord(q.count ? [NSString stringWithFormat:@"%@?%@", to, [q componentsJoinedByString:@"&"]] : to);
		}],
		@[@"Ubicación", @"mappin.and.ellipse", @[FIELD(@"Latitud", @"40.4168", UIKeyboardTypeNumbersAndPunctuation, YES), FIELD(@"Longitud", @"-3.7038", UIKeyboardTypeNumbersAndPunctuation, YES)],
			@"Latitud entre -90 y 90, longitud entre -180 y 180.", ^WaveRecord *(NSArray *v) {
			NSString *lat = Coordinate(v[0], 90), *lon = Coordinate(v[1], 180);
			return lat && lon ? WaveURIRecord([NSString stringWithFormat:@"geo:%@,%@", lat, lon]) : nil;
		}],
	];
}

@interface WaveKinds : WaveTable
@end

@implementation WaveKinds
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Nuevo registro";
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return RecordKinds().count; }
- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	NSArray *k = RecordKinds()[i.row];
	UITableViewCell *c = [self cell:k[0] detail:nil symbol:k[1]];
	c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
	NSArray *k = RecordKinds()[i.row];
	WaveForm *f = [WaveForm new];
	f.title = k[0], f.fields = k[2], f.note = [k[3] length] ? k[3] : nil, f.build = k[4];
	[self.navigationController pushViewController:f animated:YES];
}
@end

#pragma mark - Escribir

@interface WaveWriter : WaveTable
@end

@implementation WaveWriter
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Escribir";
	self.navigationItem.rightBarButtonItem = self.editButtonItem;
	[NSNotificationCenter.defaultCenter addObserver:self.tableView selector:@selector(reloadData) name:WaveStoreChanged object:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? WaveStore.shared.draft.count : 2; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 0 ? @"Registros" : nil; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
	if (s == 1) return @"Escribir sustituye todo lo que tuviera la etiqueta.";
	NSArray *d = WaveStore.shared.draft;
	return d.count ? [NSString stringWithFormat:@"%lu bytes. Caben en NTAG213 hasta 144, en NTAG215 hasta 496 y en NTAG216 hasta 872, algo menos en la práctica.", (unsigned long)WaveMessageSize(d)] : @"Añade al menos un registro.";
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	if (i.section == 0) return [self record:WaveStore.shared.draft[i.row]];
	return i.row == 0 ? [self button:@"Añadir registro" symbol:@"plus.circle"] : [self button:@"Escribir en una etiqueta" symbol:@"wave.3.right"];
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
	[t deselectRowAtIndexPath:i animated:YES];
	if (i.section == 0) return;
	if (i.row == 0) return [self.navigationController pushViewController:[WaveKinds new] animated:YES];
	if (!WaveStore.shared.draft.count) return ShowAlert(self, @"No hay nada que escribir", @"Añade al menos un registro.");
	[WaveReader.shared start:WaveModeWrite records:WaveStore.shared.draft done:^(WaveTag *tag, NSString *error) {
		if (!tag) return ShowAlert(self, @"No se pudo completar", error);
		if ([NSUserDefaults.standardUserDefaults boolForKey:WAVE_AUTOSAVE]) [WaveStore.shared saveTag:tag];
	}];
}

- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)i { return i.section == 0; }
- (BOOL)tableView:(UITableView *)t canMoveRowAtIndexPath:(NSIndexPath *)i { return i.section == 0; }

- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)i {
	NSMutableArray *a = [WaveStore.shared.draft mutableCopy];
	[a removeObjectAtIndex:i.row];
	WaveStore.shared.draft = a;
}

- (NSIndexPath *)tableView:(UITableView *)t targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)from toProposedIndexPath:(NSIndexPath *)to {
	return to.section == 0 ? to : [NSIndexPath indexPathForRow:WaveStore.shared.draft.count - 1 inSection:0];
}

- (void)tableView:(UITableView *)t moveRowAtIndexPath:(NSIndexPath *)from toIndexPath:(NSIndexPath *)to {
	NSMutableArray *a = [WaveStore.shared.draft mutableCopy];
	id r = a[from.row];
	[a removeObjectAtIndex:from.row];
	[a insertObject:r atIndex:to.row];
	// La tabla no se puede recargar mientras coloca la fila
	dispatch_async(dispatch_get_main_queue(), ^{ WaveStore.shared.draft = a; });
}
@end

#pragma mark - Guardadas

@interface WaveSaved : WaveTable
@end

@implementation WaveSaved
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Guardadas";
	self.navigationItem.rightBarButtonItem = BarButton(@"trash", @"Borrar todas", self, @selector(clear));
	[NSNotificationCenter.defaultCenter addObserver:self.tableView selector:@selector(reloadData) name:WaveStoreChanged object:nil];
}

- (void)clear {
	if (WaveStore.shared.tags.count) Confirm(self, @"¿Borrar todas?", @"Se quitan del iPhone. Las etiquetas no cambian.", @"Borrar", ^{ WaveStore.shared.tags = @[]; });
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return WaveStore.shared.tags.count; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
	return WaveStore.shared.tags.count ? nil : @"Aquí aparecen las etiquetas que leas o escribas.";
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	WaveTag *tag = WaveStore.shared.tags[i.row];
	WaveDescription *d = [tag[@"records"] count] ? WaveDescribe([tag[@"records"] firstObject]) : nil;
	UITableViewCell *c = [self cell:d ? d.title : tag[@"kind"] detail:[NSString stringWithFormat:@"%@\n%@", d ? d.text : tag[@"uid"], DateText(tag[@"date"])] symbol:d ? d.symbol : @"tag"];
	c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
	return c;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
	WaveTagScreen *s = [WaveTagScreen new];
	s.tag = WaveStore.shared.tags[i.row];
	[self.navigationController pushViewController:s animated:YES];
}

- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)i {
	NSMutableArray *a = [WaveStore.shared.tags mutableCopy];
	[a removeObjectAtIndex:i.row];
	WaveStore.shared.tags = a;
}
@end

#pragma mark - Avanzado (reprogramador)

@interface WaveAdvanced : WaveTable
@end

@implementation WaveAdvanced
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Avanzado";
}

- (NSArray *)rows {
	return @[@[@"Leer una página o bloque", @"arrow.down.doc"], @[@"Escribir en una página o bloque", @"arrow.up.doc"], @[@"Enviar un comando", @"terminal"]];
}

- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.rows.count; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
	return @"Funciona con NTAG, Ultralight e ISO 15693, los chips que iOS deja manejar por CoreNFC. iOS no da acceso a MIFARE Classic (su cifrado Crypto1) ni permite que una app emule una tarjeta.";
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	return [self button:self.rows[i.row][0] symbol:self.rows[i.row][1]];
}

// Pide datos con un cuadro de texto antes de acercar la etiqueta. fields: @[marcador, tipo de teclado]
- (void)ask:(NSString *)title message:(NSString *)message fields:(NSArray<NSArray *> *)fields do:(void (^)(NSArray<NSString *> *values))go {
	UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
	for (NSArray *f in fields)
		[a addTextFieldWithConfigurationHandler:^(UITextField *field) {
			field.placeholder = f[0];
			field.keyboardType = [f[1] integerValue];
			field.autocapitalizationType = UITextAutocapitalizationTypeNone;
			field.autocorrectionType = UITextAutocorrectionTypeNo;
		}];
	[a addAction:[UIAlertAction actionWithTitle:@"Cancelar" style:UIAlertActionStyleCancel handler:nil]];
	[a addAction:[UIAlertAction actionWithTitle:@"Continuar" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
		NSMutableArray *v = [NSMutableArray array];
		for (UITextField *field in a.textFields) [v addObject:field.text ?: @""];
		go(v);
	}]];
	[self presentViewController:a animated:YES completion:nil];
}

- (void)showResult:(NSString *)text {
	WaveDump *d = [WaveDump new];
	d.title = @"Resultado";
	d.text = text;
	[self.navigationController pushViewController:d animated:YES];
}

- (BOOL)badBlock:(NSString *)entered number:(NSInteger *)out {
	*out = entered.integerValue;
	return !entered.length || *out < 0 || *out > 255;
}

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
	[t deselectRowAtIndexPath:i animated:YES];
	NSArray *page = @[@[@"Página o bloque (p. ej. 4)", @(UIKeyboardTypeNumberPad)]];
	if (i.row == 0) {
		[self ask:@"Leer" message:@"¿Qué página o bloque quieres leer?" fields:page do:^(NSArray *v) {
			NSInteger n;
			if ([self badBlock:v[0] number:&n]) return ShowAlert(self, @"Número no válido", @"Pon un número entre 0 y 255.");
			WaveReader.shared.advancedOp = @{@"page": @(n)};
			[WaveReader.shared start:WaveModeReadRaw records:nil done:^(WaveTag *tag, NSString *error) {
				if (!tag) return ShowAlert(self, @"No se pudo leer", error);
				[self showResult:tag[@"result"]];
			}];
		}];
	} else if (i.row == 1) {
		NSArray *fields = @[page[0], @[@"Bytes en hexadecimal (p. ej. DE AD BE EF)", @(UIKeyboardTypeASCIICapable)]];
		[self ask:@"Escribir" message:@"Página o bloque y los bytes que se escriben." fields:fields do:^(NSArray *v) {
			NSInteger n;
			if ([self badBlock:v[0] number:&n]) return ShowAlert(self, @"Número no válido", @"Pon un número entre 0 y 255.");
			NSData *data = HexData(v[1]);
			if (!data.length) return ShowAlert(self, @"Bytes no válidos", @"Escribe los bytes en hexadecimal, por ejemplo DE AD BE EF.");
			Confirm(self, @"¿Escribir en el bloque?", [NSString stringWithFormat:@"Se sobrescribe el bloque %ld con %lu bytes. Si es una página de bloqueo o de configuración, la etiqueta puede quedar inservible para siempre.", (long)n, (unsigned long)data.length], @"Escribir", ^{
				WaveReader.shared.advancedOp = @{@"page": @(n), @"data": data};
				[WaveReader.shared start:WaveModeWriteRaw records:nil done:^(WaveTag *tag, NSString *error) {
					if (!tag) return ShowAlert(self, @"No se pudo escribir", error);
					[self showResult:tag[@"result"]];
				}];
			});
		}];
	} else {
		[self ask:@"Enviar un comando" message:@"Los bytes del comando en hexadecimal. Se envían tal cual a la etiqueta." fields:@[@[@"Comando (p. ej. 30 04)", @(UIKeyboardTypeASCIICapable)]] do:^(NSArray *v) {
			NSData *cmd = HexData(v[0]);
			if (!cmd.length) return ShowAlert(self, @"Comando no válido", @"Escribe el comando en hexadecimal, por ejemplo 30 04.");
			WaveReader.shared.advancedOp = @{@"command": cmd};
			[WaveReader.shared start:WaveModeCommand records:nil done:^(WaveTag *tag, NSString *error) {
				if (!tag) return ShowAlert(self, @"No se pudo enviar", error);
				[self showResult:tag[@"result"]];
			}];
		}];
	}
}
@end

#pragma mark - Herramientas

@interface WaveTools : WaveTable
@end

@implementation WaveTools
- (void)viewDidLoad {
	[super viewDidLoad];
	self.title = @"Herramientas";
}

- (NSArray *)tools {
	return @[@[@"Leer memoria", @"memorychip", @"NTAG, Ultralight e ISO 15693"], @[@"Borrar etiqueta", @"eraser", @"Quita los registros"],
		@[@"Dar formato", @"wand.and.stars", @"Prepara una NTAG o Ultralight EV1 en blanco"], @[@"Bloquear para siempre", @"lock", @"La deja en solo lectura"],
		@[@"Avanzado", @"terminal", @"Leer y escribir bloques, enviar comandos"]];
}

- (NSArray *)options {
	return @[@[@"Guardar etiquetas", WAVE_AUTOSAVE], @[@"Lectura continua", WAVE_CONTINUOUS], @[@"Ofrecer abrir enlaces", WAVE_ACTIONS]];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return s == 0 ? self.tools.count : self.options.count; }
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s { return s == 0 ? @"Etiqueta" : @"Opciones"; }
- (NSString *)tableView:(UITableView *)t titleForFooterInSection:(NSInteger)s {
	return s == 0 ? @"Borrar quita los registros, pero parte de los datos antiguos puede seguir en la memoria."
		: @"La lectura continua lee varias etiquetas seguidas, hasta 60 segundos. Las etiquetas guardadas pueden incluir contraseñas de Wi-Fi.";
}

- (UITableViewCell *)tableView:(UITableView *)t cellForRowAtIndexPath:(NSIndexPath *)i {
	if (i.section == 0) {
		NSArray *x = self.tools[i.row];
		return [self cell:x[0] detail:x[2] symbol:x[1]];
	}
	UITableViewCell *c = [self cell:self.options[i.row][0] detail:nil symbol:nil];
	UISwitch *s = [UISwitch new];
	s.on = [NSUserDefaults.standardUserDefaults boolForKey:self.options[i.row][1]];
	s.tag = i.row;
	s.accessibilityLabel = self.options[i.row][0];
	[s addTarget:self action:@selector(toggle:) forControlEvents:UIControlEventValueChanged];
	c.accessoryView = s;
	c.selectionStyle = UITableViewCellSelectionStyleNone;
	return c;
}

- (void)toggle:(UISwitch *)s { [NSUserDefaults.standardUserDefaults setBool:s.on forKey:self.options[s.tag][1]]; }

- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)i {
	[t deselectRowAtIndexPath:i animated:YES];
	if (i.section) return;
	if (i.row == 0) return [self run:WaveModeDump];
	if (i.row == 1) return Confirm(self, @"¿Borrar la etiqueta?", @"Se quitarán todos sus registros.", @"Borrar", ^{ [self run:WaveModeErase]; });
	if (i.row == 2) return Confirm(self, @"¿Dar formato?", @"Se perderá lo que tenga la etiqueta. En una en blanco, la configuración que se escribe es permanente.", @"Dar formato", ^{ [self run:WaveModeFormat]; });
	if (i.row == 3) return Confirm(self, @"¿Bloquear para siempre?", @"No se podrá volver a escribir en la etiqueta nunca más, ni con esta app ni con otra. No se puede deshacer.", @"Bloquear", ^{ [self run:WaveModeLock]; });
	[self.navigationController pushViewController:[WaveAdvanced new] animated:YES];
}

- (void)run:(WaveMode)mode {
	[WaveReader.shared start:mode records:nil done:^(WaveTag *tag, NSString *error) {
		if (!tag) return ShowAlert(self, @"No se pudo completar", error);
		if (mode != WaveModeDump) return;
		if ([NSUserDefaults.standardUserDefaults boolForKey:WAVE_AUTOSAVE]) [WaveStore.shared saveTag:tag];
		WaveTagScreen *s = [WaveTagScreen new];
		s.tag = tag;
		[self.navigationController pushViewController:s animated:YES];
	}];
}
@end

#pragma mark - Pestañas

UIViewController *WaveRootController(void) {
	WaveTagScreen *read = [WaveTagScreen new];
	read.reader = YES;
	NSMutableArray *tabs = [NSMutableArray array];
	for (NSArray *x in @[@[read, @"Leer", @"wave.3.right"], @[[WaveWriter new], @"Escribir", @"square.and.pencil"],
		@[[WaveSaved new], @"Guardadas", @"tray.full"], @[[WaveTools new], @"Herramientas", @"wrench.and.screwdriver"]]) {
		UINavigationController *n = [[UINavigationController alloc] initWithRootViewController:x[0]];
		n.navigationBar.prefersLargeTitles = YES;
		n.tabBarItem = [[UITabBarItem alloc] initWithTitle:x[1] image:[UIImage systemImageNamed:x[2]] tag:0];
		[tabs addObject:n];
	}
	UITabBarController *root = [UITabBarController new];
	root.viewControllers = tabs;
	return root;
}
