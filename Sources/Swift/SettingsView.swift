//
//  SettingsView.swift
//  玻璃大王 —— 原生 iOS 26 液态玻璃设置、作者主页（GitHub & 酷安）、沙盒通道与工具中心
//

import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var updater: UpdateChecker
    @AppStorage("ZBPreferWorseQuery") private var preferWorseQuery = false
    @AppStorage(UpdateChecker.autoCheckKey) private var autoCheckUpdates = true
    @AppStorage(GKAuroraTheme.storageKey) private var auroraThemeRaw = GKAuroraTheme.skyBlue.rawValue

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            ScrollView {
                VStack(spacing: 18) {
                    brandAndLinksSection
                    sandboxSection
                    appearanceSection
                    backupSection
                    helpAndDiagnosticsSection
                    openSourceSection
                    updateSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 34)
            }
            .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("设置")
        .navigationBarTitleDisplayMode(.large)
    }

    // MARK: - 1. 品牌与作者主页

    private var brandAndLinksSection: some View {
        settingsSection(
            footer: "所有配置均仅在本地完成修改，不收集或上传任何个人与账号数据，项目基于 GPL-3.0 免费开源。"
        ) {
            HStack(spacing: 14) {
                GKAppLogoMark(size: 62)
                VStack(alignment: .leading, spacing: 4) {
                    Text(GKBrand.name)
                        .font(.title3.bold())
                    Text("版本 \(GKBrand.version)（Build \(GKBrand.build)）")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("Liquid Glass for iOS & iPadOS · GPL-3.0")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 15)

            rowDivider(leading: 16)

            Link(destination: GKBrand.repoURL) {
                HStack(spacing: 12) {
                    GKGitHubIcon()
                    Text("GitHub 仓库")
                        .font(.body)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Text(GKBrand.repoDisplay)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            rowDivider(leading: 55)

            Link(destination: GKBrand.coolapkURL) {
                HStack(spacing: 12) {
                    GKCoolapkIcon()
                    Text("CoolApk主页")
                        .font(.body)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    Text(GKBrand.coolapkDisplay)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Image(systemName: "arrow.up.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 2. 沙盒通道

    private var sandboxSection: some View {
        settingsSection(
            header: "沙盒通道",
            footer: state.sandboxDetail.isEmpty ? nil : "[\(state.sandboxRoute)] \(state.sandboxDetail)"
        ) {
            HStack(spacing: 12) {
                iconBadge("bolt.shield.fill", colors: [.cyan, .blue])
                Text("默认通道")
                    .font(.body)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Menu {
                    Button {
                        if preferWorseQuery {
                            GKHaptic.light()
                            preferWorseQuery = false
                            ZBBackend.shared().resetGrantCache()
                            state.refreshSandboxAndInstalled()
                        }
                    } label: {
                        if !preferWorseQuery {
                            Label("hotd0g（推荐，含免 iCloud 兜底）", systemImage: "checkmark")
                        } else {
                            Text("hotd0g（推荐，含免 iCloud 兜底）")
                        }
                    }
                    Button {
                        if !preferWorseQuery {
                            GKHaptic.light()
                            preferWorseQuery = true
                            ZBBackend.shared().resetGrantCache()
                            state.refreshSandboxAndInstalled()
                        }
                    } label: {
                        if preferWorseQuery {
                            Label("worse_query（仅旧版 App Group）", systemImage: "checkmark")
                        } else {
                            Text("worse_query（仅旧版 App Group）")
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(preferWorseQuery ? "worse_query" : "hotd0g（推荐）")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                    .overlay(
                        Capsule().strokeBorder(Color.primary.opacity(0.09), lineWidth: 0.65)
                    )
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 11)

            rowDivider(leading: 55)

            HStack(spacing: 12) {
                iconBadge(
                    "antenna.radiowaves.left.and.right",
                    colors: state.sandboxOK ? [.green, .mint] : [.orange, .yellow]
                )
                Text("当前状态")
                    .font(.body)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                HStack(spacing: 6) {
                    if state.probingSandbox {
                        ProgressView().controlSize(.small)
                    } else {
                        GKPulseDot(color: state.sandboxOK ? .green : .orange, active: false)
                    }
                    Text(state.probingSandbox ? "检测中…" : (state.sandboxOK ? "已连接" : "未连接"))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(state.probingSandbox ? Color.secondary : (state.sandboxOK ? Color.green : Color.orange))
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)

            rowDivider(leading: 55)

            navRow("沙盒 Token 缓存", icon: "key.horizontal.fill", colors: [.indigo, .purple]) {
                SandboxTokenView()
            }

            rowDivider(leading: 55)

            navRow("沙盒高级诊断", icon: "slider.horizontal.3", colors: [.blue, .indigo]) {
                SandboxSettingsView()
            }
        }
    }

    // MARK: - 3. 外观（实时折射预览极光色调）

    private var appearanceSection: some View {
        settingsSection(
            header: "外观",
            footer: "切换应用背景的静态极光折射色调；零模糊渲染，不影响续航。"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    iconBadge("paintpalette.fill", colors: [.pink, .orange])
                    Text("氛围光晕色调")
                        .font(.body)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 0)
                }

                HStack(spacing: 10) {
                    ForEach(GKAuroraTheme.allCases) { theme in
                        let selected = (auroraThemeRaw == theme.rawValue)
                        Button {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.85)) {
                                auroraThemeRaw = theme.rawValue
                            }
                        } label: {
                            VStack(spacing: 7) {
                                Circle()
                                    .fill(LinearGradient(
                                        colors: theme.colors,
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ))
                                    .frame(width: 32, height: 32)
                                    .overlay {
                                        if selected {
                                            Circle()
                                                .strokeBorder(Color.primary, lineWidth: 2)
                                                .padding(-3)
                                        }
                                    }
                                Text(theme.title)
                                    .font(.caption2.weight(selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? Color.primary : Color.secondary)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                selected ? Color.primary.opacity(0.075) : Color.clear,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                            )
                            .overlay {
                                if selected {
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.65)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 14)
        }
    }

    // MARK: - 4. 数据保护

    private var backupSection: some View {
        settingsSection(
            header: "数据保护",
            footer: "首次修改前自动备份到 Documents/Backups；支持 iCloud 云盘自动镜像及 .gkbackup 备份包导出导入。"
        ) {
            navRow("备份与恢复", icon: "externaldrive.badge.icloud", colors: [.blue, .cyan]) {
                BackupView()
            }
        }
    }

    // MARK: - 5. 帮助与诊断

    private var helpAndDiagnosticsSection: some View {
        settingsSection(header: "帮助与诊断") {
            navRow("常见问题与本机自查", icon: "checklist", colors: [.teal, .green]) {
                FAQView()
            }

            rowDivider(leading: 55)

            navRow("系统兼容性", value: "iOS / iPadOS 26.0+", icon: "checkmark.shield.fill", colors: [.cyan, .blue]) {
                CompatibilityView()
            }

            rowDivider(leading: 55)

            navRow("重签安装指南", icon: "questionmark.circle.fill", colors: [.indigo, .blue]) {
                InstallGuideView()
            }

            rowDivider(leading: 55)

            ExportLogRow(styledCardRow: true)
        }
    }

    // MARK: - 6. 开源声明

    private var openSourceSection: some View {
        settingsSection(
            header: "开源声明",
            footer: "感谢所有开源社区开发者的研究与代码贡献；点击上方查看完整作者署名、上游仓库链接与 GPL-3.0 许可证。"
        ) {
            navRow("开源致谢与原作者列表", icon: "heart.text.square.fill", colors: [.pink, .red]) {
                CreditsView()
            }
        }
    }

    // MARK: - 7. 软件更新（置于设置页最底部）

    private var updateSection: some View {
        settingsSection(header: "软件更新") {
            Button {
                GKHaptic.light()
                if let release = updater.availableRelease {
                    updater.presentedRelease = release
                } else {
                    Task { await updater.checkNow(silent: false) }
                }
            } label: {
                HStack(spacing: 12) {
                    iconBadge("arrow.triangle.2.circlepath", colors: [.blue, .cyan])
                    Text("检查更新")
                        .font(.body)
                        .foregroundStyle(.primary)
                    Spacer(minLength: 8)
                    updateStatusTrailing
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(updater.isChecking)

            rowDivider(leading: 55)

            HStack(spacing: 12) {
                iconBadge("bell.badge.fill", colors: [.cyan, .teal])
                Text("启动时自动检查更新")
                    .font(.body)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                Toggle("启动时自动检查更新", isOn: $autoCheckUpdates)
                    .labelsHidden()
                    .tint(.cyan)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)

            if case .failed(let message) = updater.status {
                rowDivider(leading: 55)
                VStack(alignment: .leading, spacing: 6) {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.orange)
                    Link(destination: GKBrand.releasesURL) {
                        Label("直接前往 GitHub Releases 页面", systemImage: "arrow.up.right")
                            .font(.caption.weight(.medium))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
            }
        }
    }

    // MARK: - 液态玻璃设置卡片构建器

    private func settingsSection<Content: View>(
        header: String? = nil,
        footer: String? = nil,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            if let header {
                Text(header)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 14)
            }

            VStack(spacing: 0) {
                content()
            }
            .gkGlassSurface(cornerRadius: 24, interactive: false)

            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
            }
        }
    }

    private func navRow<Destination: View>(
        _ title: String,
        value: String? = nil,
        icon: String,
        colors: [Color],
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                iconBadge(icon, colors: colors)
                Text(title)
                    .font(.body)
                    .foregroundStyle(.primary)
                Spacer(minLength: 8)
                if let value {
                    Text(value)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func iconBadge(_ systemName: String, colors: [Color]) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 28, height: 28)
            Image(systemName: systemName)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.white)
        }
    }

    private func rowDivider(leading: CGFloat) -> some View {
        Divider()
            .opacity(0.42)
            .padding(.leading, leading)
    }

    @ViewBuilder
    private var updateStatusTrailing: some View {
        switch updater.status {
        case .checking:
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text("检查中…")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        case .available(let release):
            HStack(spacing: 5) {
                Circle().fill(Color.blue).frame(width: 7, height: 7)
                Text("发现 \(release.tagName)")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.blue)
            }
        case .upToDate:
            Text("已是最新")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.green)
        case .failed:
            Text("重试")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.orange)
        case .idle:
            Text("v\(GKBrand.version)")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - 沙盒 Token

struct SandboxTokenView: View {
    @State private var entries: [(path: String, handle: Int64)] = []
    @State private var lastRoute = "none"

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
                Section {
                    LabeledContent("当前通道", value: UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery") ? "worse_query" : "hotd0g")
                    LabeledContent("最近命中", value: lastRoute)
                    LabeledContent("已缓存句柄", value: "\(entries.count)")
                } footer: {
                    Text("授权句柄在当前进程生命期内复用，清空后下次操作会重新申请。")
                }

                Section("已授权路径") {
                    if entries.isEmpty {
                        Text("暂无缓存句柄。对任意应用执行检查或开启后会显示在这里。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.path)
                                    .font(.footnote.monospaced())
                                    .textSelection(.enabled)
                                Text("handle \(entry.handle)")
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        ZBBackend.shared().resetGrantCache()
                        reload()
                    } label: {
                        Label("清空授权缓存", systemImage: "trash")
                    }
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("沙盒 Token")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: reload)
    }

    private func reload() {
        lastRoute = ZBBackend.shared().lastRoute()
        var list: [(String, Int64)] = []
        let raw = ZBBackend.shared().grantedEntries() as NSArray
        for case let d as NSDictionary in raw {
            let p = d["path"] as? String ?? "?"
            let h = (d["handle"] as? NSNumber)?.int64Value ?? -1
            list.append((p, h))
        }
        entries = list
    }
}

// MARK: - 沙盒高级设置

struct SandboxSettingsView: View {
    @EnvironmentObject private var state: AppState
    @AppStorage("ZBPreferWorseQuery") private var preferWorseQuery = false
    @State private var entriesCount = 0
    @State private var lastRoute = "none"
    @State private var diagnosticText = ""

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
                Section("访问模式") {
                    Picker("通道模式", selection: $preferWorseQuery) {
                        Text("hotd0g（默认）").tag(false)
                        Text("worse_query（降级）").tag(true)
                    }
                    .onChange(of: preferWorseQuery) { _, _ in
                        ZBBackend.shared().resetGrantCache()
                        state.refreshSandboxAndInstalled()
                        reload()
                    }
                    Text(preferWorseQuery
                         ? "仅使用 worse_query（需要签名含真实可用的 App Group，且系统不高于 iOS 27.3 beta 1）。"
                         : "优先 hotd0g（优先 iCloud 云盘载体，未开启 iCloud 时自动回退本地 Documents 载体），失败时回退 worse_query。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("实时诊断") {
                    Text(diagnosticText.isEmpty ? "读取中…" : diagnosticText)
                        .font(.footnote.monospaced())
                        .textSelection(.enabled)
                    LabeledContent("通道详情", value: state.sandboxDetail.isEmpty ? "待检测" : state.sandboxDetail)
                    LabeledContent("最近命中", value: lastRoute)
                    LabeledContent("已缓存句柄", value: "\(entriesCount)")
                }

                Section {
                    Button {
                        ZBBackend.shared().resetGrantCache()
                        state.refreshSandboxAndInstalled()
                        reload()
                    } label: {
                        Label("清空缓存并重新检测", systemImage: "arrow.clockwise")
                    }
                    ExportLogRow()
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("沙盒设置")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .onAppear(perform: reload)
    }

    private func reload() {
        let backend = ZBBackend.shared()
        diagnosticText = backend.diagnostic()
        lastRoute = backend.lastRoute()
        entriesCount = (backend.grantedEntries() as NSArray).count
    }
}

// MARK: - 兼容性与安装指南

struct CompatibilityView: View {
    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
                Section("系统与机型") {
                    LabeledContent("最低系统", value: "iOS / iPadOS 26.0")
                    LabeledContent("适配设备", value: "iOS, iPadOS")
                    LabeledContent("当前系统", value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
                }
                Section("使用前提") {
                    tipRow("重签权限保持默认留空", "使用 SideStore / LiveContainer / 个人或企业证书重签时，无需勾选额外权限。")
                    tipRow("共享证书包名说明", "默认保持 \(GKBrand.bundleID)；若共享证书导致连接失败，可将 Bundle ID 改为证书对应包名后重签。")
                    tipRow("免 iCloud 兜底已内置", "推荐开启 iCloud 云盘以获最佳兼容性；未开启时本工具会自动尝试本地载体兜底。")
                    tipRow("先启动并彻底退出目标应用", "确保目标 App 至少登录进过首页，修改前从后台上滑彻底关闭。")
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("系统兼容性")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func tipRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.semibold))
            Text(detail).font(.footnote).foregroundStyle(.secondary)
        }
        .padding(.vertical, 2)
    }
}

struct InstallGuideView: View {
    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
                Section("重签安装步骤") {
                    guideRow("1", "通过 SideStore、LiveContainer 或证书签名工具对 GlassKing.ipa 重签并安装。")
                    guideRow("2", "重签时保持 Entitlements 默认留空，不要额外添加多余权限。")
                    guideRow("3", "默认保持 Bundle ID 为 \(GKBrand.bundleID)；若使用共享证书出现连接失败，改为证书对应包名重新安装。")
                }
                Section("日常使用步骤") {
                    guideRow("1", "打开目标应用并登录进入首页，随后从后台上滑彻底关闭。")
                    guideRow("2", "打开「玻璃大王」，在首页选择对应应用（TikTok 区分国际版与亚太版），点开液态玻璃开关。")
                    guideRow("3", "TikTok 开启后可按需开启「防还原保护」防止重启被刷回；X 与 Instagram 支持在详情页按账号独立设置。")
                    guideRow("4", "重新打开目标应用即可享受液态玻璃界面。")
                }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("重签安装指南")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
    }

    private func guideRow(_ idx: String, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(idx)
                .font(.footnote.bold().monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 18, alignment: .leading)
            Text(text).font(.subheadline)
        }
        .padding(.vertical, 2)
    }
}
