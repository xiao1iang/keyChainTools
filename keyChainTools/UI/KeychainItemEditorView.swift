//
//  KeychainItemEditorView.swift
//  keyChainTools
//
//  新增 / 编辑 Generic Password 的真实表单页。保存调用 `KeychainStore` 的真实
//  Keychain 写入；访问组为只读（v1.0 只写本 App 默认组）。失败通过 lastError 展示。
//

import SwiftUI

struct KeychainItemEditorView: View {
    enum Mode {
        case add
        case edit(KeychainItem)
    }

    let mode: Mode
    @ObservedObject var store: KeychainStore

    @Environment(\.presentationMode) private var presentationMode

    @State private var service: String
    @State private var account: String
    @State private var password: String
    @State private var label: String
    @State private var comment: String
    @State private var isSaving = false
    @State private var errorMessage: String?

    init(mode: Mode, store: KeychainStore) {
        self.mode = mode
        self.store = store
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

    private var appAccessGroup: String {
        Bundle.main.bundleIdentifier ?? MockData.appAccessGroupFull
    }

    private var canSave: Bool {
        guard !isSaving else { return false }
        guard !service.trimmingCharacters(in: .whitespaces).isEmpty,
              !account.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        // 新增需要 password；编辑时留空表示保留原密钥。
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
                        Text(appAccessGroup)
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

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .font(.system(.footnote, design: .monospaced))
                            .foregroundColor(.orange)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                    } header: {
                        Text("保存失败")
                    }
                }
            }
            .tint(Theme.accent)
            .navigationTitle(isEditMode ? "编辑条目" : "新增条目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { presentationMode.wrappedValue.dismiss() }
                        .disabled(isSaving)
                }
                ToolbarItem(placement: .confirmationAction) {
                    if isSaving {
                        ProgressView()
                    } else {
                        Button("保存") { save() }
                            .disabled(!canSave)
                    }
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

        isSaving = true
        errorMessage = nil

        Task {
            let succeeded: Bool
            switch mode {
            case .add:
                succeeded = await store.addGenericPassword(service: trimmedService,
                                                           account: trimmedAccount,
                                                           password: password,
                                                           label: trimmedLabel,
                                                           comment: trimmedComment)
            case .edit(let item):
                succeeded = await store.updateGenericPassword(item: item,
                                                              service: trimmedService,
                                                              account: trimmedAccount,
                                                              password: password.isEmpty ? nil : password,
                                                              label: trimmedLabel,
                                                              comment: trimmedComment)
            }
            isSaving = false
            if succeeded {
                presentationMode.wrappedValue.dismiss()
            } else {
                errorMessage = store.lastError ?? "保存失败（未知错误）。"
            }
        }
    }
}
