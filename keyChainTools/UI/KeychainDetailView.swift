//
//  KeychainDetailView.swift
//  keyChainTools
//
//  条目详情：属性表 + 密钥按需加载（默认打码）+ 复制 + 编辑入口 + 编辑模式下删除。
//  密钥只在点击「显示」时通过 store.loadSecret(for:) 请求真实 Data；Certificate /
//  Key / Identity 仅展示元数据，不展示私钥。
//

import SwiftUI
import UIKit

struct KeychainDetailView: View {
    let item: KeychainItem
    @ObservedObject var store: KeychainStore
    var isEditing: Bool

    @Environment(\.presentationMode) private var presentationMode
    @Environment(\.scenePhase) private var scenePhase

    @State private var revealSecret = false
    @State private var secretData: Data?
    @State private var isLoadingSecret = false
    @State private var secretError: String?
    @State private var showCopied = false
    @State private var confirmDelete = false
    @State private var showEditor = false

    /// Latest version of this item from the store (reflects edits immediately).
    private var current: KeychainItem {
        store.items.first(where: { $0.id == item.id }) ?? item
    }

    /// Certificate / Key / Identity never expose private material.
    private var isMetadataOnlyType: Bool {
        current.type == .certificate || current.type == .key || current.type == .identity
    }

    var body: some View {
        List {
            headerSection
            attributeSection
            if isMetadataOnlyType {
                metadataOnlySection
            } else {
                secretSection
            }
            actionSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle(current.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showEditor) {
            KeychainItemEditorView(mode: .edit(current), store: store)
        }
        .alert("已复制", isPresented: $showCopied) {
            Button("好", role: .cancel) {}
        } message: {
            Text("密钥已复制到剪贴板，60 秒后自动清除。")
        }
        .alert("删除此条目？", isPresented: $confirmDelete) {
            Button("删除", role: .destructive) {
                Task {
                    await store.delete(current)
                    presentationMode.wrappedValue.dismiss()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除「\(current.title) · \(current.account)」。此操作不可撤销。")
        }
        .onChange(of: scenePhase) { phase in
            // 进入后台立即隐藏已显示的密钥。
            if phase != .active { revealSecret = false }
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        Section {
            HStack(alignment: .center, spacing: Theme.Space.m) {
                TypeTile(type: current.type, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(current.title)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(Theme.textPrimary)
                    Text(current.account.isEmpty ? current.service : current.account)
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        TagPill(text: current.type.displayName, tint: current.type.tint, filled: true)
                        if current.isPossiblyOrphaned {
                            TagPill(text: "可能残留", tint: .orange,
                                    systemImage: "exclamationmark.triangle.fill", filled: true)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 4)
        }
    }

    private var attributeSection: some View {
        Section {
            detailRow("类型", current.type.technicalName)
            detailRow("service / server", current.service, monospaced: true)
            detailRow("account", current.account.isEmpty ? "—" : current.account, monospaced: true)
            if !current.label.isEmpty { detailRow("label", current.label) }
            if !current.subject.isEmpty { detailRow("subject", current.subject) }
            if !current.issuer.isEmpty { detailRow("issuer", current.issuer) }
            if !current.keyClassName.isEmpty { detailRow("key class", current.keyClassName) }
            detailRow("访问组", current.accessGroupFull.isEmpty ? "—" : current.accessGroupFull, monospaced: true)
            detailRow("bundle id", current.accessGroup.isEmpty ? "—" : current.accessGroup, monospaced: true)
            if !current.comment.isEmpty { detailRow("备注", current.comment) }
            detailRow("修改时间", RelativeTime.absolute(current.modifiedAt))
            detailRow("创建时间", RelativeTime.absolute(current.createdAt))
            detailRow("可访问性", current.accessibility, monospaced: true)
            detailRow("iCloud 同步", current.synchronizable ? "是" : "否")
        } header: {
            Text("属性")
        }
    }

    private var secretSection: some View {
        Section {
            HStack(spacing: Theme.Space.s) {
                if isLoadingSecret {
                    ProgressView()
                    Text("正在读取密钥…")
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(Theme.textSecondary)
                } else {
                    Text(secretDisplay)
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(secretError == nil ? Theme.textPrimary : .orange)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .textSelection(.enabled)
                }

                Spacer(minLength: Theme.Space.s)

                Button {
                    toggleSecret()
                } label: {
                    Label(revealSecret ? "隐藏" : "显示",
                          systemImage: revealSecret ? "eye.slash" : "eye")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 16, weight: .semibold))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .disabled(isLoadingSecret)
                .accessibilityLabel(revealSecret ? "隐藏密钥" : "显示密钥")

                Button {
                    copySecret()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .disabled(isLoadingSecret)
                .accessibilityLabel("复制密钥")
            }

            if let secretError {
                Text(secretError)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("密钥")
        } footer: {
            Text("密钥默认打码；点击显示时才从 Keychain 读取，30 秒后自动隐藏，App 退到后台立即隐藏。复制后 60 秒自动清除。")
        }
    }

    private var metadataOnlySection: some View {
        Section {
            HStack(spacing: Theme.Space.s) {
                Image(systemName: "lock.shield.fill")
                    .foregroundColor(Theme.textSecondary)
                Text("此类型（\(current.type.displayName)）仅展示元数据，不读取或展示私钥内容。")
                    .font(.footnote)
                    .foregroundColor(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minHeight: 44)
        } header: {
            Text("密钥")
        }
    }

    @ViewBuilder
    private var actionSection: some View {
        if isEditing {
            Section {
                Button {
                    showEditor = true
                } label: {
                    HStack {
                        Spacer()
                        Label("编辑条目", systemImage: "square.and.pencil")
                        Spacer()
                    }
                    .frame(minHeight: 44)
                }
                .disabled(isMetadataOnlyType)

                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    HStack {
                        Spacer()
                        Label("删除此条目", systemImage: "trash")
                        Spacer()
                    }
                    .frame(minHeight: 44)
                }
            } footer: {
                Text("删除后不可撤销。编辑仅支持 Generic Password；访问组为只读。")
            }
        } else {
            Section {
                HStack(spacing: Theme.Space.s) {
                    Image(systemName: "lock.fill")
                        .foregroundColor(Theme.textSecondary)
                    Text("当前为只读模式。如需编辑或删除，请回到列表解锁进入编辑模式。")
                        .font(.footnote)
                        .foregroundColor(Theme.textSecondary)
                }
                .frame(minHeight: 44)
            }
        }
    }

    // MARK: - Secret handling

    private var secretDisplay: String {
        if revealSecret, let data = secretData {
            return format(data)
        }
        return "••••••••••••"
    }

    private func format(_ data: Data) -> String {
        if let text = String(data: data, encoding: .utf8), !text.isEmpty {
            return text
        }
        // 非 UTF-8 数据：十六进制预览前 32 字节，避免解码崩溃。
        let preview = data.prefix(32).map { String(format: "%02x", $0) }.joined()
        return data.count > 32 ? preview + "…" : preview
    }

    private func toggleSecret() {
        if revealSecret {
            revealSecret = false
            return
        }
        if secretData != nil {
            revealSecret = true
            scheduleAutoHide()
            return
        }
        guard current.persistentRef != nil else {
            secretError = "此条目没有可用的 persistent reference，无法读取密钥。"
            return
        }
        isLoadingSecret = true
        secretError = nil
        Task {
            let data = await store.loadSecret(for: current)
            isLoadingSecret = false
            if let data {
                secretData = data
                revealSecret = true
                scheduleAutoHide()
            } else {
                secretError = store.lastError ?? "无法读取密钥。"
            }
        }
    }

    private func scheduleAutoHide() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
            if revealSecret { withAnimation { revealSecret = false } }
        }
    }

    private func copySecret() {
        Task {
            var data = secretData
            if data == nil {
                data = await store.loadSecret(for: current)
                secretData = data
            }
            guard let data else {
                secretError = store.lastError ?? "无法读取密钥。"
                return
            }
            let pasteboard = UIPasteboard.general
            pasteboard.setItems(
                [[UIPasteboard.typeAutomatic: data]],
                options: [.expirationDate: Date().addingTimeInterval(60)]
            )
            showCopied = true
        }
    }

    // MARK: - Helpers

    private func detailRow(_ label: String, _ value: String, monospaced: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.m) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(Theme.textSecondary)
                .frame(width: 108, alignment: .leading)
            Spacer(minLength: Theme.Space.s)
            Text(value)
                .font(monospaced ? .system(.subheadline, design: .monospaced) : .subheadline)
                .foregroundColor(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .frame(minHeight: 40)
    }
}
