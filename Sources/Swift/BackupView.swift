//
//  BackupView.swift
//  玻璃大王 —— 备份与恢复页面
//

import SwiftUI
import UniformTypeIdentifiers

struct BackupView: View {
    @AppStorage(BackupStore.enabledKey) private var mirrorEnabled = false
    @State private var status = BackupMirrorStatus()
    @State private var busy = false
    @State private var resultText = ""
    @State private var resultOK = true
    @State private var shareItems: [Any] = []
    @State private var showShare = false
    @State private var showImporter = false
    @State private var probed = false

    var body: some View {
        ZStack {
            GKAuroraCanvas()

            List {
            Section("本机备份") {
                LabeledContent("备份文件", value: "\(status.localFiles) 个")
                Text("Documents/Backups")
                    .font(.footnote.monospaced())
                    .foregroundStyle(.secondary)
                Text("可在「文件」App → 我的 iPhone / iPad → 玻璃大王 → Backups 中查看。卸载本工具会清除容器内本地备份。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Toggle("自动镜像到 iCloud 云盘", isOn: $mirrorEnabled)
                    .disabled(busy)
                    .onChange(of: mirrorEnabled) { _, on in
                        if on {
                            runAsync { BackupStore.syncNow() }
                        } else {
                            BackupStore.resetSession()
                            resultOK = true
                            resultText = "已关闭自动镜像；本机备份与导出功能不受影响。"
                            reloadStatus()
                        }
                    }
                LabeledContent("云端状态") {
                    HStack(spacing: 6) {
                        if busy { ProgressView().controlSize(.small) }
                        Text(cloudStatusText)
                            .foregroundStyle(status.cloudReady ? Color.primary : Color.secondary)
                    }
                }
                LabeledContent("云端目录", value: "iCloud 云盘 / \(BackupStore.mirrorFolder)")
                if status.cloudReady || !status.lastSync.isEmpty {
                    LabeledContent("云端文件", value: "\(status.cloudFiles) 个")
                    if !status.lastSync.isEmpty { LabeledContent("最近同步", value: status.lastSync) }
                }
                if !status.message.isEmpty && mirrorEnabled {
                    Text(status.message).font(.footnote).foregroundStyle(.secondary)
                }
                Button { runAsync { BackupStore.syncNow() } } label: {
                    Label("立即同步到 iCloud", systemImage: "arrow.triangle.2.circlepath.icloud")
                }
                .disabled(busy)
                Button { runAsync { BackupStore.restoreMissingFromCloud() } } label: {
                    Label("从 iCloud 补充本地缺失备份", systemImage: "arrow.down.circle")
                }
                .disabled(busy)
            } header: {
                Text("iCloud 云盘镜像")
            } footer: {
                Text("开启后自动将本机备份镜像至你自己的 iCloud 云盘「\(BackupStore.mirrorFolder)/Backups」，更换签名或重装后可自动恢复。")
            }

            Section {
                Button { exportArchive() } label: {
                    Label("导出备份包 (.gkbackup)", systemImage: "square.and.arrow.up")
                }
                .disabled(busy || status.localFiles == 0)
                Button { showImporter = true } label: {
                    Label("导入备份包（兼容 .gkbackup / .zbbackup）", systemImage: "square.and.arrow.down")
                }
                .disabled(busy)
                if !resultText.isEmpty {
                    Text(resultText)
                        .font(.footnote)
                        .foregroundStyle(resultOK ? Color.primary : Color.orange)
                }
            } header: {
                Text("导出与导入")
            } footer: {
                Text("导入仅补充本地缺失的备份文件，不会覆盖已有原始基线。")
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .vertical)
        }
        .navigationTitle("备份与恢复")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if busy { ProgressView() }
            }
        }
        .onAppear {
            reloadStatus()
            if mirrorEnabled && !probed {
                probed = true
                busy = true
                DispatchQueue.global(qos: .userInitiated).async {
                    let r = BackupStore.checkCloudAccess()
                    DispatchQueue.main.async {
                        busy = false
                        resultOK = r.ok
                        if !r.ok && resultText.isEmpty { resultText = r.message }
                        reloadStatus()
                    }
                }
            }
        }
        .sheet(isPresented: $showShare) { ShareSheet(items: shareItems) }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.data], allowsMultipleSelection: false) { res in
            switch res {
            case .success(let urls):
                guard let u = urls.first else { return }
                importArchive(from: u)
            case .failure(let err):
                resultOK = false
                resultText = "选择文件失败：\(err.localizedDescription)"
            }
        }
    }

    private var cloudStatusText: String {
        if !mirrorEnabled { return "未开启" }
        if busy { return "检测中…" }
        if status.cloudReady { return "可用" }
        return status.message.isEmpty ? "未检测" : "不可用"
    }

    private func reloadStatus() {
        BackupStore.fetchStatus { snap in status = snap }
    }

    private func runAsync(_ work: @escaping () -> (ok: Bool, message: String)) {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            let r = work()
            DispatchQueue.main.async {
                busy = false
                resultOK = r.ok
                resultText = r.message
                reloadStatus()
            }
        }
    }

    private func exportArchive() {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let url = try BackupStore.makeExportFile()
                DispatchQueue.main.async {
                    busy = false
                    shareItems = [url]
                    showShare = true
                    resultOK = true
                    resultText = "已生成备份包：\(url.lastPathComponent)"
                }
            } catch {
                DispatchQueue.main.async {
                    busy = false
                    resultOK = false
                    resultText = "导出失败：\(error.localizedDescription)"
                }
            }
        }
    }

    private func importArchive(from url: URL) {
        guard !busy else { return }
        busy = true
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let r = try BackupStore.importArchive(data)
                DispatchQueue.main.async {
                    busy = false
                    resultOK = true
                    resultText = "导入完成：新增 \(r.imported) 个，跳过 \(r.skipped) 个"
                    reloadStatus()
                    BackupStore.syncAfterOperation()
                }
            } catch {
                DispatchQueue.main.async {
                    busy = false
                    resultOK = false
                    resultText = "导入失败：\(error.localizedDescription)"
                }
            }
        }
    }
}
