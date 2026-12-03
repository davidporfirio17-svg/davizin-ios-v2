// Portado de KernalCharacter-r28.m installNativeModel: (líneas 517-550) con
// las deps a KCCharacter, self.originalNodes, self.generation, self.character
// eliminadas. La función es ahora libre y no retiene estado: para restaurar
// el modelo original, guarda tú los childNodes antes de llamar.
#import "FFModelEngine.h"
#import <objc/message.h>
#import <math.h>

FFInstallerConfig FFInstallerConfigDefault(void) {
    FFInstallerConfig c;
    c.baseHeight = 2.43489f;      // altura del sakura_model.obj original
    c.centerOffsetX = -0.00012f;
    c.centerOffsetY = -0.020196f;
    c.centerOffsetZ = -0.06597f;
    return c;
}

BOOL FFInstallNativeModel(SCNNode *model, UIView *targetView, FFInstallerConfig config) {
    if (!NSThread.isMainThread || !model || !model.childNodes.count || !targetView.window) return NO;

    id rootValue = [targetView respondsToSelector:NSSelectorFromString(@"characterRootNode")]
        ? ((id(*)(id,SEL))objc_msgSend)(targetView, NSSelectorFromString(@"characterRootNode")) : nil;
    id viewValue = [targetView respondsToSelector:NSSelectorFromString(@"scnView")]
        ? ((id(*)(id,SEL))objc_msgSend)(targetView, NSSelectorFromString(@"scnView")) : nil;
    if (![rootValue isKindOfClass:SCNNode.class] || ![viewValue isKindOfClass:SCNView.class]) return NO;
    SCNNode *root = rootValue;

    SCNVector3 minimum, maximum;
    [model getBoundingBoxMin:&minimum max:&maximum];
    float height = maximum.y - minimum.y;
    if (!isfinite(height) || height < 0.1f || height > 100.f) return NO;

    float scale = config.baseHeight / height;
    model.scale = SCNVector3Make(scale, scale, scale);
    model.position = SCNVector3Make(
        config.centerOffsetX - (minimum.x + maximum.x) * 0.5f * scale,
        config.centerOffsetY - minimum.y * scale,
        config.centerOffsetZ - (minimum.z + maximum.z) * 0.5f * scale);

    id head  = [targetView respondsToSelector:NSSelectorFromString(@"headHighlightNode")]
        ? ((id(*)(id,SEL))objc_msgSend)(targetView, NSSelectorFromString(@"headHighlightNode")) : nil;
    id neck  = [targetView respondsToSelector:NSSelectorFromString(@"neckHighlightNode")]
        ? ((id(*)(id,SEL))objc_msgSend)(targetView, NSSelectorFromString(@"neckHighlightNode")) : nil;
    id chest = [targetView respondsToSelector:NSSelectorFromString(@"chestHighlightNode")]
        ? ((id(*)(id,SEL))objc_msgSend)(targetView, NSSelectorFromString(@"chestHighlightNode")) : nil;

    NSMutableArray<SCNNode *> *toRemove = NSMutableArray.new;
    for (SCNNode *node in root.childNodes) {
        if (node != head && node != neck && node != chest) [toRemove addObject:node];
    }
    if (!toRemove.count) return NO;
    for (SCNNode *node in toRemove) [node removeFromParentNode];

    [root addChildNode:model];
    targetView.hidden = NO;
    return YES;
}
