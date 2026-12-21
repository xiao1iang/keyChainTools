//
//  Components.swift
//  keyChainTools
//
//  Shared building blocks so all three tabs speak one visual language.
//

import SwiftUI
import UIKit

// MARK: - Type tile

/// Rounded icon tile used for keychain item types.
struct TypeTile: View {
    let type: KeychainItemType
    var size: CGFloat = 40

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.tile, style: .continuous)
            .fill(type.tint.opacity(0.14))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: type.symbol)
                    .font(.system(size: size * 0.44, weight: .semibold))
                    .foregroundColor(type.tint)
            )
            .accessibilityHidden(true)
    }
}

// MARK: - Pill / tag

struct TagPill: View {
    let text: String
    var tint: Color = Theme.textSecondary
    var systemImage: String? = nil
    var filled: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            if let systemImage {
                Image(systemName: systemImage).font(.system(size: 9, weight: .semibold))
            }
            Text(text).font(.caption2.weight(.medium))
        }
        .foregroundColor(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(
            Capsule().fill(filled ? tint.opacity(0.14) : Color(uiColor: .tertiarySystemFill))
        )
        .overlay(
            Capsule().stroke(filled ? tint.opacity(0.28) : Color.clear, lineWidth: 0.5)
        )
    }
}

// MARK: - Status badge

struct StatusBadge: View {
    let status: CheckStatus
    var showToken: Bool = true

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: status.symbol)
                .font(.system(size: 11, weight: .semibold))
            if showToken {
                Text(status.token)
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
            }
        }
        .foregroundColor(status.color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(status.color.opacity(0.13)))
    }
}

// MARK: - Cards

/// A grouped card that holds rows separated by hairlines.
struct Card<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) { content }
            .background(Theme.cardBackground)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.card, style: .continuous))
    }
}

/// Card with an optional section title above it (environment dashboard style).
struct CardSection<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            if let title {
                Text(title)
                    .font(.headline)
                    .foregroundColor(Theme.textPrimary)
                    .padding(.horizontal, Theme.Space.xs)
            }
            Card { content }
        }
    }
}

/// Thin separator inset from the leading edge.
struct RowDivider: View {
    var leadingInset: CGFloat = 16

    var body: some View {
        Rectangle()
            .fill(Theme.hairline.opacity(0.6))
            .frame(height: 0.5)
            .padding(.leading, leadingInset)
    }
}

// MARK: - Info row

/// Label on the left, value on the right; optional leading icon and value tint.
struct InfoRow: View {
    let title: String
    var symbol: String? = nil
    var value: String
    var valueTint: Color = Theme.textSecondary
    var valueMonospaced: Bool = false

    var body: some View {
        HStack(spacing: Theme.Space.m) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(Theme.textSecondary)
                    .frame(width: 22)
            }
            Text(title)
                .font(.subheadline)
                .foregroundColor(Theme.textPrimary)
            Spacer(minLength: Theme.Space.s)
            Text(value)
                .font(valueMonospaced ? .system(.subheadline, design: .monospaced) : .subheadline)
                .foregroundColor(valueTint)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, Theme.Space.l)
        .padding(.vertical, Theme.Space.m)
        .frame(minHeight: 44)
    }
}

// MARK: - Primary button

struct PrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundColor(.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Theme.accent.opacity(configuration.isPressed ? 0.85 : 1))
            )
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
    }
}
