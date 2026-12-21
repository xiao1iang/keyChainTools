//
//  EnvironmentProbe.swift
//  keyChainTools
//
//  Runtime environment detection for the "环境" (Environment) tab.
//
//  Adapted from the verified `env-probe` branch implementation. It never
//  assumes a jailbreak is present: every lookup degrades to a diagnostic value
//  instead of crashing, so it is safe to run on a plain App Store build, on
//  TrollStore, on Dopamine rootless (/var/jb), on RootHide and on the simulator.
//
//  Detection is intentionally independent from RoothideCompat internals: the
//  only things we ask of it are rh_compat_backend() plus the public jbroot()
//  helper. Everything else is read straight from the filesystem.
//

import Foundation
import Darwin

// MARK: - Known environment types

/// Every environment the app knows how to describe. The UI lists *all* of
/// them (not just the active one) and highlights the detected type.
enum EnvironmentKind: String, CaseIterable, Identifiable {
    case rootHide = "RootHide"
    case dopamineRootless = "Dopamine Rootless"
    case rootful = "Rootful"
    case trollStore = "TrollStore"
    case normalApp = "普通 App"

    var id: String { rawValue }

    /// Display order used by the "所有已知类型" section.
    static let displayOrder: [EnvironmentKind] = [
        .rootHide, .dopamineRootless, .rootful, .trollStore, .normalApp
    ]

    /// SF Symbol used by the "所有已知类型" list.
    var symbol: String {
        switch self {
        case .rootHide: return "eye.slash.fill"
        case .dopamineRootless: return "shippingbox.fill"
        case .rootful: return "externaldrive.fill"
        case .trollStore: return "tortoise.fill"
        case .normalApp: return "app.fill"
        }
    }

    /// Short human readable explanation of what this type means.
    var summary: String {
        switch self {
        case .rootHide:
            return "RootHide 越狱：随机 jbroot 目录，加载 libroothide。"
        case .dopamineRootless:
            return "Dopamine（rootless）越狱：使用 /var/jb 布局。"
        case .rootful:
            return "传统 rootful 越狱：检测到 MobileSubstrate / libsubstrate。"
        case .trollStore:
            return "TrollStore 安装：无越狱运行时，fakesigned / platform-application 应用。"
        case .normalApp:
            return "普通 App：未检测到越狱或 TrollStore 环境。"
        }
    }
}

// MARK: - Probe result

/// Immutable snapshot of the current runtime environment plus the raw evidence
/// the detection was based on. Passing this around keeps the UI simple and
/// makes each self-check independent of hidden global state.
struct EnvironmentProbe {
    // Raw evidence -----------------------------------------------------------
    let backend: String
    let bundlePath: String
    let jbrootPath: String?
    let libroothidePath: String
    let libroothideExists: Bool
    let entitlementsSummary: String
    let jbrootScanDirs: [String]
    let varJbExists: Bool
    let trollStoreAppPath: String?
    let mobileSubstratePresent: Bool
    let jbrootAppDirsPresent: Bool
    let lacksProvisioningProfile: Bool
    let iosVersion: String
    let appVersion: String
    let appBuild: String

    // Derived ----------------------------------------------------------------
    let activeKind: EnvironmentKind

    var trollStoreAppPresent: Bool { trollStoreAppPath != nil }

    // MARK: Detection

    /// Build a snapshot by inspecting the running process and filesystem.
    static func current() -> EnvironmentProbe {
        let fm = FileManager.default

        // 1. Ask the RootHide compatibility layer which backend it selected.
        //    rh_compat_backend() returns a C string (UnsafePointer<CChar>!, a
        //    static buffer that is never NULL); guard anyway and convert with
        //    String(cString:) so we never operate on a raw pointer.
        let backendPtr = rh_compat_backend()
        let backend = backendPtr != nil ? String(cString: backendPtr!) : "unknown"

        // 2. Bundle path of the running app.
        let bundlePath = Bundle.main.bundlePath

        // 3. jbroot path (only meaningful for the RootHide backends).
        var jbrootPath: String?
        if backend == "roothide" || backend == "roothide-path" {
            // The public jbroot("/") returns the discovered jbroot root. The
            // header provides an Objective-C NSString overload, so Swift picks
            // the String-returning function here (no C pointer involved).
            let raw: String = jbroot("/")
            var trimmed = raw
            if trimmed.count > 1 && trimmed.hasSuffix("/") {
                trimmed = String(trimmed.dropLast())
            }
            if !trimmed.isEmpty && trimmed != "/" {
                jbrootPath = trimmed
            }
        }

        // 4. Resolve the libroothide.dylib path via the same public helper and
        //    check existence. On non-RootHide backends jbroot() is the identity
        //    transform, so this stays honest ("not present").
        let libPath: String = jbroot("/usr/lib/libroothide.dylib")
        let libExists = fm.fileExists(atPath: libPath)

        // 5. Scan for .jbroot-<16hex> application directories (diagnostic only).
        let scanDirs = scanJbrootDirs(in: "/var/containers/Bundle/Application")

        // 6. /var/jb existence (Dopamine rootless layout).
        var isVarJbDir: ObjCBool = false
        let varJbExists = fm.fileExists(atPath: "/var/jb", isDirectory: &isVarJbDir) && isVarJbDir.boolValue

        // 7. TrollStore app detection across the known locations.
        let trollStoreAppPath = findTrollStoreApp()

        // 8. Rootful substrate presence (only used when not rootless/roothide).
        let mobileSubstratePresent =
            fm.fileExists(atPath: "/Library/MobileSubstrate/MobileSubstrate.dylib") ||
            fm.fileExists(atPath: "/usr/lib/libsubstrate.dylib")

        // 9. A TrollStore / re-signed app is shipped without an Apple
        //    provisioning profile, so the bundle has no embedded.mobileprovision.
        let lacksProvision = lacksProvisioningProfile()

        // 10. Version info.
        let iosVersion = Self.systemVersion()
        let info = Bundle.main.infoDictionary
        let appVersion = (info?["CFBundleShortVersionString"] as? String) ?? "?"
        let appBuild = (info?["CFBundleVersion"] as? String) ?? "?"

        // 11. The entitlements summary is read from the running process where
        //     possible (device builds); the simulator has no signed entitlements.
        let entitlementsSummary = Self.entitlementSummary()

        // 12. Classify, honouring the documented priority:
        //     RootHide > Dopamine rootless > Rootful > (TrollStore, only with no
        //     jailbreak runtime) > plain App.
        let activeKind: EnvironmentKind
        if backend == "roothide" || backend == "roothide-path" {
            activeKind = .rootHide
        } else if backend == "dopamine-rootless" || varJbExists {
            activeKind = .dopamineRootless
        } else if mobileSubstratePresent {
            // Rootful is still a jailbreak, so it wins over TrollStore.
            activeKind = .rootful
        } else if trollStoreAppPath != nil || lacksProvision {
            // No jailbreak runtime, but a TrollStore app is present or the
            // bundle looks fakesigned -> treat as TrollStore.
            activeKind = .trollStore
        } else {
            activeKind = .normalApp
        }

        return EnvironmentProbe(
            backend: backend,
            bundlePath: bundlePath,
            jbrootPath: jbrootPath,
            libroothidePath: libPath,
            libroothideExists: libExists,
            entitlementsSummary: entitlementsSummary,
            jbrootScanDirs: scanDirs,
            varJbExists: varJbExists,
            trollStoreAppPath: trollStoreAppPath,
            mobileSubstratePresent: mobileSubstratePresent,
            jbrootAppDirsPresent: !scanDirs.isEmpty,
            lacksProvisioningProfile: lacksProvision,
            iosVersion: iosVersion,
            appVersion: appVersion,
            appBuild: appBuild,
            activeKind: activeKind
        )
    }

    // MARK: Filesystem helpers

    /// True when `name` looks like a RootHide `.jbroot-<16 hex>` directory.
    static func isJbrootName(_ name: String) -> Bool {
        guard name.count == 24, name.hasPrefix(".jbroot-") else { return false }
        return name.dropFirst(8).allSatisfy { $0.isHexDigit }
    }

    /// Collect `.jbroot-<16hex>` directories up to depth 2 under `base`.
    static func scanJbrootDirs(in base: String) -> [String] {
        let fm = FileManager.default
        var out: [String] = []
        guard let children = try? fm.contentsOfDirectory(atPath: base) else { return out }
        for child in children {
            let childPath = (base as NSString).appendingPathComponent(child)
            if isJbrootName(child) {
                out.append(childPath)
                continue
            }
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: childPath, isDirectory: &isDir), isDir.boolValue,
               let grandchildren = try? fm.contentsOfDirectory(atPath: childPath) {
                for gc in grandchildren where isJbrootName(gc) {
                    out.append((childPath as NSString).appendingPathComponent(gc))
                }
            }
        }
        return out
    }

    /// Locate a TrollStore.app anywhere in the known install locations.
    static func findTrollStoreApp() -> String? {
        let fm = FileManager.default

        // Direct locations first.
        let direct = [
            "/Applications/TrollStore.app",
            "/var/jb/Applications/TrollStore.app",
            "/private/var/jb/Applications/TrollStore.app"
        ]
        for path in direct where fm.fileExists(atPath: path) {
            return path
        }

        // Then scan the per-app container directory.
        let base = "/var/containers/Bundle/Application"
        if let children = try? fm.contentsOfDirectory(atPath: base) {
            for child in children {
                let candidate = (base as NSString)
                    .appendingPathComponent(child)
                    .appending("/TrollStore.app")
                if fm.fileExists(atPath: candidate) {
                    return candidate
                }
            }
        }
        return nil
    }

    /// A normal App Store / development build embeds a provisioning profile;
    /// TrollStore and re-signed builds do not. The simulator never has one, so
    /// we never treat it as fakesigned there.
    static func lacksProvisioningProfile() -> Bool {
        #if targetEnvironment(simulator)
        return false
        #else
        let provision = (Bundle.main.bundlePath as NSString)
            .appendingPathComponent("embedded.mobileprovision")
        return !FileManager.default.fileExists(atPath: provision)
        #endif
    }

    /// "26.5" / "15.4" style version string without the noisy extra suffix.
    static func systemVersion() -> String {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        return "\(v.majorVersion).\(v.minorVersion).\(v.patchVersion)"
    }

    // MARK: Entitlements

    /// Best-effort summary of the code-signing entitlements bound to the running
    /// process. The simulator build has none (CODE_SIGNING_ALLOWED=NO), which is
    /// reported honestly rather than faked. On device we read the real
    /// entitlement keys through SecTask* (looked up dynamically so the app never
    /// links a private symbol directly and degrades silently if unavailable).
    static func entitlementSummary() -> String {
        #if targetEnvironment(simulator)
        return "模拟器构建：无代码签名 entitlements（CODE_SIGNING_ALLOWED=NO）"
        #else
        if let entitlements = runtimeEntitlements(), !entitlements.isEmpty {
            return entitlements.keys.sorted().joined(separator: ", ")
        }
        let provision = (Bundle.main.bundlePath as NSString)
            .appendingPathComponent("embedded.mobileprovision")
        if FileManager.default.fileExists(atPath: provision) {
            return "无法在运行时枚举签名 entitlements（见 embedded.mobileprovision）"
        }
        return "无嵌入描述文件（TrollStore / ad-hoc / 未签名构建）"
        #endif
    }

    #if !targetEnvironment(simulator)
    /// Dynamically resolve SecTaskCreateFromSelf + SecTaskCopyEntitlements from
    /// the Security framework. Both are present on iOS but not part of the
    /// public SDK, so we never hard-link them: dlsym keeps the build clean and
    /// returns nil (→ fallback text) on any platform that lacks them.
    private static func runtimeEntitlements() -> [String: Any]? {
        typealias CreateFromSelfFn = @convention(c) (CFAllocator?) -> UnsafeMutableRawPointer?
        typealias CopyEntitlementsFn = @convention(c) (UnsafeMutableRawPointer?) -> Unmanaged<CFDictionary>?

        let securityPath = "/System/Library/Frameworks/Security.framework/Security"
        guard let handle = dlopen(securityPath, RTLD_LAZY) else { return nil }
        defer { dlclose(handle) }

        guard let createSym = dlsym(handle, "SecTaskCreateFromSelf"),
              let copySym = dlsym(handle, "SecTaskCopyEntitlements") else {
            return nil
        }
        let create = unsafeBitCast(createSym, to: CreateFromSelfFn.self)
        let copy = unsafeBitCast(copySym, to: CopyEntitlementsFn.self)

        guard let task = create(nil) else { return nil }
        guard let dict = copy(task)?.takeRetainedValue() else { return nil }
        return dict as? [String: Any]
    }
    #endif
}
