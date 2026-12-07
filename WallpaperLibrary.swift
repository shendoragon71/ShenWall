import Foundation
import UniformTypeIdentifiers

struct WallpaperFile: Identifiable, Hashable {
    let id = UUID()
    let url: URL
    var name: String { url.deletingPathExtension().lastPathComponent }
}

@MainActor
final class WallpaperLibrary: ObservableObject {
    @Published private(set) var files: [WallpaperFile] = []
    @Published var statusMessage = ""

    func add(url: URL) {
        guard url.pathExtension.lowercased() == "tendies" else {
            statusMessage = String(localized: "error_wrong_type")
            return
        }
        let granted = url.startAccessingSecurityScopedResource()
        defer { if granted { url.stopAccessingSecurityScopedResource() } }

        do {
            let destination = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent(url.lastPathComponent)
            if FileManager.default.fileExists(atPath: destination.path) {
                try FileManager.default.removeItem(at: destination)
            }
            try FileManager.default.copyItem(at: url, to: destination)
            files.removeAll { $0.url.lastPathComponent == destination.lastPathComponent }
            files.insert(WallpaperFile(url: destination), at: 0)
            statusMessage = String(localized: "import_success")
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    func remove(_ file: WallpaperFile) {
        try? FileManager.default.removeItem(at: file.url)
        files.removeAll { $0.id == file.id }
    }
}
