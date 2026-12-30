#import <CoreNFC/CoreNFC.h>
#import <UIKit/UIKit.h>
#import "ndef.h"

// Un registro es un diccionario que cabe en un plist: tnf (NSNumber), type, id y payload (NSData).
// Una etiqueta leída también: kind, uid, state, capacity, writable, date, records y, si se leyó la memoria, dump.
typedef NSDictionary<NSString *, id> WaveRecord;
typedef NSDictionary<NSString *, id> WaveTag;

// Records.m
WaveRecord *WaveMakeRecord(NFCTypeNameFormat tnf, NSString *type, NSData *payload);
WaveRecord *WaveURIRecord(NSString *uri);
WaveRecord *WaveTextRecord(NSString *text);
WaveRecord *WaveWiFiRecord(NSString *ssid, NSString *pass);
WaveRecord *WaveContactRecord(NSString *name, NSString *phone, NSString *mail, NSString *org);
NSUInteger WaveMessageSize(NSArray<WaveRecord *> *records);
NFCNDEFMessage *WaveMessage(NSArray<WaveRecord *> *records);
NSArray<WaveRecord *> *WaveRecordsFromMessage(NFCNDEFMessage *message);
NSString *WaveHex(NSData *data, NSString *separator);

@interface WaveDescription : NSObject
@property (nonatomic, copy) NSString *title, *symbol;
@property (nonatomic, copy) NSString *text;      // lo que se ve y se copia
@property (nonatomic, copy) NSString *password;  // solo Wi-Fi
@property (nonatomic, strong) NSURL *url;        // se puede abrir
@property (nonatomic, copy) NSData *vcard;
@end
WaveDescription *WaveDescribe(WaveRecord *record);

// Store.m
extern NSNotificationName const WaveStoreChanged;
@interface WaveStore : NSObject
@property (class, readonly) WaveStore *shared;
@property (nonatomic, copy) NSArray<WaveTag *> *tags;       // guardadas, la más reciente primero
@property (nonatomic, copy) NSArray<WaveRecord *> *draft;   // lo que se va a escribir
- (void)saveTag:(WaveTag *)tag;
@end
// Ajustes
#define WAVE_AUTOSAVE @"AutoSave"
#define WAVE_CONTINUOUS @"Continuous"
#define WAVE_ACTIONS @"OfferActions"

// Reader.m
typedef NS_ENUM(NSInteger, WaveMode) { WaveModeRead, WaveModeWrite, WaveModeErase, WaveModeFormat, WaveModeLock, WaveModeDump,
	WaveModeReadRaw, WaveModeWriteRaw, WaveModeCommand };
@interface WaveReader : NSObject <NFCTagReaderSessionDelegate>
@property (class, readonly) WaveReader *shared;
// done llega en el hilo principal: con una etiqueta (varias veces en lectura continua) o con un error.
// Si la persona cancela no se llama.
- (void)start:(WaveMode)mode records:(NSArray<WaveRecord *> *)records done:(void (^)(WaveTag *tag, NSString *error))done;
// Para los modos crudos: @"page" (NSNumber), @"data" (NSData a escribir) o @"command" (NSData). Se pone antes de start.
@property (nonatomic, copy) NSDictionary *advancedOp;
@end

// Screens.m
UIViewController *WaveRootController(void);
