//
//  KeychainListView.swift
//  keyChainTools
//
//  Page 1 — 钥匙串（默认 Tab）。列表 + 搜索 + 类型/访问组筛选 + 只读/编辑模式。
//

import SwiftUI
import UIKit

struct KeychainListView: View {
    @StateObject private var store = KeychainStore()

    @State private var searchText = ""
    @State private var selectedType: KeychainItemType? = nil
    @State private var selectedGroupID: String? = nil
    @State private var isEditing = false

    @State private var showLockConfirm = false
    @State private var showAddSheet = false

    // MARK: - Derived data

    private var filtered: [KeychainItem] {
        store.items
            .filter { item in
                (selectedType == nil || item.type == selectedType)
                    && (selectedGroupID == nil || item.accessGroupID == selectedGroupID)
                    && matchesSearch(item)
            }
            .sorted { $0.modifiedAt > $1.modifiedAt }
    }

    private var groupCount: Int {
        Set(filtered.map { $0.accessGroupID }).count
    }

    private var isFiltering: Bool {
        !searchText.isEmpty || selectedType != nil || selectedGroupID != nil
    }

    private func matchesSearch(_ item: KeychainItem) -> Bool {
        guard !searchText.isEmpty else { return true }
        let q = searchText.lowercased()
        let haystacks = [
            item.title, item.service, item.account, item.label,
            item.type.displayName, MockData.groupShortName(for: item.accessGroupID)
        ]
        return haystacks.contains { $0.lowercased().contains(q) }
    }

    private func resetFilters() {
        withAnimation {
            searchText = ""
            selectedType = nil
            selectedGroupID = nil
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationView {
            List {
                filterSection

                if filtered.isEmpty {
                    emptySection
                } else {
                    Section {
                        ForEach(filtered) { item in
                            NavigationLink(
                                destination: KeychainDetailView(item: item, store: store, isEditing: isEditing)
                            ) {
                                KeychainItemRow(item: item)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("钥匙串")
            .navigationBarTitleDisplayMode(.large)
            .searchable(
                text: $searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: Text("搜索 service、account 或标签")
            )
            .toolbar { toolbarContent }
            .sheet(isPresented: $showAddSheet) {
                AddItemView(store: store)
            }
            .alert("进入编辑模式？", isPresented: $showLockConfirm) {
                Button("进入编辑", role: .destructive) {
                    withAnimation { isEditing = true }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("编辑模式可新增与删除条目。再次点按锁图标或退出后会恢复只读。")
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Filter header

    private var filterSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                summaryRow
                typeChipRow
                groupFilterRow
            }
            .padding(.vertical, Theme.Space.s)
            .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 16))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    private var summaryRow: some View {
        HStack(alignment: .center) {
            (
                Text("\(filtered.count)").font(.title3.weight(.bold)).foregroundColor(Theme.textPrimary)
                    + Text(" 个条目 · ").font(.subheadline).foregroundColor(Theme.textSecondary)
                    + Text("\(groupCount)").font(.title3.weight(.bold)).foregroundColor(Theme.textPrimary)
                    + Text(" 个访问组").font(.subheadline).foregroundColor(Theme.textSecondary)
            )
            .lineLimit(1)
            .minimumScaleFactor(0.8)

            Spacer(minLength: Theme.Space.s)

            if isEditing {
                TagPill(text: "编辑中", tint: Theme.accent, systemImage: "lock.open.fill", filled: true)
            } else {
                TagPill(text: "只读", tint: Theme.textSecondary, systemImage: "lock.fill")
            }
        }
    }

    private var typeOptions: [KeychainItemType?] {
        [nil] + KeychainItemType.allCases
    }

    private var typeChipRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(typeOptions, id: \.self) { type in
                    typeChip(type)
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func typeChip(_ type: KeychainItemType?) -> some View {
        let selected = selectedType == type
        let label = type?.displayName ?? "全部"
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { selectedType = type }
        } label: {
            Text(label)
                .font(.subheadline.weight(selected ? .semibold : .regular))
                .foregroundColor(selected ? .white : Theme.textPrimary)
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .background(
                    Capsule().fill(selected ? Theme.accent : Color(uiColor: .tertiarySystemFill))
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("类型筛选：\(label)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var groupFilterRow: some View {
        HStack(spacing: Theme.Space.s) {
            Menu {
                Button {
                    withAnimation { selectedGroupID = nil }
                } label: {
                    if selectedGroupID == nil {
                        Label("全部访问组", systemImage: "checkmark")
                    } else {
                        Text("全部访问组")
                    }
                }
                ForEach(MockData.groups) { group in
                    Button {
                        withAnimation { selectedGroupID = group.id }
                    } label: {
                        if selectedGroupID == group.id {
                            Label("\(group.appName)（\(group.shortName)）", systemImage: "checkmark")
                        } else {
                            Text("\(group.appName)（\(group.shortName)）")
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 15, weight: .medium))
                    Text(selectedGroupID.map { MockData.groupShortName(for: $0) } ?? "全部访问组")
                        .font(.subheadline.weight(.medium))
                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .bold))
                }
                .foregroundColor(Theme.textPrimary)
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .overlay(
                    Capsule().stroke(Theme.hairline, lineWidth: 1)
                )
                .contentShape(Capsule())
            }
            .accessibilityLabel("访问组筛选")

            Spacer(minLength: 0)

            if isFiltering {
                Button("重置") { resetFilters() }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(Theme.accent)
                    .frame(minHeight: 44)
                    .accessibilityLabel("清除所有搜索与筛选条件")
            } else {
                Text("按修改时间排序")
                    .font(.caption)
                    .foregroundColor(Theme.textTertiary)
            }
        }
    }

    // MARK: - Empty state

    private var emptySection: some View {
        Section {
            emptyState
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 24, leading: 24, bottom: 24, trailing: 24))
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Space.m) {
            Image(systemName: emptySymbol)
                .font(.system(size: 40, weight: .regular))
                .foregroundColor(Theme.textTertiary)
            Text(emptyTitle)
                .font(.headline)
                .foregroundColor(Theme.textPrimary)
                .multilineTextAlignment(.center)
            Text(emptyMessage)
                .font(.subheadline)
                .foregroundColor(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if isFiltering {
                Button("清除筛选条件") { resetFilters() }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .padding(.top, Theme.Space.xs)
            } else if isEditing {
                Button("新增一条测试数据") { showAddSheet = true }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .padding(.top, Theme.Space.xs)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.xl)
    }

    private var emptySymbol: String {
        if store.items.isEmpty { return "key" }
        return searchText.isEmpty ? "line.3.horizontal.decrease.circle" : "magnifyingglass"
    }

    private var emptyTitle: String {
        if store.items.isEmpty { return "还没有钥匙串条目" }
        return "没有符合条件的结果"
    }

    private var emptyMessage: String {
        if store.items.isEmpty {
            return "当前访问组还没有钥匙串条目。进入编辑模式后点击 + 新建一条测试数据，或切换访问组查看。"
        }
        if !searchText.isEmpty {
            return "没有匹配「\(searchText)」的条目。尝试更换关键词，或清除筛选查看全部。"
        }
        return "当前筛选条件下没有条目。你可以切换到其他类型或访问组，或重置筛选。"
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .navigationBarLeading) {
            Button {
                if isEditing {
                    withAnimation { isEditing = false }
                } else {
                    showLockConfirm = true
                }
            } label: {
                Image(systemName: isEditing ? "lock.open.fill" : "lock.fill")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel(isEditing ? "退出编辑模式，当前可编辑" : "进入编辑模式，当前只读")
        }
        ToolbarItem(placement: .navigationBarTrailing) {
            Button {
                showAddSheet = true
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(minWidth: 44, minHeight: 44)
            }
            .disabled(!isEditing)
            .accessibilityLabel("新增钥匙串条目")
            .accessibilityHint(isEditing ? "添加一条 Generic Password" : "只读模式下不可用，请先进入编辑模式")
        }
    }
}

// MARK: - Row

struct KeychainItemRow: View {
    let item: KeychainItem

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            TypeTile(type: item.type)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.body.weight(.medium))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                    if item.isPossiblyOrphaned {
                        TagPill(text: "可能残留", tint: .orange,
                                systemImage: "exclamationmark.triangle.fill", filled: true)
                    }
                }

                Text(item.account.isEmpty ? item.service : item.account)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    TagPill(text: MockData.groupShortName(for: item.accessGroupID))
                    if item.type != .genericPassword {
                        TagPill(text: item.type.displayName, tint: item.type.tint)
                    }
                    Text(RelativeTime.short(item.modifiedAt))
                        .font(.caption2)
                        .foregroundColor(Theme.textTertiary)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Add sheet

struct AddItemView: View {
    @ObservedObject var store: KeychainStore
    @Environment(\.presentationMode) private var presentationMode

    @State private var title = ""
    @State private var service = ""
    @State private var account = ""
    @State private var password = ""

    private var canSave: Bool {
        !service.trimmingCharacters(in: .whitespaces).isEmpty
            && !account.trimmingCharacters(in: .whitespaces).isEmpty
            && !password.isEmpty
    }

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("显示名称（可选）", text: $title)
                    TextField("service（必填）", text: $service)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    TextField("account（必填）", text: $account)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                    SecureField("password（必填）", text: $password)
                } header: {
                    Text("Generic Password")
                } footer: {
                    Text("v1.0 仅支持写入本 App 默认访问组。")
                }

                Section {
                    HStack {
                        Text("访问组").foregroundColor(.secondary)
                        Spacer()
                        Text("本 App").foregroundColor(Theme.textPrimary)
                    }
                    .frame(minHeight: 44)
                }
            }
            .navigationTitle("新增条目")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { presentationMode.wrappedValue.dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        store.add(title: title, service: service, account: account)
                        presentationMode.wrappedValue.dismiss()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .navigationViewStyle(.stack)
    }
}
