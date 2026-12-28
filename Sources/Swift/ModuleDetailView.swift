//
//  ModuleDetailView.swift
//  玻璃大王 —— 单应用液态玻璃控制台（含实时底栏预览、TikTok 防还原、X/IG 多账号、小红书双模式）
//

import SwiftUI
import UIKit

struct ModuleDetailView: View {
    @EnvironmentObject private var state: AppState
    let module: AppModule

    @State private var option: Int = 0
    @State private var xhsMode: Int = 1
    @State private var isOn: Bool = false
    @State private var selectedAccount: String = ""
    @State private var showXHSConfirm: Bool = false
    @State private var showDetails: Bool = false
    @State private var showLogs: Bool = false
    @State private var showFullLog: Bool = false
    @State private var copiedLog: Bool = false

    private var stateKey: String { "ZBEnabled_\(module.id)" }
    private var accent: Color { module.colors.first ?? .accentColor }
    private var moduleInfo: [String: Any] { state.moduleInfo[module.id] ?? [:] }
    private var outcome: OperationOutcome? { state.outcomes[module.id] }
    private var running: Bool { state.isRunning(module) }
    private var logText: String { state.logs[module.id] ?? "" }

    private var accounts: [[String: Any]] {
        moduleInfo["accounts"] as? [[String: Any]] ?? []
    }
    private var effectiveAccount: String {
        if !selectedAccount.isEmpty { return selectedAccount }
        return moduleInfo["selectedAccount"] as? String ?? ""
    }
    private var selectedAccountDict: [String: Any]? {
        let cur = effectiveAccount
        return accounts.first(where: { ($0["id"] as? String) == cur }) ?? accounts.first
    }
    private var accountBinding: Binding<String> {
        Binding(
            get: { effectiveAccount },
            set: { newVal in
                selectedAccount = newVal
                GKHaptic.light()
                state.run(module, action: .inspect, option: option, account: newVal)
            }
        )
    }

    private var canRestore: Bool {
        (moduleInfo["canRestore"] as? NSNumber)?.boolValue ?? false
    }
    private var tikTokAntiReset: Bool {
        (moduleInfo["antiReset"] as? NSNumber)?.boolValue ?? false
    }
    private var tikTokEncoding: String {
        moduleInfo["encoding"] as? String ?? ""
    }
    private var tikTokCacheMode: String {
        moduleInfo["cacheMode"] as? String ?? ""
    }
    private var xConfigReady: Bool {
        (moduleInfo["configurationReady"] as? NSNumber)?.boolValue ?? true
    }
    private var xVersion: String {
        moduleInfo["version"] as? String ?? ""
    }
    private var xFeatures: [String: Bool] {
        guard let raw = moduleInfo["features"] as? [String: Any] else { return [:] }
        var out: [String: Bool] = [:]
        for (k, v) in raw {
            if let n = v as? NSNumber { out[k] = n.boolValue }
            else if let b = v as? Bool { out[k] = b }
        }
        return out
    }
    private var xHighlightsPref: Bool {
        (moduleInfo["highlightsPreference"] as? NSNumber)?.boolValue ?? false
    }
    private var xIsSelectedActive: Bool {
        (moduleInfo["isSelectedActive"] as? NSNumber)?.boolValue ?? false
    }

    private struct XFeatureSpec: Identifiable {
        let key: String
        let title: String
        let detail: String
        var id: String { key }
    }

    private static let xFeatureSpecs: [XFeatureSpec] = [
        .init(key: "ios_liquid_glass_redesign_enabled",
              title: "液态玻璃主界面",
              detail: "总设计开关（自动写入 dummy_test1 校验与启动门控）"),
        .init(key: "ios_liquid_glass_tab_bar_no_highlights_enabled",
              title: "底栏无默认高亮基座",
              detail: "底栏默认清爽通透，与下一项联动开放官方高光设置"),
        .init(key: "ios_liquid_glass_tab_bar_highlights_setting_enabled",
              title: "外观 → 官方高光设置入口",
              detail: "在 X「设置和隐私 → 外观」显示 Highlight selected tab"),
        .init(key: "ios_liquid_glass_redesign_quick_composer_enabled",
              title: "悬浮快捷发帖栏",
              detail: "启用液态玻璃风格快捷发帖悬浮操作"),
        .init(key: "ios_liquid_glass_post_zoom_enabled",
              title: "帖子缩放玻璃动效",
              detail: "帖子详情与媒体缩放使用液态玻璃过渡"),
        .init(key: "ios_liquid_glass_coverage_scroll_steps_enabled",
              title: "滚动液态玻璃覆盖渐变",
              detail: "信息流滚动时顶底栏渐进液态玻璃覆盖效果"),
        .init(key: "ios_jetfuel_liquid_glass_enabled",
              title: "Jetfuel 液态玻璃组件",
              detail: "开启新版 Jetfuel 界面的液态玻璃适配")
    ]

    var body: some View {
        ZStack {
            GKAuroraCanvas(colors: module.colors)

            ScrollView {
                VStack(spacing: 16) {
                    heroShowcaseCard
                    if module.kind == .xhs {
                        xhsWarningCard
                    }
                    controlCard
                    if let outcome {
                        outcomeCard(outcome)
                            .transition(.asymmetric(
                                insertion: .scale(scale: 0.95).combined(with: .opacity),
                                removal: .opacity
                            ))
                    }
                    infoAndCreditsCard
                    logCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 34)
                .animation(.spring(response: 0.42, dampingFraction: 0.84), value: outcome?.id)
            }
            .scrollEdgeEffectStyle(.soft, for: .vertical)
            .refreshable {
                GKHaptic.soft()
                inspectNow()
            }
        }
        .navigationTitle(module.editionBadge.map { "\(module.title) · \($0)" } ?? module.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if running {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        GKHaptic.light()
                        inspectNow()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .accessibilityLabel("重新检查状态")
                }
            }
        }
        .alert("请先断网并完全退出小红书", isPresented: $showXHSConfirm) {
            Button("取消", role: .cancel) {}
            Button("已断网并退出，继续开启") { performSwitch(true) }
        } message: {
            Text("请确认：已从后台彻底划掉小红书，并已打开飞行模式（或关闭 Wi-Fi 与蜂窝数据）。\n\n写入后先保持断网启动小红书确认液态玻璃生效，再恢复网络，避免联机同步把配置覆盖回去。")
        }
        .onAppear {
            isOn = state.enabledStates[module.id] ?? UserDefaults.standard.bool(forKey: stateKey)
            inspectNow()
        }
        .onChange(of: state.enabledStates[module.id]) { _, newVal in
            if let newVal {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.82)) {
                    isOn = newVal
                }
            }
        }
        .onChange(of: moduleInfo["selectedAccount"] as? String) { _, newVal in
            if (module.kind == .instagram || module.kind == .x),
               let newVal, !newVal.isEmpty,
               !accounts.contains(where: { ($0["id"] as? String) == selectedAccount }) {
                selectedAccount = newVal
            }
        }
        .onChange(of: option) { _, _ in
            if module.kind == .instagram { inspectNow() }
        }
    }

    // MARK: - 顶部折射预览卡片

    private var heroShowcaseCard: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                GKModuleIcon(module: module, size: 64)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        Text(module.title)
                            .font(.title2.bold())
                        if let badge = module.editionBadge {
                            Text(badge)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .gkGlassCapsule(interactive: false, clear: true, tint: accent.opacity(0.18))
                        }
                    }
                    Text(module.tag)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(module.bundleID)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.tertiary)
                        .textSelection(.enabled)
                }
                Spacer(minLength: 0)
            }

            GKFloatingTabBarPreview(
                items: module.previewTabs,
                glassEnabled: isOn,
                accent: accent
            )
        }
        .padding(18)
        .gkGlassSurface(cornerRadius: 28, interactive: false)
    }

    // MARK: - 小红书断网提示卡片

    private var xhsWarningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("开启前必须断网并彻底退出小红书", systemImage: "airplane.circle.fill")
                .font(.subheadline.bold())
                .foregroundStyle(.orange)
            Text("1. 从多任务后台彻底划掉小红书\n2. 打开飞行模式（或关闭 Wi-Fi 与蜂窝数据）\n3. 回到本页点击开启\n4. 保持断网启动小红书确认玻璃生效后再联网")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineSpacing(3)
            Text("仅支持 iOS 27.1 及以上系统；若被服务端写回导致失效，重新开启一次即可。")
                .font(.caption)
                .foregroundStyle(.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .gkGlassSurface(cornerRadius: 22, interactive: false, tint: Color.orange.opacity(0.12))
    }

    // MARK: - 核心控制卡片

    private var controlCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            // 主开关
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("液态玻璃")
                        .font(.headline)
                    Text("关闭时优先还原首次保存的原始配置")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("液态玻璃", isOn: Binding(
                    get: { isOn },
                    set: { newVal in handleMainSwitch(newVal) }
                ))
                .labelsHidden()
                .tint(accent == Color(red: 0.22, green: 0.25, blue: 0.32) ? .blue : accent)
                .disabled(running)
            }

            // 模块专属增强控制项
            moduleSpecificControls

            Divider().opacity(0.5)

            // 操作按钮组（GlassEffectContainer 液态融合）
            GKGlassContainer(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        GKHaptic.light()
                        inspectNow()
                    } label: {
                        Label("检查状态", systemImage: "magnifyingglass")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .disabled(running)

                    Button {
                        GKHaptic.soft()
                        performRestore()
                    } label: {
                        Label("恢复原始", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .tint(.orange)
                    .disabled(running || (!canRestore && !(module.kind == .tiktok && tikTokAntiReset)))
                }
                .controlSize(.regular)
            }

            footerHint
        }
        .padding(18)
        .gkGlassSurface(cornerRadius: 26, interactive: false)
    }

    @ViewBuilder
    private var moduleSpecificControls: some View {
        // TikTok 双包名：防还原保护触发器独立开关 + 编码/缓存状态胶囊
        if module.kind == .tiktok {
            Divider().opacity(0.5)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text("防还原保护")
                            .font(.subheadline.weight(.semibold))
                        Text("SQLite 触发器")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.cyan)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.cyan.opacity(0.14), in: Capsule())
                    }
                    Text("冻结启动快照防止重启被服务端刷回（开启后启动快照内其他实验也会暂停更新）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Toggle("防还原保护", isOn: Binding(
                    get: { tikTokAntiReset },
                    set: { newVal in
                        GKHaptic.light()
                        state.setTikTokAntiReset(module, enabled: newVal)
                    }
                ))
                .labelsHidden()
                .tint(.cyan)
                .disabled(running || (!isOn && !tikTokAntiReset))
            }

            if !tikTokEncoding.isEmpty {
                HStack(spacing: 8) {
                    miniTag("封装 \(tikTokEncoding)", icon: "doc.zipper")
                    if !tikTokCacheMode.isEmpty {
                        miniTag("缓存 \(tikTokCacheMode)", icon: "internaldrive")
                    }
                    Spacer()
                }
            }
        }

        // X：多账号选择器 + 7 项灰度自由开关
        if module.kind == .x {
            if !accounts.isEmpty {
                Divider().opacity(0.5)
                accountPickerBlock(idPrefix: "")

                // 7 项液态玻璃灰度自由选择区
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("7 项灰度自由选择", systemImage: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                        if !xConfigReady {
                            Button("全选 7 项") {
                                GKHaptic.soft()
                                performSwitch(true)
                            }
                            .font(.caption.weight(.semibold))
                            .buttonStyle(.glass)
                            .controlSize(.mini)
                            .disabled(running)
                        }
                    }

                    VStack(spacing: 0) {
                        ForEach(Array(Self.xFeatureSpecs.enumerated()), id: \.element.id) { idx, spec in
                            let on = xFeatures[spec.key] ?? false
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(spec.title)
                                        .font(.footnote.weight(.medium))
                                    Text(spec.detail)
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                Toggle(spec.title, isOn: Binding(
                                    get: { on },
                                    set: { newVal in
                                        GKHaptic.light()
                                        state.applyXFeatures(
                                            module,
                                            features: [spec.key: newVal],
                                            highlightsPref: nil,
                                            account: effectiveAccount.isEmpty ? nil : effectiveAccount
                                        )
                                    }
                                ))
                                .labelsHidden()
                                .tint(.blue)
                                .disabled(running)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                            if idx < Self.xFeatureSpecs.count - 1 {
                                Divider().opacity(0.4).padding(.leading, 12)
                            }
                        }

                        if xIsSelectedActive {
                            Divider().opacity(0.4).padding(.leading, 12)
                            HStack(spacing: 10) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("底栏选中高光（当前账号本机偏好）")
                                        .font(.footnote.weight(.medium))
                                    Text("直接切换 LiquidGlassTabBarHighlightsEnabled，与 X 外观设置同步")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                Spacer(minLength: 8)
                                Toggle("底栏选中高光", isOn: Binding(
                                    get: { xHighlightsPref },
                                    set: { newVal in
                                        GKHaptic.light()
                                        state.applyXFeatures(
                                            module,
                                            features: [:],
                                            highlightsPref: newVal,
                                            account: effectiveAccount.isEmpty ? nil : effectiveAccount
                                        )
                                    }
                                ))
                                .labelsHidden()
                                .tint(.cyan)
                                .disabled(running)
                            }
                            .padding(.vertical, 8)
                            .padding(.horizontal, 12)
                        }
                    }
                    .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.65)
                    )
                }
            }
            if !xVersion.isEmpty {
                let onCount = Self.xFeatureSpecs.filter { xFeatures[$0.key] == true }.count
                HStack(spacing: 8) {
                    miniTag("X \(xVersion)", icon: "app.badge")
                    miniTag("已启用 \(onCount)/7 项灰度", icon: "checkmark.seal")
                    Spacer(minLength: 0)
                }
            }
        }

        // Instagram：多账号 + 样式选择
        if module.kind == .instagram {
            Divider().opacity(0.5)
            if !accounts.isEmpty {
                accountPickerBlock(idPrefix: "账号 ")
            }
            optionMenuRow(
                title: isOn ? "下次开启样式" : "开启样式",
                icon: "paintbrush",
                selectedLabel: option == 0 ? "系统原生 · 样式 2" : "Instagram · 样式 1"
            ) {
                Button {
                    option = 0
                } label: {
                    if option == 0 {
                        Label("系统原生 · 样式 2（推荐）", systemImage: "checkmark")
                    } else {
                        Text("系统原生 · 样式 2（推荐）")
                    }
                }
                Button {
                    option = 1
                } label: {
                    if option == 1 {
                        Label("Instagram · 样式 1", systemImage: "checkmark")
                    } else {
                        Text("Instagram · 样式 1")
                    }
                }
            }
        }

        // 小红书：双模式选择
        if module.kind == .xhs {
            Divider().opacity(0.5)
            optionMenuRow(
                title: isOn ? "下次开启模式" : "开启模式",
                icon: "slider.horizontal.3",
                selectedLabel: xhsMode == 1 ? "直板优化版" : "全局版"
            ) {
                Button {
                    xhsMode = 1
                } label: {
                    if xhsMode == 1 {
                        Label("直板优化版（推荐）", systemImage: "checkmark")
                    } else {
                        Text("直板优化版（推荐）")
                    }
                }
                Button {
                    xhsMode = 0
                } label: {
                    if xhsMode == 0 {
                        Label("全局版", systemImage: "checkmark")
                    } else {
                        Text("全局版")
                    }
                }
            }
        }
    }

    private func accountPickerBlock(idPrefix: String) -> some View {
        let current = selectedAccountDict
        let currentID = current?["id"] as? String ?? effectiveAccount
        let currentState = current?["stateText"] as? String ?? ""
        let displayID = currentID.isEmpty ? "未知账号" : (idPrefix.isEmpty ? currentID : "\(idPrefix)\(currentID)")

        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Label("目标账号", systemImage: "person.crop.circle")
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 8)
                if !currentState.isEmpty {
                    Text(currentState)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(isOn ? Color.green : Color.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }

            Menu {
                ForEach(accounts.indices, id: \.self) { idx in
                    let id = accounts[idx]["id"] as? String ?? ""
                    let st = accounts[idx]["stateText"] as? String ?? ""
                    let labelText = id.isEmpty ? "未知账号" : (idPrefix.isEmpty ? id : "\(idPrefix)\(id)")
                    let itemText = st.isEmpty ? labelText : "\(labelText) · \(st)"
                    Button {
                        accountBinding.wrappedValue = id
                    } label: {
                        if id == currentID {
                            Label(itemText, systemImage: "checkmark")
                        } else {
                            Text(itemText)
                        }
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(displayID)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                )
            }
            .disabled(running)
        }
    }

    private func optionMenuRow<MenuContent: View>(
        title: String,
        icon: String,
        selectedLabel: String,
        @ViewBuilder content: () -> MenuContent
    ) -> some View {
        HStack(spacing: 12) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Spacer(minLength: 8)
            Menu {
                content()
            } label: {
                HStack(spacing: 6) {
                    Text(selectedLabel)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color.primary.opacity(0.055), in: Capsule())
                .overlay(
                    Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.75)
                )
            }
            .disabled(running)
        }
    }

    private func miniTag(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.caption2.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(Color.primary.opacity(0.055), in: Capsule())
            .overlay(
                Capsule().strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.65)
            )
    }

    @ViewBuilder
    private var footerHint: some View {
        Group {
            switch module.kind {
            case .tiktok:
                Text("操作包名：\(module.bundleID)。同一 SQLite 事务内同步三条记录与有效辅助缓存；若存在防还原触发器会自动事务解除并在成功后恢复。")
            case .x:
                Text("管理 7 项液态玻璃灰度与官方高光入口（Highlight selected tab 默认关闭，可在 X「设置和隐私 → 外观」中自由开关）。")
            case .instagram:
                Text("按账号独立生效；切换样式后请关闭再开启一次生效。")
            case .messenger:
                Text("通过共享 AppGroup 合并组 102680 参数 176，恢复时保留其他实验灰度。")
            case .facebook:
                Text("作用于当前安装的全部账号；带 Home 键设备仍受 Facebook 自身机型判定限制。")
            case .youtube:
                Text("作用于播放器控制栏、迷你播放器等毛玻璃组件；首页自绘底栏不受影响。")
            case .qq:
                Text("QQ 9.3.95+ 需要 iOS 27 及以上系统，不支持 SE 机型。")
            case .xhs:
                Text(xhsMode == 1
                     ? "直板优化版保留首页、底栏、消息、我的与直播玻璃，笔记/搜索/视频保持直板布局。"
                     : "全局版开启全部已识别的液态玻璃与折叠布局开关。")
            default:
                Text("请先彻底退出 \(module.title)，写入后再重新打开。")
            }
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 操作结果卡片

    private func outcomeCard(_ o: OperationOutcome) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: o.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.title3)
                .foregroundStyle(o.ok ? Color.green : Color.orange)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(o.ok ? "操作成功" : "操作未完成")
                        .font(.subheadline.bold())
                    Spacer()
                    Text(o.date, style: .time)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(o.message)
                    .font(.footnote)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .gkGlassSurface(
            cornerRadius: 22,
            interactive: false,
            tint: (o.ok ? Color.green : Color.orange).opacity(0.12)
        )
    }

    // MARK: - 配置说明与原作者署名卡片

    private var infoAndCreditsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup(isExpanded: $showDetails) {
                VStack(alignment: .leading, spacing: 10) {
                    Divider().opacity(0.4)
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "person.2.badge.gearshape.fill")
                            .font(.caption)
                            .foregroundStyle(accent)
                        Text("技术来源：\(module.credits)")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.primary)
                    }
                    Text(module.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineSpacing(3)
                    ForEach(Array(module.notes.enumerated()), id: \.offset) { _, note in
                        HStack(alignment: .top, spacing: 6) {
                            Text("·").foregroundStyle(.secondary)
                            Text(note)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.top, 6)
            } label: {
                Label("配置原理与原作者署名", systemImage: "info.circle")
                    .font(.subheadline.weight(.semibold))
            }
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 22, interactive: false)
    }

    // MARK: - 操作日志卡片

    private var logCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup(isExpanded: $showLogs) {
                VStack(alignment: .leading, spacing: 10) {
                    Divider().opacity(0.4)
                    HStack {
                        if logText.count > 600 {
                            Button(showFullLog ? "收起日志" : "展开全部") {
                                withAnimation { showFullLog.toggle() }
                            }
                            .font(.caption.weight(.medium))
                        }
                        Spacer()
                        Button {
                            UIPasteboard.general.string = logText
                            GKHaptic.light()
                            copiedLog = true
                            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { copiedLog = false }
                        } label: {
                            Label(copiedLog ? "已复制" : "复制日志", systemImage: copiedLog ? "checkmark" : "doc.on.doc")
                                .font(.caption.weight(.medium))
                        }
                        .disabled(logText.isEmpty)
                    }
                    let shown = (showFullLog || logText.count <= 2000) ? logText : String(logText.suffix(2000))
                    Text(shown.isEmpty ? "（暂无操作日志）" : shown)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.top, 6)
            } label: {
                Label("操作日志", systemImage: "terminal")
                    .font(.subheadline.weight(.semibold))
            }
        }
        .padding(16)
        .gkGlassSurface(cornerRadius: 22, interactive: false)
    }

    // MARK: - 动作调度

    private func inspectNow() {
        let acct = (module.kind == .instagram || module.kind == .x) ? effectiveAccount : nil
        state.run(module, action: .inspect, option: option, account: acct)
    }

    private func handleMainSwitch(_ on: Bool) {
        guard !running else { return }
        GKHaptic.light()
        if on && module.kind == .xhs && !isOn {
            showXHSConfirm = true
            return
        }
        performSwitch(on)
    }

    private func performSwitch(_ on: Bool) {
        guard !running else { return }
        let selectedOpt = (module.kind == .xhs && on) ? xhsMode : option
        let acct = (module.kind == .instagram || module.kind == .x) ? effectiveAccount : nil
        let prev = isOn
        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { isOn = on }
        state.setToggle(module, on: on, option: selectedOpt, account: acct) { ok in
            if ok {
                UserDefaults.standard.set(on, forKey: stateKey)
            } else {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { isOn = prev }
            }
        }
    }

    private func performRestore() {
        guard !running else { return }
        let acct = (module.kind == .instagram || module.kind == .x) ? effectiveAccount : nil
        state.run(module, action: .restore, option: option, account: acct) { ok in
            if ok {
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { isOn = false }
                UserDefaults.standard.set(false, forKey: stateKey)
            }
        }
    }
}
