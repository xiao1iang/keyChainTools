//
//  KeychainService.swift
//  keyChainTools
//
//  真实 Keychain 只读服务（Security.framework）。提供五类条目的列表查询、
//  按需密钥加载、可见访问组探测，并附带 Generic Password 的写入 / 修改 / 删除。
//
//  设计要点（对应 PRD 8.3 / 8.4）：
//  - 列表只请求属性 + persistent ref，不请求 kSecReturnData，避免一次性解密全部密钥；
//  - 详情按 persistent ref 单条加载 secret data；
//  - 所有 SecItem* 调用在专用串行后台队列执行，用 async/await 包装，不阻塞主线程；
//  - 统一 KeychainError，保留 OSStatus，并用 SecCopyErrorMessageString 生成可读文案；
//  - 结果解析对 CFArray / CFDictionary / CFData 做安全桥接，禁止强制转换崩溃。
//

import Foundation
import Security

// MARK: - Item class

/// Keychain 的五种条目类别，映射到 Security.framework 的 SecClass 常量。
enum KeychainItemClass: String, CaseIterable, Identifiable {
    case genericPassword
    case internetPassword
    case certificate
    case key
    case identity

    var id: String { rawValue }

    var secClass: CFString {
        switch self {
        case .genericPassword: return kSecClassGenericPassword
        case .internetPassword: return kSecClassInternetPassword
        case .certificate: return kSecClassCertificate
        case .key: return kSecClassKey
        case .identity: return kSecClassIdentity
        }
    }

    /// The UI-facing type used by the existing `KeychainItem`.
    var itemType: KeychainItemType {
        switch self {
        case .genericPassword: return .genericPassword
        case .internetPassword: return .internetPassword
        case .certificate: return .certificate
        case .key: return .key
        case .identity: return .identity
        }
    }

    /// Only password classes support the `kSecAttrSynchronizable` filter.
    var supportsSynchronizable: Bool {
        self == .genericPassword || self == .internetPassword
    }

    /// Human-readable operation noun used in error messages.
    var displayName: String {
        switch self {
        case .genericPassword: return "Generic Password"
        case .internetPassword: return "Internet Password"
        case .certificate: return "Certificate"
        case .key: return "Key"
        case .identity: return "Identity"
        }
    }
}

// MARK: - Type bridge

extension KeychainItemType {
    /// UI 的 `KeychainItemType` → Security `KeychainItemClass`，用于按类删除。
    var keychainClass: KeychainItemClass {
        switch self {
        case .genericPassword: return .genericPassword
        case .internetPassword: return .internetPassword
        case .certificate: return .certificate
        case .key: return .key
        case .identity: return .identity
        }
    }
}

// MARK: - Error
/// 统一错误类型：保留 OSStatus 与操作名，可读文案由 SecCopyErrorMessageString 生成。
struct KeychainError: LocalizedError, Equatable {
    let status: OSStatus
    let operation: String

    /// 系统提供的可读错误描述（可能为 nil）。
    var systemMessage: String? {
        SecCopyErrorMessageString(status, nil) as String?
    }

    /// 例如：`列表 Generic Password 失败：OSStatus -34018（缺少权限…）`
    var errorDescription: String? { localizedDescription }

    var localizedDescription: String {
        let code = Int(status)
        if let message = systemMessage {
            return "\(operation)失败：OSStatus \(code)（\(message)）"
        }
        return "\(operation)失败：OSStatus \(code)"
    }

    /// 已知状态码的补充建议（用于界面友好提示）。
    var recoverySuggestion: String? {
        switch status {
        case errSecMissingEntitlement:
            return "缺少钥匙串权限：请确认最终二进制的 keychain-access-groups 已正确签入。"
        case errSecItemNotFound:
            return "未找到条目：刷新列表或确认访问组。"
        case errSecDuplicateItem:
            return "条目已存在：可更新现有条目。"
        case errSecInteractionNotAllowed:
            return "设备锁定或需要交互：解锁设备后重试。"
        case errSecAuthFailed:
            return "认证失败：请检查 ACL / 用户认证。"
        default:
            return nil
        }
    }
}

// MARK: - Load result

struct KeychainLoadResult {
    let items: [KeychainItem]
    /// Per-class failures. A failing class never blocks the other classes.
    let errors: [KeychainError]
}

// MARK: - Attribute mapping (pure, unit-testable)

/// 把 `SecItemCopyMatching` 返回的原始属性字典映射为 UI 使用的 `KeychainItem`。
/// 该类型不触碰 Security API，便于在单元测试里直接验证。
enum KeychainAttributeMapper {

    static func map(itemClass: KeychainItemClass,
                    attributes: [String: Any],
                    persistentRef: Data?) -> KeychainItem {
        let service = stringValue(attributes[kSecAttrService as String]) ?? ""
        let server = stringValue(attributes[kSecAttrServer as String]) ?? ""
        let account = stringValue(attributes[kSecAttrAccount as String]) ?? ""
        let label = stringValue(attributes[kSecAttrLabel as String]) ?? ""
        let description = stringValue(attributes[kSecAttrDescription as String]) ?? ""
        let comment = stringValue(attributes[kSecAttrComment as String]) ?? ""
        let groupFull = stringValue(attributes[kSecAttrAccessGroup as String]) ?? ""
        let created = dateValue(attributes[kSecAttrCreationDate as String])
            ?? dateValue(attributes[kSecAttrModificationDate as String])
            ?? Date()
        let modified = dateValue(attributes[kSecAttrModificationDate as String]) ?? created
        let accessible = accessibilityName(attributes[kSecAttrAccessible as String])
        let sync = boolValue(attributes[kSecAttrSynchronizable as String]) ?? false
        let subject = dataDisplay(attributes[kSecAttrSubject as String])
        let issuer = dataDisplay(attributes[kSecAttrIssuer as String])
        let keyClass = keyClassName(attributes[kSecAttrKeyClass as String])

        var title: String
        var displayService: String
        switch itemClass {
        case .genericPassword:
            displayService = service
            title = firstNonEmpty(label, service, "未命名 密码")
        case .internetPassword:
            displayService = server.isEmpty ? service : server
            title = firstNonEmpty(label, server, service, "未命名 网络密码")
        case .certificate:
            displayService = firstNonEmpty(subject, label)
            title = firstNonEmpty(label, subject, "未命名 证书")
        case .key:
            displayService = firstNonEmpty(label, keyClass)
            title = firstNonEmpty(label, keyClass, "未命名 密钥")
        case .identity:
            displayService = firstNonEmpty(label, subject)
            title = firstNonEmpty(label, subject, "未命名 身份")
        }

        return KeychainItem(
            type: itemClass.itemType,
            title: title,
            service: displayService,
            account: account,
            accessGroup: shortGroup(groupFull),
            accessGroupFull: groupFull,
            label: label,
            comment: firstNonEmpty(comment, description),
            modifiedAt: modified,
            createdAt: created,
            isPossiblyOrphaned: false,
            accessibility: accessible,
            synchronizable: sync,
            secretPreview: "••••••••••••",
            persistentRef: persistentRef,
            subject: subject,
            issuer: issuer,
            keyClassName: keyClass
        )
    }

    // MARK: Value coercion helpers

    /// String / NSString / Data(UTF-8) → String.
    static func stringValue(_ raw: Any?) -> String? {
        switch raw {
        case let s as String: return s
        case let s as NSString: return s as String
        case let d as Data: return String(data: d, encoding: .utf8)
        case let n as NSNumber: return n.stringValue
        default: return nil
        }
    }

    static func dateValue(_ raw: Any?) -> Date? {
        switch raw {
        case let d as Date: return d
        case let n as NSNumber: return Date(timeIntervalSinceReferenceDate: n.doubleValue)
        default: return nil
        }
    }

    static func boolValue(_ raw: Any?) -> Bool? {
        switch raw {
        case let b as Bool: return b
        case let n as NSNumber: return n.boolValue
        default: return nil
        }
    }

    /// Certificate subject/issuer are DER blobs; show printable text when possible,
    /// otherwise a compact byte-count placeholder (never decode-fail / crash).
    static func dataDisplay(_ raw: Any?) -> String {
        switch raw {
        case let s as String: return s
        case let s as NSString: return s as String
        case let d as Data:
            if let text = String(data: d, encoding: .utf8),
               text.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) }) {
                return text
            }
            return "（DER 数据 \(d.count) 字节）"
        default:
            return ""
        }
    }

    /// kSecAttrAccessible 常量 → 可读名称。
    static func accessibilityName(_ raw: Any?) -> String {
        guard let value = stringValue(raw) else { return "—" }
        let map: [(CFString, String)] = [
            (kSecAttrAccessibleWhenUnlocked, "WhenUnlocked"),
            (kSecAttrAccessibleWhenUnlockedThisDeviceOnly, "WhenUnlockedThisDeviceOnly"),
            (kSecAttrAccessibleAfterFirstUnlock, "AfterFirstUnlock"),
            (kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly, "AfterFirstUnlockThisDeviceOnly"),
            (kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly, "WhenPasscodeSetThisDeviceOnly"),
            (kSecAttrAccessibleAlways, "Always"),
            (kSecAttrAccessibleAlwaysThisDeviceOnly, "AlwaysThisDeviceOnly"),
        ]
        for (key, name) in map where value == (key as String) { return name }
        return value
    }

    /// kSecAttrKeyClass 常量 → 可读名称。
    static func keyClassName(_ raw: Any?) -> String {
        guard let value = stringValue(raw) else { return "" }
        let map: [(CFString, String)] = [
            (kSecAttrKeyClassPublic, "Public Key"),
            (kSecAttrKeyClassPrivate, "Private Key"),
            (kSecAttrKeyClassSymmetric, "Symmetric Key"),
        ]
        for (key, name) in map where value == (key as String) { return name }
        return value
    }

    /// 去掉团队前缀（10 位字母数字 + "."），返回 bundle 风格的短访问组。
    static func shortGroup(_ full: String) -> String {
        guard !full.isEmpty else { return "" }
        let pattern = "^[0-9A-Za-z]{10}\\."
        if let range = full.range(of: pattern, options: .regularExpression) {
            return String(full[range.upperBound...])
        }
        return full
    }

    static func firstNonEmpty(_ candidates: String?...) -> String {
        for case let candidate? in candidates where !candidate.isEmpty {
            return candidate
        }
        return ""
    }
}

// MARK: - App attribution (bundle id → 显示名，尽力而为)

enum AppAttribution {
    static func appName(for group: String) -> String {
        if group.isEmpty { return "未知 App" }
        switch group {
        case "com.xiaoliang.keyChainTools": return "本 App"
        case "com.tencent.xin": return "微信"
        case "com.xingin.discover": return "小红书"
        case "com.taobao.taobao": return "淘宝"
        case "com.ss.iphone.ugc.Aweme": return "抖音"
        case "ph.telegra.Telegraph": return "Telegram"
        case "com.github.stormbreaker": return "GitHub"
        case "com.alipay.iphoneclient": return "支付宝"
        case "com.apple.security": return "系统钥匙串"
        default:
            if group.hasPrefix("com.apple.") { return "系统组件" }
            return group
        }
    }
}

// MARK: - Filter (pure, unit-testable)

enum KeychainFilter {
    /// Combine type / group / search filters and sort by modified date (desc).
    static func apply(_ items: [KeychainItem],
                      type: KeychainItemType?,
                      group: String?,
                      search: String) -> [KeychainItem] {
        items
            .filter { item in
                (type == nil || item.type == type)
                    && (group == nil || item.accessGroup == group)
                    && matches(item, search)
            }
            .sorted { $0.modifiedAt > $1.modifiedAt }
    }

    static func matches(_ item: KeychainItem, _ search: String) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces).lowercased()
        guard !query.isEmpty else { return true }
        let haystacks = [
            item.title, item.service, item.account, item.label, item.comment,
            item.accessGroup, item.accessGroupFull, item.type.displayName,
            AppAttribution.appName(for: item.accessGroup)
        ]
        return haystacks.contains { $0.lowercased().contains(query) }
    }
}

// MARK: - Service

/// 基于 Security.framework 的真实 Keychain 服务。所有 SecItem* 调用在专用串行队列执行。
final class KeychainService: @unchecked Sendable {

    private let queue = DispatchQueue(label: "com.xiaoliang.keychaintools.keychain",
                                      qos: .userInitiated)

    // MARK: Async bridge

    private func run<T>(_ block: @escaping () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                do {
                    continuation.resume(returning: try block())
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    // MARK: List

    /// 加载五类条目的属性（不含 secret data）。单个类别失败不影响其它类别。
    func loadAllItems() async -> KeychainLoadResult {
        await withCheckedContinuation { continuation in
            queue.async {
                var items: [KeychainItem] = []
                var errors: [KeychainError] = []
                for itemClass in KeychainItemClass.allCases {
                    do {
                        items.append(contentsOf: try self.queryItems(for: itemClass))
                    } catch let error as KeychainError {
                        errors.append(error)
                    } catch {
                        errors.append(KeychainError(status: errSecInternalError,
                                                    operation: "列表 \(itemClass.displayName)"))
                    }
                }
                items.sort { $0.modifiedAt > $1.modifiedAt }
                continuation.resume(returning: KeychainLoadResult(items: items, errors: errors))
            }
        }
    }

    /// 同步（队列内）查询单类条目，仅请求属性 + persistent ref。
    private func queryItems(for itemClass: KeychainItemClass) throws -> [KeychainItem] {
        var query: [String: Any] = [
            kSecClass as String: itemClass.secClass,
            kSecReturnAttributes as String: true,
            kSecReturnPersistentRef as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll,
        ]
        if itemClass.supportsSynchronizable {
            query[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
        }

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return [] }
        guard status == errSecSuccess else {
            throw KeychainError(status: status, operation: "列表 \(itemClass.displayName)")
        }

        let dictionaries: [[String: Any]]
        if let array = result as? [[String: Any]] {
            dictionaries = array
        } else if let single = result as? [String: Any] {
            dictionaries = [single]
        } else {
            return []
        }

        return dictionaries.compactMap { dict in
            let ref = dict[kSecValuePersistentRef as String] as? Data
            return KeychainAttributeMapper.map(itemClass: itemClass,
                                               attributes: dict,
                                               persistentRef: ref)
        }
    }

    // MARK: Secret (on-demand)

    /// 按 persistent ref 按需加载 secret data。列表阶段从不调用。
    func loadSecret(for item: KeychainItem) async throws -> Data {
        guard let reference = item.persistentRef else {
            throw KeychainError(status: errSecItemNotFound, operation: "读取密钥")
        }
        return try await run {
            let query: [String: Any] = [
                kSecValuePersistentRef as String: reference,
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne,
            ]
            var result: CFTypeRef?
            let status = SecItemCopyMatching(query as CFDictionary, &result)
            guard status == errSecSuccess else {
                throw KeychainError(status: status, operation: "读取密钥")
            }
            guard let data = result as? Data else {
                throw KeychainError(status: errSecDecode, operation: "读取密钥")
            }
            return data
        }
    }

    // MARK: Visible access groups

    /// 不带 kSecAttrAccessGroup 查询一次，收集出现过的访问组；失败返回空数组并记录错误。
    func visibleAccessGroups() async -> [String] {
        await withCheckedContinuation { continuation in
            queue.async {
                var groups = Set<String>()
                for itemClass in KeychainItemClass.allCases {
                    var query: [String: Any] = [
                        kSecClass as String: itemClass.secClass,
                        kSecReturnAttributes as String: true,
                        kSecMatchLimit as String: kSecMatchLimitAll,
                    ]
                    if itemClass.supportsSynchronizable {
                        query[kSecAttrSynchronizable as String] = kSecAttrSynchronizableAny
                    }
                    var result: CFTypeRef?
                    let status = SecItemCopyMatching(query as CFDictionary, &result)
                    guard status == errSecSuccess else {
                        if status != errSecItemNotFound {
                            let error = KeychainError(status: status,
                                                      operation: "访问组探测 \(itemClass.displayName)")
                            print("[KeychainService] \(error.localizedDescription)")
                        }
                        continue
                    }
                    let dictionaries: [[String: Any]]
                    if let array = result as? [[String: Any]] {
                        dictionaries = array
                    } else if let single = result as? [String: Any] {
                        dictionaries = [single]
                    } else {
                        continue
                    }
                    for dict in dictionaries {
                        if let group = KeychainAttributeMapper.stringValue(dict[kSecAttrAccessGroup as String]),
                           !group.isEmpty {
                            groups.insert(group)
                        }
                    }
                }
                continuation.resume(returning: groups.sorted())
            }
        }
    }

    // MARK: Write / delete (Generic Password only)

    /// 新增 Generic Password；若同 service + account 已存在则更新（避免 -25299 静默失败）。
    func addGenericPassword(service: String,
                            account: String,
                            password: String,
                            label: String,
                            comment: String) async throws {
        let data = Data(password.utf8)
        try await run {
            var attributes: [String: Any] = [
                kSecClass as String: kSecClassGenericPassword,
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
                kSecValueData as String: data,
                kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
            ]
            if !label.isEmpty { attributes[kSecAttrLabel as String] = label }
            if !comment.isEmpty { attributes[kSecAttrComment as String] = comment }

            let status = SecItemAdd(attributes as CFDictionary, nil)
            switch status {
            case errSecSuccess:
                return
            case errSecDuplicateItem:
                let query: [String: Any] = [
                    kSecClass as String: kSecClassGenericPassword,
                    kSecAttrService as String: service,
                    kSecAttrAccount as String: account,
                ]
                let update: [String: Any] = [
                    kSecValueData as String: data,
                    kSecAttrLabel as String: label,
                    kSecAttrComment as String: comment,
                ]
                let updateStatus = SecItemUpdate(query as CFDictionary, update as CFDictionary)
                guard updateStatus == errSecSuccess else {
                    throw KeychainError(status: updateStatus, operation: "更新已存在的 Generic Password")
                }
            default:
                throw KeychainError(status: status, operation: "新增 Generic Password")
            }
        }
    }

    /// 更新 Generic Password。`password` 为 nil 表示保留原密钥不变。
    func updateGenericPassword(item: KeychainItem,
                               service: String,
                               account: String,
                               password: String?,
                               label: String,
                               comment: String) async throws {
        try await run {
            var query: [String: Any] = [kSecClass as String: kSecClassGenericPassword]
            if let reference = item.persistentRef {
                query[kSecValuePersistentRef as String] = reference
            } else {
                query[kSecAttrService as String] = item.service
                query[kSecAttrAccount as String] = item.account
            }

            var update: [String: Any] = [
                kSecAttrService as String: service,
                kSecAttrAccount as String: account,
                kSecAttrLabel as String: label,
                kSecAttrComment as String: comment,
            ]
            if let password, !password.isEmpty {
                update[kSecValueData as String] = Data(password.utf8)
            }

            let status = SecItemUpdate(query as CFDictionary, update as CFDictionary)
            guard status == errSecSuccess else {
                throw KeychainError(status: status, operation: "编辑 Generic Password")
            }
        }
    }

    /// 删除条目（按 persistent ref + class）。
    func delete(_ item: KeychainItem) async throws {
        try await run {
            var query: [String: Any] = [kSecClass as String: item.type.keychainClass.secClass]
            if let reference = item.persistentRef {
                query[kSecValuePersistentRef as String] = reference
            } else if item.type == .genericPassword || item.type == .internetPassword {
                query[kSecAttrService as String] = item.service
                query[kSecAttrAccount as String] = item.account
            } else {
                throw KeychainError(status: errSecItemNotFound, operation: "删除条目")
            }
            let status = SecItemDelete(query as CFDictionary)
            guard status == errSecSuccess || status == errSecItemNotFound else {
                throw KeychainError(status: status, operation: "删除条目")
            }
        }
    }

    // MARK: Demo seeding (DEBUG only)

    #if DEBUG
    /// 仅用于模拟器截图：向本 App 自己的访问组写入 4 条 Generic Password 样例。
    /// 不指定 kSecAttrAccessGroup，即落到 App 默认组；重复写入按 duplicate 忽略。
    func seedDemoItems() async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            queue.async {
                struct DemoSeed {
                    let service: String
                    let account: String
                    let label: String
                    let secret: String
                    let comment: String
                }
                let seeds = [
                    DemoSeed(service: "com.xiaoliang.keychaintools.demo.wechat",
                             account: "wxid_demo_0001",
                             label: "微信 Demo 登录",
                             secret: "demo-wechat-token",
                             comment: "seedKeychainDemo 样例"),
                    DemoSeed(service: "com.xiaoliang.keychaintools.demo.taobao",
                             account: "tb_demo_8842",
                             label: "淘宝 Demo 凭证",
                             secret: "demo-taobao-token",
                             comment: "seedKeychainDemo 样例"),
                    DemoSeed(service: "com.xiaoliang.keychaintools.demo.github",
                             account: "dev@example.com",
                             label: "GitHub Demo Token",
                             secret: "demo-github-token",
                             comment: "seedKeychainDemo 样例"),
                    DemoSeed(service: "com.xiaoliang.keychaintools.demo.session",
                             account: "session_key",
                             label: "本 App 会话密钥",
                             secret: "demo-session-secret",
                             comment: "seedKeychainDemo 样例")
                ]
                for seed in seeds {
                    let query: [String: Any] = [
                        kSecClass as String: kSecClassGenericPassword,
                        kSecAttrService as String: seed.service,
                        kSecAttrAccount as String: seed.account,
                        kSecValueData as String: Data(seed.secret.utf8),
                        kSecAttrLabel as String: seed.label,
                        kSecAttrComment as String: seed.comment,
                        kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
                    ]
                    let status = SecItemAdd(query as CFDictionary, nil)
                    if status != errSecSuccess && status != errSecDuplicateItem {
                        let error = KeychainError(status: status, operation: "写入样例 \(seed.label)")
                        print("[KeychainService] \(error.localizedDescription)")
                    }
                }
                continuation.resume()
            }
        }
    }
    #endif
}
