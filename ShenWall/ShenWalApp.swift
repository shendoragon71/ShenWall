import SwiftUI

@main
struct ShenWalApp: App {
    @StateObject private var library = WallpaperLibrary()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(library)
                .preferredColorScheme(.dark)
        }
    }
}
