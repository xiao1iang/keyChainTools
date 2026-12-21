//
//  SettingsView.swift
//  keyChainTools
//
//  Page 3 — 设置。Inset grouped form：安全 / 诊断 / 文档 / 关于 / 危险操作 + 底部 footer。
//

import SwiftUI

struct SettingsView: View {
    @AppStorage("appLockEnabled") private var appLockEnabled = true
    @AppStorage("clipboardClearSeconds") private var clipboardSeconds = 60
    @AppStorage("secretHideSeconds") private var secretHideSeconds = 30
    @AppStorage("backgroundMaskEnabled") private var backgroundMask = true

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                Form {
                    securitySection
                    diagnosisSection
                    docsSection
                    aboutSection
                    dangerSection
                }
                .tint(Theme.accent)

                footer
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.large)
        }
        .navigationViewStyle(.stack)
    }

    // MARK: - Sections

    private var securitySection: some View {
        Section {
            Toggle(isOn: $appLockEnabled) {
                Label("App 锁", systemImage: "faceid")
            }

            Picker(selection: $clipboardSeconds) {
                Text("30 秒").tag(30)
                Text("60 秒").tag(60)
                Text("120 秒").tag(120)
            } label: {
                Label("剪贴板自动清除", systemImage: "doc.on.clipboard")
            }
            .pickerStyle(.menu)

            Picker(selection: $secretHideSeconds) {
                Text("15 秒").tag(15)
                Text("30 秒").tag(30)
                Text("60 秒").tag(60)
            } label: {
                Label("密钥自动隐藏", systemImage: "eye.slash")
            }
            .pickerStyle(.menu)

            Toggle(isOn: $backgroundMask) {
                Label("进入后台遮罩", systemImage: "rectangle.fill.on.rectangle.fill")
            }
        } header: {
            Text("安全")
        } footer: {
            Text("越狱环境下 App 锁只能提高门槛，不能作为安全边界。")
        }
    }

    private var diagnosisSection: some View {
        Section {
            SelfCheckButton()
            ExportReportButton()
            NavigationLink(destination: OperationLogView()) {
                Label("查看操作记录", systemImage: "list.bullet.rectangle")
            }
        } header: {
            Text("诊断")
        } footer: {
            Text("诊断报告仅含环境摘要与错误记录，不含任何密钥。")
        }
    }

    private var docsSection: some View {
        Section {
            NavigationLink(destination: DocDetailView(topic: .roothide)) {
                Label("RootHide 说明", systemImage: "eye.slash")
            }
            NavigationLink(destination: DocDetailView(topic: .trollstore)) {
                Label("TrollStore 说明", systemImage: "tortoise")
            }
            NavigationLink(destination: DocDetailView(topic: .sileo)) {
                Label("Sileo（Debian）说明", systemImage: "shippingbox")
            }
        } header: {
            Text("文档")
        }
    }

    private var aboutSection: some View {
        Section {
            HStack {
                Text("版本")
                Spacer()
                Text("1.0 (1)")
                    .foregroundColor(Theme.textSecondary)
            }
            .frame(minHeight: 44)

            NavigationLink(destination: DocDetailView(topic: .license)) {
                Label("开源许可", systemImage: "doc.text")
            }
            NavigationLink(destination: DocDetailView(topic: .disclaimer)) {
                Label("免责声明", systemImage: "exclamationmark.shield")
            }
        } header: {
            Text("关于")
        }
    }

    private var dangerSection: some View {
        Section {
            ClearClipboardButton()
            ResetSettingsButton()
        } header: {
            Text("危险操作")
        }
    }

    private var footer: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(Theme.hairline.opacity(0.5))
                .frame(height: 0.5)
            HStack(spacing: 6) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 11, weight: .semibold))
                Text("keyChainTools · 本地运行，不联网")
                    .font(.footnote)
            }
            .foregroundColor(Theme.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(Theme.screenBackground)
        }
    }
}

// MARK: - Self-contained action buttons (each owns its own alert)

private struct SelfCheckButton: View {
    @State private var showAlert = false

    var body: some View {
        Button {
            showAlert = true
        } label: {
            Label("运行自检", systemImage: "stethoscope")
        }
        .alert("自检完成", isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("6 项通过，2 项提示。完整结果请在「环境」页查看。")
        }
    }
}

private struct ExportReportButton: View {
    @State private var showAlert = false

    var body: some View {
        Button {
            showAlert = true
        } label: {
            Label("导出诊断报告", systemImage: "square.and.arrow.up")
        }
        .alert("导出诊断报告", isPresented: $showAlert) {
            Button("好", role: .cancel) {}
        } message: {
            Text("原型演示：真实版本会通过系统分享面板导出一份不含密钥的文本报告。")
        }
    }
}

private struct ClearClipboardButton: View {
    @State private var showConfirm = false

    var body: some View {
        Button(role: .destructive) {
            showConfirm = true
        } label: {
            Label("清空剪贴板", systemImage: "xmark.bin")
        }
        .alert("清空剪贴板？", isPresented: $showConfirm) {
            Button("清空", role: .destructive) {}
            Button("取消", role: .cancel) {}
        } message: {
            Text("将立即清除系统剪贴板中的内容。")
        }
    }
}

private struct ResetSettingsButton: View {
    @AppStorage("appLockEnabled") private var appLockEnabled = true
    @AppStorage("clipboardClearSeconds") private var clipboardSeconds = 60
    @AppStorage("secretHideSeconds") private var secretHideSeconds = 30
    @AppStorage("backgroundMaskEnabled") private var backgroundMask = true
    @State private var showConfirm = false

    var body: some View {
        Button(role: .destructive) {
            showConfirm = true
        } label: {
            Label("重置所有设置", systemImage: "arrow.counterclockwise")
        }
        .alert("重置所有设置？", isPresented: $showConfirm) {
            Button("重置", role: .destructive) {
                appLockEnabled = true
                clipboardSeconds = 60
                secretHideSeconds = 30
                backgroundMask = true
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("所有安全设置将恢复默认值。")
        }
    }
}

// MARK: - Operation log

struct OperationLogView: View {
    private struct LogEntry: Identifiable {
        let id = UUID()
        let time: String
        let action: String
        let result: String
        let status: CheckStatus
    }

    private let entries: [LogEntry] = [
        LogEntry(time: "14:32", action: "自检 Keychain 写入/读回/删除", result: "一致", status: .pass),
        LogEntry(time: "14:30", action: "读取钥匙串列表（本 App 组）", result: "9 条", status: .pass),
        LogEntry(time: "14:12", action: "删除 GitHub 残留候选", result: "用户取消", status: .info),
        LogEntry(time: "13:58", action: "读取跨组条目", result: "-34018 缺少权限", status: .fail),
        LogEntry(time: "13:40", action: "复制密钥到剪贴板", result: "60 秒后清除", status: .pass)
    ]

    var body: some View {
        List {
            Section {
                ForEach(entries) { entry in
                    HStack(spacing: Theme.Space.m) {
                        Text(entry.time)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundColor(Theme.textSecondary)
                            .frame(width: 46, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(entry.action)
                                .font(.subheadline)
                                .foregroundColor(Theme.textPrimary)
                            Text(entry.result)
                                .font(.caption)
                                .foregroundColor(Theme.textSecondary)
                        }
                        Spacer(minLength: Theme.Space.s)
                        StatusBadge(status: entry.status, showToken: false)
                    }
                    .frame(minHeight: 44)
                }
            } footer: {
                Text("最多保留最近 100 条操作记录，重启后清空，且不记录任何密钥。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("操作记录")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Document detail

struct DocDetailView: View {
    enum Topic {
        case roothide, trollstore, sileo, license, disclaimer

        var title: String {
            switch self {
            case .roothide: return "RootHide"
            case .trollstore: return "TrollStore"
            case .sileo: return "Sileo（Debian）"
            case .license: return "开源许可"
            case .disclaimer: return "免责声明"
            }
        }

        var body: String {
            switch self {
            case .roothide:
                return """
                RootHide 是一种隐藏越狱路径的越狱方案，使用随机 jbroot（形如 .jbroot-<16hex>）避免被检测。

                • App 通过 RoothideCompat 运行时发现 jbroot 并加载 libroothide。
                • backend 可能为 roothide / roothide-path。
                • 跨组 Keychain 浏览仍需真机验证，本 App 会按实际能力显示范围。
                """
            case .trollstore:
                return """
                TrollStore 利用 CoreTrust 漏洞实现永久签名安装，不需要越狱。

                • 安装包为 TIPA（IPA 变体）。
                • 在未越狱设备上，跨 App 读取钥匙串通常不可用，本 App 会降级为仅本 App / 已声明共享组。
                • 请仅从官方渠道安装，开源可审计。
                """
            case .sileo:
                return """
                Sileo（Debian）用于在越狱环境安装 deb 包，支持 rootless / roothide / rootful 三种布局。

                • 通过 package-deb.sh 打包对应架构的 deb。
                • 安装方式不同，Keychain 权限表现也不同，请以「环境」页的自检结果为准。
                """
            case .license:
                return """
                keyChainTools 以开源方式发布，便于审计与二次开发。

                原型阶段仅用于设计演示；正式发布时会附带完整许可证文本。
                """
            case .disclaimer:
                return """
                本工具仅限在本人设备或已获得明确授权的测试设备上使用。

                • 默认只读，删除需二次确认；请勿用于未授权设备。
                • 不联网、不上传、不采集任何数据。
                • 越狱环境下的安全能力有限，App 锁只能提高门槛，不能作为安全边界。
                """
            }
        }
    }

    let topic: Topic

    var body: some View {
        ScrollView {
            Text(topic.body)
                .font(.body)
                .foregroundColor(Theme.textPrimary)
                .lineSpacing(5)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Space.l)
        }
        .background(Theme.screenBackground.ignoresSafeArea())
        .navigationTitle(topic.title)
        .navigationBarTitleDisplayMode(.inline)
    }
}
