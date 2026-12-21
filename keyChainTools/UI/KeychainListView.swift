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
    @State private var selectedGroup: String? = nil
    @State private var isEditing = false

    @State private var showLockConfirm = false
    @State private var showAddSheet = false

    // MARK: - Derived data

    private var filtered: [KeychainItem] {
        KeychainFilter.apply(store.items,
                             type: selectedType,
                             group: selectedGroup,
                             search: searchText)
    }

    private var groupCount: Int {
        Set(filtered.map { $0.accessGroup }).count
    }

    private var isFiltering: Bool {
        !searchText.isEmpty || selectedType != nil || selectedGroup != nil
    }

    private func resetFilters() {
        withAnimation {
            searchText = ""
            selectedType = nil
            selectedGroup = nil
        }
    }

    // MARK: - Body

    var body: some View {
        NavigationView {
            List {
                filterSection

                if let error = store.lastError {
                    errorSection(error)
                }

                if store.isLoading && store.items.isEmpty {
                    loadingSection
                } else if filtered.isEmpty {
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
            .refreshable {
                await store.refresh()
            }
            .toolbar { toolbarContent }
            .sheet(isPresented: $showAddSheet) {
                KeychainItemEditorView(mode: .add, store: store)
            }
            .alert("进入编辑模式？", isPresented: $showLockConfirm) {
                Button("进入编辑", role: .destructive) {
                    withAnimation { isEditing = true }
                }
                Button("取消", role: .cancel) {}
            } message: {
                Text("编辑模式可新增与删除条目。再次点按锁图标或退出后会恢复只读。")
            }
            .task {
                await store.refresh()
            }
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Error / loading

    private func errorSection(_ message: String) -> some View {
        Section {
            VStack(alignment: .leading, spacing: Theme.Space.s) {
                HStack(spacing: Theme.Space.s) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("Keychain 读取失败")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(Theme.textPrimary)
                    Spacer(minLength: 0)
                    Button("重试") {
                        Task { await store.refresh() }
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(Theme.accent)
                }
                Text(message)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
            .padding(.vertical, Theme.Space.xs)
        }
    }

    private var loadingSection: some View {
        Section {
            HStack(spacing: Theme.Space.m) {
                ProgressView()
                Text("正在读取钥匙串…")
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: 60)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
        }
    }

    // MARK: - Filter header

    private var filterSection: some View {
        Section {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                summaryRow
                typeChipGrid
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

    /// Two rows of chips so all six filters are fully visible on first screen
    /// (three per row) — no horizontal scrolling / hidden sixth item.
    private var typeChipGrid: some View {
        let options = typeOptions
        let firstRow = Array(options.prefix(3))
        let secondRow = Array(options.suffix(from: 3))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                ForEach(firstRow, id: \.self) { typeChip($0) }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                ForEach(secondRow, id: \.self) { typeChip($0) }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
                .padding(.horizontal, 14)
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
                    withAnimation { selectedGroup = nil }
                } label: {
                    if selectedGroup == nil {
                        Label("全部访问组", systemImage: "checkmark")
                    } else {
                        Text("全部访问组")
                    }
                }
                ForEach(store.accessGroups) { group in
                    Button {
                        withAnimation { selectedGroup = group.id }
                    } label: {
                        if selectedGroup == group.id {
                            Label("\(group.appName) · \(group.id)", systemImage: "checkmark")
                        } else {
                            Text("\(group.appName) · \(group.id)")
                        }
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.system(size: 15, weight: .medium))
                    Text(selectedGroup ?? "全部访问组")
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .truncationMode(.middle)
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
        HStack(alignment: .top, spacing: Theme.Space.m) {
            TypeTile(type: item.type)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.body.weight(.semibold))
                        .foregroundColor(Theme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if item.isPossiblyOrphaned {
                        TagPill(text: "可能残留", tint: .orange,
                                systemImage: "exclamationmark.triangle.fill", filled: true)
                    }
                }

                Text(item.account.isEmpty ? item.service : item.account)
                    .font(.subheadline)
                    .foregroundColor(Theme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                // Real access group / bundle id, then type, then relative time.
                HStack(spacing: 5) {
                    Text(item.type.displayName)
                        .font(.caption2.weight(.semibold))
                        .foregroundColor(item.type.tint)
                    Text("·").font(.caption2).foregroundColor(Theme.textTertiary)
                    Text(item.accessGroup)
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundColor(Theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text("·").font(.caption2).foregroundColor(Theme.textTertiary)
                    Text(RelativeTime.short(item.modifiedAt))
                        .font(.caption2)
                        .foregroundColor(Theme.textTertiary)
                        .layoutPriority(1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.type.displayName)，\(item.title)，\(item.account)，访问组 \(item.accessGroup)\(item.isPossiblyOrphaned ? "，可能残留" : "")")
    }
}
