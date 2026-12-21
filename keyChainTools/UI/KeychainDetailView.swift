//
//  KeychainDetailView.swift
//  keyChainTools
//
//  条目详情：属性表 + 密钥打码/显示/复制 + 编辑入口 + 编辑模式下删除（二次确认）。
//  全部为 mock，不读取真实密钥。详情始终读取 store 中的最新条目，编辑后实时更新。
//

import SwiftUI

struct KeychainDetailView: View {
    let item: KeychainItem
    @ObservedObject var store: KeychainStore
    var isEditing: Bool

    @Environment(\.presentationMode) private var presentationMode
    @State private var revealSecret = false
    @State private var showCopied = false
    @State private var confirmDelete = false
    @State private var showEditor = false

    /// Latest version of this item from the store (reflects edits immediately).
    private var current: KeychainItem {
        store.items.first(where: { $0.id == item.id }) ?? item
    }

    var body: some View {
        List {
            headerSection
            attributeSection
            secretSection
            actionSection
        }
        .listStyle(.insetGrouped)
        .navigationTitle(current.title)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showEditor) {
            KeychainItemEditorView(mode: .edit(current)) { updated in
                store.upsert(updated)
            }
        }
        .alert("已复制", isPresented: $showCopied) {
            Button("好", role: .cancel) {}
        } message: {
            Text("密钥已复制到剪贴板，60 秒后自动清除。")
        }
        .alert("删除此条目？", isPresented: $confirmDelete) {
            Button("删除", role: .destructive) {
                store.delete(current)
                presentationMode.wrappedValue.dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除「\(current.title) · \(current.account)」。此操作不可撤销。")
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
            detailRow("访问组", current.accessGroupFull, monospaced: true)
            detailRow("bundle id", current.accessGroup, monospaced: true)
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
                Text(revealSecret ? current.secretPreview : "••••••••••••")
                    .font(.system(.body, design: .monospaced))
                    .foregroundColor(Theme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: Theme.Space.s)

                Button {
                    withAnimation { revealSecret.toggle() }
                } label: {
                    Label(revealSecret ? "隐藏" : "显示",
                          systemImage: revealSecret ? "eye.slash" : "eye")
                        .labelStyle(.iconOnly)
                        .font(.system(size: 16, weight: .semibold))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel(revealSecret ? "隐藏密钥" : "显示密钥")

                Button {
                    showCopied = true
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 15, weight: .semibold))
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityLabel("复制密钥")
            }
        } header: {
            Text("密钥")
        } footer: {
            Text("密钥默认打码；显示后请及时隐藏，复制后 60 秒自动清除。Certificate / Key / Identity 仅展示元数据。")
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
                Text("删除后不可撤销。编辑可修改 service / account / label / 备注与密钥。")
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
