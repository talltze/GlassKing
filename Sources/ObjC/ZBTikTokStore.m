//
//  ZBTikTokStore.m
//  玻璃大王 —— TikTok 液态玻璃双包名引擎（国际版 com.zhiliaoapp.musically / 亚太版 com.ss.iphone.ugc.Ame）
//
//  写入与防还原触发器模型移植自 GlassAssistant 2.0.0 / 2.1.0（ssdsl0126，GPL-3.0-or-later，基于 WCDuoGlass）
//  的 Sources/TikTokGlassStore.swift，结合 GlassForSlabs v2.2 与双包名事务兼容优化：
//    * 参数化独立支持国际版（TikTokGlobal）与亚太版（TikTokAme），备份完全隔离；
//    * 同一个 SQLite 事务内同步 groupData、persistDataKey 与 settings 三条记录；
//    * 同步 Documents/infra-filestorage/ab_chunk/regular 下的 chunk 与 __metadata（兼容零登记索引）；
//    * 归档支持 bplist00 与 ttzip 01 + Zstandard 双封装，仅改两个玻璃布尔键；
//    * 事务内自动临时解除/恢复防还原触发器（彻底修复 changes=0 / not an error），并提供独立防还原开关。
//

#import "ZBStores.h"
#import "ZBBackend.h"
#import "TikTokCodec.h"
#import <sqlite3.h>
#import <sys/stat.h>
#import <unistd.h>

static NSString *const kTTDefaultBundle = @"com.zhiliaoapp.musically";
static NSString *const kTTDBRel = @"Library/AWEStorage/UnifyStorage.sqlite";
static NSString *const kTTGroupKey = @"com.aweme.TTKLibraCommonManager.groupData";
static NSString *const kTTStartupKey = @"com.aweme.abtestManager.persistDataKey";
static NSString *const kTTChunkName = @"com.aweme.TTKLibraCommonManager.groupData.chunk";
static NSString *const kTTCacheRel = @"Documents/infra-filestorage/ab_chunk/regular/";
static NSString *const kTTDefaultBackupName = @"TikTokGlobal";
static NSString *const kTTRowKeySettings = @"aweme.snssdk.com.v1.settings";
#define TT_SQLITE_TRANSIENT ((sqlite3_destructor_type)-1)

typedef NS_ENUM(NSInteger, TTCacheMode) {
    TTCacheModeIndexed = 0,
    TTCacheModeCleared,
    TTCacheModeInconsistent
};

typedef NS_ENUM(NSInteger, TTOperation) {
    TTOperationSetEnabled = 0,
    TTOperationRestore
};

static NSError *TTError(NSString *message) {
    return [NSError errorWithDomain:@"TikTokGlass" code:1
                           userInfo:@{NSLocalizedDescriptionKey: message ?: @"TikTok 操作失败"}];
}

static BOOL TTSetError(NSError **error, NSString *message) {
    if (error) *error = TTError(message);
    return NO;
}

#pragma mark - 记录

@interface TTRecord : NSObject
@property (nonatomic) long long storageType;
@property (nonatomic, strong, nullable) NSData *data;
+ (instancetype)recordWithType:(long long)type data:(nullable NSData *)data;
@end

@implementation TTRecord
+ (instancetype)recordWithType:(long long)type data:(NSData *)data {
    TTRecord *r = [TTRecord new];
    r.storageType = type;
    r.data = data;
    return r;
}
- (BOOL)isEqual:(id)object {
    if (![object isKindOfClass:TTRecord.class]) return NO;
    TTRecord *o = (TTRecord *)object;
    if (_storageType != o.storageType) return NO;
    if (_data == o.data) return YES;
    return _data && [_data isEqualToData:o.data];
}
@end

#pragma mark - SQLite

@interface TTDatabase : NSObject {
    sqlite3 *_handle;
}
- (nullable instancetype)initWithPath:(NSString *)path write:(BOOL)write error:(NSError **)error;
- (BOOL)exec:(NSString *)sql error:(NSError **)error;
- (nullable TTRecord *)recordForKey:(NSString *)key allowsPlaceholder:(BOOL)allowsPlaceholder error:(NSError **)error;
- (nullable NSData *)readStartupWithError:(NSError **)error;
- (nullable NSData *)readSettingsWithError:(NSError **)error;
- (BOOL)updateData:(NSData *)data key:(NSString *)key error:(NSError **)error;
- (nullable NSArray<NSDictionary<NSString *, NSString *> *> *)triggersOnUnifyTableWithError:(NSError **)error;
- (nullable NSString *)unifyTableSchema;
- (BOOL)dropTriggerNamed:(NSString *)name error:(NSError **)error;
+ (BOOL)isIgnoreGuardTriggerSQL:(NSString *)sql name:(NSString *)name;
- (BOOL)backupToURL:(NSURL *)url error:(NSError **)error;
@end

@implementation TTDatabase

- (instancetype)initWithPath:(NSString *)path write:(BOOL)write error:(NSError **)error {
    if (!(self = [super init])) return nil;
    int status = sqlite3_open_v2(path.fileSystemRepresentation, &_handle,
                                 write ? SQLITE_OPEN_READWRITE : SQLITE_OPEN_READONLY, NULL);
    if (status != SQLITE_OK) {
        NSString *text = _handle ? [NSString stringWithUTF8String:sqlite3_errmsg(_handle)] : @"无法打开数据库";
        if (_handle) sqlite3_close(_handle);
        _handle = NULL;
        if (error) *error = TTError([@"TikTok 数据库操作失败：" stringByAppendingString:text ?: @"未知错误"]);
        return nil;
    }
    sqlite3_busy_timeout(_handle, 1500);
    return self;
}

- (void)dealloc {
    if (_handle) sqlite3_close(_handle);
}

- (NSError *)failureWithContext:(nullable NSString *)context rc:(int)rc {
    int errCode = _handle ? sqlite3_errcode(_handle) : rc;
    int extCode = _handle ? sqlite3_extended_errcode(_handle) : rc;
    const char *raw = _handle ? sqlite3_errmsg(_handle) : NULL;
    NSString *text = raw ? [NSString stringWithUTF8String:raw] : @"数据库已关闭";
    if (context.length) {
        return TTError([NSString stringWithFormat:@"TikTok 数据库操作失败（%@，rc=%d/err=%d/ext=%d）：%@",
                        context, rc, errCode, extCode, text ?: @"未知错误"]);
    }
    return TTError([NSString stringWithFormat:@"TikTok 数据库操作失败（rc=%d/ext=%d）：%@",
                    errCode, extCode, text ?: @"未知错误"]);
}

- (NSError *)failure {
    return [self failureWithContext:nil rc:_handle ? sqlite3_errcode(_handle) : -1];
}

- (BOOL)exec:(NSString *)sql error:(NSError **)error {
    int rc = sqlite3_exec(_handle, sql.UTF8String, NULL, NULL, NULL);
    if (rc != SQLITE_OK) {
        if (error) *error = [self failureWithContext:sql rc:rc];
        return NO;
    }
    return YES;
}

- (TTRecord *)recordForKey:(NSString *)key allowsPlaceholder:(BOOL)allowsPlaceholder error:(NSError **)error {
    sqlite3_stmt *stmt = NULL;
    NSString *sql = @"SELECT TYPE,DATA FROM UNIFYTABLE WHERE DOMAIN='com.aweme.AWEStorage.foundation' AND KEY=?";
    int rc = sqlite3_prepare_v2(_handle, sql.UTF8String, -1, &stmt, NULL);
    if (rc != SQLITE_OK) {
        if (error) *error = [self failureWithContext:[NSString stringWithFormat:@"select prepare %@", key] rc:rc];
        return nil;
    }
    rc = sqlite3_bind_text(stmt, 1, key.UTF8String, -1, TT_SQLITE_TRANSIENT);
    if (rc != SQLITE_OK) {
        NSError *e = [self failureWithContext:[NSString stringWithFormat:@"select bind %@", key] rc:rc];
        sqlite3_finalize(stmt);
        if (error) *error = e;
        return nil;
    }
    int status = sqlite3_step(stmt);
    if (status == SQLITE_DONE) {
        sqlite3_finalize(stmt);
        if (error) {
            *error = TTError([NSString stringWithFormat:@"TikTok 配置记录不存在（%@），请先启动 TikTok 一次并完全退出。", key]);
        }
        return nil;
    }
    if (status != SQLITE_ROW) {
        NSError *e = [self failureWithContext:[NSString stringWithFormat:@"select step %@", key] rc:status];
        sqlite3_finalize(stmt);
        if (error) *error = e;
        return nil;
    }
    if (sqlite3_column_type(stmt, 0) != SQLITE_INTEGER) {
        sqlite3_finalize(stmt);
        if (error) *error = TTError([NSString stringWithFormat:@"TikTok 配置记录 TYPE 类型异常（%@），未修改。", key]);
        return nil;
    }
    long long storageType = sqlite3_column_int64(stmt, 0);
    int columnType = sqlite3_column_type(stmt, 1);
    NSData *data = nil;
    if (allowsPlaceholder && storageType == 0 && columnType == SQLITE_NULL) {
        // TikTok 可将 Libra 缓存迁移到 chunk，留下 TYPE=0、DATA=NULL 的占位记录。
        data = nil;
    } else if (columnType != SQLITE_BLOB) {
        sqlite3_finalize(stmt);
        if (error) {
            *error = TTError([NSString stringWithFormat:@"TikTok 配置记录 DATA 类型异常（%@，TYPE=%lld，SQLite 类型=%d），未修改。",
                              key, storageType, columnType]);
        }
        return nil;
    } else {
        int count = sqlite3_column_bytes(stmt, 1);
        const void *bytes = sqlite3_column_blob(stmt, 1);
        if (count <= 0 || count > 64 * 1024 * 1024 || !bytes) {
            sqlite3_finalize(stmt);
            if (error) *error = TTError([NSString stringWithFormat:@"TikTok 配置记录为空或过大（%@），未修改。", key]);
            return nil;
        }
        data = [NSData dataWithBytes:bytes length:(NSUInteger)count];
    }
    int next = sqlite3_step(stmt);
    if (next == SQLITE_ROW) {
        sqlite3_finalize(stmt);
        if (error) *error = TTError([NSString stringWithFormat:@"TikTok 配置记录不唯一（%@），已停止操作。", key]);
        return nil;
    }
    if (next != SQLITE_DONE) {
        NSError *e = [self failureWithContext:[NSString stringWithFormat:@"select next %@", key] rc:next];
        sqlite3_finalize(stmt);
        if (error) *error = e;
        return nil;
    }
    sqlite3_finalize(stmt);
    return [TTRecord recordWithType:storageType data:data];
}

- (NSData *)readStartupWithError:(NSError **)error {
    TTRecord *record = [self recordForKey:kTTStartupKey allowsPlaceholder:NO error:error];
    if (!record) return nil;
    if (!record.data.length) {
        if (error) *error = TTError(@"TikTok 启动快照记录为空，未修改。");
        return nil;
    }
    return record.data;
}

- (NSData *)readSettingsWithError:(NSError **)error {
    TTRecord *record = [self recordForKey:kTTRowKeySettings allowsPlaceholder:NO error:error];
    if (!record) return nil;
    if (!record.data.length) {
        if (error) *error = TTError(@"TikTok 设置缓存记录为空，未修改。");
        return nil;
    }
    return record.data;
}

- (nullable NSArray<NSDictionary<NSString *, NSString *> *> *)triggersOnUnifyTableWithError:(NSError **)error {
    sqlite3_stmt *stmt = NULL;
    const char *sql = "SELECT name, COALESCE(sql, '') FROM sqlite_master WHERE type='trigger' AND UPPER(tbl_name)='UNIFYTABLE' ORDER BY name";
    int rc = sqlite3_prepare_v2(_handle, sql, -1, &stmt, NULL);
    if (rc != SQLITE_OK) {
        if (error) *error = [self failureWithContext:@"query triggers prepare" rc:rc];
        return nil;
    }
    NSMutableArray<NSDictionary<NSString *, NSString *> *> *list = [NSMutableArray array];
    for (;;) {
        int stepRc = sqlite3_step(stmt);
        if (stepRc == SQLITE_ROW) {
            const unsigned char *n = sqlite3_column_text(stmt, 0);
            const unsigned char *s = sqlite3_column_text(stmt, 1);
            NSString *name = n ? [NSString stringWithUTF8String:(const char *)n] : @"";
            NSString *def = s ? [NSString stringWithUTF8String:(const char *)s] : @"";
            if (name.length) [list addObject:@{@"name": name, @"sql": def}];
        } else if (stepRc == SQLITE_DONE) {
            break;
        } else {
            NSError *e = [self failureWithContext:@"query triggers step" rc:stepRc];
            sqlite3_finalize(stmt);
            if (error) *error = e;
            return nil;
        }
    }
    sqlite3_finalize(stmt);
    return list;
}

- (nullable NSString *)unifyTableSchema {
    sqlite3_stmt *stmt = NULL;
    const char *sql = "SELECT type || ':' || COALESCE(sql, '') FROM sqlite_master WHERE UPPER(name)='UNIFYTABLE' LIMIT 1";
    if (sqlite3_prepare_v2(_handle, sql, -1, &stmt, NULL) != SQLITE_OK) return nil;
    NSString *out = nil;
    if (sqlite3_step(stmt) == SQLITE_ROW) {
        const unsigned char *txt = sqlite3_column_text(stmt, 0);
        if (txt) out = [NSString stringWithUTF8String:(const char *)txt];
    }
    sqlite3_finalize(stmt);
    return out;
}

+ (BOOL)isIgnoreGuardTriggerSQL:(NSString *)sql name:(NSString *)name {
    if ([name hasPrefix:@"ga_tiktok_guard_"]) return YES;
    if (!sql.length) return NO;
    NSString *upper = sql.uppercaseString;
    BOOL isBeforeIgnore = ([upper rangeOfString:@"BEFORE"].location != NSNotFound &&
                           [upper rangeOfString:@"RAISE"].location != NSNotFound &&
                           [upper rangeOfString:@"IGNORE"].location != NSNotFound);
    if (!isBeforeIgnore) return NO;
    return ([sql rangeOfString:@"com.aweme.AWEStorage.foundation" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [sql rangeOfString:@"persistDataKey" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [sql rangeOfString:@"groupData" options:NSCaseInsensitiveSearch].location != NSNotFound ||
            [sql rangeOfString:@"aweme.snssdk.com.v1.settings" options:NSCaseInsensitiveSearch].location != NSNotFound);
}

- (BOOL)dropTriggerNamed:(NSString *)name error:(NSError **)error {
    if (!name.length) return YES;
    NSString *escaped = [name stringByReplacingOccurrencesOfString:@"\"" withString:@"\"\""];
    return [self exec:[NSString stringWithFormat:@"DROP TRIGGER IF EXISTS \"%@\"", escaped] error:error];
}

- (BOOL)updateData:(NSData *)data key:(NSString *)key error:(NSError **)error {
    sqlite3_stmt *stmt = NULL;
    NSString *sql = @"UPDATE UNIFYTABLE SET DATA=?1 WHERE DOMAIN='com.aweme.AWEStorage.foundation' AND KEY=?2";
    int rc = sqlite3_prepare_v2(_handle, sql.UTF8String, -1, &stmt, NULL);
    if (rc != SQLITE_OK) {
        if (error) *error = [self failureWithContext:[NSString stringWithFormat:@"update prepare %@", key] rc:rc];
        return NO;
    }
    rc = sqlite3_bind_blob(stmt, 1, data.bytes, (int)data.length, TT_SQLITE_TRANSIENT);
    if (rc != SQLITE_OK) {
        NSError *e = [self failureWithContext:[NSString stringWithFormat:@"update bind_blob %@ (%luB)", key, (unsigned long)data.length] rc:rc];
        sqlite3_finalize(stmt);
        if (error) *error = e;
        return NO;
    }
    rc = sqlite3_bind_text(stmt, 2, key.UTF8String, -1, TT_SQLITE_TRANSIENT);
    if (rc != SQLITE_OK) {
        NSError *e = [self failureWithContext:[NSString stringWithFormat:@"update bind_text %@", key] rc:rc];
        sqlite3_finalize(stmt);
        if (error) *error = e;
        return NO;
    }
    int stepRc = sqlite3_step(stmt);
    int changes = sqlite3_changes(_handle);
    if (stepRc != SQLITE_DONE) {
        NSError *e = [self failureWithContext:[NSString stringWithFormat:@"update step %@", key] rc:stepRc];
        sqlite3_finalize(stmt);
        if (error) *error = e;
        return NO;
    }
    sqlite3_finalize(stmt);
    if (changes != 1) {
        NSArray<NSDictionary<NSString *, NSString *> *> *triggers = [self triggersOnUnifyTableWithError:nil];
        NSMutableArray<NSString *> *names = [NSMutableArray array];
        for (NSDictionary<NSString *, NSString *> *t in triggers) {
            if (t[@"name"]) [names addObject:t[@"name"]];
        }
        NSString *trigText = names.count ? [NSString stringWithFormat:@"，触发器=[%@]", [names componentsJoinedByString:@","]] : @"，无触发器";
        if (error) {
            *error = TTError([NSString stringWithFormat:@"TikTok 数据库更新行数异常（%@，changes=%d%@）。", key, changes, trigText]);
        }
        return NO;
    }
    return YES;
}

- (BOOL)backupToURL:(NSURL *)url error:(NSError **)error {
    sqlite3 *destination = NULL;
    int rc = sqlite3_open_v2(url.path.fileSystemRepresentation, &destination,
                             SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, NULL);
    if (rc != SQLITE_OK) {
        if (destination) sqlite3_close(destination);
        if (error) *error = TTError(@"无法保存 TikTok 数据库备份。");
        return NO;
    }
    sqlite3_backup *backup = sqlite3_backup_init(destination, "main", _handle, "main");
    if (!backup) {
        sqlite3_close(destination);
        if (error) *error = TTError(@"无法初始化 TikTok 数据库备份。");
        return NO;
    }
    int step = sqlite3_backup_step(backup, -1);
    int finish = sqlite3_backup_finish(backup);
    sqlite3_close(destination);
    if (step != SQLITE_DONE || finish != SQLITE_OK) {
        if (error) *error = TTError(@"TikTok 数据库备份未完成，未修改文件。");
        return NO;
    }
    return YES;
}

@end

#pragma mark - Store

@implementation ZBTikTokStore

#pragma mark 路径安全

+ (nullable NSString *)normalizedContainer:(NSString *)container error:(NSError **)error {
    if (![container isKindOfClass:NSString.class] || !container.length) {
        TTSetError(error, @"TikTok 数据目录为空。");
        return nil;
    }
    if ([container rangeOfString:@"\0"].location != NSNotFound ||
        [[container componentsSeparatedByString:@"/"] containsObject:@".."]) {
        TTSetError(error, @"TikTok 路径含非法跳转。");
        return nil;
    }
    NSString *root = [container stringByStandardizingPath];
    if ([root hasPrefix:@"/private/var/"]) root = [root substringFromIndex:8];
    NSString *own = [[NSHomeDirectory() stringByStandardizingPath] copy];
    if ([own hasPrefix:@"/private/var/"]) own = [own substringFromIndex:8];
    if ([root isEqualToString:own]) {
        TTSetError(error, @"已拒绝玻璃助手自身目录。");
        return nil;
    }
    NSString *prefix = @"/var/mobile/Containers/Data/Application/";
    if (![root hasPrefix:prefix] ||
        ![NSUUID.alloc initWithUUIDString:[root substringFromIndex:prefix.length]]) {
        TTSetError(error, @"TikTok 数据目录不合法。");
        return nil;
    }
    return root;
}

/// 检查 root 下相对路径的每一级：目录为 S_IFDIR，末级（非 directory 时）为普通文件；拒绝符号链接。
+ (nullable NSString *)safePathUnderRoot:(NSString *)root relative:(NSString *)relative
                                directory:(BOOL)directory allowMissing:(BOOL)allowMissing
                                    error:(NSError **)error {
    NSArray<NSString *> *parts = [relative componentsSeparatedByString:@"/"];
    if ([parts containsObject:@".."] || [parts containsObject:@"."] || [parts containsObject:@""]) {
        TTSetError(error, @"TikTok 文件路径无效。");
        return nil;
    }
    NSString *cursor = root;
    NSInteger lastIndex = (NSInteger)parts.count;
    for (NSInteger index = 0; index <= lastIndex; index++) {
        NSString *part = index == 0 ? @"" : parts[(NSUInteger)(index - 1)];
        if (part.length) cursor = [cursor stringByAppendingPathComponent:part];
        struct stat info;
        if (lstat(cursor.fileSystemRepresentation, &info) != 0) {
            if (allowMissing && index == lastIndex && errno == ENOENT) return cursor;
            if (error) *error = TTError([NSString stringWithFormat:@"TikTok 文件不存在或路径含符号链接：%@", cursor]);
            return nil;
        }
        mode_t expected = (index == lastIndex && !directory) ? S_IFREG : S_IFDIR;
        if ((info.st_mode & S_IFMT) != expected) {
            if (error) *error = TTError([NSString stringWithFormat:@"TikTok 文件不存在或路径含符号链接：%@", cursor]);
            return nil;
        }
    }
    return cursor;
}

+ (BOOL)checkAbsoluteTarget:(NSString *)target root:(NSString *)root error:(NSError **)error {
    if (![target hasPrefix:[root stringByAppendingString:@"/"]]) {
        TTSetError(error, @"TikTok 文件路径越界。");
        return NO;
    }
    NSString *relative = [target substringFromIndex:root.length + 1];
    return [self safePathUnderRoot:root relative:relative directory:NO allowMissing:NO error:error] != nil;
}

+ (nullable NSData *)readFile:(NSString *)path maxSize:(NSUInteger)maxSize error:(NSError **)error {
    int fd = open(path.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_CLOEXEC);
    if (fd < 0) {
        if (error) *error = TTError([@"无法读取 TikTok 文件：" stringByAppendingString:path.lastPathComponent]);
        return nil;
    }
    NSMutableData *data = [NSMutableData data];
    uint8_t buffer[65536];
    BOOL failed = NO;
    for (;;) {
        ssize_t n = read(fd, buffer, sizeof(buffer));
        if (n < 0) {
            if (errno == EINTR) continue;
            failed = YES;
            break;
        }
        if (n == 0) break;
        if (data.length + (NSUInteger)n > maxSize) { failed = YES; break; }
        [data appendBytes:buffer length:(NSUInteger)n];
    }
    close(fd);
    if (failed || data.length == 0 || data.length > maxSize) {
        if (error) *error = TTError(@"TikTok 文件为空、过大或读取失败。");
        return nil;
    }
    return data;
}

+ (BOOL)writeData:(NSData *)data toPath:(NSString *)path attributes:(NSDictionary *)attributes error:(NSError **)error {
    if (![data writeToFile:path options:NSDataWritingAtomic error:error]) return NO;
    NSMutableDictionary *keep = [NSMutableDictionary dictionary];
    id perms = attributes[NSFilePosixPermissions];
    keep[NSFilePosixPermissions] = perms ?: @(0600);
    id protection = attributes[NSFileProtectionKey];
    if (protection) keep[NSFileProtectionKey] = protection;
    if (![[NSFileManager defaultManager] setAttributes:keep ofItemAtPath:path error:error]) return NO;
    return YES;
}

+ (BOOL)saveDataWithoutOverwriting:(NSData *)data toURL:(NSURL *)url error:(NSError **)error {
    if (![[NSFileManager defaultManager] createDirectoryAtURL:url.URLByDeletingLastPathComponent
                                  withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    if (![data writeToURL:url options:NSDataWritingWithoutOverwriting error:error]) return NO;
    NSData *readback = [NSData dataWithContentsOfURL:url];
    if (![readback isEqualToData:data]) return TTSetError(error, @"TikTok 备份回读失败。");
    return YES;
}

+ (BOOL)savePlist:(NSDictionary *)plist toURL:(NSURL *)url error:(NSError **)error {
    if (![[NSFileManager defaultManager] createDirectoryAtURL:url.URLByDeletingLastPathComponent
                                  withIntermediateDirectories:YES attributes:nil error:error]) return NO;
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:plist
                                                             format:NSPropertyListBinaryFormat_v1_0
                                                            options:0 error:error];
    if (!data) return NO;
    if (![data writeToURL:url options:NSDataWritingAtomic error:error]) return NO;
    NSData *readback = [NSData dataWithContentsOfURL:url];
    if (![readback isEqualToData:data]) return TTSetError(error, @"TikTok 备份回读失败。");
    return YES;
}

#pragma mark 容器 / 备份

+ (NSString *)resolvedBundle:(nullable NSString *)bundleID {
    return bundleID.length ? bundleID : kTTDefaultBundle;
}

+ (NSString *)resolvedBackupName:(nullable NSString *)backupName forBundle:(NSString *)bundleID {
    if (backupName.length) return backupName;
    return [bundleID isEqualToString:@"com.ss.iphone.ugc.Ame"] ? @"TikTokAme" : kTTDefaultBackupName;
}

+ (NSString *)editionLabelForBundle:(NSString *)bundleID {
    return [bundleID isEqualToString:@"com.ss.iphone.ugc.Ame"] ? @"TikTok 亚太版" : @"TikTok 国际版";
}

+ (nullable NSString *)discoverContainerForBundle:(NSString *)bundleID log:(NSMutableString *)log error:(NSError **)error {
    NSString *raw = [ZBBackend.shared containerForBundle:bundleID log:log];
    if (!raw.length) {
        TTSetError(error, [NSString stringWithFormat:@"未找到 %@（%@），请先安装并打开一次。",
                           [self editionLabelForBundle:bundleID], bundleID]);
        return nil;
    }
    return [self normalizedContainer:raw error:error];
}

+ (NSString *)backupDirectoryForRoot:(NSString *)root backupName:(NSString *)backupName {
    return [ZBBackupDir(backupName) stringByAppendingPathComponent:root.lastPathComponent];
}

+ (nullable NSDictionary *)baselineForRoot:(NSString *)root bundle:(NSString *)bundleID
                                backupName:(NSString *)backupName error:(NSError **)error {
    NSString *url = [[self backupDirectoryForRoot:root backupName:backupName] stringByAppendingPathComponent:@"OriginalSettings.plist"];
    if (!ZBFileExists(url)) return nil;
    NSData *data = [NSData dataWithContentsOfFile:url];
    id parsed = data ? [NSPropertyListSerialization propertyListWithData:data
                                                                 options:NSPropertyListImmutable
                                                                  format:NULL error:error] : nil;
    if (![parsed isKindOfClass:NSDictionary.class]) {
        TTSetError(error, @"TikTok 原始设置备份格式异常。");
        return nil;
    }
    NSDictionary *record = parsed;
    if (![record[@"container"] isEqual:root] || ![record[@"bundle"] isEqual:bundleID] ||
        ![record[@"chunk"] isKindOfClass:NSData.class]) {
        TTSetError(error, @"TikTok 备份与当前安装不匹配。");
        return nil;
    }
    if (record[@"blob"]) {
        if (![record[@"blob"] isKindOfClass:NSData.class] ||
            ![TikTokCodec blobState:record[@"blob"] error:error]) {
            TTSetError(error, @"TikTok 原始 Libra 归档备份格式异常。");
            return nil;
        }
    } else {
        if (![record[@"groupPlaceholder"] isKindOfClass:NSNumber.class] || ![record[@"groupPlaceholder"] boolValue] ||
            ![record[@"startupBlob"] isKindOfClass:NSData.class]) {
            TTSetError(error, @"TikTok 原始配置备份不完整。");
            return nil;
        }
    }
    if (![TikTokCodec chunkObject:record[@"chunk"] error:error]) {
        TTSetError(error, @"TikTok 辅助缓存备份格式异常。");
        return nil;
    }
    if (record[@"startupBlob"]) {
        if (![record[@"startupBlob"] isKindOfClass:NSData.class] ||
            ![TikTokCodec blobState:record[@"startupBlob"] error:error]) {
            TTSetError(error, @"TikTok 启动快照备份格式异常。");
            return nil;
        }
    }
    if (record[@"settingsBlob"]) {
        if (![record[@"settingsBlob"] isKindOfClass:NSData.class] ||
            ![TikTokCodec blobState:record[@"settingsBlob"] error:error]) {
            TTSetError(error, @"TikTok 设置缓存备份格式异常。");
            return nil;
        }
    }
    return record;
}

+ (BOOL)cacheModeForMetadata:(NSDictionary *)metadata chunkSize:(NSUInteger)chunkSize
                       modeOut:(TTCacheMode *)modeOut
                         error:(NSError **)error {
    id sizesObj = metadata[@"sizes"];
    id value = [sizesObj isKindOfClass:NSDictionary.class] ? sizesObj[kTTChunkName] : nil;
    if (![value isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) {
        TTSetError(error, @"TikTok 辅助缓存登记长度类型不受支持，未修改。");
        return NO;
    }
    NSNumber *number = value;
    double d = number.doubleValue;
    if (!isfinite(d) || d < 0 || d > 64.0 * 1024 * 1024 || d != (double)number.longLongValue) {
        TTSetError(error, @"TikTok 辅助缓存登记长度类型不受支持，未修改。");
        return NO;
    }
    if (number.longLongValue == (long long)chunkSize) {
        if (modeOut) *modeOut = TTCacheModeIndexed;
        return YES;
    }
    // SE2 已验证零索引与有效归档并存，辅助文件保持原样。
    id status = metadata[@"status"];
    id keys = metadata[@"keys"];
    if (number.longLongValue == 0 &&
        [status isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)status) != CFBooleanGetTypeID() &&
        [status doubleValue] == 0 &&
        [keys isKindOfClass:NSArray.class] && [(NSArray *)keys count] == 0) {
        if (modeOut) *modeOut = TTCacheModeCleared;
        return YES;
    }
    if (modeOut) *modeOut = TTCacheModeInconsistent;
    return YES;
}

#pragma mark 访问包装

+ (BOOL)checkTikTokFilesUnderRoot:(NSString *)root error:(NSError **)error {
    for (NSString *relative in @[kTTDBRel,
                                 [kTTCacheRel stringByAppendingString:kTTChunkName],
                                 [kTTCacheRel stringByAppendingString:@"__metadata"]]) {
        if (![self safePathUnderRoot:root relative:relative directory:NO allowMissing:NO error:error]) return NO;
    }
    for (NSString *suffix in @[@"-wal", @"-shm", @"-journal"]) {
        NSString *relative = [kTTDBRel stringByAppendingString:suffix];
        NSString *full = [root stringByAppendingPathComponent:relative];
        if (ZBFileExists(full)) {
            if (![self safePathUnderRoot:root relative:relative directory:NO allowMissing:NO error:error]) return NO;
        }
    }
    return YES;
}

+ (nullable id)accessContainer:(NSString *)container error:(NSError **)error
                         block:(id _Nullable (^)(NSString *root, NSError **error))block {
    NSString *root = [self normalizedContainer:container error:error];
    if (!root) return nil;
    int64_t token = [ZBBackend.shared grantAccess:root];
    if (token < 0) {
        TTSetError(error, @"无法访问 TikTok：请检查连接与签名设置");
        return nil;
    }
    if (![self checkTikTokFilesUnderRoot:root error:error]) return nil;
    return block(root, error);
}

#pragma mark 检查

+ (ZBResult *)inspectBundle:(NSString *)bundleID backupName:(nullable NSString *)backupName log:(NSMutableString *)log {
    NSString *bundle = [self resolvedBundle:bundleID];
    NSString *bkName = [self resolvedBackupName:backupName forBundle:bundle];
    NSString *label = [self editionLabelForBundle:bundle];
    [log appendFormat:@"正在检查 %@（%@）配置（只读，不写入任何文件）…\n", label, bundle];
    NSError *error = nil;
    NSString *container = [self discoverContainerForBundle:bundle log:log error:&error];
    if (!container) return ZBRes(NO, error.localizedDescription, log, nil);
    [log appendFormat:@"容器：%@\n", container];

    NSError *opError = nil;
    id result = [self accessContainer:container error:&opError block:^id _Nullable(NSString *root, NSError **err) {
        NSString *dbPath = [root stringByAppendingPathComponent:kTTDBRel];
        TTDatabase *db = [[TTDatabase alloc] initWithPath:dbPath write:NO error:err];
        if (!db) return nil;
        TTRecord *groupRecord = [db recordForKey:kTTGroupKey allowsPlaceholder:YES error:err];
        if (!groupRecord) return nil;
        NSData *startupBlob = [db readStartupWithError:err];
        if (!startupBlob) return nil;
        NSDictionary *startup = [TikTokCodec blobState:startupBlob error:err];
        if (!startup) return nil;
        NSData *settingsBlob = [db readSettingsWithError:err];
        if (!settingsBlob) return nil;
        NSDictionary *settings = [TikTokCodec blobState:settingsBlob error:err];
        if (!settings) return nil;
        NSDictionary *state = startup;
        if (groupRecord.data) {
            state = [TikTokCodec blobState:groupRecord.data error:err];
            if (!state) return nil;
        }
        NSString *chunkPath = [root stringByAppendingPathComponent:[kTTCacheRel stringByAppendingString:kTTChunkName]];
        NSString *metaPath = [root stringByAppendingPathComponent:[kTTCacheRel stringByAppendingString:@"__metadata"]];
        NSData *chunkData = [self readFile:chunkPath maxSize:64 * 1024 * 1024 error:err];
        if (!chunkData) return nil;
        NSDictionary *chunk = [TikTokCodec chunkObject:chunkData error:err];
        if (!chunk) return nil;
        NSData *metaData = [self readFile:metaPath maxSize:64 * 1024 * 1024 error:err];
        if (!metaData) return nil;
        NSDictionary *metadata = [TikTokCodec chunkObject:metaData error:err];
        if (!metadata) return nil;
        NSDictionary *auxiliary = [TikTokCodec configurationState:chunk error:err];
        if (!auxiliary) return nil;
        BOOL mainOn = [startup[@"main"] isKindOfClass:NSNumber.class] && [startup[@"main"] boolValue];
        BOOL nonOn = [startup[@"nonFullscreen"] isKindOfClass:NSNumber.class] && [startup[@"nonFullscreen"] boolValue];
        TTCacheMode mode = TTCacheModeInconsistent;
        if (![self cacheModeForMetadata:metadata chunkSize:chunkData.length
                                modeOut:&mode error:err]) return nil;
        BOOL matches = [startup[@"main"] boolValue] == [settings[@"main"] boolValue] &&
            [startup[@"nonFullscreen"] boolValue] == [settings[@"nonFullscreen"] boolValue] &&
            [startup[@"main"] boolValue] == [state[@"main"] boolValue] &&
            [startup[@"nonFullscreen"] boolValue] == [state[@"nonFullscreen"] boolValue] &&
            (mode == TTCacheModeCleared ||
             (mode == TTCacheModeIndexed &&
              [auxiliary[@"main"] boolValue] == [state[@"main"] boolValue] &&
              [auxiliary[@"nonFullscreen"] boolValue] == [state[@"nonFullscreen"] boolValue]));
        NSDictionary *saved = [self baselineForRoot:root bundle:bundle backupName:bkName error:err];
        if (err && *err) return nil;
        NSString *encoding = [startup[@"encoding"] isKindOfClass:NSString.class] ? startup[@"encoding"] : @"unknown";
        NSString *modeName = mode == TTCacheModeIndexed ? @"indexed" : (mode == TTCacheModeCleared ? @"cleared" : @"inconsistent");
        NSArray<NSDictionary<NSString *, NSString *> *> *triggers = [db triggersOnUnifyTableWithError:nil] ?: @[];
        NSUInteger guardCount = 0;
        for (NSDictionary<NSString *, NSString *> *t in triggers) {
            if ([TTDatabase isIgnoreGuardTriggerSQL:t[@"sql"] name:t[@"name"]]) guardCount++;
        }
        NSString *schema = [db unifyTableSchema] ?: @"unknown";
        [log appendFormat:@"启动快照：encoding=%@ main=%d nonFullscreen=%d；设置缓存：main=%d nonFullscreen=%d；辅助缓存：%@；groupData：%@\n",
         encoding, mainOn, nonOn, [settings[@"main"] boolValue], [settings[@"nonFullscreen"] boolValue], modeName, groupRecord.data ? @"完整归档" : @"空占位 TYPE=0/DATA=NULL"];
        [log appendFormat:@"UNIFYTABLE：%@；触发器：%lu 个（防还原：%lu）\n", schema, (unsigned long)triggers.count, (unsigned long)guardCount];
        for (NSDictionary<NSString *, NSString *> *t in triggers) {
            [log appendFormat:@"  trigger %@: %@\n", t[@"name"], t[@"sql"]];
        }
        return @{
            @"snapshot": @{
                @"container": root, @"encoding": encoding,
                @"main": @(mainOn), @"nonFullscreen": @(nonOn),
                @"enabled": @(mainOn && nonOn),
                @"cacheReady": @(matches), @"cacheMode": modeName,
                @"canRestore": @(saved != nil),
                @"antiReset": @(guardCount > 0),
                @"guardCount": @(guardCount),
                @"usesStartupSnapshotOnly": @(groupRecord.data == nil)
            }
        };
    }];
    if (!result) return ZBRes(NO, opError.localizedDescription ?: @"TikTok 检查失败", log, nil);
    NSDictionary *snap = result[@"snapshot"];
    BOOL enabled = [snap[@"enabled"] boolValue];
    BOOL cacheReady = [snap[@"cacheReady"] boolValue];
    BOOL antiReset = [snap[@"antiReset"] boolValue];
    NSString *cacheMode = snap[@"cacheMode"] ?: @"unknown";
    NSString *message = enabled
        ? [NSString stringWithFormat:@"%@ 液态玻璃已开启（%@，%@%@）%@", label, snap[@"encoding"],
           cacheReady ? @"缓存已同步" : @"缓存待同步",
           antiReset ? @"，防还原已开启" : @"",
           cacheReady ? @"" : @"，可重新开启同步底栏配置"]
        : [NSString stringWithFormat:@"%@ 液态玻璃未开启%@", label, antiReset ? @"（检测到防还原触发器）" : @""];
    if (!cacheReady && enabled && [cacheMode isEqualToString:@"inconsistent"]) {
        message = [message stringByAppendingString:@"；启动快照与辅助缓存不一致"];
    }
    return ZBRes(YES, message, log, @{
        @"enabled": @(enabled),
        @"container": snap[@"container"] ?: container,
        @"encoding": snap[@"encoding"] ?: @"unknown",
        @"cacheReady": @(cacheReady),
        @"cacheMode": cacheMode,
        @"canRestore": snap[@"canRestore"] ?: @NO,
        @"antiReset": @(antiReset),
        @"guardCount": snap[@"guardCount"] ?: @0
    });
}

+ (ZBResult *)inspectWithLog:(NSMutableString *)log {
    return [self inspectBundle:kTTDefaultBundle backupName:kTTDefaultBackupName log:log];
}

#pragma mark 写入 / 恢复 / 防还原

+ (NSArray<NSString *> *)expectedGuardTriggerSQLs {
    return @[
        @"CREATE TRIGGER ga_tiktok_guard_v1_insert BEFORE INSERT ON UNIFYTABLE WHEN NEW.DOMAIN='com.aweme.AWEStorage.foundation' AND NEW.KEY='com.aweme.abtestManager.persistDataKey' BEGIN SELECT RAISE(IGNORE); END",
        @"CREATE TRIGGER ga_tiktok_guard_v1_update BEFORE UPDATE ON UNIFYTABLE WHEN OLD.DOMAIN='com.aweme.AWEStorage.foundation' AND OLD.KEY='com.aweme.abtestManager.persistDataKey' BEGIN SELECT RAISE(IGNORE); END",
        @"CREATE TRIGGER ga_tiktok_guard_v1_delete BEFORE DELETE ON UNIFYTABLE WHEN OLD.DOMAIN='com.aweme.AWEStorage.foundation' AND OLD.KEY='com.aweme.abtestManager.persistDataKey' BEGIN SELECT RAISE(IGNORE); END"
    ];
}

+ (nullable NSString *)changeContainer:(NSString *)container bundle:(NSString *)bundleID backupName:(NSString *)backupName
                             operation:(TTOperation)operation enabled:(BOOL)enabledValue
                                   log:(NSMutableString *)log error:(NSError **)error {
    __block NSString *resultMessage = nil;
    NSError *opError = nil;
    id result = [self accessContainer:container error:&opError block:^id _Nullable(NSString *root, NSError **err) {
        [self checkTikTokFilesUnderRoot:root error:err];
        if (err && *err) return nil;
        TTDatabase *db = [[TTDatabase alloc] initWithPath:[root stringByAppendingPathComponent:kTTDBRel]
                                                    write:YES error:err];
        if (!db) return nil;
        NSArray<NSString *> *urls = @[
            [root stringByAppendingPathComponent:[kTTCacheRel stringByAppendingString:kTTChunkName]],
            [root stringByAppendingPathComponent:[kTTCacheRel stringByAppendingString:@"__metadata"]]
        ];
        NSMutableArray<NSData *> *originals = [NSMutableArray array];
        for (NSString *url in urls) {
            NSData *data = [self readFile:url maxSize:64 * 1024 * 1024 error:err];
            if (!data) return nil;
            [originals addObject:data];
        }
        TTRecord *groupRecord = [db recordForKey:kTTGroupKey allowsPlaceholder:YES error:err];
        if (!groupRecord) return nil;
        NSData *blob = groupRecord.data;
        NSData *startupBlob = [db readStartupWithError:err];
        if (!startupBlob) return nil;
        NSData *settingsBlob = [db readSettingsWithError:err];
        if (!settingsBlob) return nil;
        NSDictionary *chunk = [TikTokCodec chunkObject:originals[0] error:err];
        if (!chunk) return nil;
        NSDictionary *metadata = [TikTokCodec chunkObject:originals[1] error:err];
        if (!metadata) return nil;
        TTCacheMode mode = TTCacheModeInconsistent;
        if (![self cacheModeForMetadata:metadata chunkSize:originals[0].length
                                modeOut:&mode error:err]) return nil;
        if (mode == TTCacheModeInconsistent) {
            id sizes = metadata[@"sizes"];
            id registered = [sizes isKindOfClass:NSDictionary.class] ? sizes[kTTChunkName] : nil;
            id status = metadata[@"status"];
            id keys = metadata[@"keys"];
            NSUInteger keyCount = [keys isKindOfClass:NSArray.class] ? [(NSArray *)keys count] : 0;
            if (err) {
                *err = TTError([NSString stringWithFormat:@"TikTok 辅助缓存与元数据长度不匹配（登记 %@，实际 %lu，status=%@，keys=%lu），未修改。",
                                registered ?: @"未知", (unsigned long)originals[0].length,
                                status ?: @"无", (unsigned long)keyCount]);
            }
            return nil;
        }
        NSDictionary *saved = [self baselineForRoot:root bundle:bundleID backupName:backupName error:err];
        if (err && *err) return nil;
        BOOL restoring = operation == TTOperationRestore;
        if (restoring && !saved) {
            if (err) *err = TTError(@"当前 TikTok 安装还没有原始设置备份。");
            return nil;
        }
        NSMutableDictionary *savedMut = saved ? [saved mutableCopy] : nil;
        BOOL supplementBaseline = NO;
        if (savedMut && !savedMut[@"startupBlob"]) { savedMut[@"startupBlob"] = startupBlob; supplementBaseline = YES; }
        if (savedMut && !savedMut[@"settingsBlob"]) { savedMut[@"settingsBlob"] = settingsBlob; supplementBaseline = YES; }
        if (savedMut && !savedMut[@"blob"] && blob) { savedMut[@"blob"] = blob; supplementBaseline = YES; }
        if (mode == TTCacheModeIndexed && savedMut[@"auxiliaryManaged"] && ![savedMut[@"auxiliaryManaged"] boolValue]) {
            savedMut[@"chunk"] = originals[0];
            savedMut[@"metadata"] = originals[1];
            savedMut[@"auxiliaryManaged"] = @YES;
            supplementBaseline = YES;
        }
        NSData *oldBlob = restoring ? savedMut[@"blob"] : nil;
        NSData *oldStartup = restoring ? savedMut[@"startupBlob"] : nil;
        NSData *oldSettings = restoring ? savedMut[@"settingsBlob"] : nil;
        NSData *newSettings = [TikTokCodec patchBlob:settingsBlob enabled:enabledValue original:oldSettings error:err];
        if (!newSettings) return nil;
        NSDictionary *oldChunk = nil;
        if (restoring) {
            oldChunk = [TikTokCodec chunkObject:savedMut[@"chunk"] error:err];
            if (!oldChunk) return nil;
        }
        NSData *newBlob = blob ? [TikTokCodec patchBlob:blob enabled:enabledValue original:oldBlob error:err] : nil;
        if (blob && !newBlob) return nil;
        NSData *newStartup = [TikTokCodec patchBlob:startupBlob enabled:enabledValue original:oldStartup error:err];
        if (!newStartup) return nil;
        NSArray<NSData *> *outputs = originals;
        if (mode == TTCacheModeIndexed) {
            NSDictionary *patched = [TikTokCodec patchConfiguration:chunk enabled:enabledValue original:oldChunk error:err];
            if (!patched) return nil;
            NSData *newChunk = [patched isEqual:chunk] ? originals[0] : [TikTokCodec encodeChunk:patched error:err];
            if (!newChunk) return nil;
            NSDictionary *oldSizes = metadata[@"sizes"];
            if (![oldSizes isKindOfClass:NSDictionary.class]) {
                if (err) *err = TTError(@"TikTok 辅助缓存元数据缺少 sizes，未修改。");
                return nil;
            }
            NSMutableDictionary *sizes = [oldSizes mutableCopy];
            sizes[kTTChunkName] = @(newChunk.length);
            NSMutableDictionary *newMetadata = [metadata mutableCopy];
            newMetadata[@"sizes"] = sizes;
            NSData *newMeta = [newMetadata isEqual:metadata] ? originals[1] : [TikTokCodec encodeChunk:newMetadata error:err];
            if (!newMeta) return nil;
            outputs = @[newChunk, newMeta];
        }
        NSString *base = [self backupDirectoryForRoot:root backupName:backupName];
        NSString *transaction = [base stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        if (![[NSFileManager defaultManager] createDirectoryAtPath:transaction
                                      withIntermediateDirectories:YES attributes:nil error:err]) return nil;
        if (![db backupToURL:[NSURL fileURLWithPath:[transaction stringByAppendingPathComponent:@"UnifyStorage.sqlite"]]
                       error:err]) return nil;
        NSMutableDictionary *record = [NSMutableDictionary dictionary];
        record[@"container"] = root;
        record[@"bundle"] = bundleID;
        record[@"groupPlaceholder"] = @(blob == nil);
        record[@"startupBlob"] = startupBlob;
        record[@"settingsBlob"] = settingsBlob;
        record[@"chunk"] = originals[0];
        record[@"metadata"] = originals[1];
        record[@"auxiliaryManaged"] = @(mode == TTCacheModeIndexed);
        if (blob) record[@"blob"] = blob;
        NSData *recordData = [NSPropertyListSerialization dataWithPropertyList:record
                                                                        format:NSPropertyListBinaryFormat_v1_0
                                                                       options:0 error:err];
        if (!recordData) return nil;
        NSURL *beforeURL = [NSURL fileURLWithPath:[transaction stringByAppendingPathComponent:@"Before.plist"]];
        if (![self saveDataWithoutOverwriting:recordData toURL:beforeURL error:err]) return nil;
        NSURL *baselineURL = [NSURL fileURLWithPath:[base stringByAppendingPathComponent:@"OriginalSettings.plist"]];
        if (!saved) {
            if (![self saveDataWithoutOverwriting:recordData toURL:baselineURL error:err]) return nil;
        } else if (supplementBaseline) {
            if (![self savePlist:savedMut toURL:baselineURL error:err]) return nil;
        }
        NSMutableDictionary *journal = [NSMutableDictionary dictionaryWithDictionary:@{
            @"pending": @YES, @"container": root, @"bundle": bundleID, @"date": NSDate.date
        }];
        NSURL *journalURL = [NSURL fileURLWithPath:[transaction stringByAppendingPathComponent:@"Transaction.plist"]];
        BOOL (^saveJournal)(NSError **) = ^BOOL(NSError **journalError) {
            NSData *data = [NSPropertyListSerialization dataWithPropertyList:journal
                                                                       format:NSPropertyListBinaryFormat_v1_0
                                                                      options:0 error:journalError];
            if (!data) return NO;
            if (![data writeToURL:journalURL options:NSDataWritingAtomic error:journalError]) return NO;
            if (![[NSData dataWithContentsOfURL:journalURL] isEqualToData:data]) {
                if (journalError) *journalError = TTError(@"事务记录回读失败。");
                return NO;
            }
            return YES;
        };
        if (!saveJournal(err)) return nil;
        NSMutableArray<NSDictionary *> *attributes = [NSMutableArray array];
        for (NSString *url in urls) {
            NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:url error:err];
            if (!attrs) return nil;
            [attributes addObject:attrs];
        }
        NSArray<NSDictionary<NSString *, NSString *> *> *initialTriggers = [db triggersOnUnifyTableWithError:err];
        if (!initialTriggers) return nil;
        NSMutableArray<NSDictionary<NSString *, NSString *> *> *guardTriggers = [NSMutableArray array];
        for (NSDictionary<NSString *, NSString *> *t in initialTriggers) {
            if ([TTDatabase isIgnoreGuardTriggerSQL:t[@"sql"] name:t[@"name"]]) {
                [guardTriggers addObject:t];
            }
        }
        if (initialTriggers.count) {
            [log appendFormat:@"检测到 UNIFYTABLE 触发器 %lu 个（防还原触发器 %lu 个）\n",
             (unsigned long)initialTriggers.count, (unsigned long)guardTriggers.count];
            for (NSDictionary<NSString *, NSString *> *t in initialTriggers) {
                [log appendFormat:@"  trigger %@: %@\n", t[@"name"], t[@"sql"]];
            }
        }
        if (![db exec:@"BEGIN IMMEDIATE" error:err]) return nil;
        NSMutableArray<NSNumber *> *written = [NSMutableArray array];
        NSError *failure = nil;
        BOOL ok = YES;
        // 写前核对：数据库三份记录、触发器与辅助文件均需与刚读取时一致。
        TTRecord *recheckGroup = [db recordForKey:kTTGroupKey allowsPlaceholder:YES error:&failure];
        NSData *recheckStartup = ok ? [db readStartupWithError:&failure] : nil;
        NSData *recheckSettings = ok ? [db readSettingsWithError:&failure] : nil;
        NSArray<NSDictionary<NSString *, NSString *> *> *recheckTriggers = ok ? [db triggersOnUnifyTableWithError:&failure] : nil;
        NSMutableArray<NSData *> *recheckFiles = [NSMutableArray array];
        if (!recheckGroup || !recheckStartup || !recheckSettings || !recheckTriggers ||
            ![recheckGroup isEqual:groupRecord] || ![recheckStartup isEqualToData:startupBlob] ||
            ![recheckSettings isEqualToData:settingsBlob] || ![recheckTriggers isEqualToArray:initialTriggers]) {
            ok = NO;
            if (!failure) failure = TTError(@"TikTok 配置发生变化，请完全退出后重试。");
        }
        for (NSUInteger i = 0; ok && i < urls.count; i++) {
            NSData *data = [self readFile:urls[i] maxSize:64 * 1024 * 1024 error:&failure];
            if (!data || ![data isEqualToData:originals[i]]) {
                ok = NO;
                if (!failure) failure = TTError(@"TikTok 配置发生变化，请完全退出后重试。");
                break;
            }
            [recheckFiles addObject:data];
        }
        if (ok && guardTriggers.count) {
            for (NSDictionary<NSString *, NSString *> *t in guardTriggers) {
                if (![db dropTriggerNamed:t[@"name"] error:&failure]) { ok = NO; break; }
            }
            if (ok) [log appendFormat:@"已在事务内临时解除 %lu 个防还原触发器\n", (unsigned long)guardTriggers.count];
        }
        if (ok) {
            for (NSUInteger index = 0; index < urls.count; index++) {
                if ([outputs[index] isEqualToData:originals[index]]) continue;
                if (![self checkAbsoluteTarget:urls[index] root:root error:&failure]) { ok = NO; break; }
                [written addObject:@(index)];
                if (![self writeData:outputs[index] toPath:urls[index] attributes:attributes[index] error:&failure]) { ok = NO; break; }
                NSData *check = [self readFile:urls[index] maxSize:64 * 1024 * 1024 error:&failure];
                if (!check || ![check isEqualToData:outputs[index]]) {
                    ok = NO;
                    if (!failure) failure = TTError(@"TikTok 辅助缓存回读失败。");
                    break;
                }
            }
        }
        if (ok && newBlob && ![newBlob isEqualToData:blob]) {
            [log appendFormat:@"更新 groupData：%luB -> %luB\n", (unsigned long)blob.length, (unsigned long)newBlob.length];
            if (![db updateData:newBlob key:kTTGroupKey error:&failure]) ok = NO;
        }
        if (ok && ![newStartup isEqualToData:startupBlob]) {
            [log appendFormat:@"更新 persistDataKey：%luB -> %luB\n", (unsigned long)startupBlob.length, (unsigned long)newStartup.length];
            if (![db updateData:newStartup key:kTTStartupKey error:&failure]) ok = NO;
        }
        if (ok && ![newSettings isEqualToData:settingsBlob]) {
            [log appendFormat:@"更新 settings：%luB -> %luB\n", (unsigned long)settingsBlob.length, (unsigned long)newSettings.length];
            if (![db updateData:newSettings key:kTTRowKeySettings error:&failure]) ok = NO;
        }
        if (ok) {
            TTRecord *expectedGroup = [TTRecord recordWithType:groupRecord.storageType data:newBlob];
            TTRecord *actualGroup = [db recordForKey:kTTGroupKey allowsPlaceholder:YES error:&failure];
            NSData *actualStartup = [db readStartupWithError:&failure];
            NSData *actualSettings = [db readSettingsWithError:&failure];
            if (!actualGroup || ![actualGroup isEqual:expectedGroup] ||
                !actualStartup || ![actualStartup isEqualToData:newStartup] ||
                !actualSettings || ![actualSettings isEqualToData:newSettings]) {
                ok = NO;
                if (!failure) failure = TTError(@"TikTok 数据库回读失败。");
            }
        }
        if (ok && guardTriggers.count && enabledValue && !restoring) {
            for (NSDictionary<NSString *, NSString *> *t in guardTriggers) {
                NSString *def = t[@"sql"];
                if (def.length && ![db exec:def error:&failure]) { ok = NO; break; }
            }
            if (ok) [log appendFormat:@"已恢复 %lu 个原防还原触发器\n", (unsigned long)guardTriggers.count];
        }
        if (ok) {
            if (![db exec:@"COMMIT" error:&failure]) ok = NO;
        }
        if (!ok) {
            NSString *failureText = failure.localizedDescription ?: @"TikTok 写入失败";
            [log appendFormat:@"写入异常：%@\n", failureText];
            NSString *schema = [db unifyTableSchema];
            if (schema.length) [log appendFormat:@"UNIFYTABLE：%@\n", schema];
            BOOL rollbackOK = YES;
            if (![db exec:@"ROLLBACK" error:nil]) rollbackOK = NO;
            TTRecord *g2 = [db recordForKey:kTTGroupKey allowsPlaceholder:YES error:nil];
            NSData *s2 = [db readStartupWithError:nil];
            NSData *set2 = [db readSettingsWithError:nil];
            NSArray *t2 = [db triggersOnUnifyTableWithError:nil];
            if (![g2 isEqual:groupRecord] || !s2 || ![s2 isEqualToData:startupBlob] ||
                !set2 || ![set2 isEqualToData:settingsBlob] ||
                (t2 && ![t2 isEqualToArray:initialTriggers])) rollbackOK = NO;
            for (NSNumber *num in [written reverseObjectEnumerator]) {
                NSUInteger index = num.unsignedIntegerValue;
                NSError *rbError = nil;
                if (![self checkAbsoluteTarget:urls[index] root:root error:&rbError] ||
                    ![self writeData:originals[index] toPath:urls[index] attributes:attributes[index] error:&rbError]) {
                    rollbackOK = NO;
                    continue;
                }
                NSData *check = [self readFile:urls[index] maxSize:64 * 1024 * 1024 error:&rbError];
                if (!check || ![check isEqualToData:originals[index]]) rollbackOK = NO;
            }
            journal[@"pending"] = @(!rollbackOK);
            journal[@"rolledBack"] = @(rollbackOK);
            saveJournal(nil);
            if (err) {
                *err = TTError([failureText stringByAppendingString:
                                rollbackOK ? @"。本次修改已回滚。" : [@"。部分回滚失败，备份位于：" stringByAppendingString:transaction]]);
            }
            return nil;
        }
        journal[@"pending"] = @NO;
        saveJournal(nil);
        if (restoring) resultMessage = @"已恢复 TikTok 原始开关，请重新启动 TikTok。";
        else if (enabledValue) resultMessage = @"已同步三份数据库配置与有效辅助缓存，请重新启动 TikTok。";
        else resultMessage = @"已关闭液态玻璃底栏，请重新启动 TikTok。";
        return @YES;
    }];
    if (!result) {
        if (error) *error = opError ?: TTError(@"TikTok 操作失败");
        return nil;
    }
    [log appendFormat:@"%@\n", resultMessage];
    return resultMessage;
}

+ (ZBResult *)setEnabled:(BOOL)enabled bundle:(NSString *)bundleID backupName:(nullable NSString *)backupName log:(NSMutableString *)log {
    NSString *bundle = [self resolvedBundle:bundleID];
    NSString *bkName = [self resolvedBackupName:backupName forBundle:bundle];
    NSString *label = [self editionLabelForBundle:bundle];
    [log appendFormat:@"正在%@ %@（%@）液态玻璃…\n", enabled ? @"开启" : @"关闭", label, bundle];
    NSError *error = nil;
    NSString *container = [self discoverContainerForBundle:bundle log:log error:&error];
    if (!container) return ZBRes(NO, error.localizedDescription, log, nil);
    [log appendFormat:@"容器：%@\n", container];
    NSString *message = [self changeContainer:container bundle:bundle backupName:bkName
                                    operation:TTOperationSetEnabled enabled:enabled log:log error:&error];
    if (!message) return ZBRes(NO, error.localizedDescription, log, @{@"enabled": @NO});
    ZBResult *check = [self inspectBundle:bundle backupName:bkName log:log];
    if (check.ok) return ZBRes(YES, message, log, check.info);
    return ZBRes(YES, [message stringByAppendingFormat:@"\n配置已写入，但重新检测失败：%@", check.message],
                 log, @{@"enabled": @(enabled)});
}

+ (ZBResult *)setEnabled:(BOOL)enabled log:(NSMutableString *)log {
    return [self setEnabled:enabled bundle:kTTDefaultBundle backupName:kTTDefaultBackupName log:log];
}

+ (ZBResult *)restoreBundle:(NSString *)bundleID backupName:(nullable NSString *)backupName log:(NSMutableString *)log {
    NSString *bundle = [self resolvedBundle:bundleID];
    NSString *bkName = [self resolvedBackupName:backupName forBundle:bundle];
    NSString *label = [self editionLabelForBundle:bundle];
    [log appendFormat:@"正在恢复 %@（%@）原始配置…\n", label, bundle];
    NSError *error = nil;
    NSString *container = [self discoverContainerForBundle:bundle log:log error:&error];
    if (!container) return ZBRes(NO, error.localizedDescription, log, @{@"enabled": @NO});
    NSString *baseline = [[self backupDirectoryForRoot:container backupName:bkName] stringByAppendingPathComponent:@"OriginalSettings.plist"];
    if (ZBFileExists(baseline)) {
        NSString *message = [self changeContainer:container bundle:bundle backupName:bkName
                                        operation:TTOperationRestore enabled:NO log:log error:&error];
        if (!message) return ZBRes(NO, error.localizedDescription, log, @{@"enabled": @YES});
        ZBResult *check = [self inspectBundle:bundle backupName:bkName log:log];
        if (check.ok) return ZBRes(YES, message, log, check.info);
        return ZBRes(YES, [message stringByAppendingFormat:@"\n配置已恢复，但重新检测失败：%@", check.message],
                     log, @{@"enabled": @NO});
    }
    // 无基线备份但存在防还原触发器时，允许先解除防还原保护。
    ZBResult *preCheck = [self inspectBundle:bundle backupName:bkName log:log];
    if (preCheck.ok && [preCheck.info[@"antiReset"] boolValue]) {
        return [self setAntiReset:NO bundle:bundle backupName:bkName log:log];
    }
    return ZBRes(NO, [NSString stringWithFormat:@"当前 %@ 还没有原始设置备份。", label], log, @{@"enabled": @NO});
}

+ (ZBResult *)restoreLog:(NSMutableString *)log {
    return [self restoreBundle:kTTDefaultBundle backupName:kTTDefaultBackupName log:log];
}

+ (ZBResult *)setAntiReset:(BOOL)enabled bundle:(NSString *)bundleID backupName:(nullable NSString *)backupName log:(NSMutableString *)log {
    NSString *bundle = [self resolvedBundle:bundleID];
    NSString *bkName = [self resolvedBackupName:backupName forBundle:bundle];
    NSString *label = [self editionLabelForBundle:bundle];
    [log appendFormat:@"正在%@ %@（%@）防还原保护…\n", enabled ? @"开启" : @"关闭", label, bundle];
    NSError *error = nil;
    NSString *container = [self discoverContainerForBundle:bundle log:log error:&error];
    if (!container) return ZBRes(NO, error.localizedDescription, log, nil);

    NSError *opError = nil;
    id res = [self accessContainer:container error:&opError block:^id _Nullable(NSString *root, NSError **err) {
        TTDatabase *db = [[TTDatabase alloc] initWithPath:[root stringByAppendingPathComponent:kTTDBRel] write:YES error:err];
        if (!db) return nil;
        NSArray<NSDictionary<NSString *, NSString *> *> *before = [db triggersOnUnifyTableWithError:err];
        if (!before) return nil;

        NSString *base = [self backupDirectoryForRoot:root backupName:bkName];
        NSString *guardBk = [base stringByAppendingPathComponent:[@"Guard-" stringByAppendingString:NSUUID.UUID.UUIDString]];
        if (![[NSFileManager defaultManager] createDirectoryAtPath:guardBk withIntermediateDirectories:YES attributes:nil error:err]) return nil;
        if (![db backupToURL:[NSURL fileURLWithPath:[guardBk stringByAppendingPathComponent:@"UnifyStorage.sqlite"]] error:err]) return nil;

        if (![db exec:@"BEGIN IMMEDIATE" error:err]) return nil;
        NSError *failure = nil;
        BOOL ok = YES;
        NSArray<NSDictionary<NSString *, NSString *> *> *recheck = [db triggersOnUnifyTableWithError:&failure];
        if (!recheck || ![recheck isEqualToArray:before]) {
            ok = NO;
            if (!failure) failure = TTError(@"TikTok 配置发生变化，请完全退出后重试。");
        }
        if (ok) {
            for (NSDictionary<NSString *, NSString *> *t in before) {
                if ([TTDatabase isIgnoreGuardTriggerSQL:t[@"sql"] name:t[@"name"]]) {
                    if (![db dropTriggerNamed:t[@"name"] error:&failure]) { ok = NO; break; }
                }
            }
        }
        if (ok && enabled) {
            NSData *startupBlob = [db readStartupWithError:&failure];
            NSDictionary *state = startupBlob ? [TikTokCodec blobState:startupBlob error:&failure] : nil;
            if (!state || ![state[@"main"] boolValue] || ![state[@"nonFullscreen"] boolValue]) {
                ok = NO;
                if (!failure) failure = TTError(@"请先开启 TikTok 液态玻璃，再启用防还原保护。");
            } else {
                for (NSString *sql in [self expectedGuardTriggerSQLs]) {
                    if (![db exec:sql error:&failure]) { ok = NO; break; }
                }
            }
        }
        if (ok) {
            NSArray<NSDictionary<NSString *, NSString *> *> *after = [db triggersOnUnifyTableWithError:&failure];
            NSUInteger guardCount = 0;
            for (NSDictionary<NSString *, NSString *> *t in after ?: @[]) {
                if ([TTDatabase isIgnoreGuardTriggerSQL:t[@"sql"] name:t[@"name"]]) guardCount++;
            }
            if ((enabled && guardCount != 3) || (!enabled && guardCount != 0)) {
                ok = NO;
                if (!failure) failure = TTError(@"防还原触发器校验未通过，已回滚。");
            }
        }
        if (ok && ![db exec:@"COMMIT" error:&failure]) ok = NO;
        if (!ok) {
            [db exec:@"ROLLBACK" error:nil];
            if (err) *err = failure ?: TTError(@"防还原设置失败，已回滚。");
            return nil;
        }
        return @YES;
    }];
    if (!res) return ZBRes(NO, opError.localizedDescription ?: @"防还原操作失败", log, nil);
    NSString *msg = enabled
        ? @"已开启防还原保护（写入 3 个 SQLite 保护触发器），启动快照内其他实验也会暂停更新。"
        : @"已关闭防还原保护并移除保护触发器，启动配置可正常更新。";
    [log appendFormat:@"%@\n", msg];
    ZBResult *check = [self inspectBundle:bundle backupName:bkName log:log];
    return check.ok ? ZBRes(YES, msg, log, check.info) : ZBRes(YES, msg, log, @{@"antiReset": @(enabled)});
}

@end
