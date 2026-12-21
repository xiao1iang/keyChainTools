//
//  KeychainMock.swift
//  keyChainTools
//
//  UI mock data for the prototype. No real Keychain / Security.framework is
//  touched — everything here is synthetic and lives only in memory.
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

// MARK: - Access group

struct AccessGroup: Identifiable, Hashable {
    let id: String          // full access group identifier
    let shortName: String   // compact display name
    let appName: String
    let bundleID: String
    let isOrphan: Bool      // no matching installed app

    static func == (lhs: AccessGroup, rhs: AccessGroup) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

// MARK: - Item

struct KeychainItem: Identifiable {
    let id: UUID
    let type: KeychainItemType
    let title: String          // human display title
    let service: String        // service / server / label
    let account: String
    let accessGroupID: String
    let label: String
    let comment: String
    let modifiedAt: Date
    let createdAt: Date
    let isPossiblyOrphaned: Bool
    let accessibility: String
    let synchronizable: Bool
    let secretPreview: String  // shown only after "显示" is tapped (mock)

    init(
        id: UUID = UUID(),
        type: KeychainItemType,
        title: String,
        service: String,
        account: String,
        accessGroupID: String,
        label: String = "",
        comment: String = "",
        modifiedAt: Date,
        createdAt: Date,
        isPossiblyOrphaned: Bool = false,
        accessibility: String = "kSecAttrAccessibleWhenUnlocked",
        synchronizable: Bool = false,
        secretPreview: String = "••••••••••••"
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.service = service
        self.account = account
        self.accessGroupID = accessGroupID
        self.label = label
        self.comment = comment
        self.modifiedAt = modifiedAt
        self.createdAt = createdAt
        self.isPossiblyOrphaned = isPossiblyOrphaned
        self.accessibility = accessibility
        self.synchronizable = synchronizable
        self.secretPreview = secretPreview
    }
}

// MARK: - Mock data

enum MockData {

    // Three access groups → the header shows "N 个条目 · 3 个访问组".
    static let groups: [AccessGroup] = [
        AccessGroup(
            id: "A1B2C3D4.com.xiaoliang.keyChainTools",
            shortName: "本 App",
            appName: "钥匙串工具箱",
            bundleID: "com.xiaoliang.keyChainTools",
            isOrphan: false
        ),
        AccessGroup(
            id: "A1B2C3D4.group.com.tencent.xin",
            shortName: "腾讯组",
            appName: "微信",
            bundleID: "com.tencent.xin",
            isOrphan: false
        ),
        AccessGroup(
            id: "A1B2C3D4.com.alipay.iphoneclient.shared",
            shortName: "阿里组",
            appName: "支付宝",
            bundleID: "com.alipay.iphoneclient",
            isOrphan: false
        )
    ]

    static let appGroupID = groups[0].id

    static func hoursAgo(_ h: Double) -> Date { Date().addingTimeInterval(-h * 3600) }
    static func daysAgo(_ d: Double) -> Date { Date().addingTimeInterval(-d * 86_400) }
    static func minutesAgo(_ m: Double) -> Date { Date().addingTimeInterval(-m * 60) }

    static let items: [KeychainItem] = [
        KeychainItem(
            type: .genericPassword, title: "微信", service: "com.tencent.xin",
            account: "wxid_7f3k2m8a9c1", accessGroupID: groups[1].id,
            label: "WeChat", comment: "登录态",
            modifiedAt: hoursAgo(2), createdAt: daysAgo(410),
            secretPreview: "wxid_7f3k••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "小红书", service: "com.xingin.discover",
            account: "user_2841", accessGroupID: groups[0].id,
            label: "RED", comment: "",
            modifiedAt: hoursAgo(5), createdAt: daysAgo(180),
            secretPreview: "a9f2c1••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "淘宝", service: "com.taobao.taobao",
            account: "tb_88291045521", accessGroupID: groups[2].id,
            label: "Taobao", comment: "",
            modifiedAt: daysAgo(1.2), createdAt: daysAgo(720),
            secretPreview: "tb_8829••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "抖音", service: "com.ss.iphone.ugc.Aweme",
            account: "138****2210", accessGroupID: groups[0].id,
            label: "Douyin", comment: "",
            modifiedAt: hoursAgo(3), createdAt: daysAgo(95),
            secretPreview: "dy_5f0a••••••••"
        ),
        KeychainItem(
            type: .internetPassword, title: "Telegram", service: "ph.telegra.Telegraph",
            account: "+86 138****6690", accessGroupID: groups[0].id,
            label: "Telegram", comment: "",
            modifiedAt: minutesAgo(30), createdAt: daysAgo(260),
            accessibility: "kSecAttrAccessibleWhenUnlockedThisDeviceOnly",
            secretPreview: "MTk4••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "GitHub", service: "com.github.stormbreaker",
            account: "dev@example.com", accessGroupID: groups[0].id,
            label: "GitHub: stormbreaker", comment: "旧开发签名",
            modifiedAt: daysAgo(12), createdAt: daysAgo(500),
            isPossiblyOrphaned: true, secretPreview: "ghp_3c9d••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "支付宝", service: "com.alipay.iphoneclient",
            account: "2088***6621", accessGroupID: groups[2].id,
            label: "Alipay", comment: "支付凭证",
            modifiedAt: daysAgo(2), createdAt: daysAgo(640),
            synchronizable: true, secretPreview: "2088***••••••••"
        ),
        KeychainItem(
            type: .certificate, title: "Apple Development: Xiao Liang",
            service: "Apple Development: Xiao Liang (AB12CD34EF)",
            account: "Apple Worldwide Developer Relations",
            accessGroupID: groups[0].id, label: "Apple Development",
            comment: "开发签名证书",
            modifiedAt: daysAgo(20), createdAt: daysAgo(20),
            secretPreview: "—"
        ),
        KeychainItem(
            type: .key, title: "会话密钥", service: "com.keychaintools.session",
            account: "session_token", accessGroupID: groups[0].id,
            label: "Session Key", comment: "仅元数据，不导出",
            modifiedAt: minutesAgo(8), createdAt: daysAgo(3),
            secretPreview: "EC P-256••••••••"
        ),
        KeychainItem(
            type: .genericPassword, title: "微博", service: "com.sina.weibo",
            account: "user_9921", accessGroupID: groups[0].id,
            label: "Weibo", comment: "",
            modifiedAt: daysAgo(4), createdAt: daysAgo(320),
            secretPreview: "wb_77aa••••••••"
        ),
        KeychainItem(
            type: .internetPassword, title: "企业 VPN", service: "vpn.corp.example.com",
            account: "liang@corp.example", accessGroupID: groups[0].id,
            label: "Corp VPN", comment: "",
            modifiedAt: daysAgo(6), createdAt: daysAgo(150),
            accessibility: "kSecAttrAccessibleAfterFirstUnlock",
            secretPreview: "corp••••••••"
        ),
        KeychainItem(
            type: .identity, title: "客户端身份", service: "com.example.client-auth",
            account: "device-enroll-01", accessGroupID: groups[0].id,
            label: "Client Identity", comment: "设备登记",
            modifiedAt: daysAgo(15), createdAt: daysAgo(60),
            secretPreview: "identity••••••••"
        )
    ]

    static func group(for id: String) -> AccessGroup? { groups.first { $0.id == id } }
    static func groupShortName(for id: String) -> String { group(for: id)?.shortName ?? "未知组" }
}

// MARK: - Store

/// In-memory UI store backing the prototype list. Mirrors the PRD's
/// ObservableObject-store architecture, but performs no real Keychain work.
final class KeychainStore: ObservableObject {
    @Published private(set) var items: [KeychainItem]

    init(items: [KeychainItem] = MockData.items) {
        self.items = items
    }

    var accessGroupCount: Int {
        Set(items.map { $0.accessGroupID }).count
    }

    func delete(_ item: KeychainItem) {
        items.removeAll { $0.id == item.id }
    }

    func add(title: String, service: String, account: String) {
        let item = KeychainItem(
            type: .genericPassword,
            title: title.isEmpty ? service : title,
            service: service,
            account: account,
            accessGroupID: MockData.appGroupID,
            label: title,
            modifiedAt: Date(),
            createdAt: Date(),
            secretPreview: "new••••••••"
        )
        items.insert(item, at: 0)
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
        EnvFact(symbol: "rectangle.stack.badge.person.crop", title: "可见访问组", value: "3 个", tint: Color("AccentColor")),
        EnvFact(symbol: "arrow.triangle.branch", title: "跨组浏览", value: "已声明 / 待验证", tint: .orange)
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
