//
//  keyChainToolsTests.swift
//  keyChainToolsTests
//
//  只依赖纯逻辑（属性映射 / OSStatus 错误映射 / 过滤器），不访问真实 Keychain，
//  因此在没有钥匙串权限的 CI / 模拟器上也能稳定运行。
//

import Testing
@testable import keyChainTools
import Foundation
import Security

struct KeychainServiceTests {

    // MARK: Attribute mapping

    @Test func mapsGenericPasswordAttributes() {
        let ref = Data([0xDE, 0xAD, 0xBE, 0xEF])
        let created = Date(timeIntervalSince1970: 1_700_000_000)
        let attrs: [String: Any] = [
            kSecAttrService as String: "com.example.app",
            kSecAttrAccount as String: "user@example.com",
            kSecAttrLabel as String: "My Label",
            kSecAttrComment as String: "a note",
            kSecAttrAccessGroup as String: "ABCDE12345.com.example.app",
            kSecAttrCreationDate as String: created,
            kSecAttrModificationDate as String: created.addingTimeInterval(60),
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked,
            kSecAttrSynchronizable as String: true,
        ]

        let item = KeychainAttributeMapper.map(itemClass: .genericPassword,
                                               attributes: attrs,
                                               persistentRef: ref)

        #expect(item.type == .genericPassword)
        #expect(item.service == "com.example.app")
        #expect(item.account == "user@example.com")
        #expect(item.title == "My Label")
        #expect(item.accessGroup == "com.example.app")           // team prefix stripped
        #expect(item.accessGroupFull == "ABCDE12345.com.example.app")
        #expect(item.synchronizable == true)
        #expect(item.accessibility == "WhenUnlocked")
        #expect(item.persistentRef == ref)
        #expect(item.modifiedAt > item.createdAt)
    }

    @Test func mapsInternetPasswordUsesServerAsService() {
        let attrs: [String: Any] = [
            kSecAttrServer as String: "api.telegram.org",
            kSecAttrAccount as String: "+86 138****0000",
            kSecAttrAccessGroup as String: "ph.telegra.Telegraph",
        ]
        let item = KeychainAttributeMapper.map(itemClass: .internetPassword,
                                               attributes: attrs,
                                               persistentRef: nil)
        #expect(item.type == .internetPassword)
        #expect(item.service == "api.telegram.org")
        #expect(item.account == "+86 138****0000")
        // No label → title falls back to server.
        #expect(item.title == "api.telegram.org")
    }

    @Test func mapsCertificateMetadataWithoutCrashing() {
        let der = Data([0x30, 0x82, 0x01, 0x02, 0xFF])  // non-UTF8 DER-ish
        let attrs: [String: Any] = [
            kSecAttrLabel as String: "Apple Development",
            kSecAttrSubject as String: der,
            kSecAttrIssuer as String: "Apple Worldwide Developer Relations",
            kSecAttrAccessGroup as String: "com.apple.security",
        ]
        let item = KeychainAttributeMapper.map(itemClass: .certificate,
                                               attributes: attrs,
                                               persistentRef: Data([0x01]))
        #expect(item.type == .certificate)
        #expect(item.title == "Apple Development")
        #expect(item.issuer == "Apple Worldwide Developer Relations")
        // Non-UTF8 subject is degraded to a byte-count reminder, never decoded.
        #expect(item.subject.contains("DER"))
    }

    @Test func shortGroupStripsOnlyTenCharTeamPrefix() {
        #expect(KeychainAttributeMapper.shortGroup("ABCDE12345.com.xingin.discover") == "com.xingin.discover")
        #expect(KeychainAttributeMapper.shortGroup("com.apple.security") == "com.apple.security")
        #expect(KeychainAttributeMapper.shortGroup("") == "")
    }

    // MARK: OSStatus error mapping

    @Test func osStatusErrorKeepsCodeAndAddsSuggestion() {
        let error = KeychainError(status: errSecMissingEntitlement, operation: "列表 Generic Password")
        #expect(error.status == errSecMissingEntitlement)
        #expect(error.localizedDescription.contains("-34018"))
        #expect(error.recoverySuggestion != nil)
    }

    @Test func duplicateItemErrorIsReadable() {
        let error = KeychainError(status: errSecDuplicateItem, operation: "新增 Generic Password")
        #expect(error.localizedDescription.contains("-25299"))
    }

    // MARK: Filtering

    private func makeItem(type: KeychainItemType,
                          title: String,
                          service: String,
                          account: String,
                          group: String,
                          modified: Date) -> KeychainItem {
        KeychainItem(type: type,
                     title: title,
                     service: service,
                     account: account,
                     accessGroup: group,
                     accessGroupFull: group,
                     modifiedAt: modified,
                     createdAt: modified)
    }

    @Test func filterCombinesTypeGroupAndSearchAndSorts() {
        let now = Date()
        let items = [
            makeItem(type: .genericPassword, title: "GitHub", service: "com.github",
                     account: "dev@example.com", group: "com.a", modified: now.addingTimeInterval(-10)),
            makeItem(type: .genericPassword, title: "WeChat", service: "com.wechat",
                     account: "wxid", group: "com.a", modified: now),
            makeItem(type: .internetPassword, title: "GitHub Web", service: "github.com",
                     account: "dev@example.com", group: "com.b", modified: now.addingTimeInterval(-20)),
        ]

        // Type + search "github" → generic GitHub only (internet excluded by type).
        let typed = KeychainFilter.apply(items, type: .genericPassword, group: nil, search: "github")
        #expect(typed.count == 1)
        #expect(typed.first?.title == "GitHub")

        // Group com.a → two, sorted newest first (WeChat has later modified).
        let grouped = KeychainFilter.apply(items, type: nil, group: "com.a", search: "")
        #expect(grouped.count == 2)
        #expect(grouped.first?.title == "WeChat")

        // Empty search returns everything.
        #expect(KeychainFilter.apply(items, type: nil, group: nil, search: "").count == 3)
    }

    @Test func searchIsCaseInsensitive() {
        let item = makeItem(type: .genericPassword, title: "Telegram",
                            service: "api.telegram.org", account: "+86", group: "ph.telegra.Telegraph",
                            modified: Date())
        #expect(KeychainFilter.matches(item, "TELEGRAM"))
        #expect(KeychainFilter.matches(item, "api.tele"))
        #expect(!KeychainFilter.matches(item, "not-there"))
    }
}
