//
//  KeychainMock.swift
//  keyChainTools
//
//  Demo data used *only* for Xcode Preview / 截图演示. The shipping app reads
//  real entries through `KeychainService`; `MockData.items` is never injected on
//  a normal launch.
//
//  Each item carries a real-looking access group / bundle id (e.g.
//  com.tencent.xin) plus its full, team-prefixed identifier, so the list and
//  detail can show where an entry actually lives.
//

import Foundation
import SwiftUI
import Combine

// MARK: - Item type

enum KeychainItemType: String, CaseIterable, Identifiable {
    case genericPassword
    case internetPassword
    case certificate
    case key
    case identity

    var id: String { rawValue }

    /// Short Chinese label used in chips and row badges.
    var displayName: String {
        switch self {
        case .genericPassword: return "密码"
        case .internetPassword: return "网络密码"
        case .certificate: return "证书"
        case .key: return "密钥"
        case .identity: return "身份"
        }
    }

    /// Technical class name used in detail.
    var technicalName: String {
        switch self {
        case .genericPassword: return "Generic Password"
        case .internetPassword: return "Internet Password"
        case .certificate: return "Certificate"
        case .key: return "Key"
        case .identity: return "Identity"
        }
    }

    var symbol: String {
        switch self {
        case .genericPassword: return "key.fill"
        case .internetPassword: return "globe"
        case .certificate: return "checkmark.seal.fill"
        case .key: return "key.horizontal.fill"
        case .identity: return "person.badge.key.fill"
        }
    }

    var tint: Color {
        switch self {
        case .genericPassword: return Color("AccentColor")
        case .internetPassword: return .blue
        case .certificate: return .green
        case .key: return .orange
        case .identity: return .purple
        }
    }
}

// MARK: - Access group (derived)

/// A distinct access group present in the mock data. `id` is the bundle-style
/// short identifier (e.g. com.tencent.xin); `full` is the team-prefixed group.
struct AccessGroupInfo: Identifiable {
    let id: String            // short identifier, also used for filtering
    let full: String          // team-prefixed full identifier
    let appName: String
    let isOrphan: Bool
}

// MARK: - Item

struct KeychainItem: Identifiable {
    let id: UUID
    let type: KeychainItemType
    let title: String          // human display title
    let service: String        // service / server / label
    let account: String
    let accessGroup: String    // short bundle-style id, e.g. com.tencent.xin
    let accessGroupFull: String
    let label: String
    let comment: String
    let modifiedAt: Date
    let createdAt: Date
    let isPossiblyOrphaned: Bool
    let accessibility: String
    let synchronizable: Bool
    let secretPreview: String  // 仅 mock 预览用；真实条目的密钥按需从 Keychain 加载

    // MARK: 真实 Keychain 扩展字段（mock 预览时为空）

    /// `kSecValuePersistentRef`：真实条目用它按需读取 secret / 删除。mock 为 nil。
    let persistentRef: Data?
    /// Certificate / Key / Identity 的可用元数据。
    let subject: String
    let issuer: String
    let keyClassName: String

    init(
        id: UUID = UUID(),
        type: KeychainItemType,
        title: String,
        service: String,
        account: String,
        accessGroup: String,
        accessGroupFull: String,
        label: String = "",
        comment: String = "",
        modifiedAt: Date,
        createdAt: Date,
        isPossiblyOrphaned: Bool = false,
        accessibility: String = "kSecAttrAccessibleWhenUnlocked",
        synchronizable: Bool = false,
        secretPreview: String = "••••••••••••",
        persistentRef: Data? = nil,
        subject: String = "",
        issuer: String = "",
        keyClassName: String = ""
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.service = service
        self.account = account
        self.accessGroup = accessGroup
        self.accessGroupFull = accessGroupFull
        self.label = label
        self.comment = comment
        self.modifiedAt = modifiedAt
        self.createdAt = createdAt
        self.isPossiblyOrphaned = isPossiblyOrphaned
        self.accessibility = accessibility
        self.synchronizable = synchronizable
        self.secretPreview = secretPreview
        self.persistentRef = persistentRef
        self.subject = subject
        self.issuer = issuer
        self.keyClassName = keyClassName
    }
}

// MARK: - Mock data

enum MockData {

    static let teamPrefix = "9F2A1B7C3D"
    static let appAccessGroupShort = "com.xiaoliang.keyChainTools"
    static let appAccessGroupFull = "com.xiaoliang.keyChainTools"

    /// Team-prefixed group id for a bundle-style short id. Apple / this-app
    /// groups stay unprefixed, matching how ad-hoc / ldid signing behaves.
    static func fullGroup(_ short: String) -> String {
        if short.hasPrefix("com.apple.") || short.hasPrefix("com.xiaoliang.") {
            return short
        }
        return "\(teamPrefix).\(short)"
    }

    static func appName(for short: String) -> String {
        switch short {
        case appAccessGroupShort: return "本 App"
        case "com.tencent.xin": return "微信"
        case "com.xingin.discover": return "小红书"
        case "com.taobao.taobao": return "淘宝"
        case "com.ss.iphone.ugc.Aweme": return "抖音"
        case "ph.telegra.Telegraph": return "Telegram"
        case "com.github.stormbreaker": return "GitHub（可能残留）"
        case "com.alipay.iphoneclient": return "支付宝"
        case "com.apple.security": return "系统钥匙串"
        default: return "未知 App"
        }
    }

    static func hoursAgo(_ h: Double) -> Date { Date().addingTimeInterval(-h * 3600) }
    static func daysAgo(_ d: Double) -> Date { Date().addingTimeInterval(-d * 86_400) }
    static func minutesAgo(_ m: Double) -> Date { Date().addingTimeInterval(-m * 60) }

    static let items: [KeychainItem] = [
        KeychainItem(
            type: .genericPassword, title: "微信", service: "com.tencent.xin",
            account: "wxid_7f3k9a2b8c", accessGroup: "com.tencent.xin",
            accessGroupFull: fullGroup("com.tencent.xin"), label: "WeChat", comment: "登录态",
            modifiedAt: hoursAgo(2), createdAt: daysAgo(410),
            secretPreview: "wxid_7f3k••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "小红书", service: "com.xingin.discover",
            account: "user_2841", accessGroup: "com.xingin.discover",
            accessGroupFull: fullGroup("com.xingin.discover"), label: "RED",
            modifiedAt: hoursAgo(5), createdAt: daysAgo(180),
            secretPreview: "token_3f9a••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "淘宝", service: "com.taobao.taobao",
            account: "tb_882c41", accessGroup: "com.taobao.taobao",
            accessGroupFull: fullGroup("com.taobao.taobao"), label: "Taobao",
            modifiedAt: daysAgo(1.1), createdAt: daysAgo(720),
            secretPreview: "tb_726u••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "抖音", service: "com.ss.iphone.ugc.Aweme",
            account: "138****2210", accessGroup: "com.ss.iphone.ugc.Aweme",
            accessGroupFull: fullGroup("com.ss.iphone.ugc.Aweme"), label: "Douyin",
            modifiedAt: hoursAgo(3), createdAt: daysAgo(95),
            secretPreview: "omizc_••••••••"
        ),
        KeychainItem(
            type: .internetPassword, title: "Telegram", service: "api.telegram.org",
            account: "+86 138****6690", accessGroup: "ph.telegra.Telegraph",
            accessGroupFull: fullGroup("ph.telegra.Telegraph"), label: "Telegram",
            modifiedAt: minutesAgo(30), createdAt: daysAgo(260),
            accessibility: "kSecAttrAccessibleWhenUnlockedThisDeviceOnly",
            secretPreview: "tg_wudh••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "GitHub", service: "com.github.stormbreaker",
            account: "dev@example.com", accessGroup: "com.github.stormbreaker",
            accessGroupFull: fullGroup("com.github.stormbreaker"), label: "GitHub: stormbreaker",
            comment: "旧开发签名",
            modifiedAt: daysAgo(21), createdAt: daysAgo(260),
            isPossiblyOrphaned: true, secretPreview: "ghp_175a••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "支付宝", service: "com.alipay.iphoneclient",
            account: "2088****6621", accessGroup: "com.alipay.iphoneclient",
            accessGroupFull: fullGroup("com.alipay.iphoneclient"), label: "Alipay",
            comment: "支付凭证", modifiedAt: daysAgo(6), createdAt: daysAgo(400),
            synchronizable: true, secretPreview: "2088***••••••"
        ),
        KeychainItem(
            type: .certificate, title: "Apple Development: Liang Zhang (9F2A1B7C3D)",
            service: "Apple Development: Liang Zhang (9F2A1B7C3D)",
            account: "Apple Worldwide Developer Relations",
            accessGroup: "com.apple.security", accessGroupFull: "com.apple.security",
            label: "Apple Development", comment: "开发签名证书",
            modifiedAt: daysAgo(40), createdAt: daysAgo(40),
            secretPreview: "—"
        ),
        KeychainItem(
            type: .key, title: "会话密钥", service: "com.keychaintools.session",
            account: "session_token", accessGroup: appAccessGroupShort,
            accessGroupFull: appAccessGroupFull, label: "Session Key",
            comment: "仅元数据，不导出",
            modifiedAt: minutesAgo(8), createdAt: daysAgo(3),
            secretPreview: "EC P-256••••••"
        ),
        KeychainItem(
            type: .internetPassword, title: "微信网页登录", service: "wx.qq.com",
            account: "wxid_7f3k9a2b8c", accessGroup: "com.tencent.xin",
            accessGroupFull: fullGroup("com.tencent.xin"), label: "WeChat Web",
            modifiedAt: hoursAgo(4), createdAt: daysAgo(500),
            secretPreview: "web_up••••••"
        ),
        KeychainItem(
            type: .identity, title: "Apple ID 身份", service: "com.apple.account.AppleAccount",
            account: "Apple ID · iCloud", accessGroup: "com.apple.security",
            accessGroupFull: "com.apple.security", label: "Apple ID",
            modifiedAt: daysAgo(90), createdAt: daysAgo(90),
            secretPreview: "identity••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "小红书 Token", service: "com.xingin.discover",
            account: "token_9x72", accessGroup: "com.xingin.discover",
            accessGroupFull: fullGroup("com.xingin.discover"), label: "RED legacy",
            comment: "旧版本遗留",
            modifiedAt: daysAgo(25), createdAt: daysAgo(25),
            isPossiblyOrphaned: true, secretPreview: "token_9x72••••"
        )
    ]

    /// Distinct access groups present, in first-seen order, for the filter menu
    /// and the environment capability count. Derived so the two never drift.
    static var accessGroups: [AccessGroupInfo] {
        var seen = Set<String>()
        var result: [AccessGroupInfo] = []
        for item in items where !seen.contains(item.accessGroup) {
            seen.insert(item.accessGroup)
            result.append(
                AccessGroupInfo(
                    id: item.accessGroup,
                    full: item.accessGroupFull,
                    appName: appName(for: item.accessGroup),
                    isOrphan: item.accessGroup.hasPrefix("com.github.")
                )
            )
        }
        return result
    }
}

// MARK: - Store

/// ObservableObject store backing the keychain list. Talks to the real
/// `KeychainService` on a background queue and publishes results on the main
/// thread. `MockData` is *only* injected explicitly for Xcode Preview / 截图；
/// the default init starts empty so a normal launch never shows fake entries.
@MainActor
final class KeychainStore: ObservableObject {
    @Published private(set) var items: [KeychainItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var visibleAccessGroups: [String] = []
    /// Readable error (含 OSStatus) surfaced to the UI; nil when healthy.
    @Published var lastError: String?

    private let service: KeychainService
    /// `-seedKeychainDemo`：仅 DEBUG 生效，用于模拟器截图写入本 App 组样例。
    private let shouldSeedDemo: Bool

    init(items: [KeychainItem] = [],
         service: KeychainService = KeychainService()) {
        self.items = items
        self.service = service
        #if DEBUG
        self.shouldSeedDemo = ProcessInfo.processInfo.arguments.contains("-seedKeychainDemo")
        #else
        self.shouldSeedDemo = false
        #endif
    }

    var accessGroupCount: Int {
        Set(items.map { $0.accessGroup }).count
    }

    /// Distinct access groups present in the current items, for the filter menu.
    var accessGroups: [AccessGroupInfo] {
        var seen = Set<String>()
        var result: [AccessGroupInfo] = []
        for item in items where !seen.contains(item.accessGroup) {
            seen.insert(item.accessGroup)
            result.append(
                AccessGroupInfo(
                    id: item.accessGroup,
                    full: item.accessGroupFull,
                    appName: AppAttribution.appName(for: item.accessGroup),
                    isOrphan: false
                )
            )
        }
        return result
    }

    // MARK: Refresh

    /// 从真实 Keychain 重新加载条目。失败类别通过 `lastError` 暴露。
    func refresh() async {
        isLoading = true
        defer { isLoading = false }

        var result = await service.loadAllItems()

        #if DEBUG
        // 真实列表为空且带截图参数时，写入本 App 组样例后重新读取。
        if result.items.isEmpty && shouldSeedDemo {
            await service.seedDemoItems()
            result = await service.loadAllItems()
        }
        #endif

        items = result.items
        visibleAccessGroups = await service.visibleAccessGroups()

        if let first = result.errors.first {
            let suggestion = first.recoverySuggestion.map { " \($0)" } ?? ""
            lastError = first.localizedDescription + suggestion
        } else {
            lastError = nil
        }
    }

    // MARK: Secret (on-demand)

    /// 详情页点击「显示」时按需加载真实 Data；失败通过 `lastError` 暴露。
    func loadSecret(for item: KeychainItem) async -> Data? {
        do {
            return try await service.loadSecret(for: item)
        } catch let error as KeychainError {
            lastError = error.localizedDescription
            return nil
        } catch {
            lastError = error.localizedDescription
            return nil
        }
    }

    // MARK: Write / delete

    func delete(_ item: KeychainItem) async {
        do {
            try await service.delete(item)
            await refresh()
        } catch let error as KeychainError {
            lastError = error.localizedDescription
        } catch {
            lastError = error.localizedDescription
        }
    }

    @discardableResult
    func addGenericPassword(service: String,
                            account: String,
                            password: String,
                            label: String,
                            comment: String) async -> Bool {
        do {
            try await self.service.addGenericPassword(service: service,
                                                 account: account,
                                                 password: password,
                                                 label: label,
                                                 comment: comment)
            await refresh()
            return true
        } catch let error as KeychainError {
            lastError = error.localizedDescription
            return false
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }

    @discardableResult
    func updateGenericPassword(item: KeychainItem,
                               service: String,
                               account: String,
                               password: String?,
                               label: String,
                               comment: String) async -> Bool {
        do {
            try await self.service.updateGenericPassword(item: item,
                                                    service: service,
                                                    account: account,
                                                    password: password,
                                                    label: label,
                                                    comment: comment)
            await refresh()
            return true
        } catch let error as KeychainError {
            lastError = error.localizedDescription
            return false
        } catch {
            lastError = error.localizedDescription
            return false
        }
    }
}

// MARK: - Environment mock

struct EnvFact: Identifiable {
    let id = UUID()
    let symbol: String
    let title: String
    let value: String
    let tint: Color
}

struct KnownEnvironment: Identifiable {
    let id = UUID()
    let name: String
    let detail: String
    let symbol: String
    let isCurrent: Bool
}

struct EvidenceRow: Identifiable {
    let id = UUID()
    let label: String
    let value: String
}

struct SelfCheckResult: Identifiable {
    let id = UUID()
    let title: String
    let detail: String?
    let status: CheckStatus
}

enum EnvironmentMock {
    static let backend = "roothide"
    static let jbroot = ".jbroot-1a2b3c4d5e6f7a8b"
    static let iosVersion = "iOS 16.6.1"
    static let appVersion = "1.0 (1)"
    static let deviceModel = "iPhone 15 Pro"
    static let bundlePath = "/private/var/containers/Bundle/Application/8F2A1C3D-.../keyChainTools.app"

    static let capabilityFacts: [EnvFact] = [
        EnvFact(symbol: "key.fill", title: "本 App 组", value: "可读写", tint: .green),
        EnvFact(symbol: "rectangle.stack.badge.person.crop", title: "可见访问组",
                value: "\(MockData.accessGroups.count) 个", tint: Color("AccentColor")),
        EnvFact(symbol: "arrow.triangle.branch", title: "跨组浏览",
                value: "已声明 / 待验证", tint: .orange)
    ]

    static let knownEnvironments: [KnownEnvironment] = [
        KnownEnvironment(name: "RootHide", detail: "随机 jbroot，隐藏越狱路径（当前环境）", symbol: "eye.slash.fill", isCurrent: true),
        KnownEnvironment(name: "Dopamine Rootless", detail: "无根越狱，越狱文件位于 /var/jb", symbol: "shippingbox.fill", isCurrent: false),
        KnownEnvironment(name: "Rootful", detail: "传统有根越狱，文件写入 /", symbol: "externaldrive.fill", isCurrent: false),
        KnownEnvironment(name: "TrollStore", detail: "利用 CoreTrust 永久签名，无需越狱", symbol: "tortoise.fill", isCurrent: false),
        KnownEnvironment(name: "普通 App", detail: "App Store 沙盒环境，仅可访问本组", symbol: "app.fill", isCurrent: false)
    ]

    static let evidence: [EvidenceRow] = [
        EvidenceRow(label: "bundle path", value: bundlePath),
        EvidenceRow(label: "jbroot", value: "/private/var/mobile/.jbroot-1a2b3c4d5e6f7a8b"),
        EvidenceRow(label: "libroothide.dylib", value: "/usr/lib/libroothide.dylib"),
        EvidenceRow(label: "entitlements", value: "platform-application, no-sandbox, storage.AppBundles, storage.AppDataContainers")
    ]

    static let selfCheckTime = "上次检测 · 刚刚"

    static let selfCheckResults: [SelfCheckResult] = [
        SelfCheckResult(title: "backend 可调用", detail: "rh_compat_backend() → roothide", status: .pass),
        SelfCheckResult(title: "App 自身可启动", detail: "进程与环境初始化正常", status: .pass),
        SelfCheckResult(title: "/var/jb 可读", detail: "无根越狱路径（RootHide 下不适用）", status: .info),
        SelfCheckResult(title: "jbroot 可读", detail: jbroot, status: .pass),
        SelfCheckResult(title: "libroothide 存在", detail: "/usr/lib/libroothide.dylib", status: .pass),
        SelfCheckResult(title: "Application Support 读写", detail: "可创建并删除临时文件", status: .pass),
        SelfCheckResult(title: "Keychain 写入 / 读回 / 删除", detail: "自检条目一致（-34018 无）", status: .pass),
        SelfCheckResult(title: "uicache 存在", detail: "仅用于刷新图标缓存", status: .info)
    ]
}

// MARK: - Relative date helpers (hand-formatted to keep the UI Chinese)

enum RelativeTime {
    static func short(_ date: Date) -> String {
        let seconds = Date().timeIntervalSince(date)
        if seconds < 60 { return "刚刚" }
        if seconds < 3600 { return "\(Int(seconds / 60)) 分钟前" }
        if seconds < 86_400 { return "\(Int(seconds / 3600)) 小时前" }
        let days = Int(seconds / 86_400)
        if days == 1 { return "昨天" }
        if days < 30 { return "\(days) 天前" }
        if days < 365 { return "\(days / 30) 个月前" }
        return "\(days / 365) 年前"
    }

    static func absolute(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: date)
    }
}
