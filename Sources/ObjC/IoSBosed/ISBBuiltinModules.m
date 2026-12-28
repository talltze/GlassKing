//
//  ISBBuiltinModules.m
//  玻璃大王 —— 全部 17 款液态玻璃模块自注册清单
//

#import "ISBModule.h"
#import "ZBStores.h"

#define ISB_REGISTER_STD(mid, bundle, Klass)                                              \
    [ISBModuleRegistry registerModuleID:(mid) bundleIDs:@[(bundle)] supportsDisable:YES   \
        handler:^ISBResult *(ISBAction action, ISBContext *ctx) {                         \
            NSMutableString *log = ctx.log;                                               \
            switch (action) {                                                             \
                case ISBActionInspect: return [Klass inspectWithLog:log];                 \
                case ISBActionEnable:  return [Klass setEnabled:YES log:log];             \
                case ISBActionDisable: return [Klass setEnabled:NO log:log];              \
                case ISBActionRestore: return [Klass restoreLog:log];                     \
            }                                                                             \
            return [Klass inspectWithLog:log];                                            \
        }]

@interface ISBBuiltinModules : NSObject
@end

@implementation ISBBuiltinModules

+ (void)load {
    @autoreleasepool {
        ISB_REGISTER_STD(@"qq",        @"com.tencent.mqq",          ZBQQStore);
        ISB_REGISTER_STD(@"wechat",    @"com.tencent.xin",          ZBWeChatStore);
        ISB_REGISTER_STD(@"wecom",     @"com.tencent.ww",           ZBWeComStore);
        ISB_REGISTER_STD(@"jd",        @"com.360buy.jdmobile",      ZBJDStore);
        ISB_REGISTER_STD(@"weibo",     @"com.sina.weibo",           ZBWeiboStore);
        ISB_REGISTER_STD(@"taobao",    @"com.taobao.taobao4iphone", ZBTaobaoStore);
        ISB_REGISTER_STD(@"facebook",  @"com.facebook.Facebook",    ZBFacebookStore);
        ISB_REGISTER_STD(@"messenger", @"com.facebook.Messenger",   ZBMessengerStore);
        ISB_REGISTER_STD(@"youtube",   @"com.google.ios.youtube",   ZBYouTubeStore);

        // X（Twitter）：多账号 + 7 项液态玻璃灰度 + 官方高光入口
        [ISBModuleRegistry registerModuleID:@"x" bundleIDs:@[@"com.atebits.Tweetie2"] supportsDisable:YES
            handler:^ISBResult *(ISBAction action, ISBContext *ctx) {
                NSMutableString *log = ctx.log;
                switch (action) {
                    case ISBActionInspect: return [ZBXStore inspectLog:log account:ctx.account];
                    case ISBActionEnable:  return [ZBXStore setEnabled:YES account:ctx.account log:log];
                    case ISBActionDisable: return [ZBXStore setEnabled:NO account:ctx.account log:log];
                    case ISBActionRestore: return [ZBXStore restoreLog:log account:ctx.account];
                }
                return [ZBXStore inspectLog:log account:ctx.account];
            }];

        // 哔哩哔哩：国内版 / 国际版独立配置
        ISBModuleHandler biliHandler = ^ISBResult *(ISBAction action, ISBContext *ctx) {
            NSString *bundle = ctx.bundleID;
            if (!bundle.length) {
                return ISBRes(NO, @"哔哩哔哩模块缺少包名配置，未执行操作", @"未配置 bundleID", nil);
            }
            NSMutableString *log = ctx.log;
            switch (action) {
                case ISBActionInspect: return [ZBBiliStore inspectBundle:bundle log:log];
                case ISBActionEnable:  return [ZBBiliStore performBundle:bundle restore:NO log:log];
                case ISBActionDisable:
                case ISBActionRestore: return [ZBBiliStore performBundle:bundle restore:YES log:log];
            }
            return [ZBBiliStore inspectBundle:bundle log:log];
        };
        [ISBModuleRegistry registerModuleID:@"bili"     bundleIDs:@[@"tv.danmaku.bilianime"] supportsDisable:NO handler:biliHandler];
        [ISBModuleRegistry registerModuleID:@"biliIntl" bundleIDs:@[@"com.bilibili.inter"]   supportsDisable:NO handler:biliHandler];

        // 大众点评
        [ISBModuleRegistry registerModuleID:@"dp" bundleIDs:@[@"com.dianping.dpscope"] supportsDisable:NO
            handler:^ISBResult *(ISBAction action, ISBContext *ctx) {
                NSMutableString *log = ctx.log;
                switch (action) {
                    case ISBActionInspect: return [ZBDPStore inspectLog:log];
                    case ISBActionEnable:  return [ZBDPStore applyLog:log];
                    case ISBActionDisable:
                    case ISBActionRestore: return [ZBDPStore restoreLog:log];
                }
                return [ZBDPStore inspectLog:log];
            }];

        // 小红书：variant 0=全局 / 1=直板优化
        [ISBModuleRegistry registerModuleID:@"xhs" bundleIDs:@[@"com.xingin.discover"] supportsDisable:YES
            handler:^ISBResult *(ISBAction action, ISBContext *ctx) {
                NSMutableString *log = ctx.log;
                switch (action) {
                    case ISBActionInspect: return [ZBXHSStore inspectWithLog:log];
                    case ISBActionEnable:  return [ZBXHSStore applyMode:ctx.variant log:log];
                    case ISBActionDisable: return [ZBXHSStore disableLog:log];
                    case ISBActionRestore: return [ZBXHSStore restoreLog:log];
                }
                return [ZBXHSStore inspectWithLog:log];
            }];

        // TikTok 双包名独立支持：国际版（com.zhiliaoapp.musically）与亚太版（com.ss.iphone.ugc.Ame）
        ISBModuleHandler tiktokHandler = ^ISBResult *(ISBAction action, ISBContext *ctx) {
            NSString *bundle = ctx.bundleID.length ? ctx.bundleID : @"com.zhiliaoapp.musically";
            NSString *bkName = [bundle isEqualToString:@"com.ss.iphone.ugc.Ame"] ? @"TikTokAme" : @"TikTokGlobal";
            NSMutableString *log = ctx.log;
            switch (action) {
                case ISBActionInspect: return [ZBTikTokStore inspectBundle:bundle backupName:bkName log:log];
                case ISBActionEnable:  return [ZBTikTokStore setEnabled:YES bundle:bundle backupName:bkName log:log];
                case ISBActionDisable: return [ZBTikTokStore setEnabled:NO bundle:bundle backupName:bkName log:log];
                case ISBActionRestore: return [ZBTikTokStore restoreBundle:bundle backupName:bkName log:log];
            }
            return [ZBTikTokStore inspectBundle:bundle backupName:bkName log:log];
        };
        [ISBModuleRegistry registerModuleID:@"tiktok"    bundleIDs:@[@"com.zhiliaoapp.musically"] supportsDisable:YES handler:tiktokHandler];
        [ISBModuleRegistry registerModuleID:@"tiktokAme" bundleIDs:@[@"com.ss.iphone.ugc.Ame"]    supportsDisable:YES handler:tiktokHandler];

        // Instagram：按账号 + 样式选择（variant 0 = 样式 2 系统原生，1 = 样式 1 Instagram 自制）
        [ISBModuleRegistry registerModuleID:@"instagram" bundleIDs:@[@"com.burbn.instagram"] supportsDisable:YES
            handler:^ISBResult *(ISBAction action, ISBContext *ctx) {
                NSMutableString *log = ctx.log;
                long long style = ctx.variant == 1 ? 1 : 2;
                switch (action) {
                    case ISBActionInspect: return [ZBInstagramStore inspectLog:log account:ctx.account];
                    case ISBActionEnable:  return [ZBInstagramStore setEnabled:YES style:style account:ctx.account log:log];
                    case ISBActionDisable: return [ZBInstagramStore setEnabled:NO style:0 account:ctx.account log:log];
                    case ISBActionRestore: return [ZBInstagramStore restoreLog:log account:ctx.account];
                }
                return [ZBInstagramStore inspectLog:log account:ctx.account];
            }];
    }
}

@end

#undef ISB_REGISTER_STD
