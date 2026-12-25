import SwiftUI

@main
struct LingDongLyricsApp: App {
    @StateObject private var coordinator = LyricsCoordinator()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(coordinator)
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    if url.scheme?.lowercased() == SpotifyAuthManager.callbackScheme {
                        Task {
                            await coordinator.authManager.handleCallbackURL(url)
                            if coordinator.authManager.isAuthenticated {
                                coordinator.syncNow(forceReloadLyrics: true)
                            }
                        }
                    }
                }
        }
    }
}
