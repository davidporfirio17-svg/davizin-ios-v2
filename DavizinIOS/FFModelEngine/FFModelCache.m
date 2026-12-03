// Caché GLB por UID — reescritura simplificada de KernalCharacterCache-r28.m
// SIN owner/license/scope/schema. Guarda {uid → GLB bytes + sha256} en
// ApplicationSupport/FFModelCache/<uid>.plist. Memoria: NSCache 32 MB.
#import "FFModelEngine.h"
#import <CommonCrypto/CommonDigest.h>

static NSString *FFCSHA256(NSData *data) {
    unsigned char h[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, h);
    NSMutableString *s = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH*2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [s appendFormat:@"%02x", h[i]];
    return s;
}

static BOOL FFCValidUID(NSString *uid) {
    if (![uid isKindOfClass:NSString.class] || uid.length < 4 || uid.length > 24) return NO;
    NSCharacterSet *digits = NSCharacterSet.decimalDigitCharacterSet;
    for (NSUInteger i = 0; i < uid.length; i++) {
        if (![digits characterIsMember:[uid characterAtIndex:i]]) return NO;
    }
    return YES;
}

static NSURL *FFCDirectory(void) {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                           inDomains:NSUserDomainMask].firstObject;
    NSURL *dir = [support URLByAppendingPathComponent:@"FFModelCache" isDirectory:YES];
    [NSFileManager.defaultManager createDirectoryAtURL:dir
                           withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static NSURL *FFCFileForUID(NSString *uid) {
    return [FFCDirectory() URLByAppendingPathComponent:[uid stringByAppendingString:@".plist"]];
}

@interface FFModelCache ()
@property (nonatomic, strong) NSCache *memory;
@property (nonatomic, strong) dispatch_queue_t ioQueue;
@end

@implementation FFModelCache

+ (instancetype)sharedCache {
    static FFModelCache *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [FFModelCache new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _memory = [NSCache new];
        _memory.totalCostLimit = 32 * 1024 * 1024; // 32 MB
        _ioQueue = dispatch_queue_create("ffmodelcache.io", DISPATCH_QUEUE_SERIAL);
    }
    return self;
}

- (NSData *)modelDataForUID:(NSString *)uid sha256:(NSString **)outSHA {
    if (!FFCValidUID(uid)) return nil;

    NSDictionary *mem = [self.memory objectForKey:uid];
    if (mem) {
        if (outSHA) *outSHA = mem[@"sha256"];
        return mem[@"model"];
    }

    __block NSData *result = nil;
    __block NSString *sha = nil;
    dispatch_sync(self.ioQueue, ^{
        NSURL *file = FFCFileForUID(uid);
        NSNumber *size = nil;
        if (![file getResourceValue:&size forKey:NSURLFileSizeKey error:nil] ||
            size.unsignedLongLongValue == 0 || size.unsignedLongLongValue > 19000000) return;
        NSData *data = [NSData dataWithContentsOfURL:file options:0 error:nil];
        if (!data) return;
        id raw = [NSPropertyListSerialization propertyListWithData:data
                                                           options:NSPropertyListImmutable
                                                            format:nil error:nil];
        NSDictionary *dict = [raw isKindOfClass:NSDictionary.class] ? raw : nil;
        NSData *model = [dict[@"model"] isKindOfClass:NSData.class] ? dict[@"model"] : nil;
        NSString *storedSHA = [dict[@"sha256"] isKindOfClass:NSString.class] ? dict[@"sha256"] : nil;
        if (!model || model.length < 28 || model.length > 12000000 || !storedSHA || storedSHA.length != 64) return;
        if (![FFCSHA256(model) isEqualToString:storedSHA]) return;
        result = model;
        sha = storedSHA;
    });

    if (result) {
        [self.memory setObject:@{@"model":result, @"sha256":sha} forKey:uid cost:result.length];
        if (outSHA) *outSHA = sha;
    }
    return result;
}

- (BOOL)storeModelData:(NSData *)data forUID:(NSString *)uid {
    if (!FFCValidUID(uid) || !data || data.length < 28 || data.length > 12000000) return NO;
    NSString *sha = FFCSHA256(data);
    NSDictionary *payload = @{@"uid":uid, @"model":data, @"sha256":sha, @"saved":NSDate.date};

    [self.memory setObject:@{@"model":data, @"sha256":sha} forKey:uid cost:data.length];

    __block BOOL ok = NO;
    dispatch_sync(self.ioQueue, ^{
        NSError *err = nil;
        NSData *plist = [NSPropertyListSerialization dataWithPropertyList:payload
                                                                   format:NSPropertyListBinaryFormat_v1_0
                                                                  options:0 error:&err];
        if (!plist) return;
        ok = [plist writeToURL:FFCFileForUID(uid) options:NSDataWritingAtomic error:&err];
    });
    return ok;
}

- (void)clearUID:(NSString *)uid {
    if (!FFCValidUID(uid)) return;
    [self.memory removeObjectForKey:uid];
    dispatch_async(self.ioQueue, ^{
        [NSFileManager.defaultManager removeItemAtURL:FFCFileForUID(uid) error:nil];
    });
}

- (void)clearAll {
    [self.memory removeAllObjects];
    dispatch_async(self.ioQueue, ^{
        NSURL *dir = FFCDirectory();
        NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir
                                                     includingPropertiesForKeys:nil
                                                                        options:0 error:nil];
        for (NSURL *f in files) [NSFileManager.defaultManager removeItemAtURL:f error:nil];
    });
}

@end
