#ifndef FFModelEngine_h
#define FFModelEngine_h

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <SceneKit/SceneKit.h>

NS_ASSUME_NONNULL_BEGIN

// MARK: - GLB parser (puerto del parser estricto de Kernal r28)
//
// Acepta el subset GLB 2.0 producido por los generadores de FF:
// - UINT indices (componentType 5123), modo triangles (4), 1 buffer
// - Vértices VEC3 float32, UVs VEC2 float32, PNG baseColorTexture
// - Límites duros: 128 meshes, 512 accessors, 1024 views, 300k triángulos
// - Repara el head GangGirl Y-up/Z-up específico (928 vértices, hash conocido)
// Devuelve nil ante cualquier anomalía — por seguridad, un GLB inválido NO
// sustituye al modelo original en pantalla.
SCNNode *_Nullable FFGLBParseNode(NSData *data);

// MARK: - Instalador 3D
//
// Reemplaza los childNodes del rootNode preservando nodos de highlight
// opcionales. Portado de KernalCharacter-r28.m installNativeModel: pero
// SIN acoplamiento a KCCharacter/KCPresence/license.
//
// `targetView` debe exponer dos selectores por KVC:
//   - `characterRootNode` → SCNNode
//   - `scnView`           → SCNView
// Puede exponer opcionalmente `headHighlightNode`, `neckHighlightNode`,
// `chestHighlightNode` (se preservan). El cálculo de escala y posición
// alinea la altura del nuevo modelo con la altura del modelo base usando
// `baseHeight` (por defecto 2.43489 = sakura_model.obj de Kernal) y los
// offsets de centrado configurables.
typedef struct {
    float baseHeight;       // altura objetivo (default 2.43489)
    float centerOffsetX;    // offset X final (default -0.00012)
    float centerOffsetY;    // offset Y final (default -0.020196)
    float centerOffsetZ;    // offset Z final (default -0.06597)
} FFInstallerConfig;

FOUNDATION_EXPORT FFInstallerConfig FFInstallerConfigDefault(void);
BOOL FFInstallNativeModel(SCNNode *model, UIView *targetView, FFInstallerConfig config);

// MARK: - Caché simple por UID (sin DRM)
//
// Sustituto de KernalCharacterCache-r28.m, sin owner/license/scope.
// Guarda {uid → GLB bytes + sha256} en ApplicationSupport/FFModelCache/.
// Memoria en NSCache de 32 MB, disco con límite de 19 MB por archivo
// (mismo tope que Kernal para prevenir balloons).

@interface FFModelCache : NSObject
+ (instancetype)sharedCache;
- (nullable NSData *)modelDataForUID:(NSString *)uid sha256:(NSString *_Nullable *_Nullable)outSHA;
- (BOOL)storeModelData:(NSData *)data forUID:(NSString *)uid;
- (void)clearUID:(NSString *)uid;
- (void)clearAll;
@end

NS_ASSUME_NONNULL_END

#endif /* FFModelEngine_h */
