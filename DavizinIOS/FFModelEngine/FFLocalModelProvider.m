// Provider local de GLBs — resuelve UID → bytes GLB sin red.
// Reemplaza el rol del Worker server-side de Kernal en escenarios donde
// los modelos vienen pre-generados en el bundle o los provee el usuario.
#import "FFModelEngine.h"

@implementation FFLocalModelProvider

+ (instancetype)sharedProvider {
    static FFLocalModelProvider *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [FFLocalModelProvider new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        _searchDirectories = @[];
    }
    return self;
}

- (NSData *)modelDataForUID:(NSString *)uid {
    if (!FFValidUID(uid)) return nil;

    // 1. Caché
    NSString *sha = nil;
    NSData *cached = [[FFModelCache sharedCache] modelDataForUID:uid sha256:&sha];
    if (cached) return cached;

    // 2. Bundle: Resources/IDs/<uid>/model.glb
    NSString *bundleIDsRoot = [NSBundle.mainBundle.resourcePath
                               stringByAppendingPathComponent:@"IDs"];
    NSString *bundlePath = [[bundleIDsRoot stringByAppendingPathComponent:uid]
                            stringByAppendingPathComponent:@"model.glb"];
    NSData *fromBundle = [NSData dataWithContentsOfFile:bundlePath];
    if (fromBundle.length >= 28 && fromBundle.length <= 12000000) return fromBundle;

    // 3. Documents/FFModels/<uid>.glb y <uid>/model.glb
    NSURL *docs = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                       inDomains:NSUserDomainMask].firstObject;
    NSURL *ffmodels = [docs URLByAppendingPathComponent:@"FFModels" isDirectory:YES];
    NSArray<NSURL *> *docCandidates = @[
        [ffmodels URLByAppendingPathComponent:[uid stringByAppendingString:@".glb"]],
        [[ffmodels URLByAppendingPathComponent:uid isDirectory:YES]
            URLByAppendingPathComponent:@"model.glb"],
    ];
    for (NSURL *u in docCandidates) {
        NSData *d = [NSData dataWithContentsOfURL:u];
        if (d.length >= 28 && d.length <= 12000000) return d;
    }

    // 4. Directorios adicionales que haya configurado el integrador
    for (NSURL *dir in self.searchDirectories) {
        NSArray<NSURL *> *extraCandidates = @[
            [dir URLByAppendingPathComponent:[uid stringByAppendingString:@".glb"]],
            [[dir URLByAppendingPathComponent:uid isDirectory:YES]
                URLByAppendingPathComponent:@"model.glb"],
        ];
        for (NSURL *u in extraCandidates) {
            NSData *d = [NSData dataWithContentsOfURL:u];
            if (d.length >= 28 && d.length <= 12000000) return d;
        }
    }

    return nil;
}

- (NSArray<NSString *> *)allAvailableUIDs {
    NSMutableSet<NSString *> *result = NSMutableSet.new;

    // Bundle: Resources/IDs/<uid>/model.glb
    NSString *bundleIDsRoot = [NSBundle.mainBundle.resourcePath
                               stringByAppendingPathComponent:@"IDs"];
    for (NSString *name in [NSFileManager.defaultManager contentsOfDirectoryAtPath:bundleIDsRoot
                                                                            error:nil]) {
        if (!FFValidUID(name)) continue;
        NSString *p = [[bundleIDsRoot stringByAppendingPathComponent:name]
                       stringByAppendingPathComponent:@"model.glb"];
        if ([NSFileManager.defaultManager fileExistsAtPath:p]) [result addObject:name];
    }

    // Documents/FFModels/
    NSURL *docs = [NSFileManager.defaultManager URLsForDirectory:NSDocumentDirectory
                                                       inDomains:NSUserDomainMask].firstObject;
    NSURL *ffmodels = [docs URLByAppendingPathComponent:@"FFModels" isDirectory:YES];
    for (NSURL *u in [NSFileManager.defaultManager contentsOfDirectoryAtURL:ffmodels
                                                 includingPropertiesForKeys:nil
                                                                    options:0 error:nil]) {
        NSString *base = u.lastPathComponent.stringByDeletingPathExtension;
        if (FFValidUID(base)) [result addObject:base];
    }

    // Directorios adicionales
    for (NSURL *dir in self.searchDirectories) {
        for (NSURL *u in [NSFileManager.defaultManager contentsOfDirectoryAtURL:dir
                                                     includingPropertiesForKeys:nil
                                                                        options:0 error:nil]) {
            NSString *base = u.lastPathComponent.stringByDeletingPathExtension;
            if (FFValidUID(base)) [result addObject:base];
        }
    }

    return [result.allObjects sortedArrayUsingSelector:@selector(compare:)];
}

@end
