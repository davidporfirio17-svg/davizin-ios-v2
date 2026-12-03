// Portado del downloader embebido en KernalCharacter-r28.m
// acceptReadyForUID:pieces:url:sha256: (líneas 580-628).
// Separado como clase propia para ser reutilizable sin KCCharacter.
#import "FFModelEngine.h"

@interface FFModelDownloader () <NSURLSessionTaskDelegate>
@property (nonatomic, strong) NSURLSession *session;
@property (nonatomic, strong) NSMutableArray<NSURLSessionTask *> *tasks;
@end

@implementation FFModelDownloader

+ (instancetype)sharedDownloader {
    static FFModelDownloader *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [FFModelDownloader new]; });
    return s;
}

- (instancetype)init {
    if ((self = [super init])) {
        NSURLSessionConfiguration *cfg = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        cfg.timeoutIntervalForRequest = 20;
        cfg.waitsForConnectivity = NO;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:nil];
        _tasks = NSMutableArray.new;
    }
    return self;
}

- (void)downloadFromURL:(NSURL *)url
                 cookie:(NSHTTPCookie *)cookie
            expectedSHA:(NSString *)sha256hex
             completion:(FFModelDownloadCompletion)completion {
    if (!url || !FFValidSHA256Hex(sha256hex)) {
        if (completion) dispatch_async(dispatch_get_main_queue(), ^{
            completion(nil, @"URL o SHA256 inválido", NO);
        });
        return;
    }
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url
                                      cachePolicy:NSURLRequestReloadIgnoringLocalCacheData
                                  timeoutInterval:20];
    if (cookie) {
        [request setValue:[NSString stringWithFormat:@"%@=%@", cookie.name, cookie.value]
       forHTTPHeaderField:@"Cookie"];
    }

    NSURLSessionDataTask *task = [self.session dataTaskWithRequest:request
                                                 completionHandler:^(NSData *data,
                                                                     NSURLResponse *response,
                                                                     NSError *error) {
        @synchronized (self.tasks) { }
        NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (id)response : nil;

        NSString *failure = nil;
        BOOL transient = NO;

        if (error) {
            failure = @"No se pudo descargar el modelo";
            transient = YES;
        } else if (http.statusCode != 200) {
            failure = [NSString stringWithFormat:@"El servidor devolvió HTTP %ld al descargar el modelo",
                       (long)http.statusCode];
            transient = (http.statusCode == 404 || http.statusCode == 408 ||
                         http.statusCode == 429 || http.statusCode >= 500);
        } else if (data.length < 28 || data.length > 12000000) {
            failure = @"El tamaño del modelo no es compatible";
        } else {
            NSString *actual = FFSHA256HexOfData(data);
            if (![actual isEqualToString:sha256hex]) {
                failure = @"La verificación SHA-256 del modelo falló";
            }
        }

        NSData *resultData = failure ? nil : data;
        if (completion) dispatch_async(dispatch_get_main_queue(), ^{
            completion(resultData, failure, transient);
        });
    }];

    @synchronized (self.tasks) { [self.tasks addObject:task]; }
    [task resume];
}

- (void)cancelAll {
    @synchronized (self.tasks) {
        for (NSURLSessionTask *t in self.tasks) [t cancel];
        [self.tasks removeAllObjects];
    }
}

@end
