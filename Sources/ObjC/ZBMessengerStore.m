//
//  ZBMessengerStore.m
//  玻璃大王 —— Messenger 液态玻璃（com.facebook.Messenger 共享配置）
//
//  写入与覆盖模型移植自 GlassAssistant 2.1.0（ssdsl0126，GPL-3.0-or-later，基于 WCDuoGlass）
//  的 Sources/MessengerGlassStore.swift 与 Sources/MessengerOverrides.swift：
//    * 自动定位 group.com.facebook.Messenger 共享 AppGroup 容器；
//    * 仅合并 mobileconfig/mc_overrides.json 中组 102680:mios_liquid_glass 的参数 176（floating_tab_bar_interactions）；
//    * 首次基线备份、操作历史、写前并发校验与写后回读回滚。
//

#import "ZBStores.h"
#import "ZBBackend.h"
#import <sys/stat.h>
#import <sys/xattr.h>
#import <unistd.h>

static NSString *const kMsgGroup = @"group.com.facebook.Messenger";
static NSString *const kMsgRelative = @"mobileconfig";
static NSString *const kMsgOverrideRel = @"mobileconfig/mc_overrides.json";
static NSString *const kMsgAppGroupParent = @"/private/var/mobile/Containers/Shared/AppGroup";
static NSString *const kMsgGroupKey = @"102680:mios_liquid_glass";
static NSString *const kMsgParamName = @"floating_tab_bar_interactions";
static const NSInteger kMsgParamID = 176;

static NSError *MsgError(NSString *message) {
    return [NSError errorWithDomain:@"MessengerGlass" code:1
                           userInfo:@{NSLocalizedDescriptionKey: message ?: @"Messenger 操作失败"}];
}

static BOOL MsgSetError(NSError **error, NSString *message) {
    if (error) *error = MsgError(message);
    return NO;
}

static NSString *MsgTrim(NSString *text) {
    return [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static NSArray<NSString *> *MsgSplitMax(NSString *text, NSString *sep, NSUInteger maxSplits) {
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    NSString *rest = text;
    NSUInteger count = 0;
    while (count < maxSplits) {
        NSRange r = [rest rangeOfString:sep];
        if (r.location == NSNotFound) break;
        [out addObject:[rest substringToIndex:r.location]];
        rest = [rest substringFromIndex:r.location + r.length];
        count++;
    }
    [out addObject:rest];
    return out;
}

#pragma mark - 覆盖模型

@interface ZBMessengerOverrides : NSObject
@property (nonatomic, strong, nullable) NSData *data;
@property (nonatomic, strong) NSDictionary *object;
@property (nonatomic, copy, nullable) NSString *groupKey;
@property (nonatomic, copy) NSArray<NSString *> *lines;
@property (nonatomic, strong) NSDictionary<NSNumber *, NSNumber *> *positions;
@property (nonatomic, strong) NSDictionary<NSNumber *, NSNumber *> *values;
@property (nonatomic) BOOL enabled;
@property (nonatomic, copy) NSString *status;
- (nullable instancetype)initWithData:(nullable NSData *)data error:(NSError **)error;
- (nullable NSData *)setting:(BOOL)enabled error:(NSError **)error;
- (nullable NSData *)restoring:(ZBMessengerOverrides *)original error:(NSError **)error;
@end

@implementation ZBMessengerOverrides

static NSNumber *MsgParameterOfLine(NSString *line) {
    if (![line isKindOfClass:NSString.class]) return nil;
    NSRange r = [line rangeOfString:@":"];
    NSString *head = MsgTrim(r.location == NSNotFound ? line : [line substringToIndex:r.location]);
    if (!head.length) return nil;
    for (NSUInteger i = 0; i < head.length; i++) {
        unichar c = [head characterAtIndex:i];
        if (i == 0 && c == '-') continue;
        if (c < '0' || c > '9') return nil;
    }
    long long v = head.longLongValue;
    if (v < INT_MIN || v > INT_MAX) return nil;
    return @((int)v);
}

- (instancetype)initWithData:(NSData *)data error:(NSError **)error {
    if (!(self = [super init])) return nil;
    NSDictionary *decoded = @{};
    if (data) {
        if (!data.length || data.length > 16 * 1024 * 1024) {
            MsgSetError(error, @"Messenger 本地覆盖文件结构不兼容，未修改。");
            return nil;
        }
        id value = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
        if (![value isKindOfClass:NSDictionary.class]) {
            MsgSetError(error, @"Messenger 本地覆盖文件结构不兼容，未修改。");
            return nil;
        }
        decoded = value;
    }
    NSMutableArray<NSString *> *keys = [NSMutableArray array];
    for (id key in decoded) {
        if (![key isKindOfClass:NSString.class]) continue;
        NSString *ks = key;
        if ([ks isEqualToString:@"102680"] || [ks hasPrefix:@"102680:"]) [keys addObject:ks];
    }
    if (keys.count > 1) {
        MsgSetError(error, @"Messenger 本地覆盖包含重复底栏实验组，未修改。");
        return nil;
    }
    NSString *foundKey = keys.firstObject;
    NSArray<NSString *> *entries = @[];
    if (foundKey) {
        id list = decoded[foundKey];
        if (![list isKindOfClass:NSArray.class]) {
            MsgSetError(error, @"Messenger 底栏覆盖参数列表不兼容。");
            return nil;
        }
        for (id item in (NSArray *)list) {
            if (![item isKindOfClass:NSString.class]) {
                MsgSetError(error, @"Messenger 底栏覆盖参数列表不兼容。");
                return nil;
            }
        }
        entries = list;
    }
    NSMutableDictionary<NSNumber *, NSNumber *> *positions = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSNumber *, NSNumber *> *values = [NSMutableDictionary dictionary];
    for (NSUInteger idx = 0; idx < entries.count; idx++) {
        NSString *line = entries[idx];
        NSNumber *pid = MsgParameterOfLine(line);
        if (!pid || pid.integerValue != kMsgParamID) continue;
        if (positions[pid]) {
            MsgSetError(error, @"Messenger 本地覆盖包含重复参数 176，未修改。");
            return nil;
        }
        NSArray<NSString *> *parts = MsgSplitMax(line, @":", 2);
        if (parts.count != 3 || ![MsgTrim(parts[1]) isEqualToString:kMsgParamName]) {
            MsgSetError(error, @"Messenger 底栏参数 176 格式异常，未修改。");
            return nil;
        }
        NSString *val = MsgTrim(parts[2]);
        if (![@[@"true", @"false", @"0", @"1"] containsObject:val]) {
            MsgSetError(error, @"Messenger 底栏参数 176 覆盖值未知，未修改。");
            return nil;
        }
        positions[pid] = @(idx);
        values[pid] = @([val isEqualToString:@"true"] || [val isEqualToString:@"1"]);
    }
    _data = data;
    _object = decoded;
    _groupKey = foundKey;
    _lines = entries;
    _positions = positions;
    _values = values;
    _enabled = [values[@(kMsgParamID)] boolValue];
    if (_enabled) _status = @"已设置浮动底栏交互覆盖";
    else if (!values.count) _status = @"未设置本地覆盖，跟随 Messenger 灰度";
    else _status = @"已设置关闭覆盖";
    return self;
}

- (NSData *)setting:(BOOL)enabled error:(NSError **)error {
    if (_values[@(kMsgParamID)] && [_values[@(kMsgParamID)] boolValue] == enabled && _data) return _data;
    NSMutableDictionary *result = [_object mutableCopy];
    NSMutableArray<NSString *> *entries = [_lines mutableCopy];
    NSString *line = [NSString stringWithFormat:@"%ld: %@: %@", (long)kMsgParamID, kMsgParamName, enabled ? @"true" : @"false"];
    NSNumber *pos = _positions[@(kMsgParamID)];
    if (pos) entries[pos.unsignedIntegerValue] = line;
    else [entries addObject:line];
    result[_groupKey ?: kMsgGroupKey] = entries;
    return [NSJSONSerialization dataWithJSONObject:result
                                           options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys
                                             error:error];
}

- (NSData *)restoring:(ZBMessengerOverrides *)original error:(NSError **)error {
    NSMutableDictionary *result = [_object mutableCopy];
    NSMutableArray<NSString *> *entries = [NSMutableArray array];
    NSSet<NSNumber *> *dropIdx = [NSSet setWithArray:_positions.allValues];
    for (NSUInteger i = 0; i < _lines.count; i++) {
        if (![dropIdx containsObject:@(i)]) [entries addObject:_lines[i]];
    }
    NSNumber *origPos = original.positions[@(kMsgParamID)];
    if (origPos) {
        NSUInteger idx = MIN(origPos.unsignedIntegerValue, entries.count);
        [entries insertObject:original.lines[origPos.unsignedIntegerValue] atIndex:idx];
    }
    NSString *key = _groupKey ?: (original.groupKey ?: kMsgGroupKey);
    if (!entries.count && !original.groupKey) [result removeObjectForKey:key];
    else result[key] = entries;
    if ([result isEqualToDictionary:original.object]) return original.data;
    if (!result.count && !original.data) return nil;
    if ([result isEqualToDictionary:_object]) return _data;
    return [NSJSONSerialization dataWithJSONObject:result
                                           options:NSJSONWritingPrettyPrinted | NSJSONWritingSortedKeys
                                             error:error];
}

@end

#pragma mark - Store

@implementation ZBMessengerStore

+ (nullable NSString *)safePathUnder:(NSString *)root relative:(NSString *)relative
                           directory:(BOOL)directory allowMissing:(BOOL)allowMissing
                               error:(NSError **)error {
    NSArray<NSString *> *parts = [relative componentsSeparatedByString:@"/"];
    if ([parts containsObject:@".."] || [parts containsObject:@"."] || [parts containsObject:@""]) {
        MsgSetError(error, @"Messenger 文件路径无效。");
        return nil;
    }
    NSString *cursor = root;
    for (NSUInteger i = 0; i <= parts.count; i++) {
        if (i > 0) cursor = [cursor stringByAppendingPathComponent:parts[i - 1]];
        struct stat info;
        if (lstat(cursor.fileSystemRepresentation, &info) != 0) {
            if (allowMissing && i == parts.count && errno == ENOENT) return cursor;
            if (error) *error = MsgError([NSString stringWithFormat:@"无法读取 Messenger 路径 %@（错误 %d）。", cursor.lastPathComponent, errno]);
            return nil;
        }
        mode_t expected = (i == parts.count && !directory) ? S_IFREG : S_IFDIR;
        if ((info.st_mode & S_IFMT) != expected) {
            MsgSetError(error, @"Messenger 路径含符号链接或文件类型异常。");
            return nil;
        }
    }
    return cursor;
}

+ (nullable NSData *)readOptionalUnder:(NSString *)root relative:(NSString *)relative existedOut:(BOOL *)existedOut error:(NSError **)error {
    NSString *path = [self safePathUnder:root relative:relative directory:NO allowMissing:YES error:error];
    if (!path) return nil;
    struct stat st;
    if (lstat(path.fileSystemRepresentation, &st) != 0 && errno == ENOENT) {
        if (existedOut) *existedOut = NO;
        return nil;
    }
    if (existedOut) *existedOut = YES;
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC);
    if (fd < 0) {
        if (error) *error = MsgError([NSString stringWithFormat:@"无法打开 Messenger 文件 %@（错误 %d）。", path.lastPathComponent, errno]);
        return nil;
    }
    NSMutableData *data = [NSMutableData data];
    uint8_t buf[65536];
    BOOL failed = NO;
    for (;;) {
        ssize_t n = read(fd, buf, sizeof(buf));
        if (n < 0) { if (errno == EINTR) continue; failed = YES; break; }
        if (n == 0) break;
        if (data.length + (NSUInteger)n > 16 * 1024 * 1024) { failed = YES; break; }
        [data appendBytes:buf length:(NSUInteger)n];
    }
    close(fd);
    if (failed || !data.length) {
        MsgSetError(error, @"Messenger 配置文件为空、过大或读取失败。");
        return nil;
    }
    return data;
}

+ (BOOL)validateIdentity:(NSString *)root error:(NSError **)error {
    char buf[512] = {0};
    ssize_t cnt = getxattr(root.fileSystemRepresentation, "com.apple.containermanager.identifier", buf, sizeof(buf) - 1, 0, 0);
    if (cnt > 0) {
        NSString *ident = [[NSString alloc] initWithBytes:buf length:(NSUInteger)cnt encoding:NSUTF8StringEncoding];
        ident = [ident stringByTrimmingCharactersInSet:[NSCharacterSet characterSetWithCharactersInString:@"\0"]];
        if (ident.length) {
            if ([ident isEqualToString:kMsgGroup]) return YES;
            MsgSetError(error, @"共享目录标识属于其他应用，未修改。");
            return NO;
        }
    }
    BOOL existed = NO;
    NSData *meta = [self readOptionalUnder:root relative:@".com.apple.mobile_container_manager.metadata.plist" existedOut:&existed error:nil];
    if (meta.length) {
        id plist = [NSPropertyListSerialization propertyListWithData:meta options:0 format:NULL error:nil];
        if ([plist isKindOfClass:NSDictionary.class] && [plist[@"MCMMetadataIdentifier"] isEqualToString:kMsgGroup]) {
            return YES;
        }
        MsgSetError(error, @"共享目录元数据与 Messenger 不匹配。");
        return NO;
    }
    MsgSetError(error, @"无法确认 Messenger 共享容器标识。");
    return NO;
}

+ (nullable NSString *)discoverContainerWithLog:(NSMutableString *)log error:(NSError **)error {
    if ([ZBBackend.shared grantAccess:kMsgAppGroupParent] < 0) {
        MsgSetError(error, @"无法访问 AppGroup 共享目录，请检查沙盒连接设置。");
        return nil;
    }
    NSArray<NSString *> *names = [[NSFileManager defaultManager] contentsOfDirectoryAtPath:kMsgAppGroupParent error:error];
    if (!names) return nil;
    NSMutableArray<NSString *> *matches = [NSMutableArray array];
    for (NSString *name in [names sortedArrayUsingSelector:@selector(compare:)]) {
        if (![[NSUUID alloc] initWithUUIDString:name]) continue;
        NSString *root = [kMsgAppGroupParent stringByAppendingPathComponent:name];
        struct stat st;
        if (lstat([root stringByAppendingPathComponent:kMsgRelative].fileSystemRepresentation, &st) != 0 && errno == ENOENT) continue;
        if (![self safePathUnder:root relative:kMsgRelative directory:YES allowMissing:NO error:nil]) continue;
        if ([self validateIdentity:root error:nil]) [matches addObject:root];
    }
    [log appendFormat:@"扫描共享容器 %lu 项，命中 Messenger %lu 项\n", (unsigned long)names.count, (unsigned long)matches.count];
    if (matches.count == 1) return matches.firstObject;
    if (matches.count > 1) {
        MsgSetError(error, @"发现多个 Messenger 共享目录，已停止修改。");
        return nil;
    }
    MsgSetError(error, @"未找到 Messenger 共享目录，请先安装并登录 Messenger 打开首页后重试。");
    return nil;
}

+ (NSString *)baselinePathForRoot:(NSString *)root {
    return [[ZBBackupDir(@"Messenger") stringByAppendingPathComponent:@"OriginalOverrides"]
            stringByAppendingPathComponent:[root.lastPathComponent stringByAppendingString:@".plist"]];
}

+ (nullable ZBMessengerOverrides *)baselineForRoot:(NSString *)root error:(NSError **)error {
    NSString *path = [self baselinePathForRoot:root];
    if (!ZBFileExists(path)) { MsgSetError(error, @"当前还没有 Messenger 原始覆盖备份。"); return nil; }
    NSData *d = [NSData dataWithContentsOfFile:path];
    id obj = d ? [NSPropertyListSerialization propertyListWithData:d options:0 format:NULL error:error] : nil;
    if (![obj isKindOfClass:NSDictionary.class] ||
        [obj[@"format"] integerValue] != 1 ||
        ![obj[@"container"] isEqualToString:root.lastPathComponent] ||
        ![obj[@"existed"] isKindOfClass:NSNumber.class]) {
        MsgSetError(error, @"Messenger 本地覆盖备份格式异常。");
        return nil;
    }
    BOOL existed = [obj[@"existed"] boolValue];
    NSData *data = [obj[@"data"] isKindOfClass:NSData.class] ? obj[@"data"] : nil;
    if (existed != (data != nil)) {
        MsgSetError(error, @"Messenger 本地覆盖备份不完整。");
        return nil;
    }
    return [[ZBMessengerOverrides alloc] initWithData:data error:error];
}

+ (BOOL)savePlist:(NSDictionary *)dict toPath:(NSString *)path error:(NSError **)error {
    if (![[NSFileManager defaultManager] createDirectoryAtPath:path.stringByDeletingLastPathComponent
                                   withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    NSData *d = [NSPropertyListSerialization dataWithPropertyList:dict format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    return d && [d writeToFile:path options:NSDataWritingAtomic error:error];
}

+ (BOOL)writeOverride:(nullable NSData *)data target:(NSString *)target attributes:(NSDictionary *)attrs error:(NSError **)error {
    if (data) {
        if (![data writeToFile:target options:NSDataWritingAtomic error:error]) return NO;
        NSMutableDictionary *keep = [NSMutableDictionary dictionary];
        if (attrs[NSFilePosixPermissions]) keep[NSFilePosixPermissions] = attrs[NSFilePosixPermissions];
        if (attrs[NSFileProtectionKey]) keep[NSFileProtectionKey] = attrs[NSFileProtectionKey];
        if (keep.count && ![[NSFileManager defaultManager] setAttributes:keep ofItemAtPath:target error:error]) return NO;
        return YES;
    }
    if (ZBFileExists(target)) {
        return [[NSFileManager defaultManager] removeItemAtPath:target error:error];
    }
    return YES;
}

+ (ZBResult *)inspectWithLog:(NSMutableString *)log {
    [log appendString:@"正在检查 Messenger 共享配置（只读）…\n"];
    NSError *err = nil;
    NSString *root = [self discoverContainerWithLog:log error:&err];
    if (!root) return ZBRes(NO, err.localizedDescription, log, nil);
    [log appendFormat:@"共享容器：%@\n", root];
    BOOL existed = NO;
    NSData *raw = [self readOptionalUnder:root relative:kMsgOverrideRel existedOut:&existed error:&err];
    if (existed && !raw) return ZBRes(NO, err.localizedDescription, log, nil);
    ZBMessengerOverrides *ov = [[ZBMessengerOverrides alloc] initWithData:raw error:&err];
    if (!ov) return ZBRes(NO, err.localizedDescription, log, nil);
    BOOL canRestore = ZBFileExists([self baselinePathForRoot:root]);
    [log appendFormat:@"状态：%@；覆盖文件：%@；可还原：%d\n", ov.status, existed ? @"存在" : @"不存在", canRestore];
    return ZBRes(YES, ov.enabled ? @"Messenger 浮动底栏液态玻璃已开启" : ov.status, log, @{
        @"enabled": @(ov.enabled),
        @"container": root,
        @"status": ov.status,
        @"canRestore": @(canRestore)
    });
}

+ (ZBResult *)changeEnabled:(BOOL)enabled restore:(BOOL)restore log:(NSMutableString *)log {
    [log appendFormat:@"正在%@ Messenger 浮动底栏覆盖…\n", restore ? @"恢复" : (enabled ? @"开启" : @"关闭")];
    NSError *err = nil;
    NSString *root = [self discoverContainerWithLog:log error:&err];
    if (!root) return ZBRes(NO, err.localizedDescription, log, nil);
    [log appendFormat:@"共享容器：%@\n", root];

    BOOL existed = NO;
    NSData *raw = [self readOptionalUnder:root relative:kMsgOverrideRel existedOut:&existed error:&err];
    if (existed && !raw) return ZBRes(NO, err.localizedDescription, log, nil);
    ZBMessengerOverrides *ov = [[ZBMessengerOverrides alloc] initWithData:raw error:&err];
    if (!ov) return ZBRes(NO, err.localizedDescription, log, nil);

    NSData *replacement = nil;
    if (restore) {
        ZBMessengerOverrides *base = [self baselineForRoot:root error:&err];
        if (!base) return ZBRes(NO, err.localizedDescription, log, @{@"enabled": @(ov.enabled)});
        replacement = [ov restoring:base error:&err];
        if (err) return ZBRes(NO, err.localizedDescription, log, @{@"enabled": @(ov.enabled)});
    } else {
        replacement = [ov setting:enabled error:&err];
        if (!replacement) return ZBRes(NO, err.localizedDescription, log, @{@"enabled": @(ov.enabled)});
    }

    BOOL same = (replacement == ov.data) || (replacement && ov.data && [replacement isEqualToData:ov.data]);
    if (same) {
        return ZBRes(YES, @"Messenger 本地覆盖已是目标状态，无需重复写入。", log, @{@"enabled": @(ov.enabled), @"container": root});
    }

    NSString *basePath = [self baselinePathForRoot:root];
    BOOL hasBaseline = ZBFileExists(basePath);
    if (hasBaseline && ![self baselineForRoot:root error:&err]) {
        return ZBRes(NO, err.localizedDescription, log, @{@"enabled": @(ov.enabled)});
    }

    NSString *history = [[ZBBackupDir(@"Messenger") stringByAppendingPathComponent:@"History"] stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    [[NSFileManager defaultManager] createDirectoryAtPath:history withIntermediateDirectories:YES attributes:nil error:nil];
    if (ov.data) [ov.data writeToFile:[history stringByAppendingPathComponent:@"mc_overrides.json"] atomically:YES];
    [self savePlist:@{@"container": root, @"overrideExisted": @(ov.data != nil)}
             toPath:[history stringByAppendingPathComponent:@"operation.plist"] error:nil];

    // 写前并发核对
    BOOL reExisted = NO;
    NSData *reRaw = [self readOptionalUnder:root relative:kMsgOverrideRel existedOut:&reExisted error:&err];
    BOOL unchanged = (reRaw == ov.data) || (reRaw && ov.data && [reRaw isEqualToData:ov.data]);
    if (!unchanged) {
        return ZBRes(NO, @"Messenger 配置刚刚发生变化，请完全退出 Messenger 后重试。", log, @{@"enabled": @(ov.enabled)});
    }

    if (!hasBaseline) {
        NSMutableDictionary *rec = [@{@"format": @1, @"container": root.lastPathComponent, @"existed": @(ov.data != nil)} mutableCopy];
        if (ov.data) rec[@"data"] = ov.data;
        if (![self savePlist:rec toPath:basePath error:&err]) {
            return ZBRes(NO, @"无法保存 Messenger 基线备份，未修改目标文件。", log, @{@"enabled": @(ov.enabled)});
        }
    }

    NSString *target = [self safePathUnder:root relative:kMsgOverrideRel directory:NO allowMissing:YES error:&err];
    if (!target) return ZBRes(NO, err.localizedDescription, log, nil);
    NSDictionary *attrs = ov.data ? ([[NSFileManager defaultManager] attributesOfItemAtPath:target error:nil] ?: @{}) : @{};

    BOOL writeOK = [self writeOverride:replacement target:target attributes:attrs error:&err];
    BOOL verifyOK = NO;
    if (writeOK) {
        BOOL vEx = NO;
        NSData *vData = [self readOptionalUnder:root relative:kMsgOverrideRel existedOut:&vEx error:&err];
        verifyOK = (vData == replacement) || (vData && replacement && [vData isEqualToData:replacement]);
        if (!verifyOK && !err) err = MsgError(@"Messenger 写后回读不一致。");
    }
    if (!writeOK || !verifyOK) {
        NSString *cause = err.localizedDescription ?: @"写入失败";
        [self writeOverride:ov.data target:target attributes:attrs error:nil];
        return ZBRes(NO, [NSString stringWithFormat:@"Messenger 操作未完成，已尝试回滚并保留备份：%@", cause], log, @{@"enabled": @(ov.enabled)});
    }

    NSString *msg = restore
        ? @"已恢复首次操作前的 Messenger 底栏覆盖，请重新打开 Messenger。"
        : (enabled ? @"已开启 Messenger 浮动底栏液态玻璃覆盖，请重新打开 Messenger。"
                   : @"已关闭 Messenger 浮动底栏覆盖，请重新打开 Messenger。");
    [log appendFormat:@"%@\n", msg];
    ZBResult *check = [self inspectWithLog:log];
    return check.ok ? ZBRes(YES, msg, log, check.info) : ZBRes(YES, msg, log, @{@"enabled": @(enabled && !restore)});
}

+ (ZBResult *)setEnabled:(BOOL)enabled log:(NSMutableString *)log {
    return [self changeEnabled:enabled restore:NO log:log];
}

+ (ZBResult *)restoreLog:(NSMutableString *)log {
    return [self changeEnabled:NO restore:YES log:log];
}

@end
