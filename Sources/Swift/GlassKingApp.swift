//
//  GlassKingApp.swift
//  玻璃大王 —— iOS 26 原生液态玻璃合集入口与三标签悬浮底栏
//

import SwiftUI

enum GKRootTab: Hashable {
    case apps
    case system
    case settings
}

@main
struct GlassKingApp: App {
    @StateObject private var state = AppState()
    @StateObject private var updater = UpdateChecker()

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(state)
                .environmentObject(updater)
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var state: AppState
    @EnvironmentObject private var updater: UpdateChecker
    @State private var selectedTab: GKRootTab = .apps

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("应用", systemImage: "square.grid.2x2.fill", value: GKRootTab.apps) {
                HomeView()
            }

            Tab("系统", systemImage: "sparkles.rectangle.stack.fill", value: GKRootTab.system) {
                NavigationStack {
                    SolariumLabView()
                }
            }

            Tab("设置", systemImage: "gearshape.fill", value: GKRootTab.settings) {
                NavigationStack {
                    SettingsView()
                }
            }
        }
        .onChange(of: selectedTab) { _, _ in
            GKHaptic.light()
        }
        .fullScreenCover(isPresented: $state.showWelcome) {
            WelcomeGlassView()
                .interactiveDismissDisabled()
        }
        .sheet(item: $updater.presentedRelease) { release in
            UpdateSheetView(release: release)
        }
        .task {
            await updater.checkOnLaunchIfNeeded()
        }
    }
}
