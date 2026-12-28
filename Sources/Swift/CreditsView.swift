//
//  CreditsView.swift
//  玻璃大王 —— 开源社区开发者署名、上游出处与 GPL-3.0 许可声明
//

import SwiftUI

struct CreditsView: View {
    @State private var noticeText = "正在读取开源声明…"

    private struct CreditItem: Identifiable {
        let id = UUID()
        let icon: String
        let title: String
        let authorAndLicense: String
        let contribution: String
        let url: String?
    }

    private let items: [CreditItem] = [
        CreditItem(
            icon: "key.fill",
            title: "hotd0g",
            authorAndLicense: "Simon Münch (lostfnm) · GPL-3.0-or-later",
            contribution: "核心 iOS 15–27.3 沙盒访问底层实现（VoiceShortcuts XPC + FileProvider 书签机制），支撑本工具免越狱读写目标应用配置。",
            url: "https://github.com/lostfnm/hotd0g"
        ),
        CreditItem(
            icon: "magnifyingglass",
            title: "worse_query",
            authorAndLicense: "Taj C (forcequitOS) · GPL-3.0-or-later",
            contribution: "iOS 26.0–27.3 beta 1 App Group 沙盒访问通道，在本工具中作为自动降级回退方案原样保留。",
            url: "https://github.com/forcequitOS/worse_query"
        ),
        CreditItem(
            icon: "sparkles.rectangle.stack.fill",
            title: "GlassAssistant（玻璃助手 2.0.0 / 2.1.0）",
            authorAndLicense: "ssdsl0126 · GPL-3.0-or-later",
            contribution: "贡献 TikTok 事务写入与防还原触发器、NSKeyedArchiver / ttzip(Zstd) 双封装编解码、X 7 项液态玻璃灰度与官方高光入口、Facebook / Messenger / Instagram 共享容器覆盖模型，以及 QQ / 淘宝 / 京东 / B站实现参考。",
            url: "https://github.com/ssdsl0126/GlassAssistant"
        ),
        CreditItem(
            icon: "rectangle.stack.fill",
            title: "GlassForSlabs（直板也要玻璃 v2.2）",
            authorAndLicense: "VincentGan260 · GPL-3.0-or-later",
            contribution: "贡献 IoSBosed 统一模块分发框架、YouTube ColdConfig Protobuf 写入模块、企业微信 Solarium 开关、TikTok 零登记索引与 settings 同步修复、iCloud 备份镜像架构，以及多模块整合方案。",
            url: "https://github.com/VincentGan260/GlassForSlabs"
        ),
        CreditItem(
            icon: "bubble.left.and.bubble.right.fill",
            title: "WCLab（微信实验室）",
            authorAndLicense: "huami1314 · GPL-3.0-only",
            contribution: "微信实验缓存核心引擎（ExptStore / WCLabExptEngine），负责读写 mmexpt 缓存并写入 clicfg_ios26_redesign_enabled。",
            url: "https://github.com/huami1314/WCLab"
        ),
        CreditItem(
            icon: "square.stack.3d.up.fill",
            title: "WCDuoGlass",
            authorAndLicense: "PIE-xu · GPL-3.0-or-later",
            contribution: "直板 iPhone 数据层液态玻璃开关先驱项目，为微信、QQ 及后续多款玻璃助手奠定访问与配置修改范式。",
            url: "https://github.com/PIE-xu/WCDuoGlass"
        ),
        CreditItem(
            icon: "text.bubble.fill",
            title: "WBDuoGlass",
            authorAndLicense: "QQ1828848182 · GPL-3.0",
            contribution: "微博 16.12.1 WBAB2 SDK 实验键（p_current_liquidGlass_tab_enable 等）与账号优先 AB 文件布局实现。",
            url: "https://github.com/QQ1828848182/WBDuoGlass"
        ),
        CreditItem(
            icon: "drop.halffull",
            title: "LiquidGlassHelper（液态玻璃助手）",
            authorAndLicense: "zhosix · GPL-3.0",
            contribution: "提供 TikTok 国际版与亚太版双包名识别思路及多应用适配参考。",
            url: "https://github.com/zhosix/LiquidGlassHelper"
        ),
        CreditItem(
            icon: "book.fill",
            title: "RedGlassSwitch",
            authorAndLicense: "anothermio-pixel · GPL-3.0",
            contribution: "小红书液态玻璃配置键、直板优化/全局 profile 以及 MMKV v3 + JSON 双存储格式资料。",
            url: "https://github.com/anothermio-pixel/RedGlassSwitch-build-116"
        ),
        CreditItem(
            icon: "bolt.shield.fill",
            title: "ForceDuoApp 2.1",
            authorAndLicense: "34306 · GPL-3.0",
            contribution: "提供免 iCloud 云盘场景下使用本地 Documents/.carrier 自动兜底构建 FileProvider 书签载体的关键改进。",
            url: "https://github.com/34306/ForceDuoApp"
        ),
        CreditItem(
            icon: "wand.and.stars",
            title: "Samae",
            authorAndLicense: "Mikasa-san · GPL-3.0",
            contribution: "提供 iOS 26 原生 SwiftUI GlassEffectContainer / glassEffectID / glassEffectTransition 液态玻璃交互封装及系统级 Solarium 偏好键参考。",
            url: "https://github.com/Mikasa-san/Samae"
        ),
        CreditItem(
            icon: "sparkles.rectangle.stack",
            title: "Facet",
            authorAndLicense: "huami1314 · GPL-3.0-only",
            contribution: "提供系统级 Solarium 全局液态玻璃偏好键目录（IgnoreSolarium* / SBDisable*Specular / 实时预览与悬浮高光不透明度）及 cfprefsd 缓存刷新参考。",
            url: "https://github.com/huami1314/Facet"
        ),
        CreditItem(
            icon: "slider.horizontal.3",
            title: "plug",
            authorAndLicense: "cobradagoat · GPL-3.0",
            contribution: "提供 Solarium 外圈折射、HDR 高光与非聚焦边框线宽等系统级光学微调偏好键参考。",
            url: "https://github.com/cobradagoat/plug"
        ),
        CreditItem(
            icon: "arrow.triangle.2.circlepath",
            title: "NeoSpring",
            authorAndLicense: "rooootdev · neonmodder123 · skadz108 · GPL-3.0",
            contribution: "提供免越狱环境下的 WebKit 软注销（刷新 SpringBoard）机制，配合超时保护与安全取消逻辑。",
            url: "https://github.com/rooootdev/neospring"
        ),
        CreditItem(
            icon: "archivebox.fill",
            title: "Zstandard 1.5.7",
            authorAndLicense: "Meta (facebook/zstd) · BSD-3-Clause",
            contribution: "内置单文件 Zstandard 压缩解码库，供 TikTok ttzip 01 归档编解码使用。",
            url: "https://github.com/facebook/zstd"
        )
    ]

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
            Section {
                ForEach(items) { item in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(item.contribution)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            if let urlStr = item.url, let link = URL(string: urlStr) {
                                Link(destination: link) {
                                    Label("访问上游 GitHub 仓库", systemImage: "arrow.up.right.square")
                                        .font(.footnote.weight(.medium))
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    } label: {
                        Label {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.title).font(.body.weight(.semibold))
                                Text(item.authorAndLicense)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: item.icon)
                                .foregroundStyle(.tint)
                        }
                    }
                }
            } header: {
                Text("上游项目与原作者致谢")
            } footer: {
                Text("另外致谢 Bilibili-GlassHelper、DP-GlassHelper 与 WQ Files (kolbicz) 等开源社区贡献者。所有目标应用的名称、图标与商标权利均归各自权利人所有。")
            }

            Section("开源许可声明") {
                DisclosureGroup {
                    Text("「玻璃大王（GlassKing）」以 GNU GPL v3.0 协议免费开源发布，完整源码托管于 \(GKBrand.repoDisplay)。")
                    Text("本项目整合了 GPL-3.0-only（WCLab）、GPL-3.0-or-later（hotd0g、worse_query、WCDuoGlass、GlassAssistant、GlassForSlabs）与 BSD-3-Clause（zstd）组件，遵循上游许可条款完整保留版权署名并向所有人免费提供源码。")
                } label: {
                    Label("GNU GPL v3.0 开源合规说明", systemImage: "checkmark.seal.fill")
                }

                DisclosureGroup {
                    Text(noticeText)
                        .font(.caption2.monospaced())
                        .textSelection(.enabled)
                } label: {
                    Label("完整开源声明原文", systemImage: "doc.text")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("开源致谢")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task {
            let loaded = await Task.detached(priority: .userInitiated) { () -> String in
                guard let path = Bundle.main.path(forResource: "OpenSourceNotice", ofType: "txt"),
                      let s = try? String(contentsOfFile: path, encoding: .utf8) else {
                    return "完整开源许可声明见应用包内 LICENSE 与 OpenSourceNotice.txt。"
                }
                return s
            }.value
            noticeText = loaded
        }
    }
}
