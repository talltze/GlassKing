//
//  SolariumLabView.swift
//  玻璃大王 —— 系统级 Solarium 全局液态玻璃强开与光学精调实验室（含实时预览与情景预设）
//
//  偏好键目录、实时预览设计与 cfprefsd 刷新机制参考
//  huami1314/Facet（GPL-3.0）、Mikasa-san/Samae（GPL-3.0）与 cobradagoat/plug（GPL-3.0）。
//

import SwiftUI
import UIKit
import CoreFoundation
import Darwin

struct SolariumSwitchSpec: Identifiable {
    let key: String
    let companionKeys: [String]
    let title: String
    let detail: String
    let isSpringBoard: Bool
    /// 绝大多数布尔键写入 `true` 代表开启；少数（如 SolariumAllowHDR）写入 `false` 代表关闭高光。
    var onBoolValue: Bool = true
    var warning: String? = nil

    var id: String { key }
}

enum SolariumCatalog {
    static let forceAppSwitches: [SolariumSwitchSpec] = [
        .init(
            key: "com.apple.SwiftUI.IgnoreSolariumLinkedOnCheck",
            companionKeys: [],
            title: "跳过旧版 SDK 检查",
            detail: "让使用旧版 Xcode SDK 编译的 App 也能启用系统级液态玻璃导航栏与控件。",
            isSpringBoard: false
        ),
        .init(
            key: "com.apple.SwiftUI.IgnoreSolariumOptOut",
            companionKeys: [],
            title: "覆盖开发者关闭液态玻璃标记",
            detail: "无视部分 App 在 Info.plist 中主动关闭液态玻璃（UIDesignRequiresCompatibility）的设置。",
            isSpringBoard: false
        ),
        .init(
            key: "com.apple.SwiftUI.IgnoreSolariumHardwareCheck",
            companionKeys: [],
            title: "跳过硬件门控检查",
            detail: "忽略部分 SwiftUI 液态玻璃渲染的设备硬件能力门控。",
            isSpringBoard: false
        )
    ]

    static let opticalSwitches: [SolariumSwitchSpec] = [
        .init(
            key: "SBDisableDockSpecular",
            companionKeys: [],
            title: "去除程序坞（Dock）亮边高光",
            detail: "保留程序坞液态玻璃通透折射，仅去除外圈高亮反光描边。",
            isSpringBoard: true
        ),
        .init(
            key: "SBDisableFolderSpecular",
            companionKeys: [],
            title: "去除文件夹亮边高光",
            detail: "保留主屏幕文件夹毛玻璃质感，去除外圈亮边描边。",
            isSpringBoard: true
        ),
        .init(
            key: "SBDisableWidgetSpecular",
            companionKeys: [],
            title: "去除小组件亮边高光",
            detail: "去除桌面小组件周围的高亮反光边线。",
            isSpringBoard: true
        ),
        .init(
            key: "SBDisableSpecularEverywhere",
            companionKeys: ["SBDisableSpecularEverywhereUsingLSSAssertion"],
            title: "全局去除桌面亮边高光",
            detail: "在主屏幕、控制中心、文件夹、Dock 与小组件全面抑制高光亮边。",
            isSpringBoard: true
        ),
        .init(
            key: "SolariumDisableOuterRefraction",
            companionKeys: [],
            title: "关闭外圈折射亮边",
            detail: "去除液态玻璃外缘的折射弯折光圈，保留内部通透模糊效果。",
            isSpringBoard: false
        ),
        .init(
            key: "SolariumAllowHDR",
            companionKeys: [],
            title: "关闭液态玻璃 HDR 刺眼高光",
            detail: "写入 false，抑制强光或暗色模式下玻璃边缘过曝刺眼的 HDR 反光。",
            isSpringBoard: false,
            onBoolValue: false
        ),
        .init(
            key: "SBExcludeAllClearGlassShadows",
            companionKeys: [],
            title: "去除透明液态玻璃阴影",
            detail: "移除透明液态玻璃控件背后的深色投影，视觉更纯净。",
            isSpringBoard: true
        )
    ]

    static let surfaceSwitches: [SolariumSwitchSpec] = [
        .init(
            key: "SBUseFlatIconsEverywhere",
            companionKeys: [],
            title: "扁平化主屏幕图标",
            detail: "关闭桌面 App 图标的多层玻璃反光光泽，呈现简洁平面质感。",
            isSpringBoard: true
        ),
        .init(
            key: "SBDisableGlassDock",
            companionKeys: [],
            title: "Dock 栏还原经典磨砂",
            detail: "将底部程序坞从液态玻璃切换回柔和经典磨砂背景。",
            isSpringBoard: true
        ),
        .init(
            key: "SBExcludeDockShadow",
            companionKeys: [],
            title: "仅去除 Dock 底部阴影",
            detail: "保留 Dock 液态玻璃样式，仅消除程序坞底部的暗色投影。",
            isSpringBoard: true
        ),
        .init(
            key: "SBDisallowGlassTime",
            companionKeys: [],
            title: "锁屏时钟关闭液态玻璃",
            detail: "锁屏时间数字不使用液态玻璃折射材质。",
            isSpringBoard: true
        ),
        .init(
            key: "SBDisallowGlassLockScreen",
            companionKeys: [],
            title: "锁屏控件关闭液态玻璃",
            detail: "锁屏快捷按钮与控件恢复普通半透明材质。",
            isSpringBoard: true
        )
    ]

    static let fallbackSwitches: [SolariumSwitchSpec] = [
        .init(
            key: "UISolariumForceFallback",
            companionKeys: ["SolariumForceFallback"],
            title: "替换为雾面灰降级材质",
            detail: "将折射液态玻璃替换为低透明度雾面灰材质，便于视觉对比。",
            isSpringBoard: false
        ),
        .init(
            key: "com.apple.SwiftUI.DisableSolarium",
            companionKeys: [],
            title: "全局关闭 SwiftUI 液态玻璃",
            detail: "尝试让系统 SwiftUI 控件回退到旧版非玻璃外观。",
            isSpringBoard: false,
            warning: "仅 iOS 26 有效；iOS 27 系统镜像已移除该键，如需对比效果请使用上方「替换为雾面灰降级材质」。"
        )
    ]

    static var allSwitches: [SolariumSwitchSpec] {
        forceAppSwitches + opticalSwitches + surfaceSwitches + fallbackSwitches
    }

    static let specularOpacityKey = "UISolariumFloatingContentViewSpecularHighlightOpacity"
    static let borderOpacityKey = "UISolariumFloatingContentViewUnfocusedBorderOpacity"
    static let borderWidthKey = "UISolariumFloatingContentViewUnfocusedBorderWidth"
    static let cachedActiveCountKey = "GKSolariumActiveCount"
}

enum SolariumStoreEngine {
    static let globalPlistPath = "/private/var/mobile/Library/Preferences/.GlobalPreferences.plist"
    static let springBoardPlistPath = "/private/var/mobile/Library/Preferences/com.apple.springboard.plist"
    static let managedGlobalPlistPath = "/private/var/Managed Preferences/mobile/.GlobalPreferences.plist"
    static let managedSpringBoardPlistPath = "/private/var/Managed Preferences/mobile/com.apple.springboard.plist"

    private typealias CFPrefsFlushFn = @convention(c) (CFString, CFString) -> Void

    private static let cfPrefsFlush: CFPrefsFlushFn? = {
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_CFPreferencesFlushCachesForIdentifier") else {
            return nil
        }
        return unsafeBitCast(sym, to: CFPrefsFlushFn.self)
    }()

    static var backupURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Backups/Solarium/original-values.plist")
    }

    static var hasBackup: Bool {
        FileManager.default.fileExists(atPath: backupURL.path)
    }

    static func flushCFPrefs(isGlobal: Bool) {
        guard let flush = cfPrefsFlush else { return }
        if isGlobal {
            flush(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser)
            // 部分 iOS 27 构建按字面域名索引全局偏好缓存
            flush(".GlobalPreferences" as CFString, kCFPreferencesCurrentUser)
        } else {
            flush("com.apple.springboard" as CFString, kCFPreferencesCurrentUser)
        }
    }

    static func probeCFPrefs(isGlobal: Bool, key: String?) {
        guard let key, !key.isEmpty else { return }
        if isGlobal {
            _ = CFPreferencesCopyValue(
                key as CFString,
                kCFPreferencesAnyApplication,
                kCFPreferencesCurrentUser,
                kCFPreferencesAnyHost
            )
        } else {
            _ = CFPreferencesCopyValue(
                key as CFString,
                "com.apple.springboard" as CFString,
                kCFPreferencesCurrentUser,
                kCFPreferencesAnyHost
            )
        }
    }

    private static func grantLibraryAccess() -> Bool {
        let backend = ZBBackend.shared()
        let candidates = [
            "/private/var/mobile/Library",
            "/private/var/mobile/Library/Preferences",
            globalPlistPath
        ]
        for p in candidates {
            if backend.grantAccess(p) >= 0 {
                if FileManager.default.isReadableFile(atPath: globalPlistPath)
                    || FileManager.default.contents(atPath: globalPlistPath) != nil {
                    return true
                }
            }
        }
        return false
    }

    private static func grantManagedAccessIfPossible() -> Bool {
        let backend = ZBBackend.shared()
        if backend.grantAccess("/private/var/Managed Preferences/mobile") >= 0 {
            return true
        }
        return FileManager.default.isReadableFile(atPath: managedGlobalPlistPath)
    }

    /// 实测探测 com.apple.springboard.plist 真实写权限（仅 open(O_WRONLY) 并立即 close，不修改任何字节）
    private static func probeSpringBoardWritability() -> (writable: Bool, detail: String) {
        let fd = Darwin.open(springBoardPlistPath, O_WRONLY | O_CLOEXEC)
        if fd >= 0 {
            Darwin.close(fd)
            return (true, "可写")
        }
        let code = errno
        let desc = String(cString: strerror(code))
        if code == EPERM || code == EACCES {
            return (false, "EPERM: \(desc)")
        }
        return (false, "errno \(code): \(desc)")
    }

    private static func readPlist(at path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: path),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = obj as? [String: Any] else { return nil }
        return dict
    }

    /// POSIX 原地写入：不建临时文件、不更换 inode/vnode，保持 cfprefsd 监听有效并绕开受限目录 rename 权限问题。
    private static func writeDirectPOSIX(_ data: Data, to path: String) throws {
        var fd: Int32 = -1
        repeat { fd = Darwin.open(path, O_WRONLY | O_CLOEXEC) } while fd < 0 && errno == EINTR
        if fd < 0 && errno == ENOENT {
            repeat { fd = Darwin.open(path, O_CREAT | O_WRONLY | O_CLOEXEC, 0o644) } while fd < 0 && errno == EINTR
        }
        guard fd >= 0 else {
            let e = errno
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(e), userInfo: [
                NSLocalizedDescriptionKey: "open 失败 (errno \(e): \(String(cString: strerror(e))))"
            ])
        }
        defer { Darwin.close(fd) }

        var ok = true
        var writeErr: Int32 = 0
        data.withUnsafeBytes { raw in
            var remaining = raw.count
            var ptr = raw.baseAddress
            while remaining > 0 {
                guard let base = ptr else { break }
                let n = Darwin.write(fd, base, remaining)
                if n < 0 && errno == EINTR { continue }
                if n <= 0 {
                    writeErr = n < 0 ? errno : EIO
                    ok = false
                    break
                }
                remaining -= n
                ptr = base.advanced(by: n)
            }
        }
        guard ok else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(writeErr), userInfo: [
                NSLocalizedDescriptionKey: "write 失败 (errno \(writeErr): \(String(cString: strerror(writeErr))))"
            ])
        }
        var tr: Int32 = 0
        repeat { tr = Darwin.ftruncate(fd, off_t(data.count)) } while tr < 0 && errno == EINTR
        guard tr == 0 else {
            let e = errno
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(e), userInfo: [
                NSLocalizedDescriptionKey: "ftruncate 失败 (errno \(e): \(String(cString: strerror(e))))"
            ])
        }
        var sr: Int32 = 0
        repeat { sr = Darwin.fsync(fd) } while sr < 0 && errno == EINTR
        guard sr == 0 else {
            let e = errno
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(e), userInfo: [
                NSLocalizedDescriptionKey: "fsync 失败 (errno \(e): \(String(cString: strerror(e))))"
            ])
        }
    }

    /// 写入 + 双域名 cfprefsd 刷新 + CFPreferencesCopyValue 探针 + 多轮延迟防回写复检。
    @discardableResult
    private static func writeStablePlist(_ dict: [String: Any],
                                         to path: String,
                                         isGlobal: Bool,
                                         probeKey: String?,
                                         verify: ([String: Any]) -> Bool) throws -> Int {
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
        var stableRounds = 0
        for round in 1...4 {
            flushCFPrefs(isGlobal: isGlobal)
            try writeDirectPOSIX(data, to: path)
            flushCFPrefs(isGlobal: isGlobal)
            probeCFPrefs(isGlobal: isGlobal, key: probeKey)
            Thread.sleep(forTimeInterval: 0.25)

            if let readBack = readPlist(at: path), verify(readBack) {
                stableRounds += 1
                if stableRounds >= 2 {
                    return round
                }
            } else {
                stableRounds = 0
            }
        }
        if let finalDict = readPlist(at: path), verify(finalDict) {
            return 4
        }
        throw NSError(domain: "SolariumLab", code: 2, userInfo: [
            NSLocalizedDescriptionKey: "写入后延迟复检未保持（可能被 cfprefsd 内存缓存回写覆盖）"
        ])
    }

    struct Snapshot {
        let accessible: Bool
        let springBoardWritable: Bool
        let springBoardNote: String
        let toggles: [String: Bool]
        let customSpecularOpacity: Bool
        let specularOpacity: Double
        let customBorderOpacity: Bool
        let borderOpacity: Double
        let customBorderWidth: Bool
        let borderWidth: Double
        let hasBackup: Bool
        let activeCount: Int
        let note: String
    }

    static func load() -> Snapshot {
        guard grantLibraryAccess() else {
            return Snapshot(
                accessible: false,
                springBoardWritable: false,
                springBoardNote: "未连接",
                toggles: [:],
                customSpecularOpacity: false,
                specularOpacity: 0.10,
                customBorderOpacity: false,
                borderOpacity: 0.05,
                customBorderWidth: false,
                borderWidth: 0.0,
                hasBackup: hasBackup,
                activeCount: UserDefaults.standard.integer(forKey: SolariumCatalog.cachedActiveCountKey),
                note: "无法获取 /var/mobile/Library/Preferences 访问权限。系统级全局开关需要 hotd0g 通道支持（worse_query 不覆盖系统偏好目录）。"
            )
        }
        flushCFPrefs(isGlobal: true)
        flushCFPrefs(isGlobal: false)
        let sbProbe = probeSpringBoardWritability()
        let globalDict = readPlist(at: globalPlistPath) ?? [:]
        let sbDict = readPlist(at: springBoardPlistPath) ?? [:]

        var map: [String: Bool] = [:]
        var active = 0
        for item in SolariumCatalog.allSwitches {
            // 当 com.apple.springboard.plist 可写时，以 SpringBoard 域优先（兼查全局域）；只读时以全局域为准。
            let sourceDict = (item.isSpringBoard && sbProbe.writable && sbDict[item.key] != nil) ? sbDict : globalDict
            let mainMatch: Bool
            if let num = sourceDict[item.key] as? NSNumber {
                mainMatch = (num.boolValue == item.onBoolValue)
            } else {
                mainMatch = false
            }
            var on = mainMatch
            for c in item.companionKeys {
                if let cn = sourceDict[c] as? NSNumber {
                    on = on && (cn.boolValue == item.onBoolValue)
                } else {
                    on = false
                }
            }
            map[item.key] = on
            if on && (!item.isSpringBoard || sbProbe.writable) { active += 1 }
        }
        let specNum = globalDict[SolariumCatalog.specularOpacityKey] as? NSNumber
        let borderNum = globalDict[SolariumCatalog.borderOpacityKey] as? NSNumber
        let widthNum = globalDict[SolariumCatalog.borderWidthKey] as? NSNumber
        if specNum != nil { active += 1 }
        if borderNum != nil { active += 1 }
        if widthNum != nil { active += 1 }
        UserDefaults.standard.set(active, forKey: SolariumCatalog.cachedActiveCountKey)

        return Snapshot(
            accessible: true,
            springBoardWritable: sbProbe.writable,
            springBoardNote: sbProbe.detail,
            toggles: map,
            customSpecularOpacity: specNum != nil,
            specularOpacity: specNum?.doubleValue ?? 0.10,
            customBorderOpacity: borderNum != nil,
            borderOpacity: borderNum?.doubleValue ?? 0.05,
            customBorderWidth: widthNum != nil,
            borderWidth: widthNum?.doubleValue ?? 0.0,
            hasBackup: hasBackup,
            activeCount: active,
            note: sbProbe.writable
                ? "已读取全局偏好与 SpringBoard 偏好（均可写）"
                : "已读取全局偏好（com.apple.springboard.plist 只读：\(sbProbe.detail)）"
        )
    }

    private static func captureBaselineIfNeeded(current: [String: Any], keys: [String]) throws {
        var saved: [String: [Any]] = [:]
        if let existingData = try? Data(contentsOf: backupURL),
           let parsed = try? PropertyListSerialization.propertyList(from: existingData, options: [], format: nil) as? [String: [Any]] {
            saved = parsed
        }
        var dirty = false
        for key in keys where saved[key] == nil {
            if let v = current[key] {
                saved[key] = [v]
            } else {
                saved[key] = []
            }
            dirty = true
        }
        if dirty {
            try FileManager.default.createDirectory(at: backupURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let data = try PropertyListSerialization.data(fromPropertyList: saved, format: .binary, options: 0)
            try data.write(to: backupURL, options: .atomic)
        }
    }

    static func apply(toggles: [String: Bool],
                      customSpecular: Bool, specularOpacity: Double,
                      customBorder: Bool, borderOpacity: Double,
                      customWidth: Bool, borderWidth: Double) -> (ok: Bool, message: String, log: String) {
        var lines: [String] = ["正在申请 /var/mobile/Library/Preferences 授权…"]
        guard grantLibraryAccess() else {
            return (false, "无法访问系统全局偏好目录，请确认当前使用 hotd0g 通道且沙盒状态已连接。", lines.joined(separator: "\n"))
        }
        flushCFPrefs(isGlobal: true)
        flushCFPrefs(isGlobal: false)

        let sbProbe = probeSpringBoardWritability()
        lines.append("SpringBoard 域权限探测：\(sbProbe.writable ? "可写" : "只读（\(sbProbe.detail)）")")

        guard var global = readPlist(at: globalPlistPath) else {
            return (false, "无法解析 .GlobalPreferences.plist，已停止写入。", lines.joined(separator: "\n"))
        }

        var trackedKeys: [String] = [
            SolariumCatalog.specularOpacityKey,
            SolariumCatalog.borderOpacityKey,
            SolariumCatalog.borderWidthKey
        ]
        for item in SolariumCatalog.allSwitches {
            trackedKeys.append(item.key)
            trackedKeys.append(contentsOf: item.companionKeys)
        }
        do {
            try captureBaselineIfNeeded(current: global, keys: trackedKeys)
        } catch {
            return (false, "无法保存全局偏好原始基线备份：\(error.localizedDescription)", lines.joined(separator: "\n"))
        }

        var sbChanges: [String: Bool?] = [:]
        var changedGlobalKeys: [String] = []
        var expectedGlobalBools: [String: Bool?] = [:]
        var changedCount = 0

        for item in SolariumCatalog.allSwitches {
            let want = toggles[item.key] == true
            // 在 SpringBoard 不可写环境下，跳过新开启的 SB* 键（若用户关闭或清空旧残留，仍允许从全局域清理）
            if item.isSpringBoard && !sbProbe.writable && want {
                continue
            }
            let allKeys = [item.key] + item.companionKeys
            for k in allKeys {
                let curMatch: Bool
                if let num = global[k] as? NSNumber {
                    curMatch = (num.boolValue == item.onBoolValue)
                } else {
                    curMatch = false
                }
                if want != curMatch || (!want && global[k] != nil) {
                    if want {
                        global[k] = item.onBoolValue
                        expectedGlobalBools[k] = item.onBoolValue
                        lines.append("  [.Global] \(k) = \(item.onBoolValue ? "true" : "false")")
                    } else {
                        global.removeValue(forKey: k)
                        expectedGlobalBools[k] = nil
                        lines.append("  [.Global] \(k) = <移除>")
                    }
                    changedGlobalKeys.append(k)
                    changedCount += 1
                }
                if item.isSpringBoard {
                    sbChanges[k] = want ? item.onBoolValue : nil
                }
            }
        }

        let specRounded = (specularOpacity * 100).rounded() / 100
        if customSpecular {
            global[SolariumCatalog.specularOpacityKey] = specRounded
            lines.append("  [.Global] \(SolariumCatalog.specularOpacityKey) = \(specRounded)")
            changedGlobalKeys.append(SolariumCatalog.specularOpacityKey)
            changedCount += 1
        } else if global[SolariumCatalog.specularOpacityKey] != nil {
            global.removeValue(forKey: SolariumCatalog.specularOpacityKey)
            lines.append("  [.Global] \(SolariumCatalog.specularOpacityKey) = <移除>")
            changedGlobalKeys.append(SolariumCatalog.specularOpacityKey)
            changedCount += 1
        }

        let borderRounded = (borderOpacity * 100).rounded() / 100
        if customBorder {
            global[SolariumCatalog.borderOpacityKey] = borderRounded
            lines.append("  [.Global] \(SolariumCatalog.borderOpacityKey) = \(borderRounded)")
            changedGlobalKeys.append(SolariumCatalog.borderOpacityKey)
            changedCount += 1
        } else if global[SolariumCatalog.borderOpacityKey] != nil {
            global.removeValue(forKey: SolariumCatalog.borderOpacityKey)
            lines.append("  [.Global] \(SolariumCatalog.borderOpacityKey) = <移除>")
            changedGlobalKeys.append(SolariumCatalog.borderOpacityKey)
            changedCount += 1
        }

        let widthRounded = (borderWidth * 100).rounded() / 100
        if customWidth {
            global[SolariumCatalog.borderWidthKey] = widthRounded
            lines.append("  [.Global] \(SolariumCatalog.borderWidthKey) = \(widthRounded)")
            changedGlobalKeys.append(SolariumCatalog.borderWidthKey)
            changedCount += 1
        } else if global[SolariumCatalog.borderWidthKey] != nil {
            global.removeValue(forKey: SolariumCatalog.borderWidthKey)
            lines.append("  [.Global] \(SolariumCatalog.borderWidthKey) = <移除>")
            changedGlobalKeys.append(SolariumCatalog.borderWidthKey)
            changedCount += 1
        }

        let verifyGlobal: ([String: Any]) -> Bool = { d in
            for (k, exp) in expectedGlobalBools {
                if let exp {
                    guard (d[k] as? NSNumber)?.boolValue == exp else { return false }
                } else {
                    guard d[k] == nil else { return false }
                }
            }
            if customSpecular {
                guard let n = d[SolariumCatalog.specularOpacityKey] as? NSNumber,
                      abs(n.doubleValue - specRounded) < 0.005 else { return false }
            } else if d[SolariumCatalog.specularOpacityKey] != nil { return false }
            if customBorder {
                guard let n = d[SolariumCatalog.borderOpacityKey] as? NSNumber,
                      abs(n.doubleValue - borderRounded) < 0.005 else { return false }
            } else if d[SolariumCatalog.borderOpacityKey] != nil { return false }
            if customWidth {
                guard let n = d[SolariumCatalog.borderWidthKey] as? NSNumber,
                      abs(n.doubleValue - widthRounded) < 0.005 else { return false }
            } else if d[SolariumCatalog.borderWidthKey] != nil { return false }
            return true
        }

        do {
            let rounds = try writeStablePlist(
                global,
                to: globalPlistPath,
                isGlobal: true,
                probeKey: changedGlobalKeys.first ?? SolariumCatalog.forceAppSwitches.first?.key,
                verify: verifyGlobal
            )
            lines.append("[OK] mobile .GlobalPreferences.plist 原地写入 + 延迟复检稳定（第 \(rounds) 轮，已同步 cfprefsd）")
        } catch {
            return (false, "写入全局偏好失败：\(error.localizedDescription)", lines.joined(separator: "\n"))
        }

        // 同步 Managed Preferences 副本（仅当目录可访问且原文件存在时同步）
        if grantManagedAccessIfPossible(), var mGlobal = readPlist(at: managedGlobalPlistPath) {
            for (k, exp) in expectedGlobalBools {
                if let exp { mGlobal[k] = exp } else { mGlobal.removeValue(forKey: k) }
            }
            if customSpecular { mGlobal[SolariumCatalog.specularOpacityKey] = specRounded }
            else { mGlobal.removeValue(forKey: SolariumCatalog.specularOpacityKey) }
            if customBorder { mGlobal[SolariumCatalog.borderOpacityKey] = borderRounded }
            else { mGlobal.removeValue(forKey: SolariumCatalog.borderOpacityKey) }
            if customWidth { mGlobal[SolariumCatalog.borderWidthKey] = widthRounded }
            else { mGlobal.removeValue(forKey: SolariumCatalog.borderWidthKey) }

            do {
                _ = try writeStablePlist(mGlobal, to: managedGlobalPlistPath, isGlobal: true, probeKey: changedGlobalKeys.first, verify: verifyGlobal)
                lines.append("[OK] Managed .GlobalPreferences.plist 已同步校验")
            } catch {
                lines.append("[Skip] Managed .GlobalPreferences.plist 不可写：\(error.localizedDescription)")
            }
        }

        // 真实写入 com.apple.springboard.plist（绝不静默吞错）
        var sbWroteOK = false
        if !sbChanges.isEmpty {
            if sbProbe.writable, var sb = readPlist(at: springBoardPlistPath) {
                for (k, v) in sbChanges {
                    if let b = v { sb[k] = b } else { sb.removeValue(forKey: k) }
                }
                let verifySB: ([String: Any]) -> Bool = { d in
                    for (k, exp) in sbChanges {
                        if let exp {
                            guard (d[k] as? NSNumber)?.boolValue == exp else { return false }
                        } else {
                            guard d[k] == nil else { return false }
                        }
                    }
                    return true
                }
                do {
                    let rounds = try writeStablePlist(
                        sb,
                        to: springBoardPlistPath,
                        isGlobal: false,
                        probeKey: sbChanges.keys.first,
                        verify: verifySB
                    )
                    sbWroteOK = true
                    lines.append("[OK] com.apple.springboard.plist 原地写入 + 延迟复检稳定（第 \(rounds) 轮）")
                } catch {
                    lines.append("[Err] com.apple.springboard.plist 写入失败：\(error.localizedDescription)")
                }

                // 若 Managed SpringBoard 文件已存在且可写，一并同步（绝不凭空新建）
                if grantManagedAccessIfPossible(), var mSB = readPlist(at: managedSpringBoardPlistPath) {
                    for (k, v) in sbChanges {
                        if let b = v { mSB[k] = b } else { mSB.removeValue(forKey: k) }
                    }
                    do {
                        _ = try writeStablePlist(mSB, to: managedSpringBoardPlistPath, isGlobal: false, probeKey: sbChanges.keys.first, verify: verifySB)
                        lines.append("[OK] Managed com.apple.springboard.plist 已同步")
                    } catch {
                        lines.append("[Skip] Managed com.apple.springboard.plist 不可写：\(error.localizedDescription)")
                    }
                }
            } else {
                lines.append("[Info] 跳过 com.apple.springboard.plist（沙盒只读：\(sbProbe.detail)）")
            }
        }

        flushCFPrefs(isGlobal: true)
        flushCFPrefs(isGlobal: false)
        BackupStore.syncAfterOperation()

        let msg: String
        if sbWroteOK {
            msg = "已写入全局偏好与 SpringBoard 配置（变更 \(changedCount) 项）并完成防回写校验。点击「注销桌面」即可刷新桌面与亮边，第三方 App 需划掉重开。"
        } else {
            msg = "已写入全局偏好（变更 \(changedCount) 项）并完成 cfprefsd 防回写校验。请划掉并重开目标 App，或点击「注销桌面」刷新系统界面。"
        }
        return (true, msg, lines.joined(separator: "\n"))
    }

    static func restoreDefaults() -> (ok: Bool, message: String, log: String) {
        var lines: [String] = ["正在恢复系统液态玻璃原始配置…"]
        guard grantLibraryAccess() else {
            return (false, "无法访问系统全局偏好目录，请确认 hotd0g 通道已连接。", lines.joined(separator: "\n"))
        }
        flushCFPrefs(isGlobal: true)
        flushCFPrefs(isGlobal: false)
        let sbProbe = probeSpringBoardWritability()

        guard var global = readPlist(at: globalPlistPath) else {
            return (false, "无法读取 .GlobalPreferences.plist。", lines.joined(separator: "\n"))
        }

        let saved: [String: [Any]] = {
            guard let data = try? Data(contentsOf: backupURL),
                  let parsed = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: [Any]] else {
                return [:]
            }
            return parsed
        }()

        var allKeys: [String] = [
            SolariumCatalog.specularOpacityKey,
            SolariumCatalog.borderOpacityKey,
            SolariumCatalog.borderWidthKey
        ]
        for item in SolariumCatalog.allSwitches {
            allKeys.append(item.key)
            allKeys.append(contentsOf: item.companionKeys)
        }

        for k in allKeys {
            if let arr = saved[k], let orig = arr.first {
                global[k] = orig
                lines.append("  [.Global] 还原 \(k) = 原始值")
            } else if global[k] != nil {
                global.removeValue(forKey: k)
                lines.append("  [.Global] 移除 \(k)")
            }
        }

        do {
            let rounds = try writeStablePlist(
                global,
                to: globalPlistPath,
                isGlobal: true,
                probeKey: SolariumCatalog.forceAppSwitches.first?.key,
                verify: { d in
                    for k in allKeys where saved[k]?.first == nil {
                        if d[k] != nil { return false }
                    }
                    return true
                }
            )
            lines.append("[OK] .GlobalPreferences.plist 已恢复并稳定复检（第 \(rounds) 轮）")
        } catch {
            return (false, "恢复失败：\(error.localizedDescription)", lines.joined(separator: "\n"))
        }

        if grantManagedAccessIfPossible(), var mGlobal = readPlist(at: managedGlobalPlistPath) {
            for k in allKeys { mGlobal.removeValue(forKey: k) }
            if (try? writeStablePlist(mGlobal, to: managedGlobalPlistPath, isGlobal: true, probeKey: allKeys.first, verify: { _ in true })) != nil {
                lines.append("[OK] Managed .GlobalPreferences.plist 已清理")
            }
        }

        if sbProbe.writable, var sb = readPlist(at: springBoardPlistPath) {
            for k in allKeys where k.hasPrefix("SB") {
                sb.removeValue(forKey: k)
            }
            do {
                let rounds = try writeStablePlist(
                    sb,
                    to: springBoardPlistPath,
                    isGlobal: false,
                    probeKey: "SBDisableGlassDock",
                    verify: { d in
                        for k in allKeys where k.hasPrefix("SB") {
                            if d[k] != nil { return false }
                        }
                        return true
                    }
                )
                lines.append("[OK] com.apple.springboard.plist 已清理并稳定复检（第 \(rounds) 轮）")
            } catch {
                lines.append("[Err] com.apple.springboard.plist 恢复失败：\(error.localizedDescription)")
            }
        } else {
            lines.append("[Info] 跳过 com.apple.springboard.plist（沙盒只读：\(sbProbe.detail)）")
        }

        flushCFPrefs(isGlobal: true)
        flushCFPrefs(isGlobal: false)
        UserDefaults.standard.set(0, forKey: SolariumCatalog.cachedActiveCountKey)
        return (true, "已恢复系统液态玻璃默认配置，请划掉重开目标 App 或点击「注销桌面」刷新。", lines.joined(separator: "\n"))
    }
}

// MARK: - 顶部实时液态玻璃微缩预览（iOS 27 同图案明暗自适应壁纸 + 原生搜索胶囊与 4 图标液态玻璃程序坞）

private enum SolariumAssetCache {
    static let darkWallpaper: UIImage? = load("iOS27Wallpaper", ext: "jpg")
    static let lightWallpaper: UIImage? = load("iOS27WallpaperLight", ext: "jpg")
    static let dockPhone: UIImage? = load("DockIcon_phone", ext: "png")
    static let dockSafari: UIImage? = load("DockIcon_safari", ext: "png")
    static let dockMessages: UIImage? = load("DockIcon_messages", ext: "png")
    static let dockMusic: UIImage? = load("DockIcon_music", ext: "png")

    private static func load(_ name: String, ext: String) -> UIImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }
}

private struct SolariumLivePreviewCard: View {
    @Environment(\.colorScheme) private var scheme
    @State private var cardWidth: CGFloat = 368

    let disabled: Bool
    let fallbackGray: Bool
    let dockGlassOff: Bool
    let dockSpecularOff: Bool
    let globalSpecularOff: Bool
    let outerRefractionOff: Bool
    let hdrOff: Bool
    let shadowsOff: Bool
    let dockShadowOff: Bool
    let flatIcons: Bool
    let customOptical: Bool
    let rimAlpha: Double
    let borderLineWidth: Double

    private var isDark: Bool { scheme == .dark }

    private var effectiveRimAlpha: Double {
        var v = rimAlpha
        if hdrOff { v *= 0.62 }
        if outerRefractionOff { v *= 0.45 }
        return max(0.0, min(0.85, v))
    }

    private var useNativeSearchGlass: Bool {
        !disabled && !fallbackGray && !globalSpecularOff && !outerRefractionOff && !hdrOff && !customOptical
    }

    private var useNativeDockGlass: Bool {
        !disabled && !fallbackGray && !dockGlassOff && !dockSpecularOff && !globalSpecularOff
            && !outerRefractionOff && !hdrOff && !customOptical
    }

    private var searchRim: Double {
        (disabled || fallbackGray || globalSpecularOff) ? 0 : effectiveRimAlpha
    }

    private var dockRim: Double {
        (disabled || fallbackGray || dockGlassOff || dockSpecularOff || globalSpecularOff) ? 0 : effectiveRimAlpha
    }

    private var animSignature: String {
        "\(isDark)\(disabled)\(fallbackGray)\(dockGlassOff)\(dockSpecularOff)\(globalSpecularOff)\(outerRefractionOff)\(hdrOff)\(shadowsOff)\(dockShadowOff)\(flatIcons)\(customOptical)\(Int(rimAlpha * 100))\(Int(borderLineWidth * 100))"
    }

    var body: some View {
        VStack(spacing: 18) {
            // 顶部居中：iOS 原生主屏幕「搜索」液态玻璃胶囊
            searchPill

            // 底部：iOS 原生 4 图标液态玻璃程序坞（电话 / Safari / 信息 / 音乐）
            nativeDock
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 16)
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { newWidth in
            if newWidth > 0 { cardWidth = newWidth }
        }
        .background {
            // 背景：跟随系统明暗模式自动切换 iOS 27 浅色 / 深色波形壁纸
            wallpaperBackground
        }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(isDark ? Color.white.opacity(0.20) : Color.black.opacity(0.12), lineWidth: 0.75)
        )
        .animation(.easeInOut(duration: 0.22), value: animSignature)
    }

    @ViewBuilder
    private var wallpaperBackground: some View {
        if let wp = (isDark ? SolariumAssetCache.darkWallpaper : SolariumAssetCache.lightWallpaper) {
            GeometryReader { geo in
                Image(uiImage: wp)
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
        } else {
            LinearGradient(
                colors: isDark
                    ? [
                        Color(red: 0.11, green: 0.10, blue: 0.15),
                        Color(red: 0.22, green: 0.19, blue: 0.29),
                        Color(red: 0.14, green: 0.13, blue: 0.19)
                    ]
                    : [
                        Color(red: 0.25, green: 0.23, blue: 0.22),
                        Color(red: 0.48, green: 0.45, blue: 0.43),
                        Color(red: 0.78, green: 0.75, blue: 0.73)
                    ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    @ViewBuilder
    private var searchPill: some View {
        let label = HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .semibold))
            Text("搜索")
                .font(.system(size: 12.5, weight: .medium))
        }
        .foregroundStyle(Color.white.opacity(0.94))
        .padding(.horizontal, 14)
        .padding(.vertical, 6.5)

        let shadowAlpha: Double = shadowsOff ? 0 : (isDark ? 0.24 : 0.18)
        if useNativeSearchGlass {
            label
                .glassEffect(.clear, in: Capsule())
                .shadow(color: .black.opacity(shadowAlpha), radius: 8, y: 4)
        } else {
            label
                .background {
                    parametricSurface(isDock: false, cornerRadius: 99, rimOpacity: searchRim)
                }
                .shadow(color: .black.opacity(shadowAlpha), radius: 8, y: 4)
        }
    }

    @ViewBuilder
    private var nativeDock: some View {
        // 严格还原 iOS 原生程序坞比例：图标 : 间距 : 左右边距 ≈ 1.00 : 0.50 : 0.41，同心圆角
        let dockW = min(max(cardWidth - 28, 280), 384)
        let iconSize = (dockW / 6.35).rounded()
        let hPad = (iconSize * 0.41).rounded()
        let vPad = (iconSize * 0.34).rounded()
        let iconRadius = iconSize * 0.235
        let dockRadius = min((iconSize + vPad * 2) * 0.5, iconRadius + vPad)

        let iconRow = HStack(spacing: 0) {
            dockAppIcon(SolariumAssetCache.dockPhone, size: iconSize, radius: iconRadius, fallbackSymbol: "phone.fill", fallbackBg: Color.green)
            Spacer(minLength: 8)
            dockAppIcon(SolariumAssetCache.dockSafari, size: iconSize, radius: iconRadius, fallbackSymbol: "safari.fill", fallbackBg: Color.blue)
            Spacer(minLength: 8)
            dockAppIcon(SolariumAssetCache.dockMessages, size: iconSize, radius: iconRadius, fallbackSymbol: "message.fill", fallbackBg: Color.green)
            Spacer(minLength: 8)
            dockAppIcon(SolariumAssetCache.dockMusic, size: iconSize, radius: iconRadius, fallbackSymbol: "music.note", fallbackBg: Color.white)
        }
        .padding(.horizontal, hPad)
        .padding(.vertical, vPad)
        .frame(width: dockW)

        let dockShape = RoundedRectangle(cornerRadius: dockRadius, style: .continuous)
        let shadowAlpha: Double = (shadowsOff || dockShadowOff) ? 0 : (isDark ? 0.30 : 0.22)
        if useNativeDockGlass {
            iconRow
                .glassEffect(.clear, in: dockShape)
                .shadow(color: .black.opacity(shadowAlpha), radius: 12, y: 6)
        } else {
            iconRow
                .background {
                    parametricSurface(isDock: true, cornerRadius: dockRadius, rimOpacity: dockRim)
                }
                .shadow(color: .black.opacity(shadowAlpha), radius: 12, y: 6)
        }
    }

    private func dockAppIcon(_ image: UIImage?, size: CGFloat, radius: CGFloat, fallbackSymbol: String, fallbackBg: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                ZStack {
                    fallbackBg
                    Image(systemName: fallbackSymbol)
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(fallbackBg == Color.white ? Color.black : Color.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .contrast(flatIcons ? 0.90 : 1.0)
        .saturation(flatIcons ? 0.88 : 1.0)
        .overlay {
            if !flatIcons {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.42), .white.opacity(0.06), .white.opacity(0.22)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.6
                )
            }
        }
        .shadow(color: .black.opacity(flatIcons ? 0 : (isDark ? 0.28 : 0.20)), radius: 5, y: 3)
    }

    @ViewBuilder
    private func parametricSurface(isDock: Bool, cornerRadius: CGFloat, rimOpacity: Double) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if fallbackGray {
            shape.fill(Color(uiColor: .systemGray).opacity(isDark ? 0.86 : 0.72))
        } else if disabled || (isDock && dockGlassOff) {
            shape.fill(.ultraThinMaterial)
        } else {
            shape
                .fill(.ultraThinMaterial.opacity(isDark ? 0.62 : 0.58))
                .overlay(
                    shape.fill(
                        LinearGradient(
                            colors: isDark
                                ? [.white.opacity(0.16), .white.opacity(0.03)]
                                : [.white.opacity(0.24), .white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )
                .overlay(
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                .white.opacity(min(1.0, rimOpacity * 1.50)),
                                .white.opacity(rimOpacity * 0.24),
                                .white.opacity(min(1.0, rimOpacity * 1.05))
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: rimOpacity > 0 ? max(0, borderLineWidth) : 0
                    )
                )
        }
    }
}

struct SolariumLabView: View {
    @EnvironmentObject private var state: AppState
    @State private var accessible = true
    @State private var springBoardWritable = true
    @State private var springBoardNote = ""
    @State private var toggles: [String: Bool] = [:]
    @State private var customSpecular = false
    @State private var specularOpacity: Double = 0.10
    @State private var customBorder = false
    @State private var borderOpacity: Double = 0.05
    @State private var customWidth = false
    @State private var borderWidth: Double = 0.0
    @State private var hasBackup = false
    @State private var busy = false
    @State private var statusOK = true
    @State private var statusText = ""
    @State private var logText = ""
    @State private var showFallback = false
    @State private var showLog = false
    @State private var showRespringConfirm = false
    @State private var showRespring = false

    private var allForceAppsOn: Bool {
        SolariumCatalog.forceAppSwitches.allSatisfy { toggles[$0.key] == true }
    }

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            ScrollView {
                VStack(spacing: 16) {
                    livePreviewSection
                    presetBar
                    forceAppsCard
                    opticalCard
                    surfaceCard
                    fallbackCard
                    actionCard
                    if !statusText.isEmpty {
                        resultBanner
                    }
                    if !logText.isEmpty {
                        logCard
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 34)
            }
            .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("系统液态玻璃")
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    GKHaptic.light()
                    reload()
                } label: {
                    if busy { ProgressView().controlSize(.small) }
                    else { Image(systemName: "arrow.clockwise") }
                }
                .disabled(busy)
            }
        }
        .task { reload() }
        .onChange(of: state.sandboxRoute) { _, _ in
            reload()
        }
        .alert("注销刷新桌面？", isPresented: $showRespringConfirm) {
            Button("取消", role: .cancel) {}
            Button("立即注销") {
                GKHaptic.soft()
                showRespring = true
            }
        } message: {
            Text("将通过软注销（NeoSpring）刷新 SpringBoard，屏幕会短暂黑屏并返回锁屏界面，不会影响任何个人数据。\n\n若当前系统构建不支持软注销，可随时取消并改用强制重启（依次按音量+、音量-，再长按电源键）。")
        }
        .fullScreenCover(isPresented: $showRespring) {
            NeoSpringView()
        }
    }

    private var livePreviewSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SolariumLivePreviewCard(
                disabled: toggles["com.apple.SwiftUI.DisableSolarium"] == true,
                fallbackGray: toggles["UISolariumForceFallback"] == true,
                dockGlassOff: toggles["SBDisableGlassDock"] == true,
                dockSpecularOff: toggles["SBDisableDockSpecular"] == true,
                globalSpecularOff: toggles["SBDisableSpecularEverywhere"] == true,
                outerRefractionOff: toggles["SolariumDisableOuterRefraction"] == true,
                hdrOff: toggles["SolariumAllowHDR"] == true,
                shadowsOff: toggles["SBExcludeAllClearGlassShadows"] == true,
                dockShadowOff: toggles["SBExcludeDockShadow"] == true,
                flatIcons: toggles["SBUseFlatIconsEverywhere"] == true,
                customOptical: customSpecular || customBorder || customWidth,
                rimAlpha: customSpecular ? specularOpacity : 0.38,
                borderLineWidth: customWidth ? borderWidth : 1.25
            )
            Text("强开三键适用于采用系统原生控件的旧版或未适配 App；首次修改自动留存基线，随时可一键恢复（方案参考 Facet / Samae / plug）。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 4)
        }
    }

    private var presetBar: some View {
        GKGlassContainer(spacing: 8) {
            HStack(spacing: 8) {
                presetButton("强开老 App", icon: "wand.and.stars", tint: .blue) {
                    for item in SolariumCatalog.forceAppSwitches { toggles[item.key] = true }
                    toggles["com.apple.SwiftUI.DisableSolarium"] = false
                    toggles["UISolariumForceFallback"] = false
                }
                presetButton("极简去亮边", icon: "sparkles", tint: .cyan) {
                    if springBoardWritable {
                        toggles["SBDisableSpecularEverywhere"] = true
                        toggles["SBExcludeAllClearGlassShadows"] = true
                    }
                    toggles["SolariumDisableOuterRefraction"] = true
                    toggles["SolariumAllowHDR"] = true
                }
                presetButton("清空勾选", icon: "arrow.counterclockwise", tint: .orange) {
                    for item in SolariumCatalog.allSwitches { toggles[item.key] = false }
                    customSpecular = false
                    customBorder = false
                    customWidth = false
                }
            }
        }
    }

    private func presetButton(_ title: String, icon: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button {
            GKHaptic.light()
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84)) {
                action()
            }
        } label: {
            Label(title, systemImage: icon)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .gkGlassCapsule(interactive: true, clear: true, tint: tint.opacity(0.12))
        }
        .buttonStyle(.plain)
        .disabled(busy)
    }

    private var forceAppsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("老 App / 拒适配 App 强开（3 键）", systemImage: "wand.and.stars")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button(allForceAppsOn ? "全部关闭" : "一键全开") {
                    GKHaptic.light()
                    let target = !allForceAppsOn
                    for item in SolariumCatalog.forceAppSwitches {
                        toggles[item.key] = target
                    }
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.glass)
                .controlSize(.mini)
                .disabled(busy)
            }

            switchList(SolariumCatalog.forceAppSwitches)
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 24, interactive: false)
    }

    private var opticalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("亮边高光与光学质感精调", systemImage: "sun.max.fill")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 6)
                springBoardAccessBadge
            }

            if accessible && !springBoardWritable {
                springBoardReadOnlyBanner
            }

            switchList(SolariumCatalog.opticalSwitches)

            VStack(alignment: .leading, spacing: 10) {
                Toggle("自定义悬浮玻璃高光不透明度", isOn: $customSpecular)
                    .font(.footnote.weight(.medium))
                    .tint(.cyan)
                if customSpecular {
                    HStack {
                        Slider(value: $specularOpacity, in: 0...1, step: 0.02)
                            .tint(.cyan)
                        Text(String(format: "%.2f", specularOpacity))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }

                Divider().opacity(0.4)

                Toggle("自定义非聚焦边框不透明度", isOn: $customBorder)
                    .font(.footnote.weight(.medium))
                    .tint(.cyan)
                if customBorder {
                    HStack {
                        Slider(value: $borderOpacity, in: 0...1, step: 0.02)
                            .tint(.cyan)
                        Text(String(format: "%.2f", borderOpacity))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }

                Divider().opacity(0.4)

                Toggle("自定义非聚焦边框线宽（0.0 彻底去边）", isOn: $customWidth)
                    .font(.footnote.weight(.medium))
                    .tint(.cyan)
                if customWidth {
                    HStack {
                        Slider(value: $borderWidth, in: 0...2, step: 0.05)
                            .tint(.cyan)
                        Text(String(format: "%.2f", borderWidth))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }
            }
            .padding(12)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 24, interactive: false)
    }

    private var surfaceCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label("桌面与锁屏玻璃细节", systemImage: "apps.iphone")
                    .font(.subheadline.weight(.semibold))
                Spacer(minLength: 6)
                springBoardAccessBadge
            }
            if accessible && !springBoardWritable {
                springBoardReadOnlyBanner
            }
            switchList(SolariumCatalog.surfaceSwitches)
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 24, interactive: false)
    }

    @ViewBuilder
    private var springBoardAccessBadge: some View {
        if accessible {
            Text(springBoardWritable ? "SpringBoard 可写" : "沙盒只读")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(springBoardWritable ? Color.green : Color.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    (springBoardWritable ? Color.green : Color.orange).opacity(0.14),
                    in: Capsule()
                )
        }
    }

    private var springBoardReadOnlyBanner: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "lock.shield.fill")
                .font(.caption)
                .foregroundStyle(.orange)
                .padding(.top, 1)
            Text("当前沙盒环境对 com.apple.springboard.plist 无写权限（\(springBoardNote.isEmpty ? "EPERM" : springBoardNote)），标记「需无沙盒」的桌面 / 锁屏开关仅在无沙盒环境（如 TrollStore）生效。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.22), lineWidth: 0.65)
        )
    }

    private var fallbackCard: some View {
        DisclosureGroup(isExpanded: $showFallback) {
            VStack(alignment: .leading, spacing: 8) {
                Text("以下选项用于临时对比或回退系统液态玻璃外观，一般用户无需开启。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 4)
                switchList(SolariumCatalog.fallbackSwitches)
            }
        } label: {
            Label("反向降级与关闭选项（进阶）", systemImage: "slider.horizontal.below.square.filled.and.square")
                .font(.subheadline.weight(.semibold))
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 22, interactive: false)
    }

    private func switchList(_ items: [SolariumSwitchSpec]) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { idx, item in
                let locked = item.isSpringBoard && !springBoardWritable
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(item.title)
                                .font(.footnote.weight(.medium))
                            if locked {
                                Text("需无沙盒")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Color.orange.opacity(0.14), in: Capsule())
                            }
                        }
                        Text(item.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let warn = item.warning {
                            Text(warn)
                                .font(.caption2)
                                .foregroundStyle(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Spacer(minLength: 8)
                    Toggle(item.title, isOn: Binding(
                        get: { toggles[item.key] == true },
                        set: { toggles[item.key] = $0 }
                    ))
                    .labelsHidden()
                    .tint(.blue)
                    .disabled(busy || locked)
                }
                .opacity(locked ? 0.56 : 1.0)
                .padding(.vertical, 9)
                .padding(.horizontal, 12)
                if idx < items.count - 1 {
                    Divider().opacity(0.4).padding(.leading, 12)
                }
            }
        }
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.65)
        )
    }

    private var actionCard: some View {
        VStack(spacing: 10) {
            GKGlassContainer(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        GKHaptic.soft()
                        applyNow()
                    } label: {
                        Label(busy ? "处理中…" : "应用更改", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(busy || !accessible)

                    Button {
                        GKHaptic.soft()
                        restoreNow()
                    } label: {
                        Label("恢复默认", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .tint(.orange)
                    .disabled(busy || !accessible)
                }
            }

            Button {
                GKHaptic.light()
                showRespringConfirm = true
            } label: {
                Label("注销桌面（刷新 SpringBoard）", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .tint(.cyan)
            .disabled(busy)
        }
    }

    private var resultBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: statusOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(statusOK ? Color.green : Color.orange)
                Text(statusText)
                    .font(.footnote)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            if statusOK {
                Button {
                    GKHaptic.light()
                    showRespringConfirm = true
                } label: {
                    Label("立即注销桌面", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.glass)
                .controlSize(.small)
                .tint(.cyan)
            }
        }
        .padding(14)
        .gkGlassSurface(cornerRadius: 20, interactive: false, tint: (statusOK ? Color.green : Color.orange).opacity(0.12))
    }

    private var logCard: some View {
        DisclosureGroup(isExpanded: $showLog) {
            Text(logText)
                .font(.caption2.monospaced())
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 6)
        } label: {
            Label("写入日志", systemImage: "terminal")
                .font(.subheadline.weight(.semibold))
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 22, interactive: false)
    }

    private func reload() {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let snap = SolariumStoreEngine.load()
            DispatchQueue.main.async {
                accessible = snap.accessible
                springBoardWritable = snap.springBoardWritable
                springBoardNote = snap.springBoardNote
                toggles = snap.toggles
                customSpecular = snap.customSpecularOpacity
                specularOpacity = snap.specularOpacity
                customBorder = snap.customBorderOpacity
                borderOpacity = snap.borderOpacity
                customWidth = snap.customBorderWidth
                borderWidth = snap.borderWidth
                hasBackup = snap.hasBackup
                if !snap.accessible {
                    statusOK = false
                    statusText = snap.note
                }
                busy = false
            }
        }
    }

    private func applyNow() {
        guard !busy else { return }
        busy = true
        let curToggles = toggles
        let cs = customSpecular, so = specularOpacity
        let cb = customBorder, bo = borderOpacity
        let cw = customWidth, bw = borderWidth
        DispatchQueue.global(qos: .userInitiated).async {
            let res = SolariumStoreEngine.apply(
                toggles: curToggles,
                customSpecular: cs, specularOpacity: so,
                customBorder: cb, borderOpacity: bo,
                customWidth: cw, borderWidth: bw
            )
            let snap = SolariumStoreEngine.load()
            DispatchQueue.main.async {
                statusOK = res.ok
                statusText = res.message
                logText = res.log
                springBoardWritable = snap.springBoardWritable
                springBoardNote = snap.springBoardNote
                toggles = snap.toggles
                hasBackup = snap.hasBackup
                busy = false
                if res.ok { GKHaptic.success() } else { GKHaptic.error() }
            }
        }
    }

    private func restoreNow() {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let res = SolariumStoreEngine.restoreDefaults()
            let snap = SolariumStoreEngine.load()
            DispatchQueue.main.async {
                statusOK = res.ok
                statusText = res.message
                logText = res.log
                springBoardWritable = snap.springBoardWritable
                springBoardNote = snap.springBoardNote
                toggles = snap.toggles
                customSpecular = snap.customSpecularOpacity
                specularOpacity = snap.specularOpacity
                customBorder = snap.customBorderOpacity
                borderOpacity = snap.borderOpacity
                customWidth = snap.customBorderWidth
                borderWidth = snap.borderWidth
                hasBackup = snap.hasBackup
                busy = false
                if res.ok { GKHaptic.success() } else { GKHaptic.error() }
            }
        }
    }
}
