//
//  SolariumLabView.swift
//  玻璃大王 —— 系统级 Solarium 全局液态玻璃强开与光学精调实验室（含实时预览与情景预设）
//
//  偏好键目录、实时预览设计与 cfprefsd 刷新机制参考
//  huami1314/Facet（GPL-3.0）、Mikasa-san/Samae（GPL-3.0）与 cobradagoat/plug（GPL-3.0）。
//

import SwiftUI
import UIKit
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
            warning: "在 iOS 27+ 上全局关闭 Solarium 可能导致控制中心出现少量排版异常，如遇异常点击「恢复默认」即可。"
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

    static func flushCFPrefs(domain: String?) {
        guard let flush = cfPrefsFlush else { return }
        if let domain {
            flush(domain as CFString, kCFPreferencesCurrentUser)
        } else {
            flush(kCFPreferencesAnyApplication, kCFPreferencesCurrentUser)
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

    private static func readPlist(at path: String) -> [String: Any]? {
        guard let data = FileManager.default.contents(atPath: path),
              let obj = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = obj as? [String: Any] else { return nil }
        return dict
    }

    private static func writeVerifiedPlist(_ dict: [String: Any], to path: String) throws {
        let data = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
        try data.write(to: URL(fileURLWithPath: path), options: .atomic)
        guard let verify = FileManager.default.contents(atPath: path), verify == data else {
            throw NSError(domain: "SolariumLab", code: 2, userInfo: [NSLocalizedDescriptionKey: "写入后回读校验不一致"])
        }
    }

    struct Snapshot {
        let accessible: Bool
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
        flushCFPrefs(domain: nil)
        let dict = readPlist(at: globalPlistPath) ?? [:]
        var map: [String: Bool] = [:]
        var active = 0
        for item in SolariumCatalog.allSwitches {
            let mainMatch: Bool
            if let num = dict[item.key] as? NSNumber {
                mainMatch = (num.boolValue == item.onBoolValue)
            } else {
                mainMatch = false
            }
            var on = mainMatch
            for c in item.companionKeys {
                if let cn = dict[c] as? NSNumber {
                    on = on && (cn.boolValue == item.onBoolValue)
                } else {
                    on = false
                }
            }
            map[item.key] = on
            if on { active += 1 }
        }
        let specNum = dict[SolariumCatalog.specularOpacityKey] as? NSNumber
        let borderNum = dict[SolariumCatalog.borderOpacityKey] as? NSNumber
        let widthNum = dict[SolariumCatalog.borderWidthKey] as? NSNumber
        if specNum != nil { active += 1 }
        if borderNum != nil { active += 1 }
        if widthNum != nil { active += 1 }
        UserDefaults.standard.set(active, forKey: SolariumCatalog.cachedActiveCountKey)

        return Snapshot(
            accessible: true,
            toggles: map,
            customSpecularOpacity: specNum != nil,
            specularOpacity: specNum?.doubleValue ?? 0.10,
            customBorderOpacity: borderNum != nil,
            borderOpacity: borderNum?.doubleValue ?? 0.05,
            customBorderWidth: widthNum != nil,
            borderWidth: widthNum?.doubleValue ?? 0.0,
            hasBackup: hasBackup,
            activeCount: active,
            note: "已读取全局偏好（.GlobalPreferences.plist）"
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
        flushCFPrefs(domain: nil)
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
        var changedCount = 0

        for item in SolariumCatalog.allSwitches {
            let want = toggles[item.key] == true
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
                        lines.append("  \(k) = \(item.onBoolValue ? "true" : "false")")
                    } else {
                        global.removeValue(forKey: k)
                        lines.append("  \(k) = <移除>")
                    }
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
            lines.append("  \(SolariumCatalog.specularOpacityKey) = \(specRounded)")
            changedCount += 1
        } else if global[SolariumCatalog.specularOpacityKey] != nil {
            global.removeValue(forKey: SolariumCatalog.specularOpacityKey)
            lines.append("  \(SolariumCatalog.specularOpacityKey) = <移除>")
            changedCount += 1
        }

        let borderRounded = (borderOpacity * 100).rounded() / 100
        if customBorder {
            global[SolariumCatalog.borderOpacityKey] = borderRounded
            lines.append("  \(SolariumCatalog.borderOpacityKey) = \(borderRounded)")
            changedCount += 1
        } else if global[SolariumCatalog.borderOpacityKey] != nil {
            global.removeValue(forKey: SolariumCatalog.borderOpacityKey)
            lines.append("  \(SolariumCatalog.borderOpacityKey) = <移除>")
            changedCount += 1
        }

        let widthRounded = (borderWidth * 100).rounded() / 100
        if customWidth {
            global[SolariumCatalog.borderWidthKey] = widthRounded
            lines.append("  \(SolariumCatalog.borderWidthKey) = \(widthRounded)")
            changedCount += 1
        } else if global[SolariumCatalog.borderWidthKey] != nil {
            global.removeValue(forKey: SolariumCatalog.borderWidthKey)
            lines.append("  \(SolariumCatalog.borderWidthKey) = <移除>")
            changedCount += 1
        }

        do {
            try writeVerifiedPlist(global, to: globalPlistPath)
            flushCFPrefs(domain: nil)
            flushCFPrefs(domain: "com.apple.springboard")
            lines.append("已写入并回读校验 .GlobalPreferences.plist，已刷新 cfprefsd 缓存。")
        } catch {
            return (false, "写入全局偏好失败：\(error.localizedDescription)", lines.joined(separator: "\n"))
        }

        // 尽力同步写入 com.apple.springboard.plist（沙盒不可写时静默跳过，不影响全局生效）。
        if !sbChanges.isEmpty, var sb = readPlist(at: springBoardPlistPath) {
            for (k, v) in sbChanges {
                if let b = v { sb[k] = b } else { sb.removeValue(forKey: k) }
            }
            if (try? writeVerifiedPlist(sb, to: springBoardPlistPath)) != nil {
                flushCFPrefs(domain: "com.apple.springboard")
                lines.append("已同步写入 com.apple.springboard.plist。")
            }
        }

        BackupStore.syncAfterOperation()
        return (true, "已应用系统液态玻璃配置（变更 \(changedCount) 项）。重启目标 App 生效，桌面/亮边调整需重启设备后生效。", lines.joined(separator: "\n"))
    }

    static func restoreDefaults() -> (ok: Bool, message: String, log: String) {
        var lines: [String] = ["正在恢复系统液态玻璃原始配置…"]
        guard grantLibraryAccess() else {
            return (false, "无法访问系统全局偏好目录，请确认 hotd0g 通道已连接。", lines.joined(separator: "\n"))
        }
        flushCFPrefs(domain: nil)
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
                lines.append("  还原 \(k) = 原始值")
            } else {
                global.removeValue(forKey: k)
                lines.append("  移除 \(k)")
            }
        }

        do {
            try writeVerifiedPlist(global, to: globalPlistPath)
            flushCFPrefs(domain: nil)
            flushCFPrefs(domain: "com.apple.springboard")
            lines.append("已恢复并回读校验 .GlobalPreferences.plist。")
        } catch {
            return (false, "恢复失败：\(error.localizedDescription)", lines.joined(separator: "\n"))
        }

        if var sb = readPlist(at: springBoardPlistPath) {
            for k in allKeys where k.hasPrefix("SB") {
                sb.removeValue(forKey: k)
            }
            _ = try? writeVerifiedPlist(sb, to: springBoardPlistPath)
            flushCFPrefs(domain: "com.apple.springboard")
        }

        UserDefaults.standard.set(0, forKey: SolariumCatalog.cachedActiveCountKey)
        return (true, "已恢复系统液态玻璃默认配置，重启目标 App 或重启设备后生效。", lines.joined(separator: "\n"))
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
                    toggles["SBDisableSpecularEverywhere"] = true
                    toggles["SolariumDisableOuterRefraction"] = true
                    toggles["SolariumAllowHDR"] = true
                    toggles["SBExcludeAllClearGlassShadows"] = true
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
            Label("亮边高光与光学质感精调", systemImage: "sun.max.fill")
                .font(.subheadline.weight(.semibold))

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
            Label("桌面与锁屏玻璃细节", systemImage: "apps.iphone")
                .font(.subheadline.weight(.semibold))
            switchList(SolariumCatalog.surfaceSwitches)
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 24, interactive: false)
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
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.title)
                            .font(.footnote.weight(.medium))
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
                    .disabled(busy)
                }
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
    }

    private var resultBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: statusOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(statusOK ? Color.green : Color.orange)
            Text(statusText)
                .font(.footnote)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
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
