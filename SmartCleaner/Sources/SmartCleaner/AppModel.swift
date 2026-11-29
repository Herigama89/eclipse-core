import Foundation
import AppKit
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    @Published var junk: [JunkCategory] = []
    @Published var junkScanning = false

    @Published var storage: StorageResult?
    @Published var storageScanning = false
    @Published var storageFiles = 0
    @Published var storageBytes: Int64 = 0
    @Published var storageRoot: URL = Scanner.home

    @Published var apps: [AppItem] = []
    @Published var appsScanning = false

    @Published var volume: VolumeInfo?
    @Published var lastScan: Date?
    @Published var message: String?
    @Published var cleaning = false

    private var storageCancel = CancelToken()
    private var junkCancel = CancelToken()

    init() {
        volume = Scanner.volumeInfo()
        let t = UserDefaults.standard.double(forKey: "lastScan")
        if t > 0 { lastScan = Date(timeIntervalSince1970: t) }
        if let p = UserDefaults.standard.string(forKey: "scanRoot"), FileManager.default.fileExists(atPath: p) {
            storageRoot = URL(fileURLWithPath: p)
        }
    }

    var isSmartScanning: Bool { junkScanning || storageScanning }
    var junkTotal: Int64 { junk.reduce(0) { $0 + $1.total } }
    var junkSelectedTotal: Int64 { junk.reduce(0) { $0 + $1.selectedTotal } }

    var largeFileThreshold: Int64 {
        let mb = UserDefaults.standard.integer(forKey: "largeFileMB")
        return Int64(mb > 0 ? mb : 100) * 1_000_000
    }
    var includeHidden: Bool { UserDefaults.standard.bool(forKey: "includeHidden") }

    var largeFiles: [FileItem] {
        let t = largeFileThreshold
        return (storage?.bigFiles ?? []).filter { $0.size >= t }
    }

    // MARK: Smart Scan

    func smartScan() {
        if isSmartScanning { stopAll(); return }
        storageRoot = Scanner.home
        scanJunk()
        scanStorage()
    }

    func stopAll() {
        junkCancel.isCancelled = true
        storageCancel.isCancelled = true
    }

    func scanJunk() {
        guard !junkScanning else { return }
        junkScanning = true
        let c = CancelToken()
        junkCancel = c
        Task.detached(priority: .userInitiated) {
            let r = Scanner.scanJunk(cancel: c)
            await MainActor.run {
                self.junk = r
                self.junkScanning = false
                self.lastScan = Date()
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "lastScan")
                self.volume = Scanner.volumeInfo()
            }
        }
    }

    func scanStorage() {
        guard !storageScanning else { return }
        storageScanning = true
        storageFiles = 0
        storageBytes = 0
        let c = CancelToken()
        storageCancel = c
        let root = storageRoot
        let hidden = includeHidden
        Task.detached(priority: .userInitiated) {
            let r = Scanner.scanStorage(root: root, includeHidden: hidden, cancel: c) { n, b in
                DispatchQueue.main.async {
                    self.storageFiles = n
                    self.storageBytes = b
                }
            }
            await MainActor.run {
                self.storage = r
                self.storageScanning = false
                self.volume = Scanner.volumeInfo()
            }
        }
    }

    func stopStorage() { storageCancel.isCancelled = true }

    func chooseScanRoot() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Scan"
        panel.message = "Choose a folder or disk to analyze"
        if panel.runModal() == .OK, let url = panel.url {
            setScanRoot(url)
        }
    }

    func setScanRoot(_ url: URL) {
        storageRoot = url
        UserDefaults.standard.set(url.path, forKey: "scanRoot")
        scanStorage()
    }

    // MARK: Cleaning

    func cleanSelected() {
        let groups = junk.map { ($0.items.filter { $0.selected }, $0.permanent) }
        cleaning = true
        Task.detached(priority: .userInitiated) {
            var freed: Int64 = 0
            var failed = 0
            for (items, permanent) in groups where !items.isEmpty {
                let r = Scanner.clean(items, permanent: permanent)
                freed += r.0
                failed += r.1
            }
            let totalFreed = freed
            let totalFailed = failed
            await MainActor.run {
                self.cleaning = false
                var m = "Freed \(bytes(totalFreed))."
                if totalFailed > 0 { m += " \(totalFailed) item(s) were in use or protected and were skipped." }
                self.message = m
                self.scanJunk()
            }
        }
    }

    func trash(_ files: [FileItem]) {
        let paths = files.map { $0.path }
        let r = Scanner.trash(paths: paths)
        let gone = Set(paths)
        storage?.bigFiles.removeAll { gone.contains($0.path) }
        volume = Scanner.volumeInfo()
        var m = "Moved \(r.0) file(s) to the Trash."
        if r.1 > 0 { m += " \(r.1) couldn't be moved." }
        message = m
    }

    // MARK: Apps

    func scanApps() {
        guard !appsScanning else { return }
        appsScanning = true
        let c = CancelToken()
        Task.detached(priority: .userInitiated) {
            let r = Scanner.scanApps(cancel: c)
            await MainActor.run {
                self.apps = r
                self.appsScanning = false
            }
        }
    }

    func uninstall(_ app: AppItem, includeLeftovers: Bool) {
        var paths = [app.path]
        if includeLeftovers { paths += app.leftovers }
        let r = Scanner.trash(paths: paths)
        if FileManager.default.fileExists(atPath: app.path) {
            message = "\(app.name) couldn't be moved to the Trash. It may be running or installed by the system — quit it and try again."
        } else {
            apps.removeAll { $0.id == app.id }
            message = "\(app.name) was moved to the Trash" + (includeLeftovers && r.0 > 1 ? " with \(r.0 - 1) leftover item(s)." : ".")
        }
        volume = Scanner.volumeInfo()
    }

    // MARK: Helpers

    static func reveal(_ path: String) {
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
    }

    static func openFullDiskAccess() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }

    func badge(for s: SidebarSection) -> Bool {
        switch s {
        case .cleanup: return junkTotal > 0
        case .largeFiles: return !largeFiles.isEmpty
        case .storage: return storage != nil
        default: return false
        }
    }
}
