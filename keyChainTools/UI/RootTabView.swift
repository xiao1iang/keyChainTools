//
//  RootTabView.swift
//  keyChainTools
//
//  The three top-level tabs: 钥匙串 / 环境 / 设置.
//

import SwiftUI

enum AppTab: Hashable {
    case keychain
    case environment
    case settings
}

struct RootTabView: View {
    @State private var selection: AppTab

    init() {
        _selection = State(initialValue: RootTabView.initialTab())
    }

    var body: some View {
        TabView(selection: $selection) {
            KeychainListView()
                .tabItem { Label("钥匙串", systemImage: "key.fill") }
                .tag(AppTab.keychain)

            EnvironmentView()
                .tabItem { Label("环境", systemImage: "shield.lefthalf.filled") }
                .tag(AppTab.environment)

            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .tint(Theme.accent)
        .environment(\.locale, Locale(identifier: "zh_CN"))
    }

    /// Debug-only helper for screenshots:
    /// `simctl launch <udid> <bundle> -uiPreviewTab keychain|environment|settings`
    /// jumps straight to a tab. Normal launches always open 钥匙串.
    private static func initialTab() -> AppTab {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uiPreviewTab"), idx + 1 < args.count else {
            return .keychain
        }
        switch args[idx + 1] {
        case "environment": return .environment
        case "settings": return .settings
        default: return .keychain
        }
    }
}

#if DEBUG
struct RootTabView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            RootTabView()
            RootTabView().preferredColorScheme(.dark)
        }
    }
}
#endif
