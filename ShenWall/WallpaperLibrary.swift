import Foundation
import Combine

struct WallpaperFile: Identifiable, Hashable {
    let url: URL

    var id: String { url.lastPathComponent }
    var name: String {
        let storedName = url.deletingPathExtension().lastPathComponent
        guard let separator = storedName.range(of: "__") else { return storedName }
        return String(storedName[separator.upperBound...])
    }
    var byteCount: Int64 {
        Int64((try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }
}

@MainActor
final class WallpaperLibrary: ObservableObject {
    @Published private(set) var files: [WallpaperFile] = []
    @Published private(set) var isBusy = false
    @Published var statusMessage = ""
    @Published private(set) var latestReport: TendiesArchiveReport?
    @Published private(set) var logLines: [String] = []

    private let manager = FileManager.default
    private var libraryURL: URL {
        manager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ImportedWallpapers", isDirectory: true)
    }

    init() {
        UserDefaults.standard.register(defaults: ["saveLogs": true])
        try? manager.createDirectory(at: libraryURL, withIntermediateDirectories: true)
        loadFiles()
        if UserDefaults.standard.bool(forKey: "saveLogs") {
            logLines = UserDefaults.standard.stringArray(forKey: "savedLogs") ?? []
        }
        statusMessage = String(localized: "status_ready")
        appendLog(String(localized: "log_app_started"))
    }

    func add(url: URL) {
        guard !isBusy else { return }
        isBusy = true
        latestReport = nil
        statusMessage = String(localized: "status_validating")
        appendLog(String(format: String(localized: "log_import_started"), url.lastPathComponent))

        Task {
            do {
                let imported = try await Task.detached(priority: .userInitiated) {
                    try TendiesArchiveImporter.importArchive(from: url)
                }.value
                files.insert(WallpaperFile(url: imported.url), at: 0)
                latestReport = imported.report
                statusMessage = String(localized: "import_success")
                appendLog(String(format: String(localized: "log_import_success"), imported.url.lastPathComponent))
            } catch {
                statusMessage = error.localizedDescription
                appendLog(String(format: String(localized: "log_import_error"), error.localizedDescription))
            }
            isBusy = false
        }
    }

    func remove(_ file: WallpaperFile) {
        do {
            try manager.removeItem(at: file.url)
            files.removeAll { $0.id == file.id }
            statusMessage = String(localized: "status_file_removed")
            appendLog(String(format: String(localized: "log_file_removed"), file.name))
        } catch {
            statusMessage = error.localizedDescription
            appendLog(String(format: String(localized: "log_remove_error"), error.localizedDescription))
        }
    }

    func clearLogs() {
        logLines.removeAll()
        UserDefaults.standard.removeObject(forKey: "savedLogs")
    }

    func setSaveLogs(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "saveLogs")
        if enabled {
            UserDefaults.standard.set(logLines, forKey: "savedLogs")
        } else {
            UserDefaults.standard.removeObject(forKey: "savedLogs")
        }
    }

    func appendLog(_ message: String) {
        let line = "\(Date.now.formatted(date: .omitted, time: .shortened))  \(message)"
        logLines.append(line)
        if logLines.count > 300 { logLines.removeFirst(logLines.count - 300) }
        if UserDefaults.standard.bool(forKey: "saveLogs") {
            UserDefaults.standard.set(logLines, forKey: "savedLogs")
        }
    }

    private func loadFiles() {
        let urls = (try? manager.contentsOfDirectory(
            at: libraryURL,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        files = urls
            .filter { ["tendies", "zip"].contains($0.pathExtension.lowercased()) }
            .sorted {
                let first = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let second = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return first > second
            }
            .map { WallpaperFile(url: $0) }
    }
}
