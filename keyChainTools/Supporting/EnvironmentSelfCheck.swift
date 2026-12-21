//
//  EnvironmentSelfCheck.swift
//  keyChainTools
//
//  Button-driven runtime self-checks for the "环境" (Environment) tab.
//
//  Adapted from the verified `env-probe` branch implementation. Every check is
//  written defensively: a check that does not apply to the current environment
//  reports INFO and returns normally, so pressing "运行自检" on any device (or
//  the simulator) can never crash the app.
//
//  Note: the status enum is named `EnvCheckStatus` here to avoid clashing with
//  the design-system `CheckStatus` in Theme.swift (which also carries .warn and
//  a colour). The Environment screen maps one to the other for its badges.
//

import Foundation
import Security

// MARK: - Result types

enum EnvCheckStatus: String {
    case pass = "PASS"
    case fail = "FAIL"
    case info = "INFO"

    /// SF Symbol used by the UI row.
    var symbolName: String {
        switch self {
        case .pass: return "checkmark.seal.fill"
        case .fail: return "xmark.octagon.fill"
        case .info: return "info.circle.fill"
        }
    }
}

struct EnvironmentCheckResult: Identifiable {
    let id = UUID()
    let title: String
    let status: EnvCheckStatus
    let detail: String
}

// MARK: - Keychain capability snapshot

/// Real capability data backing the dashboard "Keychain 能力" card. Derived
/// from an actual Keychain write/read/delete self-check plus an attribute-only
/// enumeration of visible access groups — no mock numbers.
struct KeychainCapability {
    enum AppGroupState {
        case unknown   // not yet probed
        case ok
        case failed
    }

    var appGroup: AppGroupState = .unknown
    var appGroupDetail: String = "待验证"
    var visibleAccessGroups: [String] = []
    var accessGroupScanSucceeded: Bool = false
    var accessGroupDetail: String = "待验证"

    static let pending = KeychainCapability()
}

// MARK: - Runner

enum EnvironmentSelfCheck {

    /// Run every check against the given probe snapshot.
    static func run(probe: EnvironmentProbe) -> [EnvironmentCheckResult] {
        return [
            checkBackend(probe: probe),
            checkAppLaunch(probe: probe),
            checkVarJb(),
            checkJbrootReadable(probe: probe),
            checkJbrootLibrary(probe: probe),
            checkApplicationSupport(),
            checkKeychain(),
            checkUicache(probe: probe)
        ]
    }

    // MARK: 1. rh_compat_backend()

    private static func checkBackend(probe: EnvironmentProbe) -> EnvironmentCheckResult {
        if probe.backend.isEmpty {
            return EnvironmentCheckResult(title: "RoothideCompat backend 可调用",
                                          status: .fail,
                                          detail: "rh_compat_backend() 返回空字符串")
        }
        return EnvironmentCheckResult(title: "RoothideCompat backend 可调用",
                                      status: .pass,
                                      detail: "backend = \(probe.backend)")
    }

    // MARK: 2. App launch

    private static func checkAppLaunch(probe: EnvironmentProbe) -> EnvironmentCheckResult {
        return EnvironmentCheckResult(
            title: "App 自身可启动",
            status: .pass,
            detail: "版本 \(probe.appVersion) (\(probe.appBuild))，iOS \(probe.iosVersion)"
        )
    }

    // MARK: 3. /var/jb readable (Dopamine)

    private static func checkVarJb() -> EnvironmentCheckResult {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        let exists = fm.fileExists(atPath: "/var/jb", isDirectory: &isDir) && isDir.boolValue
        guard exists else {
            return EnvironmentCheckResult(
                title: "/var/jb 可读（Dopamine）",
                status: .info,
                detail: "不适用：/var/jb 不存在（非 Dopamine rootless）"
            )
        }
        if fm.isReadableFile(atPath: "/var/jb") {
            return EnvironmentCheckResult(title: "/var/jb 可读（Dopamine）",
                                          status: .pass,
                                          detail: "/var/jb 存在且可读")
        }
        return EnvironmentCheckResult(title: "/var/jb 可读（Dopamine）",
                                      status: .fail,
                                      detail: "/var/jb 存在但不可读（可能缺少 no-sandbox 权限）")
    }

    // MARK: 4. jbroot readable (RootHide)

    private static func checkJbrootReadable(probe: EnvironmentProbe) -> EnvironmentCheckResult {
        let title = "jbroot 可读（RootHide）"
        if probe.backend == "stub" {
            return EnvironmentCheckResult(title: title,
                                          status: .info,
                                          detail: "不适用：backend=stub（无 RootHide 运行时）")
        }
        if probe.backend == "dopamine-rootless" {
            return EnvironmentCheckResult(title: title,
                                          status: .info,
                                          detail: "不适用：Dopamine 使用 /var/jb，无 RootHide jbroot")
        }
        guard let jb = probe.jbrootPath else {
            return EnvironmentCheckResult(title: title,
                                          status: .info,
                                          detail: "未定位到 jbroot 路径（backend=\(probe.backend)）")
        }
        if FileManager.default.isReadableFile(atPath: jb) {
            return EnvironmentCheckResult(title: title, status: .pass, detail: "jbroot 可读：\(jb)")
        }
        return EnvironmentCheckResult(title: title,
                                      status: .fail,
                                      detail: "jbroot 存在但不可读：\(jb)")
    }

    // MARK: 5. jbroot("/usr/lib/libroothide.dylib") exists

    private static func checkJbrootLibrary(probe: EnvironmentProbe) -> EnvironmentCheckResult {
        let title = "jbroot(\"/usr/lib/libroothide.dylib\") 存在"
        guard probe.backend == "roothide" || probe.backend == "roothide-path" else {
            return EnvironmentCheckResult(title: title,
                                          status: .info,
                                          detail: "不适用：backend=\(probe.backend)（非 RootHide）")
        }
        // jbroot() has an Objective-C NSString overload, so Swift resolves this
        // to the String-returning function (explicit type documents that).
        let libPath: String = jbroot("/usr/lib/libroothide.dylib")
        if FileManager.default.fileExists(atPath: libPath) {
            return EnvironmentCheckResult(title: title, status: .pass, detail: "存在：\(libPath)")
        }
        return EnvironmentCheckResult(
            title: title,
            status: .fail,
            detail: "不存在：\(libPath)（backend=\(probe.backend)，RootHide 环境缺少 libroothide）"
        )
    }

    // MARK: 6. Application Support write / read / delete

    private static func checkApplicationSupport() -> EnvironmentCheckResult {
        let title = "Application Support 写入/读回/删除"
        let fm = FileManager.default
        do {
            let dir = try fm.url(for: .applicationSupportDirectory,
                                 in: .userDomainMask,
                                 appropriateFor: nil,
                                 create: true)
            let file = dir.appendingPathComponent("envprobe-\(UUID().uuidString).tmp",
                                                  isDirectory: false)
            let payload = Data("envprobe-\(UUID().uuidString)".utf8)
            try payload.write(to: file, options: .atomic)
            let readBack = try Data(contentsOf: file)
            try fm.removeItem(at: file)
            if readBack == payload {
                return EnvironmentCheckResult(title: title,
                                              status: .pass,
                                              detail: "写入/读回/删除成功：\(file.path)")
            }
            return EnvironmentCheckResult(title: title,
                                          status: .fail,
                                          detail: "读回内容与写入不一致：\(file.path)")
        } catch {
            return EnvironmentCheckResult(title: title,
                                          status: .fail,
                                          detail: "失败：\(error.localizedDescription)")
        }
    }

    // MARK: 7. Keychain write / read / delete

    private static func checkKeychain() -> EnvironmentCheckResult {
        let title = "Keychain 写入/读回/删除"
        let service = "com.xiaoliang.keychaintools.envprobe"
        let account = "runtime-selfcheck"
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        // Clear any stale item from a previous run.
        SecItemDelete(baseQuery as CFDictionary)

        let secret = "keychaintools-\(UUID().uuidString)"
        let secretData = Data(secret.utf8)

        var addQuery = baseQuery
        addQuery[kSecValueData as String] = secretData
        let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
        guard addStatus == errSecSuccess else {
            var detail = "SecItemAdd 失败：\(describe(addStatus))"
            if addStatus == errSecMissingEntitlement {
                detail += "（-34018：未签名构建或未签入 keychain-access-groups）"
            }
            return EnvironmentCheckResult(title: title, status: .fail, detail: detail)
        }

        var readQuery = baseQuery
        readQuery[kSecReturnData as String] = true
        readQuery[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        let readStatus = SecItemCopyMatching(readQuery as CFDictionary, &item)

        // Delete regardless of the read result so we leave no residue.
        let deleteStatus = SecItemDelete(baseQuery as CFDictionary)

        guard readStatus == errSecSuccess else {
            return EnvironmentCheckResult(title: title,
                                          status: .fail,
                                          detail: "SecItemCopyMatching 失败：\(describe(readStatus))")
        }
        guard let data = item as? Data, let readBack = String(data: data, encoding: .utf8) else {
            return EnvironmentCheckResult(title: title,
                                          status: .fail,
                                          detail: "读回数据格式异常")
        }
        guard readBack == secret else {
            return EnvironmentCheckResult(title: title,
                                          status: .fail,
                                          detail: "读回数据与写入不一致")
        }
        guard deleteStatus == errSecSuccess || deleteStatus == errSecItemNotFound else {
            return EnvironmentCheckResult(title: title,
                                          status: .fail,
                                          detail: "SecItemDelete 失败：\(describe(deleteStatus))")
        }
        return EnvironmentCheckResult(title: title,
                                      status: .pass,
                                      detail: "GenericPassword 写入/读回/删除成功")
    }

    // MARK: 8. uicache presence

    private static func checkUicache(probe: EnvironmentProbe) -> EnvironmentCheckResult {
        let title = "uicache 是否存在"
        var candidates = ["/var/jb/usr/bin/uicache", "/usr/bin/uicache"]
        if let jb = probe.jbrootPath {
            candidates.append(jb + "/usr/bin/uicache")
        }
        // jbroot(NSString) overload returns a Swift String here.
        let viaJbroot: String = jbroot("/usr/bin/uicache")
        if viaJbroot != "/usr/bin/uicache" && !candidates.contains(viaJbroot) {
            candidates.append(viaJbroot)
        }
        if let found = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) {
            return EnvironmentCheckResult(title: title, status: .pass, detail: "找到：\(found)")
        }
        return EnvironmentCheckResult(
            title: title,
            status: .info,
            detail: "未找到 uicache（非越狱 / TrollStore 环境常见，可忽略）"
        )
    }

    // MARK: Helpers

    private static func describe(_ status: OSStatus) -> String {
        let code = Int(status)
        if let message = SecCopyErrorMessageString(status, nil) as String? {
            return "OSStatus \(code)（\(message)）"
        }
        return "OSStatus \(code)"
    }
}

// MARK: - Capability probing (drives the dashboard "Keychain 能力" card)

extension EnvironmentSelfCheck {

    /// Public entry point: run the real Keychain write/read/delete self-check and
    /// hand the result to the capability card.
    static func keychainCheck() -> EnvironmentCheckResult {
        return checkKeychain()
    }

    /// Build the capability snapshot shown on the Environment screen. Runs the
    /// Keychain self-check (app-group read/write) plus an attribute-only scan of
    /// the access groups the process can actually see.
    static func capability() -> KeychainCapability {
        var snapshot = KeychainCapability()

        let check = checkKeychain()
        snapshot.appGroup = (check.status == .pass) ? .ok : .failed
        snapshot.appGroupDetail = check.detail

        let scan = scanVisibleAccessGroups()
        snapshot.visibleAccessGroups = scan.groups
        snapshot.accessGroupScanSucceeded = scan.succeeded
        snapshot.accessGroupDetail = scan.detail

        return snapshot
    }

    /// Enumerate visible Generic Password entries (attributes only, never
    /// kSecReturnData) and collect the distinct access groups they report.
    private static func scanVisibleAccessGroups() -> (groups: [String], succeeded: Bool, detail: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitAll
        ]

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return ([], true, "Generic Password 条目为空，未枚举到访问组")
        }
        guard status == errSecSuccess else {
            return ([], false, "枚举失败：\(describe(status))")
        }

        var groups: [String] = []
        var seen = Set<String>()
        let collect: ([String: Any]) -> Void = { dict in
            if let g = dict[kSecAttrAccessGroup as String] as? String, !seen.contains(g) {
                seen.insert(g)
                groups.append(g)
            }
        }
        if let array = result as? [[String: Any]] {
            array.forEach(collect)
        } else if let dict = result as? [String: Any] {
            collect(dict)
        }
        groups.sort()
        return (groups, true, groups.isEmpty ? "条目未携带 kSecAttrAccessGroup" : "枚举到 \(groups.count) 个访问组")
    }
}
