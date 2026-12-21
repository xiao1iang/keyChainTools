//
//  EnvironmentView.swift
//  keyChainTools
//
//  Page 2 — 环境。一眼看懂当前运行环境与 Keychain 能力，证据可展开，自检分层。
//
//  数据来源：Supporting/EnvironmentProbe.swift（真实运行时探测）与
//  Supporting/EnvironmentSelfCheck.swift（真实 Keychain 自检）。不再使用
//  静态 mock 数据。视觉语言（绿色渐变 Hero、绿色盾牌、胶囊、卡片、间距、
//  圆角）沿用 A 基线，未改动设计系统。
//

import SwiftUI

struct EnvironmentView: View {
    @State private var probe = EnvironmentProbe.current()
    @State private var capability = KeychainCapability.pending
    @State private var results: [EnvironmentCheckResult] = []
    @State private var hasRun = false
    @State private var isRunning = false
    @State private var lastRunText: String?
    @State private var evidenceExpanded = false

    // MARK: - Derived summary counts

    private var passCount: Int { results.filter { $0.status == .pass }.count }
    private var infoCount: Int { results.filter { $0.status == .info }.count }
    private var failCount: Int { results.filter { $0.status == .fail }.count }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    heroCard
                    capabilityCard
                    knownEnvironmentCard
                    evidenceCard
                    selfCheckCard
                    footerNote
                }
                .padding(.horizontal, Theme.Space.l)
                .padding(.top, Theme.Space.s)
                .padding(.bottom, Theme.Space.xxl)
            }
            .background(Theme.screenBackground.ignoresSafeArea())
            .navigationTitle("环境")
            .navigationBarTitleDisplayMode(.large)
        }
        .navigationViewStyle(.stack)
        .onAppear {
            // Screenshot-only hook: `-uiRunSelfCheck` auto-runs the real self
            // check so a captured image can show actual PASS/FAIL results.
            // Normal launches never pass this argument.
            if ProcessInfo.processInfo.arguments.contains("-uiRunSelfCheck") {
                runSelfCheck()
            } else {
                refreshSnapshot()
            }
        }
    }

    // MARK: - Hero

    /// Status pill text/tint derived from the *real* detected environment.
    /// stub / plain-app environments must not claim "已就绪".
    private var heroStatusText: String {
        switch probe.activeKind {
        case .rootHide, .dopamineRootless, .rootful: return "已就绪"
        case .trollStore: return "TrollStore"
        case .normalApp: return probe.backend == "stub" ? "普通环境" : "受限"
        }
    }

    private var heroStatusTint: Color {
        switch probe.activeKind {
        case .rootHide, .dopamineRootless, .rootful, .trollStore: return .green
        case .normalApp: return Theme.textSecondary
        }
    }

    private var heroStatusSymbol: String {
        switch probe.activeKind {
        case .rootHide, .dopamineRootless, .rootful, .trollStore: return "checkmark.circle.fill"
        case .normalApp: return "minus.circle.fill"
        }
    }

    private var heroCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.l) {
            HStack(spacing: Theme.Space.m) {
                ZStack {
                    Circle()
                        .fill(Color.green.opacity(0.16))
                        .frame(width: 52, height: 52)
                    Image(systemName: "shield.lefthalf.filled")
                        .font(.system(size: 24, weight: .semibold))
                        .foregroundColor(.green)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(probe.activeKind.rawValue)
                        .font(.title2.weight(.bold))
                        .foregroundColor(Theme.textPrimary)
                    Text("backend=\(probe.backend)")
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundColor(Theme.textSecondary)
                }

                Spacer(minLength: Theme.Space.s)

                TagPill(text: heroStatusText, tint: heroStatusTint,
                        systemImage: heroStatusSymbol, filled: true)
            }

            Rectangle().fill(Theme.hairline.opacity(0.6)).frame(height: 0.5)

            VStack(spacing: Theme.Space.m) {
                heroFact("folder.badge.gearshape", "jbroot",
                         probe.jbrootPath ?? "无（非 RootHide）", mono: true)
                heroFact("iphone", "系统", "iOS \(probe.iosVersion)")
                heroFact("shippingbox", "App 版本", "\(probe.appVersion) (\(probe.appBuild))")
            }
        }
        .padding(Theme.Space.l)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [Color.green.opacity(0.12), Theme.cardBackground],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }

    private func heroFact(_ symbol: String, _ label: String, _ value: String, mono: Bool = false) -> some View {
        HStack(spacing: Theme.Space.m) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.green)
                .frame(width: 22)
            Text(label)
                .font(.subheadline)
                .foregroundColor(Theme.textSecondary)
            Spacer(minLength: Theme.Space.s)
            Text(value)
                .font(mono ? .system(.subheadline, design: .monospaced) : .subheadline)
                .foregroundColor(Theme.textPrimary)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
        }
    }

    // MARK: - Capability

    /// Real Keychain capability rows, derived from the self-check result and an
    /// attribute-only access-group scan. No mock numbers.
    private var capabilityRows: [(symbol: String, title: String, value: String, tint: Color)] {
        let appGroupValue: String
        let appGroupTint: Color
        switch capability.appGroup {
        case .unknown:
            appGroupValue = "待验证"; appGroupTint = Theme.textSecondary
        case .ok:
            appGroupValue = "可读写"; appGroupTint = .green
        case .failed:
            appGroupValue = "失败"; appGroupTint = .red
        }

        let accessValue = capability.accessGroupScanSucceeded
            ? "\(capability.visibleAccessGroups.count) 个" : "待验证"
        let accessTint: Color = capability.accessGroupScanSucceeded ? Theme.accent : Theme.textSecondary

        let crossValue: String
        let crossTint: Color
        if !capability.accessGroupScanSucceeded {
            crossValue = "待验证"; crossTint = Theme.textSecondary
        } else if capability.visibleAccessGroups.count > 1 {
            crossValue = "可跨组（\(capability.visibleAccessGroups.count) 组）"; crossTint = .orange
        } else {
            crossValue = "仅本 App 组"; crossTint = Theme.textSecondary
        }

        return [
            ("key.fill", "本 App 组", appGroupValue, appGroupTint),
            ("rectangle.stack.badge.person.crop", "可见访问组", accessValue, accessTint),
            ("arrow.triangle.branch", "跨组浏览", crossValue, crossTint)
        ]
    }

    private var capabilityCard: some View {
        CardSection("Keychain 能力") {
            VStack(spacing: 0) {
                ForEach(Array(capabilityRows.enumerated()), id: \.offset) { index, fact in
                    HStack(spacing: Theme.Space.m) {
                        Image(systemName: fact.symbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(fact.tint)
                            .frame(width: 22)
                        Text(fact.title)
                            .font(.subheadline)
                            .foregroundColor(Theme.textPrimary)
                        Spacer(minLength: Theme.Space.s)
                        Text(fact.value)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(fact.tint)
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.vertical, 2)

                    if index != capabilityRows.count - 1 {
                        RowDivider()
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Known environments

    private var knownEnvironmentCard: some View {
        CardSection("所有已知类型") {
            VStack(spacing: 0) {
                ForEach(EnvironmentKind.displayOrder) { env in
                    let isCurrent = (env == probe.activeKind)
                    HStack(spacing: Theme.Space.m) {
                        Image(systemName: env.symbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(isCurrent ? Theme.accent : Theme.textSecondary)
                            .frame(width: 22)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(env.rawValue)
                                .font(.subheadline.weight(isCurrent ? .semibold : .regular))
                                .foregroundColor(Theme.textPrimary)
                            Text(env.summary)
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: Theme.Space.s)

                        if isCurrent {
                            TagPill(text: "当前", tint: Theme.accent,
                                    systemImage: "checkmark", filled: true)
                        }
                    }
                    .frame(minHeight: 48)
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.vertical, 4)
                    .background(isCurrent ? Theme.accent.opacity(0.08) : Color.clear)

                    if env.id != EnvironmentKind.displayOrder.last?.id {
                        RowDivider(leadingInset: Theme.Space.l + 22 + Theme.Space.m)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Evidence

    /// Real evidence rows pulled straight from the probe snapshot.
    private var evidenceRows: [(label: String, value: String)] {
        var rows: [(label: String, value: String)] = [
            ("bundle path", probe.bundlePath),
            ("jbroot", probe.jbrootPath ?? "无"),
            ("libroothide.dylib",
             probe.libroothideExists ? probe.libroothidePath : "\(probe.libroothidePath)（不存在）"),
            ("entitlements", probe.entitlementsSummary)
        ]
        if !probe.jbrootScanDirs.isEmpty {
            rows.append(("jbroot 应用目录", probe.jbrootScanDirs.joined(separator: "\n")))
        }
        return rows
    }

    private var evidenceCard: some View {
        CardSection("原始证据") {
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { evidenceExpanded.toggle() }
                } label: {
                    HStack(spacing: Theme.Space.m) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(Theme.textSecondary)
                            .frame(width: 22)
                        Text("bundle path、jbroot、entitlements 摘要")
                            .font(.subheadline)
                            .foregroundColor(Theme.textPrimary)
                        Spacer(minLength: Theme.Space.s)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Theme.textSecondary)
                            .rotationEffect(.degrees(evidenceExpanded ? 0 : -90))
                    }
                    .frame(minHeight: 44)
                    .padding(.horizontal, Theme.Space.l)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(evidenceExpanded ? "收起原始证据" : "展开原始证据")

                if evidenceExpanded {
                    VStack(alignment: .leading, spacing: Theme.Space.m) {
                        ForEach(Array(evidenceRows.enumerated()), id: \.offset) { _, row in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(row.label)
                                    .font(.caption)
                                    .foregroundColor(Theme.textTertiary)
                                Text(row.value)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundColor(Theme.textPrimary)
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.bottom, Theme.Space.l)
                    .padding(.top, Theme.Space.xs)
                }
            }
        }
    }

    // MARK: - Self check

    private func uiStatus(_ status: EnvCheckStatus) -> CheckStatus {
        switch status {
        case .pass: return .pass
        case .fail: return .fail
        case .info: return .info
        }
    }

    private var selfCheckCard: some View {
        CardSection("运行时自检") {
            VStack(alignment: .leading, spacing: Theme.Space.l) {
                Button {
                    runSelfCheck()
                } label: {
                    HStack(spacing: Theme.Space.s) {
                        Image(systemName: "stethoscope")
                        Text(isRunning ? "检测中…" : "运行自检")
                        Spacer()
                        if isRunning {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "play.fill").font(.caption)
                        }
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isRunning)
                .padding(.horizontal, Theme.Space.l)
                .padding(.top, Theme.Space.l)

                if let lastRunText {
                    Text(lastRunText)
                        .font(.caption)
                        .foregroundColor(Theme.textTertiary)
                        .padding(.horizontal, Theme.Space.l)
                } else if !hasRun {
                    Text("点击上方按钮对当前环境运行 8 项真实自检。")
                        .font(.caption)
                        .foregroundColor(Theme.textTertiary)
                        .padding(.horizontal, Theme.Space.l)
                }

                if hasRun {
                    VStack(spacing: 0) {
                        ForEach(results) { result in
                            HStack(alignment: .top, spacing: Theme.Space.m) {
                                Image(systemName: uiStatus(result.status).symbol)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundColor(uiStatus(result.status).color)
                                    .frame(width: 22)
                                    .padding(.top, 1)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(result.title)
                                        .font(.subheadline)
                                        .foregroundColor(Theme.textPrimary)
                                    Text(result.detail)
                                        .font(.caption)
                                        .foregroundColor(Theme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Spacer(minLength: Theme.Space.s)

                                StatusBadge(status: uiStatus(result.status))
                            }
                            .frame(minHeight: 44)
                            .padding(.horizontal, Theme.Space.l)
                            .padding(.vertical, 6)

                            if result.id != results.last?.id {
                                RowDivider(leadingInset: Theme.Space.l + 22 + Theme.Space.m)
                            }
                        }
                    }

                    summaryBar
                }
            }
            .padding(.bottom, Theme.Space.s)
        }
    }

    private var summaryBar: some View {
        HStack(spacing: Theme.Space.m) {
            Label("\(passCount) 项通过", systemImage: "checkmark.circle.fill")
                .foregroundColor(.green)
            if infoCount > 0 {
                Label("\(infoCount) 项提示", systemImage: "info.circle.fill")
                    .foregroundColor(.blue)
            }
            if failCount > 0 {
                Label("\(failCount) 项失败", systemImage: "xmark.circle.fill")
                    .foregroundColor(.red)
            }
            Spacer(minLength: 0)
        }
        .font(.caption.weight(.medium))
        .padding(.horizontal, Theme.Space.l)
        .padding(.top, Theme.Space.s)
    }

    private var footerNote: some View {
        Text("环境信息来自本地运行时探测。")
            .font(.caption)
            .foregroundColor(Theme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, Theme.Space.xs)
    }

    // MARK: - Actions

    /// Refresh the probe + capability off the main thread; SecItem calls and
    /// filesystem scans never block the first frame.
    private func refreshSnapshot() {
        DispatchQueue.global(qos: .userInitiated).async {
            let snapshot = EnvironmentProbe.current()
            let cap = EnvironmentSelfCheck.capability()
            DispatchQueue.main.async {
                probe = snapshot
                capability = cap
            }
        }
    }

    private func runSelfCheck() {
        guard !isRunning else { return }
        isRunning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let snapshot = EnvironmentProbe.current()
            let checkResults = EnvironmentSelfCheck.run(probe: snapshot)
            let cap = EnvironmentSelfCheck.capability()
            DispatchQueue.main.async {
                probe = snapshot
                results = checkResults
                capability = cap
                hasRun = true
                isRunning = false
                lastRunText = "上次检测 · 刚刚"
                #if DEBUG
                print("[ENV-PROBE] kind=\(snapshot.activeKind.rawValue) backend=\(snapshot.backend) jbroot=\(snapshot.jbrootPath ?? "nil")")
                for r in checkResults {
                    print("[ENV-SELFCHECK] \(r.status.rawValue) | \(r.title) | \(r.detail)")
                }
                #endif
            }
        }
    }
}

struct EnvironmentView_Previews: PreviewProvider {
    static var previews: some View {
        EnvironmentView()
    }
}
