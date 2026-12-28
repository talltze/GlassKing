//
//  Diagnostics.swift
//  玻璃大王 —— 诊断日志记录与错误报告导出
//

import Foundation
import SwiftUI
import UIKit

struct DiagnosticSnapshot {
    struct OutcomeItem {
        let id: String
        let title: String
        let ok: Bool
        let message: String
        let date: Date
    }
    struct LogItem {
        let id: String
        let title: String
        let text: String
    }
    let outcomes: [OutcomeItem]
    let logs: [LogItem]
    let enabled: [String: Bool]
}

enum DiagnosticsCenter {
    private static let fm = FileManager.default
    static var docsDir: URL { fm.urls(for: .documentDirectory, in: .userDomainMask)[0] }
    static var logsDir: URL { docsDir.appendingPathComponent("Logs", isDirectory: true) }
    static var failuresURL: URL { docsDir.appendingPathComponent("gk_failures.log") }
    static var lifecycleURL: URL { docsDir.appendingPathComponent("gk_app.log") }
    static var backupsDir: URL { docsDir.appendingPathComponent("Backups", isDirectory: true) }

    private static let stampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        df.locale = Locale(identifier: "en_US_POSIX")
        return df
    }()

    private static let fileStampFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd-HHmmss"
        df.locale = Locale(identifier: "en_US_POSIX")
        return df
    }()

    private static let ioLock = NSRecursiveLock()
    private static let maxLogBytes = 512 * 1024

    private static func formatted(_ date: Date) -> String {
        ioLock.lock(); defer { ioLock.unlock() }
        return stampFormatter.string(from: date)
    }

    private static func append(_ text: String, to url: URL) {
        guard let data = text.data(using: .utf8) else { return }
        ioLock.lock(); defer { ioLock.unlock() }
        if !fm.fileExists(atPath: url.path) { fm.createFile(atPath: url.path, contents: nil) }
        if let attrs = try? fm.attributesOfItem(atPath: url.path),
           let size = attrs[.size] as? NSNumber, size.intValue > maxLogBytes,
           let old = try? Data(contentsOf: url) {
            let keepFrom = old.count - maxLogBytes / 2
            var cut = keepFrom
            if let nl = old.range(of: Data([0x0A]), options: [], in: keepFrom..<old.count) {
                cut = nl.upperBound
            }
            try? old.subdata(in: cut..<old.count).write(to: url, options: .atomic)
        }
        guard let fh = try? FileHandle(forWritingTo: url) else { return }
        defer { try? fh.close() }
        _ = try? fh.seekToEnd()
        try? fh.write(contentsOf: data)
    }

    @MainActor
    static func snapshot(from state: AppState) -> DiagnosticSnapshot {
        var outcomes: [DiagnosticSnapshot.OutcomeItem] = []
        var logs: [DiagnosticSnapshot.LogItem] = []
        for module in AppModule.all {
            if let o = state.outcomes[module.id] {
                outcomes.append(.init(id: module.id, title: module.title, ok: o.ok, message: o.message, date: o.date))
            }
            let text = state.logs[module.id] ?? ""
            if !text.isEmpty || state.outcomes[module.id] != nil {
                logs.append(.init(id: module.id, title: module.title, text: text))
            }
        }
        var enabled: [String: Bool] = [:]
        for module in AppModule.all {
            enabled[module.id] = state.enabledStates[module.id] ?? UserDefaults.standard.bool(forKey: "ZBEnabled_\(module.id)")
        }
        return DiagnosticSnapshot(outcomes: outcomes, logs: logs, enabled: enabled)
    }

    static func exportReport(snapshot: DiagnosticSnapshot, completion: @escaping (URL?) -> Void) {
        DispatchQueue.global(qos: .userInitiated).async {
            let url = writeReport(snapshot: snapshot)
            DispatchQueue.main.async { completion(url) }
        }
    }

    static func record(moduleID: String, title: String, action: String, ok: Bool, message: String, log: String) {
        let stamp = formatted(Date())
        let entry = """
        ===== [\(stamp)] \(title) (\(moduleID)) · \(action) · \(ok ? "成功" : "失败") =====
        结果: \(message)
        \(log.isEmpty ? "(无详细日志)" : log)

        """
        ioLock.lock(); defer { ioLock.unlock() }
        try? fm.createDirectory(at: logsDir, withIntermediateDirectories: true)
        try? entry.write(to: logsDir.appendingPathComponent("last_\(moduleID).log"), atomically: true, encoding: .utf8)
        if !ok { append(entry, to: failuresURL) }
    }

    static func recordLifecycle(_ event: String) {
        let mode = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery") ? "worse_query-only" : "hotd0g-first"
        let line = "[\(formatted(Date()))] v\(GKBrand.version)(\(GKBrand.build)) mode=\(mode) \(event)\n"
        append(line, to: lifecycleURL)
    }

    static func writeReport(snapshot: DiagnosticSnapshot) -> URL? {
        let text = buildReport(snapshot: snapshot)
        let name = "玻璃大王_诊断报告_\(fileStampFormatter.string(from: Date())).txt"
        let url = fm.temporaryDirectory.appendingPathComponent(name)
        do {
            try text.write(to: url, atomically: true, encoding: .utf8)
            return url
        } catch { return nil }
    }

    static func buildReport(snapshot: DiagnosticSnapshot) -> String {
        let bundleID = Bundle.main.bundleIdentifier ?? "?"
        let device = UIDevice.current
        let backend = ZBBackend.shared()
        let preferWQ = UserDefaults.standard.bool(forKey: "ZBPreferWorseQuery")

        var out = ""
        out += "玻璃大王 (GlassKing) · 诊断报告\n"
        out += "生成时间: \(formatted(Date()))\n"
        out += "App: \(GKBrand.version) (\(GKBrand.build))  Bundle: \(bundleID)\n"
        out += "仓库: \(GKBrand.repoURL.absoluteString)\n"
        out += "系统: \(device.systemName) \(device.systemVersion) (\(ProcessInfo.processInfo.operatingSystemVersionString))\n"
        out += "设备: \(device.model) / \(deviceModelIdentifier())\n"
        out += "通道模式: \(preferWQ ? "仅 worse_query" : "hotd0g 优先，worse_query 回退")\n"
        let sig = backend.signatureIdentityStatus() as NSDictionary
        out += "签名身份: appID=\(sig["applicationIdentifier"] ?? "(none)") signingID=\(sig["signingIdentifier"] ?? "(none)")\n"
        out += "后端诊断: \(backend.diagnostic())\n"
        out += "最近成功通道: \(backend.lastRoute())\n\n"

        out += "===== 一、模块启用状态 =====\n"
        for m in AppModule.all {
            let on = snapshot.enabled[m.id] ?? false
            let ed = m.editionBadge.map { " [\($0)]" } ?? ""
            out += "\(m.title)\(ed) (\(m.id) / \(m.bundleID)): \(on ? "开启" : "关闭")\n"
        }
        out += "\n===== 二、最近操作结果 =====\n"
        if snapshot.outcomes.isEmpty { out += "(无)\n" }
        for item in snapshot.outcomes {
            out += "[\(formatted(item.date))] \(item.title) (\(item.id)): \(item.ok ? "成功" : "失败") - \(item.message)\n"
        }
        out += "\n===== 三、详细操作日志 =====\n"
        for item in snapshot.logs {
            out += "----- \(item.title) (\(item.id)) -----\n\(item.text)\n\n"
        }
        out += "===== 四、历史失败记录 =====\n"
        out += tailText(url: failuresURL, maxChars: 120_000)
        out += "\n===== 五、备份目录清单 =====\n"
        out += directoryListing(backupsDir, prefix: "Backups/", depth: 0, limit: 400)
        out += "\n===== 六、调试日志 =====\n"
        out += tailText(url: URL(fileURLWithPath: backend.debugLogPath()), maxChars: 160_000)
        return out
    }

    private static func directoryListing(_ dir: URL, prefix: String, depth: Int, limit: Int) -> String {
        guard depth <= 4, fm.fileExists(atPath: dir.path),
              let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey]) else {
            return depth == 0 ? "(备份目录不存在)\n" : ""
        }
        var lines: [String] = []
        for url in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            if lines.count >= limit { lines.append("  …(已截断)\n"); break }
            let vals = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
            if vals?.isDirectory == true {
                lines.append("  \(prefix)\(url.lastPathComponent)/\n")
                lines.append(directoryListing(url, prefix: prefix + url.lastPathComponent + "/", depth: depth + 1, limit: limit - lines.count))
            } else {
                lines.append("  \(prefix)\(url.lastPathComponent)  \(vals?.fileSize ?? 0) B\n")
            }
        }
        return lines.joined()
    }

    private static func tailText(url: URL, maxChars: Int) -> String {
        guard let data = try? Data(contentsOf: url) else { return "(无)\n" }
        let text = String(decoding: data, as: UTF8.self)
        if text.count <= maxChars { return text.isEmpty ? "(空)\n" : text }
        return "…(已省略前 \(text.count - maxChars) 字符)\n" + String(text.suffix(maxChars))
    }

    static func deviceModelIdentifier() -> String {
        var uts = utsname()
        uname(&uts)
        return withUnsafeBytes(of: &uts.machine) { buf in
            String(decoding: Array(buf.prefix(while: { $0 != 0 })), as: UTF8.self)
        }
    }
}

struct ExportLogRow: View {
    var styledCardRow: Bool = false
    @EnvironmentObject private var state: AppState
    @State private var exporting = false
    @State private var shareItem: ShareItem?
    @State private var exportError: String?

    var body: some View {
        Group {
            if styledCardRow {
                Button {
                    GKHaptic.light()
                    exportLogs()
                } label: {
                    HStack(spacing: 12) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 28, height: 28)
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        Text(exporting ? "正在生成诊断报告…" : "导出诊断错误报告")
                            .font(.body)
                            .foregroundStyle(.primary)
                        Spacer(minLength: 8)
                        if exporting {
                            ProgressView().controlSize(.small)
                        } else {
                            Image(systemName: "arrow.up.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    exportLogs()
                } label: {
                    Label(exporting ? "正在生成诊断报告…" : "导出诊断错误报告", systemImage: "square.and.arrow.up")
                }
            }
        }
        .disabled(exporting)
        .sheet(item: $shareItem) { item in
            ShareSheet(items: [item.url])
        }
        .alert("导出失败", isPresented: Binding(
            get: { exportError != nil },
            set: { if !$0 { exportError = nil } }
        )) {
            Button("好", role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
    }

    private func exportLogs() {
        guard !exporting else { return }
        exporting = true
        let snap = DiagnosticsCenter.snapshot(from: state)
        DiagnosticsCenter.exportReport(snapshot: snap) { url in
            exporting = false
            if let url { shareItem = ShareItem(url: url) }
            else { exportError = "无法生成诊断报告文件，请检查设备存储空间。" }
        }
    }
}
