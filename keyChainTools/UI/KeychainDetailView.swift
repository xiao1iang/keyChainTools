//
//  KeychainDetailView.swift
//  keyChainTools
//
//  条目详情：属性表 + 密钥打码/显示/复制 + 编辑模式下的删除（二次确认）。
//  全部为 mock，不读取真实密钥。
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

    private var groupName: String { MockData.groupShortName(for: item.accessGroupID) }
    private var fullGroup: String { item.accessGroupID }

    var body: some View {
        List {
            headerSection
            attributeSection
            secretSection
            if isEditing {
                Section {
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
                    Text("删除后不可撤销。请确认该条目不属于正在使用的 App。")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(item.title)
        .navigationBarTitleDisplayMode(.inline)
        .alert("已复制", isPresented: $showCopied) {
            Button("好", role: .cancel) {}
        } message: {
            Text("密钥已复制到剪贴板，60 秒后自动清除。")
        }
        .alert("删除此条目？", isPresented: $confirmDelete) {
            Button("删除", role: .destructive) {
                store.delete(item)
                presentationMode.wrappedValue.dismiss()
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除「\(item.title) · \(item.account)」。此操作不可撤销。")
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        Section {
            HStack(alignment: .center, spacing: Theme.Space.m) {
                TypeTile(type: item.type, size: 52)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(Theme.textPrimary)
                    Text(item.account.isEmpty ? item.service : item.account)
                        .font(.subheadline)
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(2)
                    HStack(spacing: 6) {
                        TagPill(text: item.type.displayName, tint: item.type.tint, filled: true)
                        TagPill(text: groupName)
                        if item.isPossiblyOrphaned {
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
            detailRow("类型", item.type.technicalName)
            detailRow("service / server", item.service, monospaced: true)
            detailRow("account", item.account.isEmpty ? "—" : item.account, monospaced: true)
            if !item.label.isEmpty { detailRow("label", item.label) }
            detailRow("访问组", fullGroup, monospaced: true)
            if !item.comment.isEmpty { detailRow("备注", item.comment) }
            detailRow("修改时间", RelativeTime.absolute(item.modifiedAt))
            detailRow("创建时间", RelativeTime.absolute(item.createdAt))
            detailRow("可访问性", item.accessibility, monospaced: true)
            detailRow("iCloud 同步", item.synchronizable ? "是" : "否")
        } header: {
            Text("属性")
        }
    }

    private var secretSection: some View {
        Section {
            HStack(spacing: Theme.Space.s) {
                Text(revealSecret ? item.secretPreview : "••••••••••••")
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
