//
//  GlassKingApp.swift
//  玻璃大王 —— iOS 26 原生液态玻璃合集入口
//

import SwiftUI

@main
struct GlassKingApp: App {
    @StateObject private var state = AppState()
    @StateObject private var updater = UpdateChecker()

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(state)
                .environmentObject(updater)
        }
    }
}
