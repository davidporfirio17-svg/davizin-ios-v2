// Portado de Character3DView de IDsFixture.m (líneas 5-11). SCNView autónomo
// con scene, cámara 35° FOV, root rotatorio y pan horizontal del dedo, sin
// deps a KCCharacter. Sustituto directo del WKWebView + three.js del v2 actual.
#import "FFModelEngine.h"

@interface FFCharacter3DView ()
@property (nonatomic, strong, readwrite) SCNView *scnView;
@property (nonatomic, strong, readwrite) SCNNode *characterRootNode;
@property (nonatomic, strong) UIPanGestureRecognizer *pan;
@property (nonatomic) float panStartYaw;
@end

@implementation FFCharacter3DView

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _panRotationEnabled = YES;

        // SCNView fills us. Transparent so UI underneath shows through.
        _scnView = [[SCNView alloc] initWithFrame:self.bounds];
        _scnView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _scnView.backgroundColor = UIColor.clearColor;
        _scnView.autoenablesDefaultLighting = YES;
        _scnView.allowsCameraControl = NO;
        [self addSubview:_scnView];

        SCNScene *scene = SCNScene.scene;

        // Root que gira horizontalmente con el pan del dedo. El modelo del UID
        // se instala como hijo de este root.
        _characterRootNode = SCNNode.node;
        [scene.rootNode addChildNode:_characterRootNode];

        // Placeholder: caja con las proporciones del character original
        // (0.8 ancho x 2.4 alto x 0.3 fondo). FFInstallNativeModel la remueve
        // al instalar el primer modelo.
        SCNNode *placeholder = [SCNNode nodeWithGeometry:
            [SCNBox boxWithWidth:.8 height:2.4 length:.3 chamferRadius:0]];
        placeholder.name = @"original-model";
        [_characterRootNode addChildNode:placeholder];

        // Cámara (35° FOV, 5m atrás, mirando al pecho).
        SCNNode *camera = SCNNode.node;
        camera.camera = SCNCamera.camera;
        camera.camera.fieldOfView = 35;
        camera.position = SCNVector3Make(0, 1.2, 5);
        [scene.rootNode addChildNode:camera];

        _scnView.scene = scene;
        _scnView.pointOfView = camera;

        // Pan horizontal rota el root.
        _pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        [self addGestureRecognizer:_pan];
    }
    return self;
}

- (void)setPanRotationEnabled:(BOOL)enabled {
    _panRotationEnabled = enabled;
    self.pan.enabled = enabled;
}

- (void)handlePan:(UIPanGestureRecognizer *)g {
    if (!self.panRotationEnabled) return;
    if (g.state == UIGestureRecognizerStateBegan) {
        self.panStartYaw = self.characterRootNode.eulerAngles.y;
    }
    CGPoint t = [g translationInView:self];
    float yaw = self.panStartYaw + (float)(t.x / self.bounds.size.width) * (float)M_PI * 2;
    self.characterRootNode.eulerAngles = SCNVector3Make(0, yaw, 0);
}

@end
