#ifndef FFModelEngine_h
#define FFModelEngine_h

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <SceneKit/SceneKit.h>

NS_ASSUME_NONNULL_BEGIN

// =============================================================================
// FFModelEngine — Motor de clonado 3D portado desde KERNAL_CLIENT58_BILE 27545.89.18
//
// Capas, de abajo hacia arriba:
//   FFValid*            validadores de UID/manifest/hash (puros)
//   FFGLBParseNode      parser GLB estricto → SCNNode
//   FFModelDownloader   NSURLSession con verificación SHA256
//   FFInstallNativeModel  reemplaza childNodes preservando highlights
//   FFCharacter3DView   contenedor SCNView con cámara, luz, root (reemplaza WKWebView)
//   FFModelCache        {uid → GLB+sha256} en ApplicationSupport/FFModelCache/
//   FFCharacterController orquestador: UID → cache|download → parse → install
// =============================================================================


// MARK: - Validadores puros (FFValid*)

FOUNDATION_EXPORT BOOL FFValidUID(NSString *_Nullable uid);
FOUNDATION_EXPORT BOOL FFValidSHA256Hex(NSString *_Nullable hex);
FOUNDATION_EXPORT NSString *_Nullable FFSHA256HexOfData(NSData *data);

// Valida un dict manifest {pieces: NSNumber, url: NSString, sha256: NSString}
// Regex de URL (Kernal): ^/v1/characters/[A-Za-z0-9_-]{32}/model\.glb$
// Puedes pasar un pattern distinto si tu backend usa otra forma.
FOUNDATION_EXPORT BOOL FFValidModelManifest(NSDictionary *_Nullable manifest,
                                            NSString *_Nullable urlPathPattern);


// MARK: - Parser GLB

// Acepta el subset GLB 2.0 producido por los generadores de FF.
// Devuelve nil ante cualquier anomalía (seguro contra GLB corruptos/maliciosos).
SCNNode *_Nullable FFGLBParseNode(NSData *data);


// MARK: - Instalador 3D

typedef struct {
    float baseHeight;       // altura objetivo (default 2.43489 = sakura_model.obj)
    float centerOffsetX;    // offset X final (default -0.00012)
    float centerOffsetY;    // offset Y final (default -0.020196)
    float centerOffsetZ;    // offset Z final (default -0.06597)
} FFInstallerConfig;

FOUNDATION_EXPORT FFInstallerConfig FFInstallerConfigDefault(void);

// `targetView` debe exponer `characterRootNode` (SCNNode) y `scnView` (SCNView)
// por KVC. Opcionalmente `headHighlightNode/neckHighlightNode/chestHighlightNode`
// se preservan al reemplazar el modelo.
FOUNDATION_EXPORT BOOL FFInstallNativeModel(SCNNode *model, UIView *targetView,
                                            FFInstallerConfig config);


// MARK: - Downloader con verificación SHA256

typedef void (^FFModelDownloadCompletion)(NSData *_Nullable data,
                                          NSString *_Nullable errorReason,
                                          BOOL transient);

@interface FFModelDownloader : NSObject
+ (instancetype)sharedDownloader;

// GET `url` con timeout 20s, cachePolicy ReloadIgnoringLocalCacheData, Cookie
// opcional. Valida: status==200, 28 ≤ bytes ≤ 12 MB, SHA256(data)==expectedSHA.
// `transient` indica si vale la pena reintentar (network error/408/429/5xx/404).
- (void)downloadFromURL:(NSURL *)url
                 cookie:(nullable NSHTTPCookie *)cookie
            expectedSHA:(NSString *)sha256hex
             completion:(FFModelDownloadCompletion)completion;

- (void)cancelAll;
@end


// MARK: - Container 3D nativo (sustituye WKWebView)

// Reemplazo directo de Character3DView (de IDsFixture.m) pero expuesto público.
// Trae su propia SCNScene, root rotatorio, cámara 35° FOV, y un node placeholder
// como "original-model" para que FFInstallNativeModel tenga algo que reemplazar.
@interface FFCharacter3DView : UIView
@property (nonatomic, strong, readonly) SCNView *scnView;
@property (nonatomic, strong, readonly) SCNNode *characterRootNode;
// Opcionales: si quieres preservar puntos del placeholder al instalar un GLB,
// asigna aquí los nodos que no deben removerse.
@property (nonatomic, strong, nullable) SCNNode *headHighlightNode;
@property (nonatomic, strong, nullable) SCNNode *neckHighlightNode;
@property (nonatomic, strong, nullable) SCNNode *chestHighlightNode;
// Rotación horizontal por pan del dedo (habilitada por defecto).
@property (nonatomic) BOOL panRotationEnabled;
@end


// MARK: - Caché simple por UID (sin DRM)

@interface FFModelCache : NSObject
+ (instancetype)sharedCache;
- (nullable NSData *)modelDataForUID:(NSString *)uid
                              sha256:(NSString *_Nullable *_Nullable)outSHA;
- (BOOL)storeModelData:(NSData *)data forUID:(NSString *)uid;
- (void)clearUID:(NSString *)uid;
- (void)clearAll;
@end


// MARK: - Provider local (UID → bytes GLB, sin red)
//
// Resuelve un UID a bytes GLB usando tres estrategias en orden:
//   1. Caché (FFModelCache)
//   2. Bundle principal: `Resources/IDs/<uid>/model.glb`
//   3. Carpeta del usuario: `Documents/FFModels/<uid>.glb` o `<uid>/model.glb`
// Devuelve nil si nada hay. Ni un byte toca la red.

@interface FFLocalModelProvider : NSObject
+ (instancetype)sharedProvider;

// Si pones directorios adicionales a scanear, se buscan en este orden
// después del bundle. Útil para colecciones de GLBs en carpetas externas.
@property (nonatomic, copy) NSArray<NSURL *> *searchDirectories;

- (nullable NSData *)modelDataForUID:(NSString *)uid;
- (nullable NSArray<NSString *> *)allAvailableUIDs;
@end


// MARK: - Orquestador (UID → cache|download → parse → install)

typedef NS_ENUM(NSInteger, FFCharacterLoadStage) {
    FFCharacterLoadStageIdle,
    FFCharacterLoadStageCacheHit,   // se instaló desde caché
    FFCharacterLoadStageDownloading,
    FFCharacterLoadStageInstalling,
    FFCharacterLoadStageSuccess,    // modelo en pantalla
    FFCharacterLoadStageError,
    FFCharacterLoadStageRetrying,
};

typedef void (^FFCharacterProgress)(FFCharacterLoadStage stage,
                                    NSString *_Nullable message);

@interface FFCharacterController : NSObject
// Vista destino: debe tener superview (para que install pase chequeo de window).
@property (nonatomic, weak) FFCharacter3DView *targetView;
// Si tu backend necesita cookie de sesión, ponla aquí antes de cargar.
@property (nonatomic, strong, nullable) NSHTTPCookie *sessionCookie;
// Factory de URL para un UID+SHA (tú decides el schema del backend).
// Firma típica: `^NSURL *(NSString *uid, NSString *sha256hex) { return ...; }`
@property (nonatomic, copy, nullable) NSURL *_Nullable (^urlForUIDAndSHA)(NSString *uid,
                                                                         NSString *sha256hex);
@property (nonatomic, copy, nullable) FFCharacterProgress progress;

// Flujo completo:
//   1. valida UID
//   2. consulta FFModelCache — si hay, parsea + instala (stage=CacheHit→Success)
//   3. si no, pide manifest (via `urlForUIDAndSHA`), descarga con SHA256 verify
//   4. parsea → instala → guarda en caché
//   5. error transiente → reintenta hasta 3 veces con backoff 2*n segundos
- (void)loadUID:(NSString *)uid withSHA256:(NSString *)sha256hex;

// Cancela descarga en curso. Deja el modelo instalado si lo hay.
- (void)cancel;

// MARK: Modo offline puro (sin red, sin server)
//
// Resuelve el UID a través de FFLocalModelProvider y si lo encuentra, lo
// instala directo. NO consulta urlForUIDAndSHA. NO necesita SHA256
// anunciado (confía en los bytes locales). Útil para apps que vienen con
// un bundle de GLBs pre-generados o que dejan al usuario proveerlos.
//
// Stages reportados: Installing → Success | Error.
// Retorna YES si inició la instalación, NO si no encontró GLB para el UID.
- (BOOL)loadUIDOffline:(NSString *)uid;
@end


NS_ASSUME_NONNULL_END

#endif /* FFModelEngine_h */
