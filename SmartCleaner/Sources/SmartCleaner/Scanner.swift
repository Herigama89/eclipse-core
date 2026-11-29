import Foundation
import SwiftUI
import UniformTypeIdentifiers
import CoreServices

// MARK: - Formatting

func bytes(_ n: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: n, countStyle: .file)
}

final class CancelToken {
    var isCancelled = false
}

// MARK: - File kinds

enum FileKind: String, CaseIterable, Identifiable {
    case video = "Videos"
    case audio = "Music & Audio"
    case images = "Photos & Images"
    case documents = "Documents"
    case archives = "Archives & Installers"
    case apps = "Apps"
    case developer = "Developer"
    case caches = "Caches & Logs"
    case other = "Other"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .video: return Color(red: 1.0, green: 0.27, blue: 0.55)
        case .audio: return Color(red: 0.75, green: 0.38, blue: 1.0)
        case .images: return Color(red: 1.0, green: 0.62, blue: 0.22)
        case .documents: return Color(red: 0.25, green: 0.85, blue: 1.0)
        case .archives: return Color(red: 1.0, green: 0.86, blue: 0.28)
        case .apps: return Color(red: 0.36, green: 0.55, blue: 1.0)
        case .developer: return Color(red: 0.3, green: 1.0, blue: 0.55)
        case .caches: return Color(red: 1.0, green: 0.38, blue: 0.32)
        case .other: return Color(white: 0.55)
        }
    }

    var symbol: String {
        switch self {
        case .video: return "film"
        case .audio: return "music.note"
        case .images: return "photo"
        case .documents: return "doc.text"
        case .archives: return "archivebox"
        case .apps: return "square.grid.2x2"
        case .developer: return "hammer"
        case .caches: return "clock.arrow.circlepath"
        case .other: return "questionmark.folder"
        }
    }

    static let archiveExts: Set<String> = ["dmg", "pkg", "mpkg", "iso", "zip", "rar", "7z", "tar", "gz", "tgz", "bz2", "xz", "xip"]

    static func classify(path: String, ext: String, cache: inout [String: FileKind]) -> FileKind {
        if path.contains(".app/") { return .apps }
        if path.contains("/Library/Caches/") || path.contains("/Library/Logs/") || path.contains("/DerivedData/") { return .caches }
        if path.contains("/node_modules/") || path.contains("/.git/") || path.contains("/Library/Developer/") { return .developer }
        let e = ext.lowercased()
        if e.isEmpty { return .other }
        if let k = cache[e] { return k }
        var kind = FileKind.other
        if archiveExts.contains(e) {
            kind = .archives
        } else if let t = UTType(filenameExtension: e) {
            if t.conforms(to: .movie) || t.conforms(to: .video) { kind = .video }
            else if t.conforms(to: .audio) { kind = .audio }
            else if t.conforms(to: .image) { kind = .images }
            else if t.conforms(to: .sourceCode) || t.conforms(to: .script) { kind = .developer }
            else if t.conforms(to: .archive) || t.conforms(to: .diskImage) { kind = .archives }
            else if t.conforms(to: .pdf) || t.conforms(to: .presentation) || t.conforms(to: .spreadsheet)
                        || t.conforms(to: .text) || t.conforms(to: .rtf) || t.conforms(to: .compositeContent) { kind = .documents }
        }
        cache[e] = kind
        return kind
    }
}

// MARK: - Models

struct FileItem: Identifiable, Hashable {
    var id: String { path }
    let path: String
    let size: Int64
    let kind: FileKind
    let modified: Date?
    var url: URL { URL(fileURLWithPath: path) }
    var name: String { (path as NSString).lastPathComponent }
    var folder: String { (path as NSString).deletingLastPathComponent }
}

struct FolderRow: Identifiable {
    let id: String
    let size: Int64
    var name: String { (id as NSString).lastPathComponent }
}

struct StorageResult {
    var root: String
    var totalBytes: Int64 = 0
    var fileCount = 0
    var kindBytes: [FileKind: Int64] = [:]
    var kindCounts: [FileKind: Int] = [:]
    var dirSizes: [String: Int64] = [:]
    var directBytes: [String: Int64] = [:]
    var children: [String: [String]] = [:]
    var bigFiles: [FileItem] = []
    var date = Date()

    func folders(in path: String) -> [FolderRow] {
        (children[path] ?? []).map { FolderRow(id: $0, size: dirSizes[$0] ?? 0) }.sorted { $0.size > $1.size }
    }
}

struct JunkItem: Identifiable {
    var id: String { path }
    let path: String
    let size: Int64
    var selected: Bool
    var name: String { (path as NSString).lastPathComponent }
}

struct JunkCategory: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    var items: [JunkItem]
    var permanent: Bool = false
    var note: String? = nil
    var total: Int64 { items.reduce(0) { $0 + $1.size } }
    var selectedTotal: Int64 { items.filter { $0.selected }.reduce(0) { $0 + $1.size } }
}

struct AppItem: Identifiable {
    var id: String { path }
    let path: String
    let name: String
    let bundleID: String?
    let version: String?
    let size: Int64
    let lastUsed: Date?
    let leftovers: [String]
    let leftoverSize: Int64
    var isApple: Bool { bundleID?.hasPrefix("com.apple.") ?? false }
}

struct VolumeInfo {
    let name: String
    let total: Int64
    let available: Int64
    var used: Int64 { max(total - available, 0) }
}

// MARK: - Scanner

enum Scanner {
    static let fm = FileManager.default
    static var home: URL { fm.homeDirectoryForCurrentUser }
    static let sizeKeys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileSizeKey, .contentModificationDateKey]

    static func volumeInfo() -> VolumeInfo? {
        let url = URL(fileURLWithPath: "/")
        guard let v = try? url.resourceValues(forKeys: [.volumeNameKey, .volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey, .volumeAvailableCapacityKey]) else { return nil }
        let total = Int64(v.volumeTotalCapacity ?? 0)
        let avail = v.volumeAvailableCapacityForImportantUsage ?? Int64(v.volumeAvailableCapacity ?? 0)
        return VolumeInfo(name: v.volumeName ?? "Macintosh HD", total: total, available: avail)
    }

    /// Recursive allocated size of a file or folder.
    static func size(of url: URL, cancel: CancelToken? = nil) -> Int64 {
        if let v = try? url.resourceValues(forKeys: Set(sizeKeys)), v.isRegularFile == true {
            return Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
        }
        var total: Int64 = 0
        guard let en = fm.enumerator(at: url, includingPropertiesForKeys: sizeKeys, options: [], errorHandler: { _, _ in true }) else { return 0 }
        for case let f as URL in en {
            if cancel?.isCancelled == true { break }
            guard let v = try? f.resourceValues(forKeys: Set(sizeKeys)), v.isRegularFile == true else { continue }
            total += Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
        }
        return total
    }

    // MARK: Storage

    static func scanStorage(root: URL, includeHidden: Bool, cancel: CancelToken, progress: @escaping (Int, Int64) -> Void) -> StorageResult {
        var rootPath = root.standardizedFileURL.path
        if rootPath.count > 1 && rootPath.hasSuffix("/") { rootPath.removeLast() }
        var r = StorageResult(root: rootPath)
        r.dirSizes[rootPath] = 0
        var opts: FileManager.DirectoryEnumerationOptions = []
        if !includeHidden { opts.insert(.skipsHiddenFiles) }
        guard let en = fm.enumerator(at: root, includingPropertiesForKeys: sizeKeys, options: opts, errorHandler: { _, _ in true }) else { return r }
        var extCache: [String: FileKind] = [:]
        let keySet = Set(sizeKeys)
        let minBig: Int64 = 10 * 1_000_000

        for case let url as URL in en {
            if cancel.isCancelled { break }
            let path = url.path
            if rootPath == "/" {
                if path.hasPrefix("/System/Volumes") || path.hasPrefix("/Volumes") || path == "/dev" || path.hasPrefix("/private/var/vm") || path == "/cores" {
                    en.skipDescendants()
                    continue
                }
            }
            guard let v = try? url.resourceValues(forKeys: keySet), v.isRegularFile == true else { continue }
            let size = Int64(v.totalFileAllocatedSize ?? v.fileSize ?? 0)
            let kind = FileKind.classify(path: path, ext: url.pathExtension, cache: &extCache)

            r.totalBytes += size
            r.fileCount += 1
            r.kindBytes[kind, default: 0] += size
            r.kindCounts[kind, default: 0] += 1
            if size >= minBig {
                r.bigFiles.append(FileItem(path: path, size: size, kind: kind, modified: v.contentModificationDate))
            }

            // add size to every ancestor folder up to the root
            var d = (path as NSString).deletingLastPathComponent
            var first = true
            while d.count >= rootPath.count {
                if let cur = r.dirSizes[d] {
                    r.dirSizes[d] = cur + size
                } else {
                    r.dirSizes[d] = size
                    if d != rootPath {
                        r.children[(d as NSString).deletingLastPathComponent, default: []].append(d)
                    }
                }
                if first { r.directBytes[d, default: 0] += size; first = false }
                if d == rootPath { break }
                let p = (d as NSString).deletingLastPathComponent
                if p == d { break }
                d = p
            }

            if r.fileCount % 4000 == 0 { progress(r.fileCount, r.totalBytes) }
        }
        r.bigFiles.sort { $0.size > $1.size }
        r.date = Date()
        progress(r.fileCount, r.totalBytes)
        return r
    }

    // MARK: Junk

    private static func items(in dir: URL, selected: Bool, filter: ((URL) -> Bool)? = nil, exclude: Set<String> = [], cancel: CancelToken) throws -> [JunkItem] {
        let kids = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: sizeKeys, options: [])
        var out: [JunkItem] = []
        for k in kids {
            if cancel.isCancelled { break }
            if exclude.contains(k.lastPathComponent) || k.lastPathComponent == ".DS_Store" { continue }
            if let f = filter, !f(k) { continue }
            let s = size(of: k, cancel: cancel)
            if s > 0 { out.append(JunkItem(path: k.path, size: s, selected: selected)) }
        }
        return out.sorted { $0.size > $1.size }
    }

    static func scanJunk(cancel: CancelToken) -> [JunkCategory] {
        let lib = home.appendingPathComponent("Library")
        var cats: [JunkCategory] = []

        let caches = (try? items(in: lib.appendingPathComponent("Caches"), selected: true,
                                 exclude: ["com.herigama.smartcleaner"], cancel: cancel)) ?? []
        cats.append(JunkCategory(id: "caches", title: "User Cache Files",
                                 detail: "Temporary data apps rebuild automatically (~/Library/Caches).",
                                 symbol: "clock.arrow.circlepath", items: caches))

        let logs = (try? items(in: lib.appendingPathComponent("Logs"), selected: true, cancel: cancel)) ?? []
        cats.append(JunkCategory(id: "logs", title: "User Log Files",
                                 detail: "Diagnostic logs written by apps (~/Library/Logs).",
                                 symbol: "doc.plaintext", items: logs))

        var dev: [JunkItem] = []
        let devDirs = [lib.appendingPathComponent("Developer/Xcode/DerivedData"),
                       lib.appendingPathComponent("Developer/CoreSimulator/Caches"),
                       lib.appendingPathComponent("Developer/Xcode/iOS DeviceSupport")]
        for d in devDirs where fm.fileExists(atPath: d.path) {
            dev += (try? items(in: d, selected: true, cancel: cancel)) ?? []
        }
        if !dev.isEmpty {
            cats.append(JunkCategory(id: "dev", title: "Xcode Junk",
                                     detail: "DerivedData, simulator caches and old device support files.",
                                     symbol: "hammer", items: dev.sorted { $0.size > $1.size }))
        }

        let installerExts: Set<String> = ["dmg", "pkg", "mpkg", "xip", "iso"]
        let installers = (try? items(in: home.appendingPathComponent("Downloads"), selected: false,
                                     filter: { installerExts.contains($0.pathExtension.lowercased()) }, cancel: cancel)) ?? []
        cats.append(JunkCategory(id: "installers", title: "Old Installers",
                                 detail: "Disk images and installer packages in Downloads.",
                                 symbol: "shippingbox", items: installers))

        var trash = JunkCategory(id: "trash", title: "Trash",
                                 detail: "Items already in the Trash. Removing them is permanent.",
                                 symbol: "trash", items: [], permanent: true)
        do {
            trash.items = try items(in: home.appendingPathComponent(".Trash"), selected: false, cancel: cancel)
        } catch {
            trash.note = "Give Smart Cleaner Full Disk Access (Settings tab) to scan the Trash."
        }
        cats.append(trash)
        return cats
    }

    static func clean(_ items: [JunkItem], permanent: Bool) -> (Int64, Int) {
        var freed: Int64 = 0
        var failed = 0
        for it in items {
            do {
                if permanent {
                    try fm.removeItem(atPath: it.path)
                } else {
                    try fm.trashItem(at: URL(fileURLWithPath: it.path), resultingItemURL: nil)
                }
                freed += it.size
            } catch {
                failed += 1
            }
        }
        return (freed, failed)
    }

    static func trash(paths: [String]) -> (Int, Int) {
        var ok = 0, failed = 0
        for p in paths {
            do { try fm.trashItem(at: URL(fileURLWithPath: p), resultingItemURL: nil); ok += 1 } catch { failed += 1 }
        }
        return (ok, failed)
    }

    // MARK: Apps

    static func lastUsed(_ url: URL) -> Date? {
        guard let md = MDItemCreateWithURL(kCFAllocatorDefault, url as CFURL) else { return nil }
        return MDItemCopyAttribute(md, kMDItemLastUsedDate) as? Date
    }

    static func scanApps(cancel: CancelToken) -> [AppItem] {
        let dirs = [URL(fileURLWithPath: "/Applications"), home.appendingPathComponent("Applications")]
        let lib = home.appendingPathComponent("Library")
        var out: [AppItem] = []
        for dir in dirs {
            guard let kids = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { continue }
            for app in kids where app.pathExtension == "app" {
                if cancel.isCancelled { return out }
                let bundle = Bundle(url: app)
                let bid = bundle?.bundleIdentifier
                let version = bundle?.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                let name = (fm.displayName(atPath: app.path) as NSString).deletingPathExtension
                var leftovers: [String] = []
                if let bid = bid {
                    let candidates = [
                        lib.appendingPathComponent("Application Support/\(bid)"),
                        lib.appendingPathComponent("Application Support/\(name)"),
                        lib.appendingPathComponent("Caches/\(bid)"),
                        lib.appendingPathComponent("Preferences/\(bid).plist"),
                        lib.appendingPathComponent("Saved Application State/\(bid).savedState"),
                        lib.appendingPathComponent("Containers/\(bid)"),
                        lib.appendingPathComponent("HTTPStorages/\(bid)"),
                        lib.appendingPathComponent("WebKit/\(bid)"),
                        lib.appendingPathComponent("Logs/\(name)"),
                    ]
                    for c in candidates where fm.fileExists(atPath: c.path) && !leftovers.contains(c.path) {
                        leftovers.append(c.path)
                    }
                }
                let leftoverSize = leftovers.reduce(Int64(0)) { $0 + size(of: URL(fileURLWithPath: $1), cancel: cancel) }
                out.append(AppItem(path: app.path, name: name, bundleID: bid, version: version,
                                   size: size(of: app, cancel: cancel), lastUsed: lastUsed(app),
                                   leftovers: leftovers, leftoverSize: leftoverSize))
            }
        }
        return out.sorted { $0.size > $1.size }
    }

    // MARK: Memory

    static func memory() -> (used: UInt64, total: UInt64, compressed: UInt64) {
        let total = ProcessInfo.processInfo.physicalMemory
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { ptr -> kern_return_t in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(mach_host_self(), HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, total, 0) }
        let page = UInt64(vm_kernel_page_size)
        let used = (UInt64(stats.active_count) + UInt64(stats.wire_count) + UInt64(stats.compressor_page_count)) * page
        return (min(used, total), total, UInt64(stats.compressor_page_count) * page)
    }
}
