//
//  keyChainToolsApp.swift
//  keyChainTools
//
//  Created by xiaoliang on 2026/12/20.
//

import SwiftUI

@main
struct keyChainToolsApp: App {
    init() {
        // Initialize the RootHide compatibility layer early so the selected
        // backend is logged and jbroot discovery happens at launch.
        // (Unchanged — the compat layer is part of the shipping app, not the UI.)
        _ = rh_compat_backend()
    }

    var body: some Scene {
        WindowGroup {
            RootTabView()
        }
    }
}
