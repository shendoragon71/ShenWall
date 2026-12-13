import Foundation

struct TendiesArchiveReport: Sendable {
    let entryCount: Int
    let uncompressedBytes: Int64
    let containsWallpaperDescriptors: Bool
}

struct ImportedTendiesArchive: Sendable {
    let url: URL
    let report: TendiesArchiveReport
}

enum TendiesArchiveError: LocalizedError {
    case unsupportedType
    case tooLarge
    case malformed(String)
    case encrypted
    case unsupportedCompression
    case unsafePath(String)
    case missingDescriptors

    var errorDescription: String? {
        switch self {
        case .unsupportedType:
            return String(localized: "error_unsupported_type")
        case .tooLarge:
            return String(localized: "error_archive_too_large")
        case .malformed(let detail):
            return String(format: String(localized: "error_archive_invalid_format"), detail)
        case .encrypted:
            return String(localized: "error_archive_encrypted")
        case .unsupportedCompression:
            return String(localized: "error_archive_compression")
        case .unsafePath(let path):
            return String(format: String(localized: "error_archive_unsafe_path"), path)
        case .missingDescriptors:
            return String(localized: "error_archive_no_descriptors")
        }
    }
}

enum TendiesArchiveImporter {
    private static let maxArchiveBytes = 256 * 1024 * 1024
    private static let maxExpandedBytes: Int64 = 512 * 1024 * 1024
    private static let maxEntries = 10_000

    private struct Entry {
        let name: String
        let nameBytes: Data
        let flags: UInt16
        let method: UInt16
        let compressedSize: Int
        let expandedSize: Int
        let localOffset: Int
    }

    static func importArchive(from source: URL) throws -> ImportedTendiesArchive {
        guard ["tendies", "zip"].contains(source.pathExtension.lowercased()) else {
            throw TendiesArchiveError.unsupportedType
        }

        let hasScope = source.startAccessingSecurityScopedResource()
        defer { if hasScope { source.stopAccessingSecurityScopedResource() } }

        let manager = FileManager.default
        let library = manager.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("ImportedWallpapers", isDirectory: true)
        try manager.createDirectory(at: library, withIntermediateDirectories: true)

        let storedName = "\(UUID().uuidString)__\(source.lastPathComponent)"
        let destination = library.appendingPathComponent(storedName)
        let staging = library.appendingPathComponent(".import-\(UUID().uuidString)")

        var coordinationError: NSError?
        var copyError: Error?
        var report: TendiesArchiveReport?

        NSFileCoordinator(filePresenter: nil).coordinate(readingItemAt: source,
                                                          options: [],
                                                          error: &coordinationError) { readableURL in
            do {
                report = try inspect(readableURL)
                try manager.copyItem(at: readableURL, to: staging)
                try manager.moveItem(at: staging, to: destination)
            } catch {
                copyError = error
            }
        }

        if let coordinationError { throw coordinationError }
        if let copyError {
            try? manager.removeItem(at: staging)
            throw copyError
        }
        guard let report else {
            try? manager.removeItem(at: staging)
            throw TendiesArchiveError.malformed("file coordination returned no data")
        }
        return ImportedTendiesArchive(url: destination, report: report)
    }

    static func inspect(_ url: URL) throws -> TendiesArchiveReport {
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        guard let fileSize = values.fileSize, fileSize > 0 else {
            throw TendiesArchiveError.malformed("empty file")
        }
        guard fileSize <= maxArchiveBytes else { throw TendiesArchiveError.tooLarge }

        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count >= 22 else { throw TendiesArchiveError.malformed("missing ZIP directory") }
        guard let eocd = findEndOfCentralDirectory(in: data) else {
            throw TendiesArchiveError.malformed("missing end-of-directory record")
        }

        let diskNumber = read16(data, eocd + 4)
        let centralDisk = read16(data, eocd + 6)
        let diskEntries = read16(data, eocd + 8)
        let totalEntries = read16(data, eocd + 10)
        let centralSize = read32(data, eocd + 12)
        let centralOffset = read32(data, eocd + 16)

        guard diskNumber == 0, centralDisk == 0, diskEntries == totalEntries else {
            throw TendiesArchiveError.malformed("multi-disk ZIP is not supported")
        }
        guard totalEntries > 0, totalEntries != UInt16.max,
              centralSize != UInt32.max, centralOffset != UInt32.max else {
            throw TendiesArchiveError.malformed("empty or ZIP64 archive is not supported")
        }
        guard Int(totalEntries) <= maxEntries else { throw TendiesArchiveError.tooLarge }

        let directoryStart = Int(centralOffset)
        let directoryLength = Int(centralSize)
        guard directoryStart <= eocd,
              directoryLength <= eocd - directoryStart else {
            throw TendiesArchiveError.malformed("central directory is out of bounds")
        }

        var cursor = directoryStart
        let directoryEnd = directoryStart + directoryLength
        var expandedBytes: Int64 = 0
        var descriptorFound = false

        for _ in 0..<Int(totalEntries) {
            guard cursor <= directoryEnd - 46,
                  read32(data, cursor) == 0x02014b50 else {
                throw TendiesArchiveError.malformed("invalid central directory entry")
            }

            let flags = read16(data, cursor + 8)
            let method = read16(data, cursor + 10)
            let compressed = read32(data, cursor + 20)
            let expanded = read32(data, cursor + 24)
            let nameLength = Int(read16(data, cursor + 28))
            let extraLength = Int(read16(data, cursor + 30))
            let commentLength = Int(read16(data, cursor + 32))
            let entryDisk = read16(data, cursor + 34)
            let localOffset = read32(data, cursor + 42)
            let recordLength = 46 + nameLength + extraLength + commentLength

            guard recordLength <= directoryEnd - cursor,
                  entryDisk == 0,
                  compressed != UInt32.max,
                  expanded != UInt32.max,
                  localOffset != UInt32.max else {
                throw TendiesArchiveError.malformed("invalid entry lengths or ZIP64 entry")
            }
            guard flags & 0x0001 == 0, flags & 0x0040 == 0 else {
                throw TendiesArchiveError.encrypted
            }
            guard method == 0 || method == 8 else { throw TendiesArchiveError.unsupportedCompression }
            if method == 0 && compressed != expanded {
                throw TendiesArchiveError.malformed("stored entry has inconsistent sizes")
            }

            let nameRange = (cursor + 46)..<(cursor + 46 + nameLength)
            let nameBytes = data.subdata(in: nameRange)
            guard let name = String(data: nameBytes, encoding: .utf8)
                    ?? String(data: nameBytes, encoding: .isoLatin1) else {
                throw TendiesArchiveError.malformed("entry name is not readable")
            }
            try validatePath(name)

            let entry = Entry(name: name,
                              nameBytes: nameBytes,
                              flags: flags,
                              method: method,
                              compressedSize: Int(compressed),
                              expandedSize: Int(expanded),
                              localOffset: Int(localOffset))
            try validateLocalHeader(entry, in: data, before: directoryStart)

            expandedBytes += Int64(entry.expandedSize)
            guard expandedBytes <= maxExpandedBytes else { throw TendiesArchiveError.tooLarge }
            let lowerName = name.lowercased()
            if lowerName.hasSuffix("providerinfo.plist")
                || (lowerName.contains("descriptor") && lowerName.contains("identifier")) {
                descriptorFound = true
            }
            cursor += recordLength
        }

        guard cursor == directoryEnd else {
            throw TendiesArchiveError.malformed("central directory size does not match entries")
        }
        guard descriptorFound else { throw TendiesArchiveError.missingDescriptors }

        return TendiesArchiveReport(entryCount: Int(totalEntries),
                                    uncompressedBytes: expandedBytes,
                                    containsWallpaperDescriptors: true)
    }

    private static func validatePath(_ path: String) throws {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        let components = normalized.split(separator: "/", omittingEmptySubsequences: false)
        let meaningful = normalized.hasSuffix("/") ? components.dropLast() : components[...]
        guard !normalized.isEmpty,
              !normalized.hasPrefix("/"),
              !normalized.hasPrefix("~"),
              !normalized.unicodeScalars.contains(where: { $0.value == 0 }),
              !meaningful.isEmpty,
              !meaningful.contains(where: { $0.isEmpty || $0 == "." || $0 == ".." }),
              !(meaningful.first?.contains(":") ?? false) else {
            throw TendiesArchiveError.unsafePath(path)
        }
    }

    private static func validateLocalHeader(_ entry: Entry, in data: Data, before directoryStart: Int) throws {
        let offset = entry.localOffset
        guard offset >= 0, offset <= directoryStart - 30,
              read32(data, offset) == 0x04034b50 else {
            throw TendiesArchiveError.malformed("invalid local header for \(entry.name)")
        }
        let localFlags = read16(data, offset + 6)
        let localMethod = read16(data, offset + 8)
        let localNameLength = Int(read16(data, offset + 26))
        let localExtraLength = Int(read16(data, offset + 28))
        let dataStart = offset + 30 + localNameLength + localExtraLength
        guard localFlags == entry.flags, localMethod == entry.method,
              localNameLength == entry.nameBytes.count,
              dataStart >= offset, dataStart <= directoryStart,
              entry.compressedSize <= directoryStart - dataStart else {
            throw TendiesArchiveError.malformed("local header does not match \(entry.name)")
        }
        let localName = data.subdata(in: (offset + 30)..<(offset + 30 + localNameLength))
        guard localName == entry.nameBytes else {
            throw TendiesArchiveError.malformed("local and central file names differ")
        }

        if entry.flags & 0x0008 == 0 {
            let localCompressed = read32(data, offset + 18)
            let localExpanded = read32(data, offset + 22)
            guard localCompressed == UInt32(entry.compressedSize),
                  localExpanded == UInt32(entry.expandedSize) else {
                throw TendiesArchiveError.malformed("local entry sizes do not match")
            }
        }
    }

    private static func findEndOfCentralDirectory(in data: Data) -> Int? {
        let minimum = max(0, data.count - 65_557)
        guard data.count >= 22 else { return nil }
        var index = data.count - 22
        while index >= minimum {
            if read32(data, index) == 0x06054b50 {
                let commentLength = Int(read16(data, index + 20))
                if index + 22 + commentLength == data.count { return index }
            }
            if index == minimum { break }
            index -= 1
        }
        return nil
    }

    private static func read16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func read32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
