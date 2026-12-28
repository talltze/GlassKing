//
//  XFeatureArchive.h
//  玻璃大王 —— X（Twitter）NSKeyedArchiver 7 项液态玻璃灰度编解码
//
//  移植自 GlassAssistant 2.1.0（ssdsl0126，GPL-3.0-or-later，基于 WCDuoGlass）
//  的 Sources/XFeatureArchive.h，保留原有 GPL-3.0-or-later 许可。
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSString *const XGlassMainKey;
extern NSString *const XGlassSecondKey;
extern NSString *const XGlassNoHighlightsKey;
extern NSString *const XGlassHighlightsSettingKey;
extern NSString *const XGlassQuickComposerKey;
extern NSString *const XGlassPostZoomKey;
extern NSString *const XGlassScrollStepsKey;
extern NSString *const XGlassJetfuelKey;

@interface XFeatureArchive : NSObject

+ (nullable NSDictionary *)stateFromData:(NSData *)data error:(NSError **)error;
+ (nullable NSData *)patchData:(NSData *)data enabled:(BOOL)enabled error:(NSError **)error;
+ (nullable NSData *)patchData:(NSData *)data features:(NSDictionary<NSString *, NSNumber *> *)features error:(NSError **)error;
+ (nullable NSData *)restoreData:(NSData *)data original:(NSData *)original error:(NSError **)error;
+ (nullable NSData *)restoreData:(NSData *)data original:(NSData *)original highlightsOriginal:(NSData *)highlightsOriginal error:(NSError **)error;
+ (nullable NSData *)restoreData:(NSData *)data original:(NSData *)original highlightsOriginal:(NSData *)highlightsOriginal extensionsOriginal:(NSData *)extensionsOriginal error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
