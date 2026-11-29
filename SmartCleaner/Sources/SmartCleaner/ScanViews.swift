import SwiftUI
import AppKit

// MARK: - Smart Scan

struct SmartScanView: View {
    @EnvironmentObject var model: AppModel
    var goTo: (SidebarSection) -> Void

    private var lastScanText: String {
        guard let d = model.lastScan else { return "Never" }
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .full
        return f.localizedString(for: d, relativeTo: Date())
    }

    private var memoryText: (String, Color) {
        let m = Scanner.memory()
        let f = m.total > 0 ? Double(m.used) / Double(m.total) : 0
        if f < 0.7 { return ("Good", Neon.green) }
        if f < 0.88 { return ("Fair", .yellow) }
        return ("Busy", Neon.red)
    }

    private var status: String {
        if model.isSmartScanning {
            return "Scanning… \(model.storageFiles.formatted()) files checked"
        }
        if model.lastScan == nil { return "Run a Smart Scan to find junk and see what's filling your disk." }
        return "Found \(bytes(model.junkTotal)) of junk and \(model.largeFiles.count) large files."
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)
            NeonOrb(fast: model.isSmartScanning)
                .frame(width: 380, height: 380)
            Text(status)
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            if !model.isSmartScanning && model.junkTotal > 0 {
                Button("Review & Clean \(bytes(model.junkSelectedTotal))") { goTo(.cleanup) }
                    .buttonStyle(.borderedProminent)
                    .tint(Neon.magenta)
                    .padding(.top, 10)
            }
            Spacer(minLength: 8)
            HStack(alignment: .center, spacing: 0) {
                stat("Last Scan:", lastScanText, .primary)
                stat("System Junk:", model.junkScanning ? "…" : bytes(model.junkTotal), Neon.red)
                scanButton.frame(width: 150)
                stat("Performance:", memoryText.0, memoryText.1)
                stat("Large Files:", model.storageScanning ? "…" : bytes(model.largeFiles.reduce(0) { $0 + $1.size }), .primary)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 26)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stat(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text(title).font(.callout).foregroundStyle(.secondary)
            Text(value).font(.title3).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var scanButton: some View {
        Button(action: { model.smartScan() }) {
            ZStack {
                Circle().fill(Color(red: 0.08, green: 0.09, blue: 0.11))
                Circle().stroke(model.isSmartScanning ? AnyShapeStyle(Neon.rainbow) : AnyShapeStyle(Neon.cyan), lineWidth: 3)
                    .shadow(color: Neon.cyan.opacity(0.9), radius: 10)
                VStack(spacing: 2) {
                    Text(model.isSmartScanning ? "Stop" : "Scan").font(.system(size: 24, weight: .regular))
                    Text(model.isSmartScanning ? "Scanning…" : "Scan Now").font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(width: 104, height: 104)
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cleanup

struct CleanupView: View {
    @EnvironmentObject var model: AppModel
    @State private var confirm = false

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Cleanup").font(.largeTitle.bold())
                            Text("Pick what to remove. Everything goes to the Trash so you can restore it — except items already in the Trash.")
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button { model.scanJunk() } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                            .disabled(model.junkScanning)
                    }
                    if model.junkScanning {
                        HStack { ProgressView().controlSize(.small); Text("Looking for junk…").foregroundStyle(.secondary) }
                    } else if model.junk.isEmpty {
                        Button("Scan for junk") { model.scanJunk() }.buttonStyle(.borderedProminent).tint(Neon.magenta)
                    }
                    ForEach($model.junk) { $cat in
                        CategoryCard(cat: $cat)
                    }
                }
                .padding(24)
            }
            Divider()
            HStack {
                Text("Selected: ").foregroundColor(.secondary) + Text(bytes(model.junkSelectedTotal)).bold()
                Spacer()
                if model.cleaning { ProgressView().controlSize(.small) }
                Button("Clean") { confirm = true }
                    .buttonStyle(.borderedProminent)
                    .tint(Neon.magenta)
                    .disabled(model.junkSelectedTotal == 0 || model.cleaning || model.junkScanning)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
        }
        .onAppear { if model.junk.isEmpty && !model.junkScanning { model.scanJunk() } }
        .confirmationDialog("Remove \(bytes(model.junkSelectedTotal))?", isPresented: $confirm) {
            Button("Clean", role: .destructive) { model.cleanSelected() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Selected items will be moved to the Trash. Items selected under \"Trash\" are deleted permanently. Quit apps first for the best result.")
        }
    }
}

struct CategoryCard: View {
    @Binding var cat: JunkCategory
    @State private var expanded = false

    private var allSelected: Binding<Bool> {
        Binding(
            get: { !cat.items.isEmpty && cat.items.allSatisfy { $0.selected } },
            set: { v in for i in cat.items.indices { cat.items[i].selected = v } }
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Toggle("", isOn: allSelected).labelsHidden().disabled(cat.items.isEmpty)
                Image(systemName: cat.symbol).font(.title2).foregroundStyle(Neon.cyan).frame(width: 30)
                VStack(alignment: .leading, spacing: 2) {
                    Text(cat.title).font(.headline)
                    Text(cat.detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text(bytes(cat.total)).font(.title3.monospacedDigit())
                    if cat.selectedTotal != cat.total {
                        Text("\(bytes(cat.selectedTotal)) selected").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            if let note = cat.note {
                HStack {
                    Text(note).font(.caption).foregroundStyle(.orange)
                    Button("Open Settings") { AppModel.openFullDiskAccess() }.buttonStyle(.link).font(.caption)
                }
            }
            if !cat.items.isEmpty {
                DisclosureGroup(isExpanded: $expanded) {
                    VStack(spacing: 4) {
                        ForEach($cat.items) { $item in
                            HStack {
                                Toggle(isOn: $item.selected) {
                                    Text(item.name).lineLimit(1).truncationMode(.middle)
                                }
                                Spacer()
                                Text(bytes(item.size)).monospacedDigit().foregroundStyle(.secondary)
                                Button { AppModel.reveal(item.path) } label: { Image(systemName: "magnifyingglass") }
                                    .buttonStyle(.borderless)
                                    .help("Show in Finder")
                            }
                            .font(.callout)
                        }
                    }
                    .padding(.top, 6)
                } label: {
                    Text("\(cat.items.count) items").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .card()
    }
}

// MARK: - Shared file row

struct FileRow: View {
    let file: FileItem
    var selected: Binding<Bool>? = nil
    var onTrash: (() -> Void)? = nil

    private static let dateFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        HStack(spacing: 10) {
            if let selected = selected {
                Toggle("", isOn: selected).labelsHidden()
            }
            Image(nsImage: NSWorkspace.shared.icon(forFile: file.path))
                .resizable()
                .frame(width: 28, height: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.name).lineLimit(1).truncationMode(.middle)
                Text(file.folder.replacingOccurrences(of: Scanner.home.path, with: "~"))
                    .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            }
            Spacer(minLength: 12)
            Text(file.kind.rawValue)
                .font(.caption2)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background(Capsule().fill(file.kind.color.opacity(0.2)))
                .foregroundStyle(file.kind.color)
            if let m = file.modified {
                Text(Self.dateFmt.string(from: m)).font(.caption).foregroundStyle(.secondary).frame(width: 90, alignment: .trailing)
            }
            Text(bytes(file.size)).monospacedDigit().frame(width: 80, alignment: .trailing)
            Button { AppModel.reveal(file.path) } label: { Image(systemName: "magnifyingglass") }
                .buttonStyle(.borderless).help("Show in Finder")
            if let onTrash = onTrash {
                Button(action: onTrash) { Image(systemName: "trash") }
                    .buttonStyle(.borderless).help("Move to Trash")
            }
        }
        .padding(.vertical, 4)
    }
}
