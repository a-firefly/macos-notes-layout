//
//  notesApp.swift
//  notes
//
//  Created by dev on 2026/12/26.
//

import SwiftUI

@main
struct notesApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .defaultSize(width: 1200, height: 780)
        .windowResizability(.contentMinSize)
        .windowToolbarStyle(.unifiedCompact)
    }
}
