// Validadores puros portados desde KernalCharacter-r28.m
// (KCValidUID líneas 35-39, KCModelEventHasManifest líneas 44-56).
#import "FFModelEngine.h"
#import <CommonCrypto/CommonDigest.h>

BOOL FFValidUID(NSString *uid) {
    if (![uid isKindOfClass:NSString.class] || uid.length < 1 || uid.length > 20) return NO;
    NSCharacterSet *bad = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
    return [uid rangeOfCharacterFromSet:bad].location == NSNotFound && uid.longLongValue > 0;
}

BOOL FFValidSHA256Hex(NSString *hex) {
    if (![hex isKindOfClass:NSString.class] || hex.length != 64) return NO;
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^[0-9a-f]{64}$"
                                                                        options:0 error:nil];
    return [re numberOfMatchesInString:hex options:0 range:NSMakeRange(0, hex.length)] == 1;
}

NSString *FFSHA256HexOfData(NSData *data) {
    if (!data.length) return nil;
    unsigned char buf[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, buf);
    NSMutableString *out = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [out appendFormat:@"%02x", buf[i]];
    return out;
}

BOOL FFValidModelManifest(NSDictionary *manifest, NSString *urlPathPattern) {
    if (![manifest isKindOfClass:NSDictionary.class]) return NO;
    id piecesValue = manifest[@"pieces"];
    if (![piecesValue respondsToSelector:@selector(integerValue)] ||
        [piecesValue integerValue] < 1) return NO;

    NSString *path = manifest[@"url"];
    NSString *sha = manifest[@"sha256"];
    if (![path isKindOfClass:NSString.class] || path.length > 160 ||
        ![sha isKindOfClass:NSString.class] || sha.length != 64) return NO;

    NSString *pattern = urlPathPattern.length ? urlPathPattern
        : @"^/v1/characters/[A-Za-z0-9_-]{32}/model\\.glb$";
    NSRegularExpression *modelPath = [NSRegularExpression regularExpressionWithPattern:pattern
                                                                               options:0 error:nil];
    if (!modelPath) return NO;
    return [modelPath numberOfMatchesInString:path options:0 range:NSMakeRange(0, path.length)] == 1 &&
           FFValidSHA256Hex(sha);
}
