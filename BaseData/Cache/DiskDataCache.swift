import CryptoKit
import Foundation

public protocol ClearableCache: Sendable {
    func clear() async throws
}

public actor DiskDataCache: ClearableCache {
    private struct Entry: Codable {
        let version: Int
        let keyDigest: String
        let createdAt: Date
        let expiresAt: Date?
        let payload: Data
    }

    public let directory: URL
    private let fileManager: FileManager
    private let now: @Sendable () -> Date
    private let encoder: PropertyListEncoder
    private let decoder: PropertyListDecoder

    public init(
        directory: URL,
        fileManager: FileManager = .default,
        now: @escaping @Sendable () -> Date = { Date() }
    ) throws {
        self.directory = directory
        self.fileManager = fileManager
        self.now = now
        self.encoder = PropertyListEncoder()
        self.decoder = PropertyListDecoder()
        try Self.ensureDirectory(directory, fileManager: fileManager)
    }

    public static func defaultDirectory(
        name: String = "BaseData",
        fileManager: FileManager = .default
    ) throws -> URL {
        let root = try fileManager.url(
            for: .cachesDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return root.appendingPathComponent(name, isDirectory: true)
    }

    public static func stableKey(for key: String) -> String {
        SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    public func data(forKey key: String) -> Data? {
        let digest = Self.stableKey(for: key)
        let url = entryURL(forDigest: digest)

        do {
            let encoded = try Data(contentsOf: url, options: [.mappedIfSafe])
            let entry = try decoder.decode(Entry.self, from: encoded)
            guard entry.version == 1, entry.keyDigest == digest else {
                try? fileManager.removeItem(at: url)
                return nil
            }
            if let expiry = entry.expiresAt, expiry <= now() {
                try? fileManager.removeItem(at: url)
                return nil
            }
            return entry.payload
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        } catch {
            // A partial/externally modified entry must never poison future reads.
            try? fileManager.removeItem(at: url)
            return nil
        }
    }

    public func set(_ data: Data, forKey key: String, expiry: Date? = nil) throws {
        try ensureDirectory()
        let digest = Self.stableKey(for: key)
        let entry = Entry(
            version: 1,
            keyDigest: digest,
            createdAt: now(),
            expiresAt: expiry,
            payload: data
        )
        let encoded = try encoder.encode(entry)
        try encoded.write(to: entryURL(forDigest: digest), options: [.atomic])
    }

    public func set(_ data: Data, forKey key: String, timeToLive: TimeInterval?) throws {
        let expiry = timeToLive.map { now().addingTimeInterval(max(0, $0)) }
        try set(data, forKey: key, expiry: expiry)
    }

    public func removeValue(forKey key: String) throws {
        let url = entryURL(forDigest: Self.stableKey(for: key))
        do {
            try fileManager.removeItem(at: url)
        } catch let error as CocoaError where error.code == .fileNoSuchFile {
            return
        }
    }

    public func removeExpired() throws {
        guard fileManager.fileExists(atPath: directory.path) else { return }
        let urls = try fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        for url in urls where url.pathExtension == "cache" {
            do {
                let data = try Data(contentsOf: url)
                let entry = try decoder.decode(Entry.self, from: data)
                if entry.version != 1 || (entry.expiresAt.map { $0 <= now() } ?? false) {
                    try? fileManager.removeItem(at: url)
                }
            } catch {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    public func clear() throws {
        if fileManager.fileExists(atPath: directory.path) {
            try fileManager.removeItem(at: directory)
        }
        try ensureDirectory()
    }

    private func entryURL(forDigest digest: String) -> URL {
        directory.appendingPathComponent(digest).appendingPathExtension("cache")
    }

    private func ensureDirectory() throws {
        try Self.ensureDirectory(directory, fileManager: fileManager)
    }

    private static func ensureDirectory(_ directory: URL, fileManager: FileManager) throws {
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        var mutableDirectory = directory
        try? mutableDirectory.setResourceValues(resourceValues)
    }
}
