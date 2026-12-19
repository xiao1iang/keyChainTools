//
//  keyChainToolsApp.swift
//  keyChainTools
//
//  Created by xiaoliang on 2026/12/20.
//

import SwiftUI
import SwiftData

@main
struct keyChainToolsApp: App {
    init() {
        // Initialize the RootHide compatibility layer early so the selected
        // backend is logged and jbroot discovery happens at launch.
        _ = rh_compat_backend()
    }

    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Item.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            return try ModelContainer(for: schema, configurations: [modelConfiguration])
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(sharedModelContainer)
    }
}
