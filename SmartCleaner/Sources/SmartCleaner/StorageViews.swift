import SwiftUI
import AppKit

// MARK: - Storage: what is taking space, by type and by location

struct StorageView: View {
    @EnvironmentObject var model: AppModel
    @State private var current: String? = nil
    @State private var kindFilter: FileKind? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                DiskCard(volume: model.volume, scanned: model.storage)
                if model.storageScanning {
                    HStack(spacing: 10) {
                        ProgressView().controlSize(.small)
                        Text("Scanning \(displayPath(model.storageRoot.path))… \(model.storageFiles.formatted()) files · \(bytes(model.storageBytes))")
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Stop") { model.stopStorage() }
                    }
                    .card()
                }
                if let r = model.storage {
                    TypeBreakdown(result: r, filter: $kindFilter)
                    LocationBreakdown(result: r, current: $current)
                    LargestFiles(result: r, current: current, kindFilter: $kindFilter)
                } else if !model.storageScanning {
                    VStack(spacing: 12) {
                        Image(systemName: "internaldrive").font(.system(size: 44)).foregroundStyle(Neon.cyan)
                        Text("See what's taking up space").font(.title2.bold())
                        Text("Smart Cleaner adds up every file by type and by folder so you can find the space hogs.")
                            .foregroundStyle(.secondary)
                        Button("Scan \(displayPath(model.storageRoot.path))") { model.scanStorage() }
                            .buttonStyle(.borderedProminent).tint(Neon.magenta)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }
            }
            .padding(24)
        }
        .onChange(of: model.storage?.root) { _ in current = nil }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Storage").font(.largeTitle.bold())
                Text("What's using your disk — by file type, by location, and the biggest files.")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                Button("Home Folder") { model.setScanRoot(Scanner.home) }
                Button("Whole Disk (Macintosh HD)") { model.setScanRoot(URL(fileURLWithPath: "/")) }
                Button("Applications") { model.setScanRoot(URL(fileURLWithPath: "/Applications")) }
                Divider()
                Button("Choose Folder…") { model.chooseScanRoot() }
            } label: {
                Label(displayPath(model.storageRoot.path), systemImage: "folder")
            }
            .fixedSize()
            Button {
                model.scanStorage()
            } label: {
                Label(model.storage == nil ? "Scan" : "Rescan", systemImage: "arrow.clockwise")
            }
            .disabled(model.storageScanning)
        }
    }
}

func displayPath(_ p: String) -> String {
    if p == "/" { return "Macintosh HD" }
    if p == Scanner.home.path { return "Home" }
    return p.replacingOccurrences(of: Scanner.home.path, with: "~")
}

struct UsageBar: View {
    var fraction: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.08))
                Capsule().fill(Neon.bar)
                    .frame(width: max(4, g.size.width * CGFloat(min(max(fraction, 0), 1))))
                    .shadow(color: Neon.magenta.opacity(0.6), radius: 6)
            }
        }
        .frame(height: 10)
    }
}

struct DiskCard: View {
    let volume: VolumeInfo?
    let scanned: StorageResult?

    var body: some View {
        HStack(spacing: 18) {
            Image(systemName: "internaldrive.fill")
                .font(.system(size: 38))
                .foregroundStyle(Neon.cyan)
                .shadow(color: Neon.cyan.opacity(0.7), radius: 8)
            VStack(alignment: .leading, spacing: 8) {
                if let v = volume, v.total > 0 {
                    HStack {
                        Text(v.name).font(.title3.bold())
                        Spacer()
                        Text("\(bytes(v.available)) available").foregroundStyle(Neon.green)
                    }
                    UsageBar(fraction: Double(v.used) / Double(v.total))
                    HStack {
                        Text("\(bytes(v.used)) used of \(bytes(v.total))").font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        if let s = scanned {
                            Text("Last scan: \(displayPath(s.root)) · \(bytes(s.totalBytes)) in \(s.fileCount.formatted()) files")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Text("Disk information unavailable").foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }
}

struct TypeBreakdown: View {
    let result: StorageResult
    @Binding var filter: FileKind?

    private var kinds: [FileKind] {
        FileKind.allCases
            .filter { (result.kindBytes[$0] ?? 0) > 0 }
            .sorted { (result.kindBytes[$0] ?? 0) > (result.kindBytes[$1] ?? 0) }
    }

    var body: some View {
        let total = Double(max(result.totalBytes, 1))
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("By file type").font(.title3.bold())
                Spacer()
                Text("Click a type to list its biggest files").font(.caption).foregroundStyle(.secondary)
            }
            GeometryReader { g in
                HStack(spacing: 2) {
                    ForEach(kinds) { k in
                        Rectangle()
                            .fill(k.color)
                            .frame(width: max(2, g.size.width * CGFloat(Double(result.kindBytes[k] ?? 0) / total) - 2))
                            .opacity(filter == nil || filter == k ? 1 : 0.3)
                    }
                }
            }
            .frame(height: 18)
            .clipShape(Capsule())
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), spacing: 10)], alignment: .leading, spacing: 10) {
                ForEach(kinds) { k in
                    let b = result.kindBytes[k] ?? 0
                    Button {
                        filter = (filter == k) ? nil : k
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: k.symbol).foregroundStyle(k.color).frame(width: 22)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(k.rawValue)
                                Text("\((result.kindCounts[k] ?? 0).formatted()) files · \(Int((Double(b) / total * 100).rounded()))%")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(bytes(b)).monospacedDigit()
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(filter == k ? k.color.opacity(0.2) : Color.white.opacity(0.04)))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(filter == k ? k.color : Color.clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .card()
    }
}

struct LocationBreakdown: View {
    let result: StorageResult
    @Binding var current: String?

    var body: some View {
        let path = current ?? result.root
        let rows = Array(result.folders(in: path).prefix(40))
        let parentSize = Double(max(result.dirSizes[path] ?? 1, 1))
        let here = result.directBytes[path] ?? 0
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("By location").font(.title3.bold())
                Spacer()
                if path != result.root {
                    Button {
                        let up = (path as NSString).deletingLastPathComponent
                        current = (up.count <= result.root.count) ? nil : up
                    } label: { Label("Up", systemImage: "chevron.up") }
                    Button("Top") { current = nil }
                }
                Button { AppModel.reveal(path) } label: { Image(systemName: "magnifyingglass") }
                    .buttonStyle(.borderless).help("Show in Finder")
            }
            Text("\(displayPath(path)) — \(bytes(result.dirSizes[path] ?? 0))")
                .font(.callout).foregroundStyle(.secondary).lineLimit(1).truncationMode(.head)
            if rows.isEmpty && here == 0 {
                Text("No files here.").foregroundStyle(.secondary)
            }
            ForEach(rows) { row in
                Button {
                    if !(result.children[row.id] ?? []).isEmpty { current = row.id } else { AppModel.reveal(row.id) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "folder.fill").foregroundStyle(Neon.cyan)
                        Text(row.name).lineLimit(1).frame(width: 220, alignment: .leading)
                        UsageBar(fraction: Double(row.size) / parentSize)
                        Text(bytes(row.size)).monospacedDigit().frame(width: 80, alignment: .trailing)
                        Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                            .opacity((result.children[row.id] ?? []).isEmpty ? 0 : 1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if here > 0 {
                HStack(spacing: 10) {
                    Image(systemName: "doc.fill").foregroundStyle(.secondary)
                    Text("Files directly in this folder").foregroundStyle(.secondary).frame(width: 220, alignment: .leading)
                    UsageBar(fraction: Double(here) / parentSize)
                    Text(bytes(here)).monospacedDigit().frame(width: 80, alignment: .trailing)
                    Image(systemName: "chevron.right").font(.caption).opacity(0)
                }
            }
        }
        .card()
    }
}

struct LargestFiles: View {
    @EnvironmentObject var model: AppModel
    let result: StorageResult
    let current: String?
    @Binding var kindFilter: FileKind?

    var body: some View {
        let prefix: String? = current.map { $0 == "/" ? "/" : $0 + "/" }
        let files = Array(result.bigFiles.filter { f in
            (prefix == nil || f.path.hasPrefix(prefix!)) && (kindFilter == nil || f.kind == kindFilter)
        }.prefix(60))
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Largest files").font(.title3.bold())
                if let k = kindFilter {
                    Text(k.rawValue).font(.caption)
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(k.color.opacity(0.2)))
                        .foregroundStyle(k.color)
                    Button("Clear") { kindFilter = nil }.buttonStyle(.link)
                }
                Spacer()
                if let c = current { Text("in \(displayPath(c))").font(.caption).foregroundStyle(.secondary) }
            }
            if files.isEmpty {
                Text("No files over 10 MB here.").foregroundStyle(.secondary)
            }
            ForEach(files) { f in
                FileRow(file: f, onTrash: { model.trash([f]) })
                Divider().opacity(0.3)
            }
        }
        .card()
    }
}

// MARK: - Large Files

enum FileSort: String, CaseIterable, Identifiable {
    case size = "Size", name = "Name", date = "Date"
    var id: String { rawValue }
}

struct LargeFilesView: View {
    @EnvironmentObject var model: AppModel
    @State private var selection = Set<String>()
    @State private var sort: FileSort = .size
    @State private var kind: FileKind? = nil
    @State private var confirm = false

    private var files: [FileItem] {
        var f = model.largeFiles
        if let k = kind { f = f.filter { $0.kind == k } }
        switch sort {
        case .size: f.sort { $0.size > $1.size }
        case .name: f.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        case .date: f.sort { ($0.modified ?? .distantPast) < ($1.modified ?? .distantPast) }
        }
        return f
    }

    private var selectedFiles: [FileItem] { model.largeFiles.filter { selection.contains($0.id) } }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Large Files").font(.largeTitle.bold())
                            Text("Files over \(bytes(model.largeFileThreshold)) in \(displayPath(model.storage?.root ?? model.storageRoot.path)). Change the limit in Settings.")
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Picker("Type", selection: $kind) {
                            Text("All types").tag(FileKind?.none)
                            ForEach(FileKind.allCases) { k in Text(k.rawValue).tag(FileKind?.some(k)) }
                        }
                        .fixedSize()
                        Picker("Sort", selection: $sort) {
                            ForEach(FileSort.allCases) { s in Text(s.rawValue).tag(s) }
                        }
                        .pickerStyle(.segmented)
                        .fixedSize()
                    }
                    if model.storage == nil {
                        if model.storageScanning {
                            HStack { ProgressView().controlSize(.small); Text("Scanning… \(model.storageFiles.formatted()) files").foregroundStyle(.secondary) }
                        } else {
                            Button("Scan \(displayPath(model.storageRoot.path))") { model.scanStorage() }
                                .buttonStyle(.borderedProminent).tint(Neon.magenta)
                        }
                    } else if files.isEmpty {
                        Text("No large files found.").foregroundStyle(.secondary)
                    }
                    VStack(spacing: 0) {
                        ForEach(files) { f in
                            FileRow(file: f, selected: Binding(
                                get: { selection.contains(f.id) },
                                set: { v in if v { selection.insert(f.id) } else { selection.remove(f.id) } }
                            ))
                            Divider().opacity(0.3)
                        }
                    }
                    .padding(.horizontal, files.isEmpty ? 0 : 12)
                    .background(RoundedRectangle(cornerRadius: 14).fill(files.isEmpty ? Color.clear : Neon.panel))
                }
                .padding(24)
            }
            Divider()
            HStack {
                Text("\(selection.count) selected · \(bytes(selectedFiles.reduce(0) { $0 + $1.size }))").foregroundStyle(.secondary)
                Spacer()
                Button("Move to Trash") { confirm = true }
                    .buttonStyle(.borderedProminent).tint(Neon.magenta)
                    .disabled(selection.isEmpty)
            }
            .padding(.horizontal, 24).padding(.vertical, 12)
        }
        .confirmationDialog("Move \(selection.count) file(s) to the Trash?", isPresented: $confirm) {
            Button("Move to Trash", role: .destructive) {
                model.trash(selectedFiles)
                selection.removeAll()
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}
