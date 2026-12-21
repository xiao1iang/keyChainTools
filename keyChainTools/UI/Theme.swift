//
//  Theme.swift
//  keyChainTools
//
//  Design tokens for the three-tab UI prototype. Operate-mode, restrained
//  palette: neutral system surfaces + one "verification teal" tint.
//  All colors are semantic / asset-backed so Dark Mode adapts automatically.
//

import SwiftUI
import UIKit

enum Theme {
    /// The single interactive tint ("验真青"). Defined in Assets with light/dark
    /// variants so it stays legible on both appearances.
    static let accent = Color("AccentColor")

    // Spacing scale
    enum Space {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 22
        static let xxl: CGFloat = 30
    }

    enum Radius {
        static let card: CGFloat = 16
        static let tile: CGFloat = 12
    }

    // Surfaces
    static let screenBackground = Color(uiColor: .systemGroupedBackground)
    static let cardBackground = Color(uiColor: .secondarySystemGroupedBackground)
    static let groupedBackground = Color(uiColor: .systemGroupedBackground)
    static let hairline = Color(uiColor: .separator)

    // Text
    static let textPrimary = Color(uiColor: .label)
    static let textSecondary = Color(uiColor: .secondaryLabel)
    static let textTertiary = Color(uiColor: .tertiaryLabel)
}

/// Outcome of a runtime self-check, or a capability status.
/// Always rendered as icon + text (never colour alone).
enum CheckStatus {
    case pass
    case fail
    case info
    case warn

    /// Short token shown in the badge — kept as an instrument-style token.
    var token: String {
        switch self {
        case .pass: return "PASS"
        case .fail: return "FAIL"
        case .info: return "INFO"
        case .warn: return "WARN"
        }
    }

    var symbol: String {
        switch self {
        case .pass: return "checkmark.circle.fill"
        case .fail: return "xmark.circle.fill"
        case .info: return "info.circle.fill"
        case .warn: return "exclamationmark.triangle.fill"
        }
    }

    var color: Color {
        switch self {
        case .pass: return .green
        case .fail: return .red
        case .info: return .blue
        case .warn: return .orange
        }
    }
}
