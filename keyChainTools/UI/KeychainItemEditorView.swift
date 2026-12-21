//
//  KeychainItemEditorView.swift
//  keyChainTools
//
//  新增 / 编辑 Generic Password 的独立表单页（mock）。写入仅限本 App 默认
//  访问组；保存后把新的 `KeychainItem` 交回给调用方（列表或详情页）。
//

import SwiftUI

struct KeychainItemEditorView: View {
    enum Mode {
        case add
        case edit(KeychainItem)
    }

    let mode: Mode
    let onSave: (KeychainItem) -> Void

    @Environment(\.presentationMode) private var presentationMode

    @State private var service: String
    @State private var account: String
    @State private var password: String
    @State private var label: String
    @State private var comment: String

    init(mode: Mode, onSave: @escaping (KeychainItem) -> Void) {
        self.mode = mode
        self.onSave = onSave
        switch mode {
        case .add:
            _service = State(initialValue: "")
            _account = State(initialValue: "")
            _password = State(initialValue: "")
            _label = State(initialValue: "")
            _comment = State(initialValue: "")
        case .edit(let item):
            _service = State(initialValue: item.service)
            _account = State(initialValue: item.account)
            _password = State(initialValue: "")
            _label = State(initialValue: item.label)
            _comment = State(initialValue: item.comment)
        }
    }

    private var editingItem: KeychainItem? {
        if case let .edit(item) = mode { return item }
        return nil
    }

    private var isEditMode: Bool { editingItem != nil }

    private var canSave: Bool {
        guard !service.trimmingCharacters(in: .whitespaces).isEmpty,
              !account.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        // Adding a new item requires a password; editing may leave it blank to
        // keep the existing (mock) secret.
        return isEditMode || !password.isEmpty
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("service（必填，如 com.example.app）", text: $service)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    TextField("account（必填）", text: $account)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    SecureField(isEditMode ? "password（留空则不修改）" : "password（必填）", text: $password)
                    TextField("label（可选）", text: $label)
                    TextField("备注（可选）", text: $comment)
                } header: {
                    Text("Generic Password")
                } footer: {
                    Text("v1.0 仅支持新增 / 编辑 Generic Password，且写入本 App 默认访问组。")
                }

                Section {
                    HStack {
                        Text("访问组")
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        Text(MockData.appAccessGroupFull)
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundColor(Theme.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                    .frame(minHeight: 44)

                    HStack {
                        Text("可访问性")
                            .foregroundColor(Theme.textSecondary)
                        Spacer()
                        Text("WhenUnlocked")
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundColor(Theme.textPrimary)
                    }
                    .frame(minHeight: 44)
                } footer: {
                    Text("访问组为只读；v1.0 暂不支持跨组写入。")
                }
            }
            .tint(Theme.accent)
            .navigationTitle(isEditMode ? "编辑条目" : "新增条目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { presentationMode.wrappedValue.dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled(!canSave)
                }
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Save

    private func save() {
        let trimmedService = service.trimmingCharacters(in: .whitespaces)
        let trimmedAccount = account.trimmingCharacters(in: .whitespaces)
        let trimmedLabel = label.trimmingCharacters(in: .whitespaces)
        let trimmedComment = comment.trimmingCharacters(in: .whitespaces)

        if let existing = editingItem {
            let secret = password.isEmpty ? existing.secretPreview : masked(password)
            let updated = KeychainItem(
                id: existing.id,
                type: existing.type,
                title: existing.title.isEmpty ? trimmedService : existing.title,
                service: trimmedService,
                account: trimmedAccount,
                accessGroup: existing.accessGroup,
                accessGroupFull: existing.accessGroupFull,
                label: trimmedLabel,
                comment: trimmedComment,
                modifiedAt: Date(),
                createdAt: existing.createdAt,
                isPossiblyOrphaned: existing.isPossiblyOrphaned,
                accessibility: existing.accessibility,
                synchronizable: existing.synchronizable,
                secretPreview: secret
            )
            onSave(updated)
        } else {
            let newItem = KeychainItem(
                type: .genericPassword,
                title: trimmedLabel.isEmpty ? trimmedService : trimmedLabel,
                service: trimmedService,
                account: trimmedAccount,
                accessGroup: MockData.appAccessGroupShort,
                accessGroupFull: MockData.appAccessGroupFull,
                label: trimmedLabel,
                comment: trimmedComment,
                modifiedAt: Date(),
                createdAt: Date(),
                secretPreview: masked(password)
            )
            onSave(newItem)
        }
        presentationMode.wrappedValue.dismiss()
    }

    private func masked(_ secret: String) -> String {
        guard !secret.isEmpty else { return "••••••••••••" }
        let prefix = String(secret.prefix(min(4, secret.count)))
        return prefix + "••••••••"
    }
}
