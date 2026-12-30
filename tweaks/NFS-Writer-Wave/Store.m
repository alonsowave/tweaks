#import "Wave.h"

NSNotificationName const WaveStoreChanged = @"WaveStoreChanged";
enum { MAX_TAGS = 200 };

@implementation WaveStore {
	NSURL *_file;
}

+ (WaveStore *)shared {
	static WaveStore *s;
	static dispatch_once_t once;
	dispatch_once(&once, ^{ s = [WaveStore new]; });
	return s;
}

- (instancetype)init {
	if ((self = [super init])) {
		[NSUserDefaults.standardUserDefaults registerDefaults:@{WAVE_AUTOSAVE: @YES, WAVE_ACTIONS: @YES}];
		_draft = @[];
		_tags = @[];
		NSURL *dir = [[NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject
			URLByAppendingPathComponent:NSBundle.mainBundle.bundleIdentifier];
		[NSFileManager.defaultManager createDirectoryAtURL:dir withIntermediateDirectories:YES attributes:nil error:nil];
		_file = [dir URLByAppendingPathComponent:@"etiquetas.plist"];
		NSData *data = [NSData dataWithContentsOfURL:_file];
		id saved = data ? [NSPropertyListSerialization propertyListWithData:data options:0 format:nil error:nil] : nil;
		if ([saved isKindOfClass:NSArray.class]) _tags = saved;
	}
	return self;
}

- (void)setTags:(NSArray<WaveTag *> *)tags {
	_tags = [tags copy];
	// Puede haber contraseñas de Wi-Fi: el archivo queda cifrado con el iPhone bloqueado
	NSData *data = [NSPropertyListSerialization dataWithPropertyList:_tags format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
	NSError *error;
	if (![data writeToURL:_file options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:&error]) NSLog(@"[Wave] no se pudo guardar: %@", error);
	[NSNotificationCenter.defaultCenter postNotificationName:WaveStoreChanged object:self];
}

- (void)setDraft:(NSArray<WaveRecord *> *)draft {
	_draft = [draft copy];
	[NSNotificationCenter.defaultCenter postNotificationName:WaveStoreChanged object:self];
}

- (void)saveTag:(WaveTag *)tag {
	NSMutableArray *a = [NSMutableArray arrayWithObject:tag];
	for (WaveTag *t in _tags)  // la misma etiqueta con el mismo contenido solo se guarda una vez
		if (a.count < MAX_TAGS && !([t[@"uid"] isEqual:tag[@"uid"]] && [t[@"records"] isEqual:tag[@"records"]] && (!t[@"dump"] || tag[@"dump"]))) [a addObject:t];
	self.tags = a;
}
@end
