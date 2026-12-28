//
//  ZBXStore.m
//  玻璃大王 —— X（Twitter）液态玻璃多账号 7 项灰度与官方高光引擎
//
//  写入与多账号恢复模型移植自 GlassAssistant 2.1.0（ssdsl0126，GPL-3.0-or-later，基于 WCDuoGlass）
//  的 Sources/XGlassStore.m 与 XFeatureArchive.m，接入玻璃大王统一沙盒后端 ZBBackend。
//

#import "ZBStores.h"
#import "ZBBackend.h"
#import "XFeatureArchive.h"
#import <CommonCrypto/CommonDigest.h>
#import <sys/stat.h>

static NSString *const kXBundle = @"com.atebits.Tweetie2";
static NSString *const kXArchiveDirRel = @"Documents/com.twitter.TFSFeatureSwitches.config";
static NSString *const kXArchivePrefix = @"app.featureswitches.4.";
static NSString *const kXPrefsRel = @"Library/Preferences/com.atebits.Tweetie2.plist";
static NSString *const kXGateKey = @"T1LiquidGlassRedesignPersistedGate";
static NSString *const kXHighlightsPrefKey = @"LiquidGlassTabBarHighlightsEnabled";

static BOOL XPrefBool(id value) {
    return value && CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

static NSString *XIdentityRoot(NSString *root) {
    if (![root isKindOfClass:NSString.class]) return nil;
    return [root hasPrefix:@"/private/var/"] ? [root substringFromIndex:8] : root;
}

static BOOL XAccountValid(NSString *account) {
    if (!account.length || account.length > 160 || [account isEqualToString:@"."] || [account isEqualToString:@".."]) return NO;
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_.-"];
    return [account rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound;
}

static BOOL XSafePath(NSString *root, NSString *path) {
    if (![path hasPrefix:[root stringByAppendingString:@"/"]]) return NO;
    NSString *cursor = root;
    struct stat st;
    if (lstat(root.fileSystemRepresentation, &st) != 0 || !S_ISDIR(st.st_mode)) return NO;
    for (NSString *part in [[path substringFromIndex:root.length + 1] pathComponents]) {
        cursor = [cursor stringByAppendingPathComponent:part];
        if (lstat(cursor.fileSystemRepresentation, &st) != 0 || S_ISLNK(st.st_mode)) return NO;
    }
    return YES;
}

static NSData *XReadSafe(NSString *root, NSString *path, NSError **error) {
    struct stat st;
    if (!XSafePath(root, path) || lstat(path.fileSystemRepresentation, &st) != 0 ||
        !S_ISREG(st.st_mode) || st.st_size < 0 || st.st_size > 16 * 1024 * 1024) return nil;
    return [NSData dataWithContentsOfFile:path options:0 error:error];
}

static NSString *XBaselinePathForAccount(NSString *root, NSString *account) {
    NSString *canonical = XIdentityRoot(root) ?: root;
    NSData *data = [[canonical stringByAppendingFormat:@"/%@", account] dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA256_DIGEST_LENGTH * 2];
    for (NSUInteger i = 0; i < sizeof(hash); i++) [hex appendFormat:@"%02x", hash[i]];
    return [[ZBBackupDir(@"X") stringByAppendingPathComponent:@"OriginalSettings"]
            stringByAppendingPathComponent:[hex stringByAppendingString:@".plist"]];
}

static BOOL XSaveRecordPlist(NSDictionary *record, NSString *path, NSError **error) {
    if (![[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent
                                   withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:record
                                                              format:NSPropertyListBinaryFormat_v1_0
                                                             options:0 error:error];
    return data && [data writeToFile:path options:NSDataWritingAtomic error:error] &&
           [[NSData dataWithContentsOfFile:path] isEqualToData:data];
}

static BOOL XWritePreserving(NSData *data, NSString *path, NSError **error) {
    NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:error];
    if (!attrs || ![data writeToFile:path options:NSDataWritingAtomic error:error]) return NO;
    NSMutableDictionary *keep = [NSMutableDictionary dictionary];
    if (attrs[NSFilePosixPermissions]) keep[NSFilePosixPermissions] = attrs[NSFilePosixPermissions];
    if (attrs[NSFileProtectionKey]) keep[NSFileProtectionKey] = attrs[NSFileProtectionKey];
    if (![[NSFileManager defaultManager] setAttributes:keep ofItemAtPath:path error:error]) return NO;
    return [[NSData dataWithContentsOfFile:path] isEqualToData:data];
}

@implementation ZBXStore

+ (nullable NSString *)discoverContainerWithLog:(NSMutableString *)log {
    NSString *container = [ZBBackend.shared containerForBundle:kXBundle log:log];
    if (!container.length) return nil;
    if ([ZBBackend.shared grantAccess:container] < 0) return nil;
    return container;
}

+ (NSDictionary *)inspectContainer:(NSString *)root selectedAccount:(nullable NSString *)requested log:(NSMutableString *)log {
    NSError *err = nil;
    NSString *prefsPath = [root stringByAppendingPathComponent:kXPrefsRel];
    NSData *prefsData = XReadSafe(root, prefsPath, &err);
    NSDictionary *prefs = prefsData ? [NSPropertyListSerialization propertyListWithData:prefsData options:0 format:NULL error:&err] : nil;
    if (![prefs isKindOfClass:NSDictionary.class]) {
        return @{@"ok": @NO, @"message": @"X 偏好文件无法读取，请先登录并打开 X 一次"};
    }
    NSString *cfgDir = [root stringByAppendingPathComponent:kXArchiveDirRel];
    if (!XSafePath(root, cfgDir)) {
        return @{@"ok": @NO, @"message": @"未找到 X 账号灰度目录，请先登录 X 并进入首页"};
    }
    NSArray<NSString *> *files = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:cfgDir error:&err];
    NSString *activeID = [prefs[@"currentAccountID"] isKindOfClass:NSString.class] ? prefs[@"currentAccountID"] : @"";
    NSString *version = [prefs[@"previousApplicationVersion"] isKindOfClass:NSString.class] ? prefs[@"previousApplicationVersion"] : @"未知";
    BOOL localHighlights = XPrefBool(prefs[kXHighlightsPrefKey]) && [prefs[kXHighlightsPrefKey] boolValue];
    BOOL gateOn = [prefs[kXGateKey] boolValue];

    NSMutableArray<NSDictionary *> *accounts = [NSMutableArray array];
    for (NSString *name in [files sortedArrayUsingSelector:@selector(compare:)]) {
        if (![name hasPrefix:kXArchivePrefix]) continue;
        NSString *acct = [name substringFromIndex:kXArchivePrefix.length];
        if (!XAccountValid(acct)) continue;
        NSString *p = [cfgDir stringByAppendingPathComponent:name];
        NSError *parseErr = nil;
        NSData *data = XReadSafe(root, p, &parseErr);
        NSDictionary *state = data ? [XFeatureArchive stateFromData:data error:&parseErr] : nil;
        if (state && ![state[@"account"] isEqualToString:acct]) continue;
        BOOL isActive = [activeID isEqualToString:acct];
        BOOL enabled = [state[@"enabled"] boolValue];
        BOOL configReady = [state[@"configurationReady"] boolValue];
        BOOL hlReady = [state[@"highlightsOverridesReady"] boolValue];
        BOOL extReady = [state[@"extensionsOverridesReady"] boolValue];
        BOOL localReady = !isActive || (XPrefBool(prefs[kXHighlightsPrefKey]) && gateOn);
        BOOL canRestore = [[NSFileManager defaultManager] fileExistsAtPath:XBaselinePathForAccount(root, acct)];
        NSDictionary *featureMap = [state[@"features"] isKindOfClass:NSDictionary.class] ? state[@"features"] : @{};
        NSUInteger activeCount = 0;
        for (NSNumber *v in featureMap.allValues) {
            if ([v boolValue]) activeCount++;
        }
        NSString *stateText = !state ? @"暂不可读" : (enabled ? (configReady ? @"已开启（7项完整）" : [NSString stringWithFormat:@"已开启（%lu/7项）", (unsigned long)activeCount]) : (activeCount > 0 ? [NSString stringWithFormat:@"已选 %lu/7 项", (unsigned long)activeCount] : @"未开启"));
        if (isActive) stateText = [stateText stringByAppendingString:@" · 当前登录"];
        [accounts addObject:@{
            @"id": acct,
            @"active": @(isActive),
            @"readable": @(state != nil),
            @"enabled": @(enabled),
            @"configurationReady": @(configReady),
            @"highlightsReady": @(hlReady),
            @"extensionsReady": @(extReady),
            @"localSettingsReady": @(localReady),
            @"canRestore": @(canRestore),
            @"features": featureMap,
            @"stateText": stateText,
            @"error": state ? @"" : (parseErr.localizedDescription ?: @"归档无法解析")
        }];
        [log appendFormat:@"账号 %@%@：enabled=%d configReady=%d highlights=%d ext=%d backup=%d\n",
         acct, isActive ? @"(当前)" : @"", enabled, configReady, hlReady, extReady, canRestore];
        if (accounts.count >= 200) break;
    }

    NSString *selected = nil;
    if (requested.length) {
        for (NSDictionary *a in accounts) {
            if ([a[@"id"] isEqualToString:requested]) { selected = requested; break; }
        }
    }
    if (!selected && activeID.length) {
        for (NSDictionary *a in accounts) {
            if ([a[@"id"] isEqualToString:activeID]) { selected = activeID; break; }
        }
    }
    if (!selected && accounts.count) selected = accounts.firstObject[@"id"];

    NSDictionary *selObj = nil;
    for (NSDictionary *a in accounts) {
        if ([a[@"id"] isEqualToString:selected]) { selObj = a; break; }
    }
    return @{
        @"ok": @YES,
        @"container": root,
        @"version": version,
        @"activeAccount": activeID,
        @"selectedAccount": selected ?: @"",
        @"accounts": accounts,
        @"enabled": selObj[@"enabled"] ?: @NO,
        @"configurationReady": selObj[@"configurationReady"] ?: @NO,
        @"highlightsReady": selObj[@"highlightsReady"] ?: @NO,
        @"localSettingsReady": selObj[@"localSettingsReady"] ?: @NO,
        @"highlightsPreference": @(localHighlights),
        @"isSelectedActive": selObj[@"active"] ?: @NO,
        @"features": selObj[@"features"] ?: @{},
        @"canRestore": selObj[@"canRestore"] ?: @NO
    };
}

+ (ZBResult *)inspectLog:(NSMutableString *)log account:(nullable NSString *)account {
    [log appendString:@"正在检查 X 配置（7 项液态玻璃灰度与多账号）…\n"];
    NSString *root = [self discoverContainerWithLog:log];
    if (!root.length) return ZBRes(NO, @"未找到 X 容器或无法访问，请先打开一次 X 并检查沙盒连接。", log, nil);
    [log appendFormat:@"容器：%@\n", root];
    NSDictionary *res = [self inspectContainer:root selectedAccount:account log:log];
    if (![res[@"ok"] boolValue]) return ZBRes(NO, res[@"message"] ?: @"X 检查失败", log, nil);
    NSArray *accounts = res[@"accounts"];
    if (!accounts.count) return ZBRes(NO, @"尚未发现已登录的 X 账号灰度文件，请先登录 X 并进入首页。", log, res);
    BOOL enabled = [res[@"enabled"] boolValue];
    BOOL cfgReady = [res[@"configurationReady"] boolValue];
    NSString *sel = res[@"selectedAccount"] ?: @"";
    NSString *msg = enabled
        ? [NSString stringWithFormat:@"账号 %@ 液态玻璃已开启（%@）", sel, cfgReady ? @"7 项灰度与高光入口已完整" : @"可重新开启补齐 7 项灰度"]
        : [NSString stringWithFormat:@"账号 %@ 液态玻璃未开启（共发现 %lu 个账号，X %@）", sel, (unsigned long)accounts.count, res[@"version"]];
    return ZBRes(YES, msg, log, res);
}

+ (ZBResult *)changeEnabled:(BOOL)enabled restore:(BOOL)restore account:(nullable NSString *)account log:(NSMutableString *)log {
    [log appendFormat:@"正在%@ X 液态玻璃…\n", restore ? @"恢复" : (enabled ? @"开启" : @"关闭")];
    NSString *root = [self discoverContainerWithLog:log];
    if (!root.length) return ZBRes(NO, @"未找到 X 容器或无法访问，请先检查沙盒连接。", log, nil);
    NSDictionary *snap = [self inspectContainer:root selectedAccount:account log:log];
    if (![snap[@"ok"] boolValue]) return ZBRes(NO, snap[@"message"] ?: @"X 状态读取失败", log, nil);
    NSString *targetAccount = snap[@"selectedAccount"];
    if (!targetAccount.length || !XAccountValid(targetAccount)) {
        return ZBRes(NO, @"未找到可操作的 X 账号，请先登录 X 并进入首页。", log, snap);
    }
    [log appendFormat:@"目标账号：%@\n", targetAccount];

    NSError *err = nil;
    NSString *archivePath = [[root stringByAppendingPathComponent:kXArchiveDirRel]
                             stringByAppendingPathComponent:[kXArchivePrefix stringByAppendingString:targetAccount]];
    NSString *prefPath = [root stringByAppendingPathComponent:kXPrefsRel];
    NSData *archive = XReadSafe(root, archivePath, &err);
    NSData *prefData = XReadSafe(root, prefPath, &err);
    NSDictionary *state = archive ? [XFeatureArchive stateFromData:archive error:&err] : nil;
    NSPropertyListFormat fmt = NSPropertyListBinaryFormat_v1_0;
    NSMutableDictionary *prefs = prefData ? [NSPropertyListSerialization propertyListWithData:prefData
                                                                                      options:NSPropertyListMutableContainers
                                                                                       format:&fmt error:&err] : nil;
    if (!state || ![state[@"account"] isEqualToString:targetAccount] || ![prefs isKindOfClass:NSDictionary.class]) {
        return ZBRes(NO, err.localizedDescription ?: @"X 账号配置与偏好读取失败", log, snap);
    }

    BOOL isActive = [prefs[@"currentAccountID"] isEqualToString:targetAccount];
    if (isActive && prefs[kXHighlightsPrefKey] && !XPrefBool(prefs[kXHighlightsPrefKey])) {
        return ZBRes(NO, @"X 本地高光设置不是布尔类型，已停止修改。", log, snap);
    }

    NSString *baselinePath = XBaselinePathForAccount(root, targetAccount);
    NSMutableDictionary *original = [[NSDictionary dictionaryWithContentsOfFile:baselinePath] mutableCopy];
    if (!original && [[NSFileManager defaultManager] fileExistsAtPath:baselinePath]) {
        return ZBRes(NO, @"X 原始设置备份无法读取，已停止修改。", log, snap);
    }
    if (restore && !original) {
        return ZBRes(NO, [NSString stringWithFormat:@"账号 %@ 还没有原始设置备份。", targetAccount], log, snap);
    }

    BOOL baselineChanged = (original == nil);
    if (!original) {
        original = [@{
            @"account": targetAccount,
            @"container": root,
            @"archive": archive,
            @"gateExisted": @(prefs[kXGateKey] != nil),
            @"gateValue": prefs[kXGateKey] ?: @NO
        } mutableCopy];
    }
    if (![original[@"account"] isEqualToString:targetAccount] ||
        ![XIdentityRoot(original[@"container"]) isEqualToString:XIdentityRoot(root)] ||
        ![original[@"archive"] isKindOfClass:NSData.class]) {
        return ZBRes(NO, @"X 原始设置备份与当前账号/容器不匹配。", log, snap);
    }
    if (!original[@"highlightsArchive"]) { original[@"highlightsArchive"] = archive; baselineChanged = YES; }
    if (!original[@"extensionsArchive"]) { original[@"extensionsArchive"] = archive; baselineChanged = YES; }
    for (NSString *k in @[@"archive", @"highlightsArchive", @"extensionsArchive"]) {
        if (![original[k] isKindOfClass:NSData.class]) return ZBRes(NO, @"X 原始设置备份损坏。", log, snap);
        NSDictionary *bs = [XFeatureArchive stateFromData:original[k] error:&err];
        if (!bs || ![bs[@"account"] isEqualToString:targetAccount]) {
            return ZBRes(NO, @"X 原始设置归档与账号不匹配。", log, snap);
        }
    }
    BOOL firstActiveOp = ![original[@"highlightsPreferenceCaptured"] boolValue];
    if (isActive && firstActiveOp) {
        original[@"highlightsPreferenceCaptured"] = @YES;
        original[@"highlightsPreferenceExisted"] = @(prefs[kXHighlightsPrefKey] != nil);
        original[@"highlightsPreferenceValue"] = prefs[kXHighlightsPrefKey] ?: @NO;
        baselineChanged = YES;
    }
    if (baselineChanged && !XSaveRecordPlist(original, baselinePath, &err)) {
        return ZBRes(NO, @"无法保存 X 原始设置基线，已停止修改。", log, snap);
    }

    NSData *newArchive = nil;
    if (restore || !enabled) {
        newArchive = [XFeatureArchive restoreData:archive
                                         original:original[@"archive"]
                               highlightsOriginal:original[@"highlightsArchive"]
                               extensionsOriginal:original[@"extensionsArchive"]
                                            error:&err];
    } else {
        newArchive = archive;
    }
    if (!restore && newArchive) {
        newArchive = [XFeatureArchive patchData:newArchive enabled:enabled error:&err];
    }
    if (!newArchive) {
        return ZBRes(NO, err.localizedDescription ?: @"X 灰度改写校验失败。", log, snap);
    }

    if (isActive) {
        if (restore) {
            if ([original[@"gateExisted"] boolValue]) prefs[kXGateKey] = original[@"gateValue"];
            else [prefs removeObjectForKey:kXGateKey];
        } else {
            prefs[kXGateKey] = @(enabled);
        }
        if (restore || !enabled) {
            if ([original[@"highlightsPreferenceExisted"] boolValue]) prefs[kXHighlightsPrefKey] = original[@"highlightsPreferenceValue"];
            else [prefs removeObjectForKey:kXHighlightsPrefKey];
        } else if (firstActiveOp || ![state[@"enabled"] boolValue] || !prefs[kXHighlightsPrefKey]) {
            // 默认只开放官方高光入口，实际高光保持关闭；用户自行开启后保留选择。
            prefs[kXHighlightsPrefKey] = @NO;
        }
    }

    NSData *newPrefs = isActive ? [NSPropertyListSerialization dataWithPropertyList:prefs format:fmt options:0 error:&err] : prefData;
    if (!newPrefs) return ZBRes(NO, @"X 启动偏好无法编码。", log, snap);
    if ([prefs isEqual:[NSPropertyListSerialization propertyListWithData:prefData options:0 format:NULL error:NULL]]) newPrefs = prefData;

    BOOL archiveChanged = ![newArchive isEqualToData:archive];
    BOOL prefsChanged = ![newPrefs isEqualToData:prefData];
    NSString *txDir = [[ZBBackupDir(@"X") stringByAppendingPathComponent:@"History"] stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    if (!XSaveRecordPlist(@{@"account": targetAccount, @"container": root, @"archive": archive, @"preferences": prefData},
                          [txDir stringByAppendingPathComponent:@"OriginalFiles.plist"], &err)) {
        return ZBRes(NO, @"X 操作历史备份失败。", log, snap);
    }

    if (![XReadSafe(root, archivePath, NULL) isEqualToData:archive] ||
        ![XReadSafe(root, prefPath, NULL) isEqualToData:prefData]) {
        return ZBRes(NO, @"X 正在更新文件，请从后台完全退出 X 后重试。", log, snap);
    }

    if (archiveChanged && !XWritePreserving(newArchive, archivePath, &err)) {
        BOOL rb = XWritePreserving(archive, archivePath, NULL);
        return ZBRes(NO, rb ? @"X 灰度写入失败，已还原原文件。" : @"X 灰度写入失败，请从备份目录恢复。", log, snap);
    }
    if (prefsChanged && !XWritePreserving(newPrefs, prefPath, &err)) {
        BOOL rb1 = XWritePreserving(archive, archivePath, NULL);
        BOOL rb2 = XWritePreserving(prefData, prefPath, NULL);
        return ZBRes(NO, (rb1 && rb2) ? @"X 偏好写入失败，两个文件已回滚。" : @"X 偏好写入失败，请从备份目录恢复。", log, snap);
    }

    NSString *msg = restore
        ? [NSString stringWithFormat:@"已恢复账号 %@ 的 X 原始设置", targetAccount]
        : (enabled
           ? [NSString stringWithFormat:@"已为账号 %@ 开启 X 7 项液态玻璃灰度与官方高光入口", targetAccount]
           : [NSString stringWithFormat:@"已关闭账号 %@ 的 X 液态玻璃", targetAccount]);
    msg = [msg stringByAppendingString:isActive ? @"，请重新打开 X。" : @"；请在 X 中切换至该账号并重新启动。"];
    [log appendFormat:@"%@\n", msg];
    NSDictionary *after = [self inspectContainer:root selectedAccount:targetAccount log:log];
    return ZBRes(YES, msg, log, [after[@"ok"] boolValue] ? after : @{@"enabled": @(enabled && !restore), @"selectedAccount": targetAccount});
}

+ (ZBResult *)setEnabled:(BOOL)enabled account:(nullable NSString *)account log:(NSMutableString *)log {
    return [self changeEnabled:enabled restore:NO account:account log:log];
}

+ (ZBResult *)applyFeatures:(NSDictionary<NSString *, NSNumber *> *)features
             highlightsPref:(nullable NSNumber *)highlightsPref
                    account:(nullable NSString *)account
                        log:(NSMutableString *)log {
    [log appendString:@"正在按自定义选项写入 X 液态玻璃灰度…\n"];
    NSString *root = [self discoverContainerWithLog:log];
    if (!root.length) return ZBRes(NO, @"未找到 X 容器或无法访问，请先打开一次 X 并检查沙盒连接。", log, nil);
    NSDictionary *snap = [self inspectContainer:root selectedAccount:account log:log];
    if (![snap[@"ok"] boolValue]) return ZBRes(NO, snap[@"message"] ?: @"X 状态读取失败", log, nil);
    NSString *targetAccount = snap[@"selectedAccount"];
    if (!targetAccount.length || !XAccountValid(targetAccount)) {
        return ZBRes(NO, @"未找到可操作的 X 账号，请先登录 X 并进入首页。", log, snap);
    }
    [log appendFormat:@"目标账号：%@\n", targetAccount];

    NSError *err = nil;
    NSString *archivePath = [[root stringByAppendingPathComponent:kXArchiveDirRel]
                             stringByAppendingPathComponent:[kXArchivePrefix stringByAppendingString:targetAccount]];
    NSString *prefPath = [root stringByAppendingPathComponent:kXPrefsRel];
    NSData *archive = XReadSafe(root, archivePath, &err);
    NSData *prefData = XReadSafe(root, prefPath, &err);
    NSDictionary *state = archive ? [XFeatureArchive stateFromData:archive error:&err] : nil;
    NSPropertyListFormat fmt = NSPropertyListBinaryFormat_v1_0;
    NSMutableDictionary *prefs = prefData ? [NSPropertyListSerialization propertyListWithData:prefData
                                                                                      options:NSPropertyListMutableContainers
                                                                                       format:&fmt error:&err] : nil;
    if (!state || ![state[@"account"] isEqualToString:targetAccount] || ![prefs isKindOfClass:NSDictionary.class]) {
        return ZBRes(NO, err.localizedDescription ?: @"X 账号配置与偏好读取失败", log, snap);
    }

    BOOL isActive = [prefs[@"currentAccountID"] isEqualToString:targetAccount];
    if (isActive && prefs[kXHighlightsPrefKey] && !XPrefBool(prefs[kXHighlightsPrefKey])) {
        return ZBRes(NO, @"X 本地高光设置不是布尔类型，已停止修改。", log, snap);
    }

    // 首次修改前保存原始基线（与一键开关共用同一基线文件，保证还原完全无损）。
    NSString *baselinePath = XBaselinePathForAccount(root, targetAccount);
    NSMutableDictionary *original = [[NSDictionary dictionaryWithContentsOfFile:baselinePath] mutableCopy];
    if (!original && [[NSFileManager defaultManager] fileExistsAtPath:baselinePath]) {
        return ZBRes(NO, @"X 原始设置备份无法读取，已停止修改。", log, snap);
    }
    BOOL baselineChanged = (original == nil);
    if (!original) {
        original = [@{
            @"account": targetAccount,
            @"container": root,
            @"archive": archive,
            @"gateExisted": @(prefs[kXGateKey] != nil),
            @"gateValue": prefs[kXGateKey] ?: @NO
        } mutableCopy];
    }
    if (![original[@"account"] isEqualToString:targetAccount] ||
        ![XIdentityRoot(original[@"container"]) isEqualToString:XIdentityRoot(root)] ||
        ![original[@"archive"] isKindOfClass:NSData.class]) {
        return ZBRes(NO, @"X 原始设置备份与当前账号/容器不匹配。", log, snap);
    }
    if (!original[@"highlightsArchive"]) { original[@"highlightsArchive"] = archive; baselineChanged = YES; }
    if (!original[@"extensionsArchive"]) { original[@"extensionsArchive"] = archive; baselineChanged = YES; }
    BOOL firstActiveOp = ![original[@"highlightsPreferenceCaptured"] boolValue];
    if (isActive && firstActiveOp) {
        original[@"highlightsPreferenceCaptured"] = @YES;
        original[@"highlightsPreferenceExisted"] = @(prefs[kXHighlightsPrefKey] != nil);
        original[@"highlightsPreferenceValue"] = prefs[kXHighlightsPrefKey] ?: @NO;
        baselineChanged = YES;
    }
    if (baselineChanged && !XSaveRecordPlist(original, baselinePath, &err)) {
        return ZBRes(NO, @"无法保存 X 原始设置基线，已停止修改。", log, snap);
    }

    NSData *newArchive = features.count ? [XFeatureArchive patchData:archive features:features error:&err] : archive;
    if (!newArchive) {
        return ZBRes(NO, err.localizedDescription ?: @"X 灰度项改写校验失败。", log, snap);
    }

    if (isActive) {
        if (features[XGlassMainKey] != nil) {
            prefs[kXGateKey] = @([features[XGlassMainKey] boolValue]);
        }
        if (highlightsPref != nil) {
            prefs[kXHighlightsPrefKey] = @([highlightsPref boolValue]);
        }
    }

    NSData *newPrefs = isActive ? [NSPropertyListSerialization dataWithPropertyList:prefs format:fmt options:0 error:&err] : prefData;
    if (!newPrefs) return ZBRes(NO, @"X 启动偏好无法编码。", log, snap);
    if ([prefs isEqual:[NSPropertyListSerialization propertyListWithData:prefData options:0 format:NULL error:NULL]]) newPrefs = prefData;

    BOOL archiveChanged = ![newArchive isEqualToData:archive];
    BOOL prefsChanged = ![newPrefs isEqualToData:prefData];
    NSString *txDir = [[ZBBackupDir(@"X") stringByAppendingPathComponent:@"History"] stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    if (!XSaveRecordPlist(@{@"account": targetAccount, @"container": root, @"archive": archive, @"preferences": prefData},
                          [txDir stringByAppendingPathComponent:@"OriginalFiles.plist"], &err)) {
        return ZBRes(NO, @"X 操作历史备份失败。", log, snap);
    }

    if (![XReadSafe(root, archivePath, NULL) isEqualToData:archive] ||
        ![XReadSafe(root, prefPath, NULL) isEqualToData:prefData]) {
        return ZBRes(NO, @"X 正在更新文件，请从后台完全退出 X 后重试。", log, snap);
    }

    if (archiveChanged && !XWritePreserving(newArchive, archivePath, &err)) {
        BOOL rb = XWritePreserving(archive, archivePath, NULL);
        return ZBRes(NO, rb ? @"X 灰度写入失败，已还原原文件。" : @"X 灰度写入失败，请从备份目录恢复。", log, snap);
    }
    if (prefsChanged && !XWritePreserving(newPrefs, prefPath, &err)) {
        BOOL rb1 = XWritePreserving(archive, archivePath, NULL);
        BOOL rb2 = XWritePreserving(prefData, prefPath, NULL);
        return ZBRes(NO, (rb1 && rb2) ? @"X 偏好写入失败，两个文件已回滚。" : @"X 偏好写入失败，请从备份目录恢复。", log, snap);
    }

    NSDictionary *after = [self inspectContainer:root selectedAccount:targetAccount log:log];
    NSDictionary *fm = [after[@"features"] isKindOfClass:NSDictionary.class] ? after[@"features"] : @{};
    NSUInteger onCount = 0;
    for (NSNumber *v in fm.allValues) if ([v boolValue]) onCount++;
    NSString *msg = [NSString stringWithFormat:@"已更新账号 %@ 的 X 灰度配置（当前已选 %lu/7 项），请重新打开 X。", targetAccount, (unsigned long)onCount];
    [log appendFormat:@"%@\n", msg];
    return ZBRes(YES, msg, log, [after[@"ok"] boolValue] ? after : snap);
}

+ (ZBResult *)restoreLog:(NSMutableString *)log account:(nullable NSString *)account {
    return [self changeEnabled:NO restore:YES account:account log:log];
}

@end
