// Orquestador UID → cache|download → parse → install.
// Portado de KCCharacter startForUID:/acceptReadyForUID:/restoreCached (líneas
// 440-700 de KernalCharacter-r28.m) con todas las deps a backend/presence/
// transport/WKWebView eliminadas. Expone un API pequeño que tú controlas.
#import "FFModelEngine.h"

@interface FFCharacterController ()
@property (nonatomic, copy) NSString *currentUID;
@property (nonatomic, copy) NSString *currentSHA;
@property (nonatomic) NSUInteger generation;
@property (nonatomic) NSUInteger attempts;
@property (nonatomic, strong) NSURLSessionTask *inFlight;
@end

@implementation FFCharacterController

- (void)loadUID:(NSString *)uid withSHA256:(NSString *)sha256hex {
    if (!FFValidUID(uid)) { [self report:FFCharacterLoadStageError message:@"UID inválido"]; return; }
    if (!FFValidSHA256Hex(sha256hex)) { [self report:FFCharacterLoadStageError message:@"SHA256 inválido"]; return; }
    if (!self.targetView) { [self report:FFCharacterLoadStageError message:@"Sin targetView"]; return; }

    self.generation++;
    self.currentUID = uid;
    self.currentSHA = sha256hex;
    self.attempts = 0;

    // Paso 1: intentar caché
    NSString *cachedSHA = nil;
    NSData *cached = [[FFModelCache sharedCache] modelDataForUID:uid sha256:&cachedSHA];
    if (cached && [cachedSHA isEqualToString:sha256hex]) {
        SCNNode *node = FFGLBParseNode(cached);
        if (node) {
            [self report:FFCharacterLoadStageCacheHit message:@"Desde caché"];
            [self report:FFCharacterLoadStageInstalling message:nil];
            if (FFInstallNativeModel(node, self.targetView, FFInstallerConfigDefault())) {
                [self report:FFCharacterLoadStageSuccess message:nil];
                return;
            }
        }
        [[FFModelCache sharedCache] clearUID:uid]; // caché corrupta
    }

    // Paso 2: descarga (requiere urlForUIDAndSHA del integrador)
    [self startDownloadForGeneration:self.generation];
}

- (void)startDownloadForGeneration:(NSUInteger)generation {
    if (generation != self.generation) return;
    if (!self.urlForUIDAndSHA) {
        [self report:FFCharacterLoadStageError message:@"Falta urlForUIDAndSHA; sin backend no se puede descargar"];
        return;
    }
    NSURL *url = self.urlForUIDAndSHA(self.currentUID, self.currentSHA);
    if (!url) { [self report:FFCharacterLoadStageError message:@"La URL es nula"]; return; }

    self.attempts++;
    [self report:FFCharacterLoadStageDownloading message:@"Preparando personaje 3D"];

    NSString *uid = self.currentUID;
    NSString *sha = self.currentSHA;
    __weak typeof(self) weakSelf = self;

    [[FFModelDownloader sharedDownloader]
        downloadFromURL:url
                 cookie:self.sessionCookie
            expectedSHA:sha
             completion:^(NSData *data, NSString *errorReason, BOOL transient) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || generation != self.generation || ![uid isEqualToString:self.currentUID]) return;

        if (data) {
            SCNNode *node = FFGLBParseNode(data);
            if (!node) { [self retryOrFail:generation reason:@"No se pudo leer la estructura 3D" transient:NO]; return; }
            [self report:FFCharacterLoadStageInstalling message:nil];
            if (FFInstallNativeModel(node, self.targetView, FFInstallerConfigDefault())) {
                [[FFModelCache sharedCache] storeModelData:data forUID:uid];
                [self report:FFCharacterLoadStageSuccess message:nil];
            } else {
                [self retryOrFail:generation reason:@"No se pudo instalar en la vista" transient:NO];
            }
        } else {
            [self retryOrFail:generation reason:errorReason transient:transient];
        }
    }];
}

- (void)retryOrFail:(NSUInteger)generation reason:(NSString *)reason transient:(BOOL)transient {
    if (generation != self.generation) return;
    if (transient && self.attempts < 3) {
        NSTimeInterval delay = 2.0 * (NSTimeInterval)self.attempts;
        [self report:FFCharacterLoadStageRetrying message:[NSString stringWithFormat:@"Reintentando en %.0fs (%@)", delay, reason ?: @"error"]];
        __weak typeof(self) weak = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            __strong typeof(weak) self = weak;
            if (!self || generation != self.generation) return;
            if (UIApplication.sharedApplication.applicationState != UIApplicationStateActive) {
                [self report:FFCharacterLoadStageError message:@"App en background, se reintentará"];
                return;
            }
            [self startDownloadForGeneration:generation];
        });
    } else {
        [self report:FFCharacterLoadStageError message:reason ?: @"Error desconocido"];
    }
}

- (void)cancel {
    self.generation++;
    [[FFModelDownloader sharedDownloader] cancelAll];
    [self report:FFCharacterLoadStageIdle message:nil];
}

- (BOOL)loadUIDOffline:(NSString *)uid {
    if (!FFValidUID(uid)) { [self report:FFCharacterLoadStageError message:@"UID inválido"]; return NO; }
    if (!self.targetView) { [self report:FFCharacterLoadStageError message:@"Sin targetView"]; return NO; }

    self.generation++;
    self.currentUID = uid;
    self.currentSHA = nil;
    self.attempts = 0;

    NSData *data = [[FFLocalModelProvider sharedProvider] modelDataForUID:uid];
    if (!data) {
        [self report:FFCharacterLoadStageError
             message:[NSString stringWithFormat:@"No hay GLB local para UID %@", uid]];
        return NO;
    }

    SCNNode *node = FFGLBParseNode(data);
    if (!node) {
        [self report:FFCharacterLoadStageError message:@"GLB local inválido o fuera de subset"];
        return NO;
    }

    [self report:FFCharacterLoadStageInstalling message:nil];
    if (FFInstallNativeModel(node, self.targetView, FFInstallerConfigDefault())) {
        // Guarda en caché para acelerar próximas cargas.
        [[FFModelCache sharedCache] storeModelData:data forUID:uid];
        [self report:FFCharacterLoadStageSuccess message:nil];
        return YES;
    }

    [self report:FFCharacterLoadStageError message:@"No se pudo instalar en la vista"];
    return NO;
}

- (void)report:(FFCharacterLoadStage)stage message:(NSString *)message {
    if (!self.progress) return;
    void (^block)(void) = ^{ self.progress(stage, message); };
    if (NSThread.isMainThread) block();
    else dispatch_async(dispatch_get_main_queue(), block);
}

@end
