//
//  FAQView.swift
//  玻璃大王 —— 本机自查与常见问题排查
//

import SwiftUI
import UIKit

private enum CheckLevel { case ok, warn, fail, info }

private struct LiveCheck: Identifiable {
    let id: String
    let title: String
    let value: String
    let detail: String
    let level: CheckLevel
}

struct FAQView: View {
    @State private var checks: [LiveCheck] = []
    @State private var probing = false

    private let faqs: [(String, String)] = [
        ("打开后白屏、黑屏或闪退", "重签时请保持权限默认留空，不要额外勾选权限；共享证书无法访问时，将 Bundle ID 改为证书对应包名重新安装。"),
        ("提示未找到目标应用容器", "请确认已安装对应版本（例如 TikTok 区分国际版 musically 与亚太版 Ame），并至少打开登录进入首页一次，再彻底划掉后台重试。"),
        ("开启成功但界面无变化", "请确认写入前已从后台完全退出目标 App；小红书仅支持 iOS 27.1+ 且建议断网操作；TikTok 建议同时开启「防还原保护」。"),
        ("TikTok 此前装过其他工具的防还原触发器", "本工具已在事务内自动兼容并安全解除/恢复防还原触发器，不会再报 not an error。")
    ]

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
            Section {
                if checks.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text(probing ? "正在自查本机环境…" : "尚未检测").foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(checks) { item in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: icon(item.level))
                                .foregroundStyle(color(item.level))
                                .frame(width: 22)
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(item.title).font(.subheadline.weight(.semibold))
                                    Spacer()
                                    Text(item.value)
                                        .font(.footnote)
                                        .foregroundStyle(color(item.level))
                                }
                                Text(item.detail)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 2)
                    }
                }
                Button { runChecks() } label: {
                    Label(probing ? "正在检测…" : "重新自查", systemImage: "arrow.clockwise")
                }
                .disabled(probing)
            } header: {
                Text("本机环境自查")
            }

            Section("常见问题") {
                ForEach(Array(faqs.enumerated()), id: \.offset) { _, pair in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(pair.0).font(.subheadline.weight(.semibold))
                        Text(pair.1).font(.footnote).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 3)
                }
            }

            Section("还是解决不了？") {
                ExportLogRow()
                Link(destination: GKBrand.repoURL) {
                    Label("前往 GitHub 仓库反馈", systemImage: "link")
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("常见问题与自查")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task { runChecks() }
    }

    private func icon(_ level: CheckLevel) -> String {
        switch level {
        case .ok: return "checkmark.circle.fill"
        case .warn: return "exclamationmark.triangle.fill"
        case .fail: return "xmark.circle.fill"
        case .info: return "info.circle.fill"
        }
    }

    private func color(_ level: CheckLevel) -> Color {
        switch level {
        case .ok: return .green
        case .warn: return .orange
        case .fail: return .red
        case .info: return .secondary
        }
    }

    private func runChecks() {
        guard !probing else { return }
        probing = true
        let device = UIDevice.current
        let sysText = "\(device.systemName) \(device.systemVersion)"
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let machine = DiagnosticsCenter.deviceModelIdentifier()
        let isPhone = device.userInterfaceIdiom == .phone || machine.hasPrefix("iPhone")
        let isPad = device.userInterfaceIdiom == .pad || machine.hasPrefix("iPad")
        let isSupportedDevice = isPhone || isPad
        let deviceLabel = isPhone ? "iPhone (\(machine))" : (isPad ? "iPad (\(machine))" : machine)
        let bundleID = Bundle.main.bundleIdentifier ?? ""
        let preferWQ = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery")

        DispatchQueue.global(qos: .userInitiated).async {
            let backend = ZBBackend.shared()
            let prereq = backend.hotd0gPrereqStatus() as NSDictionary
            let xpcOK = (prereq["xpc"] as? NSNumber)?.boolValue ?? false
            let carrierOK = (prereq["carrier"] as? NSNumber)?.boolValue ?? false
            let carrierSrc = prereq["carrierSource"] as? String ?? "none"
            let probe = backend.probeSandboxStatus() as NSDictionary
            let probeOK = (probe["ok"] as? NSNumber)?.boolValue ?? false

            var out: [LiveCheck] = []
            if os.majorVersion < 26 {
                out.append(.init(id: "os", title: "系统版本", value: sysText, detail: "需要 iOS / iPadOS 26.0 或更高版本。", level: .fail))
            } else if os.majorVersion > 27 || (os.majorVersion == 27 && os.minorVersion > 3) {
                out.append(.init(id: "os", title: "系统版本", value: sysText, detail: "系统版本较新，沙盒通道可能受限。", level: .warn))
            } else {
                out.append(.init(id: "os", title: "系统版本", value: sysText, detail: "满足要求。", level: .ok))
            }

            out.append(.init(
                id: "dev", title: "设备类型",
                value: deviceLabel,
                detail: isSupportedDevice ? "满足 iOS / iPadOS 设备要求。" : "仅支持 iOS / iPadOS 设备。",
                level: isSupportedDevice ? .ok : .fail
            ))

            out.append(.init(
                id: "bid", title: "Bundle ID",
                value: bundleID.isEmpty ? "未知" : bundleID,
                detail: bundleID == GKBrand.bundleID ? "默认包名；共享证书如无法访问可改为证书包名。" : "已使用自定义 Bundle ID。",
                level: bundleID == GKBrand.bundleID ? .ok : .info
            ))

            if preferWQ {
                out.append(.init(
                    id: "route", title: "访问通道", value: probeOK ? "worse_query 正常" : "不可用",
                    detail: probe["detail"] as? String ?? "请改回默认 hotd0g 通道。",
                    level: probeOK ? .ok : .fail
                ))
            } else if xpcOK && carrierOK {
                out.append(.init(
                    id: "route", title: "访问通道", value: "hotd0g 正常",
                    detail: "VoiceShortcuts XPC 正常，当前书签载体：\(carrierSrc)。",
                    level: .ok
                ))
            } else {
                out.append(.init(
                    id: "route", title: "访问通道", value: "需检查",
                    detail: prereq["error"] as? String ?? "请确认已开启 iCloud 云盘并重启手机后重试。",
                    level: .fail
                ))
            }

            DispatchQueue.main.async {
                checks = out
                probing = false
            }
        }
    }
}
