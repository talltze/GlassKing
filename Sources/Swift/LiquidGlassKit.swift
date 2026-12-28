//
//  LiquidGlassKit.swift
//  玻璃大王 —— iOS 26 原生液态玻璃视觉组件与动效体系
//
//  原生 Liquid Glass 容器融合与几何形变封装参考 Mikasa-san/Samae（GPL-3.0）
//  与 Apple iOS 26 SwiftUI GlassEffect API 设计规范。
//

import SwiftUI
import UIKit

// MARK: - 品牌常量与链接

enum GKBrand {
    static let name = "玻璃大王"
    static let englishName = "GlassKing"
    static let bundleID = "com.talltze.glassking"
    static let repoDisplay = "talltze/GlassKing"
    static let repoURL = URL(string: "https://github.com/talltze/GlassKing")!
    static let releasesURL = URL(string: "https://github.com/talltze/GlassKing/releases")!
    static let latestReleaseAPIURL = URL(string: "https://api.github.com/repos/talltze/GlassKing/releases/latest")!
    static let coolapkDisplay = "@温度不迷茫"
    static let coolapkURL = URL(string: "http://www.coolapk.com/u/1514409")!

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
    static var build: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
}

// MARK: - iOS 26 原生 Liquid Glass 封装

struct GKGlassContainer<Content: View>: View {
    var spacing: CGFloat = 12
    @ViewBuilder var content: () -> Content

    var body: some View {
        GlassEffectContainer(spacing: spacing) {
            content()
        }
    }
}

extension View {
    func gkGlassSurface(cornerRadius: CGFloat = 22, interactive: Bool = false,
                        clear: Bool = false, tint: Color? = nil) -> some View {
        let base: Glass = clear ? .clear : .regular
        let tinted = tint.map { base.tint($0) } ?? base
        return self.glassEffect(interactive ? tinted.interactive() : tinted,
                                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }

    func gkGlassCapsule(interactive: Bool = true, clear: Bool = false, tint: Color? = nil) -> some View {
        let base: Glass = clear ? .clear : .regular
        let tinted = tint.map { base.tint($0) } ?? base
        return self.glassEffect(interactive ? tinted.interactive() : tinted, in: Capsule())
    }

    func gkGlassCircle(interactive: Bool = true, clear: Bool = false, tint: Color? = nil) -> some View {
        let base: Glass = clear ? .clear : .regular
        let tinted = tint.map { base.tint($0) } ?? base
        return self.glassEffect(interactive ? tinted.interactive() : tinted, in: Circle())
    }

    func gkGlassMorph<ID: Hashable & Sendable>(_ id: ID, in namespace: Namespace.ID) -> some View {
        self.glassEffectID(id, in: namespace).glassEffectTransition(.matchedGeometry)
    }
}

// MARK: - 触觉反馈

enum GKHaptic {
    static func light() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }
    static func soft() {
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }
    static func success() {
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
    static func warning() {
        UINotificationFeedbackGenerator().notificationOccurred(.warning)
    }
    static func error() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

// MARK: - 静态极光氛围色调主题（纯 GPU 静态渲染，零模糊、零耗电）

enum GKAuroraTheme: String, CaseIterable, Identifiable {
    case skyBlue
    case auroraMint
    case warmAmber
    case pureMinimal

    static let storageKey = "GKAuroraTheme"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .skyBlue: return "晴空冰蓝"
        case .auroraMint: return "极光薄荷"
        case .warmAmber: return "暖阳琥珀"
        case .pureMinimal: return "纯净极简"
        }
    }

    var colors: [Color] {
        switch self {
        case .skyBlue:
            return [
                Color(red: 0.14, green: 0.46, blue: 0.98),
                Color(red: 0.22, green: 0.80, blue: 0.94),
                Color(red: 0.48, green: 0.30, blue: 0.96)
            ]
        case .auroraMint:
            return [
                Color(red: 0.09, green: 0.72, blue: 0.56),
                Color(red: 0.20, green: 0.78, blue: 0.94),
                Color(red: 0.23, green: 0.51, blue: 0.96)
            ]
        case .warmAmber:
            return [
                Color(red: 0.96, green: 0.62, blue: 0.08),
                Color(red: 0.98, green: 0.44, blue: 0.52),
                Color(red: 0.95, green: 0.46, blue: 0.16)
            ]
        case .pureMinimal:
            return [
                Color(red: 0.56, green: 0.64, blue: 0.74),
                Color(red: 0.70, green: 0.76, blue: 0.84),
                Color(red: 0.48, green: 0.54, blue: 0.64)
            ]
        }
    }
}

// MARK: - 静态极光折射背景画布（零模糊、零常驻循环动画，待机可降至 1Hz 零 GPU 占用）

struct GKAuroraCanvas: View {
    var colors: [Color]? = nil
    @Environment(\.colorScheme) private var scheme
    @AppStorage(GKAuroraTheme.storageKey) private var themeRaw: String = GKAuroraTheme.skyBlue.rawValue

    private var palette: [Color] {
        if let colors, !colors.isEmpty { return colors }
        return (GKAuroraTheme(rawValue: themeRaw) ?? .skyBlue).colors
    }

    private var primary: Color { palette.first ?? .blue }
    private var secondary: Color { palette.count > 1 ? palette[1] : .cyan }
    private var tertiary: Color { palette.count > 2 ? palette[2] : Color(red: 0.46, green: 0.34, blue: 0.96) }

    var body: some View {
        let dark = (scheme == .dark)
        let baseColor = dark
            ? Color(red: 0.04, green: 0.05, blue: 0.09)
            : Color(red: 0.94, green: 0.96, blue: 0.99)

        ZStack {
            baseColor

            // 采用 GPU 原生多段径向渐变替代大半径 .blur()，无离屏模糊缓冲、无 120Hz 常驻重绘
            RadialGradient(
                stops: [
                    .init(color: primary.opacity(dark ? 0.30 : 0.20), location: 0.0),
                    .init(color: primary.opacity(dark ? 0.12 : 0.07), location: 0.48),
                    .init(color: .clear, location: 1.0)
                ],
                center: UnitPoint(x: 0.16, y: 0.08),
                startRadius: 8,
                endRadius: 340
            )

            RadialGradient(
                stops: [
                    .init(color: secondary.opacity(dark ? 0.24 : 0.17), location: 0.0),
                    .init(color: secondary.opacity(dark ? 0.09 : 0.06), location: 0.50),
                    .init(color: .clear, location: 1.0)
                ],
                center: UnitPoint(x: 0.88, y: 0.34),
                startRadius: 8,
                endRadius: 320
            )

            RadialGradient(
                stops: [
                    .init(color: tertiary.opacity(dark ? 0.20 : 0.13), location: 0.0),
                    .init(color: tertiary.opacity(dark ? 0.07 : 0.04), location: 0.52),
                    .init(color: .clear, location: 1.0)
                ],
                center: UnitPoint(x: 0.28, y: 0.88),
                startRadius: 8,
                endRadius: 340
            )
        }
        .drawingGroup(opaque: true)
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }
}

// MARK: - 精致液态玻璃图标组件

struct GKAppLogoMark: View {
    var size: CGFloat = 64

    private static let cachedLogo: UIImage? = {
        guard let path = Bundle.main.path(forResource: "AppLogo", ofType: "png") else { return nil }
        return UIImage(contentsOfFile: path)
    }()

    var body: some View {
        Group {
            if let img = Self.cachedLogo {
                Image(uiImage: img)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: [.blue, .cyan, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "crown.fill")
                        .font(.system(size: size * 0.44, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.235, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [.white.opacity(0.65), .white.opacity(0.14), .white.opacity(0.32)],
                        startPoint: .topLeading, endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.9
                )
        }
        .shadow(color: Color.cyan.opacity(0.24), radius: size * 0.22, y: size * 0.08)
        .accessibilityHidden(true)
    }
}

struct GKModuleIcon: View {
    let module: AppModule
    var size: CGFloat = 46

    var body: some View {
        let assetName = "ModuleIcon_\(module.id)"
        Group {
            if let ui = UIImage(named: assetName) {
                Image(uiImage: ui)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(colors: module.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: module.symbol)
                        .font(.system(size: size * 0.42, weight: .semibold))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: size * 0.235, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
                .strokeBorder(.white.opacity(0.28), lineWidth: 0.7)
        }
        .shadow(color: (module.colors.first ?? .black).opacity(0.18), radius: 8, y: 4)
        .accessibilityHidden(true)
    }
}

struct GKGitHubIcon: View {
    var body: some View {
        Group {
            if let path = Bundle.main.path(forResource: "GitHubMark", ofType: "png"),
               let mark = UIImage(contentsOfFile: path) {
                Image(uiImage: mark)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "chevron.left.forwardslash.chevron.right")
            }
        }
        .foregroundStyle(.primary)
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

struct GKCoolapkIcon: View {
    var body: some View {
        Group {
            if let path = Bundle.main.path(forResource: "CoolapkIcon", ofType: "png"),
               let icon = UIImage(contentsOfFile: path) {
                Image(uiImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .foregroundStyle(.green)
            }
        }
        .frame(width: 22, height: 22)
        .accessibilityHidden(true)
    }
}

// MARK: - 实时可交互微型液态玻璃底栏预览

struct GKTabPreviewItem: Hashable {
    let title: String
    let symbol: String
}

struct GKFloatingTabBarPreview: View {
    let items: [GKTabPreviewItem]
    let glassEnabled: Bool
    let accent: Color
    @State private var activeIndex: Int = 0
    @Namespace private var pillNS

    var body: some View {
        VStack(spacing: 8) {
            GKGlassContainer(spacing: 6) {
                HStack(spacing: 2) {
                    ForEach(Array(items.enumerated()), id: \.offset) { idx, item in
                        let selected = idx == activeIndex
                        Button {
                            GKHaptic.light()
                            withAnimation(.spring(response: 0.36, dampingFraction: 0.76)) {
                                activeIndex = idx
                            }
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: item.symbol)
                                    .font(.system(size: 16, weight: selected ? .semibold : .regular))
                                    .symbolEffect(.bounce, value: selected)
                                Text(item.title)
                                    .font(.system(size: 9.5, weight: selected ? .semibold : .medium))
                                    .lineLimit(1)
                            }
                            .foregroundStyle(selected ? accent : Color.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background {
                                if selected {
                                    Capsule()
                                        .fill(accent.opacity(glassEnabled ? 0.16 : 0.10))
                                        .matchedGeometryEffect(id: "previewPill", in: pillNS)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .modifier(TabPreviewSurfaceModifier(glassEnabled: glassEnabled, accent: accent))
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: glassEnabled)

            Text(glassEnabled ? "液态玻璃悬浮底栏预览（点击图标可交互）" : "传统扁平底栏预览（开启开关查看玻璃效果）")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: 330)
    }
}

private struct TabPreviewSurfaceModifier: ViewModifier {
    let glassEnabled: Bool
    let accent: Color

    func body(content: Content) -> some View {
        if glassEnabled {
            content
                .gkGlassCapsule(interactive: true, clear: false, tint: accent.opacity(0.06))
                .shadow(color: accent.opacity(0.18), radius: 16, y: 8)
        } else {
            content
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .strokeBorder(.primary.opacity(0.08), lineWidth: 0.7)
                }
        }
    }
}

// MARK: - 呼吸状态胶囊与分享面板

struct GKPulseDot: View {
    let color: Color
    var active: Bool = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            if active {
                Circle()
                    .fill(color.opacity(0.35))
                    .frame(width: 14, height: 14)
                    .scaleEffect(pulse ? 1.35 : 0.75)
                    .opacity(pulse ? 0.0 : 0.9)
                    .onAppear {
                        pulse = false
                        withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) {
                            pulse = true
                        }
                    }
                    .onDisappear { pulse = false }
            } else {
                // 稳态仅使用静态柔和光晕，避免常驻动画阻止 ProMotion 降频待机
                Circle()
                    .fill(color.opacity(0.22))
                    .frame(width: 13, height: 13)
            }
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
        }
        .frame(width: 14, height: 14)
    }
}

struct ShareItem: Identifiable {
    let id = UUID()
    let url: URL
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
