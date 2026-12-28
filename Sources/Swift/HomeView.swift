//
//  HomeView.swift
//  玻璃大王 —— 原生 iOS 26 液态玻璃主界面
//

import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var updater: UpdateChecker
    @State private var selectedCategory: AppCategory = .all
    @State private var searchText: String = ""
    @State private var showSettings: Bool = false
    @State private var showSandboxQuick: Bool = false
    @State private var showSolarium: Bool = false
    @AppStorage(SolariumCatalog.cachedActiveCountKey) private var solariumActiveCount: Int = 0
    @State private var selecting: Bool = false
    @State private var selectedIDs: Set<String> = []
    @State private var upToDateFlash: Bool = false
    @Namespace private var filterNS
    @Namespace private var batchNS

    private var filteredModules: [AppModule] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return AppModule.all.filter { mod in
            let matchCat = (selectedCategory == .all || mod.category == selectedCategory)
            guard matchCat else { return false }
            if q.isEmpty { return true }
            return mod.title.lowercased().contains(q)
                || mod.subtitle.lowercased().contains(q)
                || mod.bundleID.lowercased().contains(q)
                || (mod.editionBadge?.lowercased().contains(q) ?? false)
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                GKAuroraCanvas()

                ScrollView {
                    VStack(spacing: 18) {
                        if let release = updater.homeBannerRelease {
                            updateBannerCard(release)
                                .transition(.asymmetric(
                                    insertion: .move(edge: .top).combined(with: .opacity),
                                    removal: .scale(scale: 0.96).combined(with: .opacity)
                                ))
                        }
                        heroCard
                        if !selecting && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            solariumBannerCard
                        }
                        categoryBar
                        if state.batchRunning && !state.batchProgressText.isEmpty {
                            batchBanner
                                .transition(.asymmetric(
                                    insertion: .scale(scale: 0.94).combined(with: .opacity),
                                    removal: .opacity
                                ))
                        }
                        noticeRibbon
                        moduleList
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, selecting ? 132 : 34)
                    .animation(.spring(response: 0.42, dampingFraction: 0.84), value: updater.homeBannerRelease?.id)
                }
                .scrollEdgeEffectStyle(.soft, for: .vertical)
                .refreshable {
                    GKHaptic.soft()
                    state.refreshSandboxAndInstalled()
                }
            }
            .navigationTitle(selecting ? "已选 \(selectedIDs.count) 款应用" : GKBrand.name)
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "搜索应用名称或 Bundle ID…")
            .toolbar {
                if selecting {
                    ToolbarItem(placement: .topBarLeading) {
                        let visibleIDs = Set(filteredModules.map(\.id))
                        let allSelected = !visibleIDs.isEmpty && visibleIDs.isSubset(of: selectedIDs)
                        Button(allSelected ? "取消全选" : "全选") {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                                if allSelected {
                                    selectedIDs.subtract(visibleIDs)
                                } else {
                                    selectedIDs.formUnion(visibleIDs)
                                }
                            }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                                selecting = false
                                selectedIDs = []
                            }
                        }
                    }
                } else {
                    ToolbarItem(placement: .topBarLeading) {
                        Button {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                                selecting = true
                            }
                        } label: {
                            Label("批量", systemImage: "checklist")
                        }
                    }
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button {
                            GKHaptic.soft()
                            state.refreshSandboxAndInstalled()
                        } label: {
                            if state.probingSandbox {
                                ProgressView().controlSize(.small)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                        }
                        .disabled(state.probingSandbox)
                        .accessibilityLabel("刷新沙盒与应用状态")

                        Button {
                            GKHaptic.light()
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape.fill")
                        }
                        .accessibilityLabel("设置")
                    }
                }
            }
            .safeAreaBar(edge: .bottom) {
                if selecting {
                    batchDock
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationDestination(for: AppModule.self) { module in
                ModuleDetailView(module: module)
            }
            .navigationDestination(isPresented: $showSettings) {
                SettingsView()
            }
            .navigationDestination(isPresented: $showSandboxQuick) {
                SandboxSettingsView()
            }
            .navigationDestination(isPresented: $showSolarium) {
                SolariumLabView()
            }
            .onChange(of: showSolarium) { _, presented in
                if !presented { refreshSolariumSummary() }
            }
            .fullScreenCover(isPresented: $state.showWelcome) {
                WelcomeGlassView()
                    .interactiveDismissDisabled()
            }
            .sheet(item: $updater.presentedRelease) { release in
                UpdateSheetView(release: release)
            }
            .task {
                await updater.checkOnLaunchIfNeeded()
                refreshSolariumSummary()
            }
        }
    }

    // MARK: - 发现新版本液态玻璃提示条

    private func updateBannerCard(_ release: GKReleaseInfo) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.blue.opacity(0.18))
                    .frame(width: 36, height: 36)
                Image(systemName: "arrow.down.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.blue)
            }

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text("发现新版本 \(release.tagName)")
                        .font(.subheadline.weight(.semibold))
                    if let size = release.formattedSize {
                        Text(size)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                Text("点击查看更新日志并下载最新 IPA")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Button("更新") {
                GKHaptic.light()
                updater.presentedRelease = release
            }
            .font(.caption.weight(.semibold))
            .buttonStyle(.glassProminent)
            .controlSize(.small)

            Button {
                GKHaptic.soft()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    updater.dismissBanner(for: release.tagName)
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .padding(6)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("忽略此版本提醒")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .gkGlassSurface(cornerRadius: 22, interactive: true, tint: Color.blue.opacity(0.14))
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .onTapGesture {
            GKHaptic.light()
            updater.presentedRelease = release
        }
    }

    // MARK: - 顶部折射 Hero 卡片

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 14) {
                GKAppLogoMark(size: 62)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(GKBrand.name)
                            .font(.title2.bold())
                        Button {
                            GKHaptic.light()
                            if let release = updater.availableRelease {
                                updater.presentedRelease = release
                            } else {
                                Task {
                                    await updater.checkNow(silent: false)
                                    if case .upToDate = updater.status {
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                            upToDateFlash = true
                                        }
                                        try? await Task.sleep(nanoseconds: 2_000_000_000)
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                            upToDateFlash = false
                                        }
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if updater.isChecking {
                                    ProgressView().controlSize(.mini)
                                } else if updater.availableRelease != nil {
                                    Circle().fill(Color.blue).frame(width: 6, height: 6)
                                } else if upToDateFlash {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.caption2)
                                        .foregroundStyle(.green)
                                }
                                Text(upToDateFlash ? "已是最新" : "v\(GKBrand.version)")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(upToDateFlash ? Color.green : Color.secondary)
                            }
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .gkGlassCapsule(interactive: true, clear: true)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("检查更新")
                    }
                    Text("Liquid Glass for iOS & iPadOS")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                Spacer(minLength: 0)
            }

            GKGlassContainer(spacing: 8) {
                HStack(spacing: 8) {
                    Button {
                        GKHaptic.light()
                        showSandboxQuick = true
                    } label: {
                        HStack(spacing: 6) {
                            GKPulseDot(
                                color: state.probingSandbox ? .blue : (state.sandboxOK ? .green : .orange),
                                active: state.probingSandbox
                            )
                            Text(sandboxBadgeText)
                                .font(.caption.weight(.semibold))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .gkGlassCapsule(
                            interactive: true,
                            tint: (state.sandboxOK ? Color.green : Color.orange).opacity(0.14)
                        )
                    }
                    .buttonStyle(.plain)

                    Spacer(minLength: 4)

                    statPill(title: "收录", value: "\(AppModule.all.count)")
                    if !state.installedIDs.isEmpty {
                        statPill(title: "本机", value: "\(state.installedIDs.count)")
                    }
                    statPill(title: "已开", value: "\(state.enabledCount)", tint: state.enabledCount > 0 ? .green : nil)
                }
            }
        }
        .padding(18)
        .gkGlassSurface(cornerRadius: 28, interactive: false, clear: false)
    }

    private var sandboxBadgeText: String {
        if state.probingSandbox { return "检测通道…" }
        if state.sandboxOK {
            return state.sandboxRoute.isEmpty ? "通道就绪" : "\(state.sandboxRoute) 就绪"
        }
        return "通道待检测"
    }

    private func statPill(title: String, value: String, tint: Color? = nil) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.caption.bold().monospacedDigit())
                .foregroundStyle(tint ?? .primary)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            (tint?.opacity(0.13) ?? Color.primary.opacity(0.055)),
            in: Capsule()
        )
        .overlay(
            Capsule().strokeBorder(
                (tint?.opacity(0.22) ?? Color.primary.opacity(0.08)),
                lineWidth: 0.65
            )
        )
    }

    // MARK: - 系统级液态玻璃通栏卡片（方案 A，带实时启用状态）

    private var solariumBannerCard: some View {
        Button {
            GKHaptic.light()
            showSolarium = true
        } label: {
            HStack(spacing: 13) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: [.cyan, .blue], startPoint: .topLeading, endPoint: .bottomTrailing))
                        .frame(width: 44, height: 44)
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text("系统液态玻璃")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text("强开旧版与拒适配 App · 光学精调")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 6)

                Text(solariumActiveCount > 0 ? "已启用 \(solariumActiveCount) 项" : "未开启")
                    .font(.caption2.weight(.semibold).monospacedDigit())
                    .foregroundStyle(solariumActiveCount > 0 ? Color.green : Color.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        (solariumActiveCount > 0 ? Color.green.opacity(0.14) : Color.primary.opacity(0.055)),
                        in: Capsule()
                    )
                    .overlay(
                        Capsule().strokeBorder(
                            (solariumActiveCount > 0 ? Color.green.opacity(0.24) : Color.primary.opacity(0.08)),
                            lineWidth: 0.65
                        )
                    )

                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .gkGlassSurface(
                cornerRadius: 22,
                interactive: true,
                tint: solariumActiveCount > 0 ? Color.cyan.opacity(0.10) : Color.cyan.opacity(0.05)
            )
        }
        .buttonStyle(.plain)
    }

    private func refreshSolariumSummary() {
        DispatchQueue.global(qos: .utility).async {
            let snap = SolariumStoreEngine.load()
            if snap.accessible {
                DispatchQueue.main.async {
                    solariumActiveCount = snap.activeCount
                }
            }
        }
    }

    // MARK: - 分类液态玻璃滑动胶囊栏

    private var categoryBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GKGlassContainer(spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(AppCategory.allCases) { cat in
                        let active = selectedCategory == cat
                        let count = cat == .all ? AppModule.all.count : AppModule.all.filter { $0.category == cat }.count
                        Button {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                                selectedCategory = cat
                            }
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: cat.symbol)
                                    .font(.caption.weight(.semibold))
                                Text(cat.rawValue)
                                    .font(.subheadline.weight(active ? .semibold : .medium))
                                Text("\(count)")
                                    .font(.caption2.monospacedDigit())
                                    .foregroundStyle(active ? Color.primary.opacity(0.75) : Color.secondary)
                            }
                            .foregroundStyle(active ? Color.primary : Color.secondary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .gkGlassCapsule(
                                interactive: true,
                                clear: !active,
                                tint: active ? Color.cyan.opacity(0.24) : nil
                            )
                            .gkGlassMorph("cat-\(cat.id)", in: filterNS)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 3)
            }
        }
        .scrollClipDisabled()
    }

    // MARK: - 提醒条与批量进度

    private var noticeRibbon: some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.subheadline)
                .foregroundStyle(.orange)
            Text("操作前请先从多任务界面彻底划掉目标应用，写入后再重新打开。")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .gkGlassSurface(cornerRadius: 16, interactive: false, clear: true, tint: Color.orange.opacity(0.08))
    }

    private var batchBanner: some View {
        HStack(spacing: 10) {
            ProgressView().controlSize(.small)
            Text(state.batchProgressText)
                .font(.footnote.weight(.medium))
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .gkGlassSurface(cornerRadius: 16, interactive: false, tint: Color.cyan.opacity(0.14))
    }

    // MARK: - 17 款应用液态玻璃卡片列表

    private var moduleList: some View {
        LazyVStack(spacing: 11) {
            if filteredModules.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Text("没有匹配的应用")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .gkGlassSurface(cornerRadius: 22, interactive: false, clear: true)
            } else {
                ForEach(filteredModules) { module in
                    if selecting {
                        Button {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                if selectedIDs.contains(module.id) { selectedIDs.remove(module.id) }
                                else { selectedIDs.insert(module.id) }
                            }
                        } label: {
                            moduleCard(module, isSelected: selectedIDs.contains(module.id))
                        }
                        .buttonStyle(.plain)
                    } else {
                        NavigationLink(value: module) {
                            moduleCard(module, isSelected: false)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .animation(.spring(response: 0.40, dampingFraction: 0.84), value: selectedCategory)
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: selecting)
    }

    private func moduleCard(_ module: AppModule, isSelected: Bool) -> some View {
        let isOn = state.enabledStates[module.id] == true
        let isInstalled = state.installedIDs.contains(module.id)
        let isBusy = state.isRunning(module)

        return HStack(spacing: 13) {
            if selecting {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary.opacity(0.45))
                    .symbolEffect(.bounce, value: isSelected)
            }

            GKModuleIcon(module: module, size: 46)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(module.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    if let badge = module.editionBadge {
                        Text(badge)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(module.colors.first ?? .accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background((module.colors.first ?? .accentColor).opacity(0.14), in: Capsule())
                    }

                    if isInstalled && !isOn {
                        Circle()
                            .fill(Color.cyan)
                            .frame(width: 6, height: 6)
                            .accessibilityLabel("本机已检测到")
                    }
                }

                Text(module.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 6)

            if isBusy {
                ProgressView().controlSize(.small)
            } else if isOn {
                Text("已开启")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.green)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.14), in: Capsule())
                    .overlay(
                        Capsule().strokeBorder(Color.green.opacity(0.24), lineWidth: 0.65)
                    )
            } else if let result = state.outcomes[module.id] {
                Image(systemName: result.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(result.ok ? Color.green : Color.orange)
            }

            if !selecting {
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .gkGlassSurface(
            cornerRadius: 22,
            interactive: true,
            clear: false,
            tint: isSelected ? Color.accentColor.opacity(0.16) : (isOn ? Color.green.opacity(0.05) : nil)
        )
    }

    // MARK: - 底部批量操作液态玻璃停靠栏

    private var batchDock: some View {
        VStack(spacing: 10) {
            Text(selectedIDs.isEmpty
                 ? "点击上方应用卡片勾选需要批量处理的项目"
                 : "已选择 \(selectedIDs.count) 款应用，将按顺序依次执行")
                .font(.caption)
                .foregroundStyle(.secondary)

            GKGlassContainer(spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        applyBatch(on: true)
                    } label: {
                        Label("批量开启", systemImage: "sparkles")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(selectedIDs.isEmpty || state.batchRunning)
                    .gkGlassMorph("batchOn", in: batchNS)

                    Button {
                        applyBatch(on: false)
                    } label: {
                        Label("批量关闭", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.glass)
                    .disabled(selectedIDs.isEmpty || state.batchRunning)
                    .gkGlassMorph("batchOff", in: batchNS)
                }
                .controlSize(.large)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 8)
    }

    private func applyBatch(on: Bool) {
        let targets = AppModule.all.filter { selectedIDs.contains($0.id) }
        guard !targets.isEmpty else { return }
        GKHaptic.soft()
        state.setToggleBatch(targets, on: on)
    }
}

// MARK: - 首次启动欢迎液态玻璃引导页

struct WelcomeGlassView: View {
    @EnvironmentObject private var state: AppState
    @State private var appeared = false

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            ScrollView {
                VStack(spacing: 28) {
                    VStack(spacing: 14) {
                        GKAppLogoMark(size: 102)
                            .scaleEffect(appeared ? 1.0 : 0.88)
                            .opacity(appeared ? 1.0 : 0.0)
                        Text("欢迎使用\n\(GKBrand.name)")
                            .font(.largeTitle.bold())
                            .multilineTextAlignment(.center)
                        Text("为应用解锁原生液态玻璃体验，纯本地配置，优雅无侵入。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, 22)

                    VStack(spacing: 14) {
                        welcomeRow("sparkles", "多应用与系统级液态玻璃",
                                   "覆盖主流社交、社区、视频与生活类应用，并支持系统级 Solarium 液态玻璃强开与光学精调，后续持续扩展适配。",
                                   tint: .cyan)
                        welcomeRow("exclamationmark.triangle.fill", "操作前完全退出目标应用",
                                   "在多任务界面上滑关闭目标 App，开启或还原后再重新打开，避免被应用内存中的旧配置写回。",
                                   tint: .orange)
                        welcomeRow("externaldrive.badge.icloud", "事务回滚与双备份保护",
                                   "首次修改自动留存原始基线，异常自动回滚；支持 iCloud 云盘自动镜像与 .gkbackup 备份包导出导入，数据绝不上传开发者。",
                                   tint: .blue)
                        welcomeRow("heart.text.square.fill", "免费开源 · 尊重原作者",
                                   "基于 GPL-3.0 开源发布，在设置 → 开源致谢中完整保留每一位上游开发者的署名与项目链接。",
                                   tint: .pink)
                    }
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, 22)
                .padding(.bottom, 110)
                .frame(maxWidth: .infinity)
            }
            .scrollEdgeEffectStyle(.soft, for: .vertical)
            .safeAreaBar(edge: .bottom) {
                Button {
                    GKHaptic.success()
                    state.acknowledgeWelcome()
                } label: {
                    Text("开启玻璃之旅")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .frame(maxWidth: 520)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
            }
        }
        .onAppear {
            withAnimation(.spring(response: 0.65, dampingFraction: 0.8)) {
                appeared = true
            }
        }
    }

    private func welcomeRow(_ icon: String, _ title: String, _ message: String, tint: Color) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 36, height: 36)
                .gkGlassCircle(interactive: false, clear: true, tint: tint.opacity(0.18))
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .gkGlassSurface(cornerRadius: 22, interactive: false)
    }
}
