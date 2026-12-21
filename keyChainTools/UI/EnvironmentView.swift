//
//  EnvironmentView.swift
//  keyChainTools
//
//  Page 2 — 环境。一眼看懂当前运行环境与 Keychain 能力，证据可展开，自检分层。
//

import SwiftUI

struct EnvironmentView: View {
    @State private var evidenceExpanded = false
    @State private var isRunning = false
    @State private var lastRunText = EnvironmentMock.selfCheckTime

    private var passCount: Int { EnvironmentMock.selfCheckResults.filter { $0.status == .pass }.count }
    private var infoCount: Int { EnvironmentMock.selfCheckResults.filter { $0.status == .info }.count }
    private var failCount: Int { EnvironmentMock.selfCheckResults.filter { $0.status == .fail }.count }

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
    }

    // MARK: - Hero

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
                    Text("RootHide")
                        .font(.title2.weight(.bold))
                        .foregroundColor(Theme.textPrimary)
                    Text("backend=\(EnvironmentMock.backend)")
                        .font(.system(.subheadline, design: .monospaced))
                        .foregroundColor(Theme.textSecondary)
                }

                Spacer(minLength: Theme.Space.s)

                TagPill(text: "已就绪", tint: .green,
                        systemImage: "checkmark.circle.fill", filled: true)
            }

            Rectangle().fill(Theme.hairline.opacity(0.6)).frame(height: 0.5)

            VStack(spacing: Theme.Space.m) {
                heroFact("folder.badge.gearshape", "jbroot", EnvironmentMock.jbroot, mono: true)
                heroFact("iphone", "系统", EnvironmentMock.iosVersion)
                heroFact("shippingbox", "App 版本", EnvironmentMock.appVersion)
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

    private var capabilityCard: some View {
        CardSection("Keychain 能力") {
            VStack(spacing: 0) {
                ForEach(EnvironmentMock.capabilityFacts) { fact in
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

                    if fact.id != EnvironmentMock.capabilityFacts.last?.id {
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
                ForEach(EnvironmentMock.knownEnvironments) { env in
                    HStack(spacing: Theme.Space.m) {
                        Image(systemName: env.symbol)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(env.isCurrent ? Theme.accent : Theme.textSecondary)
                            .frame(width: 22)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(env.name)
                                .font(.subheadline.weight(env.isCurrent ? .semibold : .regular))
                                .foregroundColor(Theme.textPrimary)
                            Text(env.detail)
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: Theme.Space.s)

                        if env.isCurrent {
                            TagPill(text: "当前", tint: Theme.accent,
                                    systemImage: "checkmark", filled: true)
                        }
                    }
                    .frame(minHeight: 48)
                    .padding(.horizontal, Theme.Space.l)
                    .padding(.vertical, 4)
                    .background(env.isCurrent ? Theme.accent.opacity(0.08) : Color.clear)

                    if env.id != EnvironmentMock.knownEnvironments.last?.id {
                        RowDivider(leadingInset: Theme.Space.l + 22 + Theme.Space.m)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Evidence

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
                        ForEach(EnvironmentMock.evidence) { row in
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

                Text(lastRunText)
                    .font(.caption)
                    .foregroundColor(Theme.textTertiary)
                    .padding(.horizontal, Theme.Space.l)

                VStack(spacing: 0) {
                    ForEach(EnvironmentMock.selfCheckResults) { result in
                        HStack(alignment: .top, spacing: Theme.Space.m) {
                            Image(systemName: result.status.symbol)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(result.status.color)
                                .frame(width: 22)
                                .padding(.top, 1)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title)
                                    .font(.subheadline)
                                    .foregroundColor(Theme.textPrimary)
                                if let detail = result.detail {
                                    Text(detail)
                                        .font(.caption)
                                        .foregroundColor(Theme.textSecondary)
                                        .lineLimit(2)
                                }
                            }

                            Spacer(minLength: Theme.Space.s)

                            StatusBadge(status: result.status)
                        }
                        .frame(minHeight: 44)
                        .padding(.horizontal, Theme.Space.l)
                        .padding(.vertical, 6)

                        if result.id != EnvironmentMock.selfCheckResults.last?.id {
                            RowDivider(leadingInset: Theme.Space.l + 22 + Theme.Space.m)
                        }
                    }
                }

                summaryBar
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
        Text("环境信息为本地 mock 数据，用于 UI 原型演示，不进行真实探测。")
            .font(.caption)
            .foregroundColor(Theme.textTertiary)
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, Theme.Space.xs)
    }

    private func runSelfCheck() {
        isRunning = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            isRunning = false
            lastRunText = "上次检测 · 刚刚"
        }
    }
}
