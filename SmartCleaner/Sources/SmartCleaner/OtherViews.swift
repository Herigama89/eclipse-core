import SwiftUI
import AppKit
import Combine

// MARK: - Applications

struct ApplicationsView: View {
    @EnvironmentObject var model: AppModel
    @State private var pending: AppItem? = nil
    @State private var search = ""

    private static let dateFmt: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.unitsStyle = .short
        return f
    }()

    private var apps: [AppItem] {
        search.isEmpty ? model.apps : model.apps.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Applications").font(.largeTitle.bold())
                        Text("Your apps by size, with the support files they leave behind. Uninstall moves the app and its leftovers to the Trash.")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    TextField("Search", text: $search).textFieldStyle(.roundedBorder).frame(width: 180)
                    Button { model.scanApps() } label: { Label("Rescan", systemImage: "arrow.clockwise") }
                        .disabled(model.appsScanning)
                }
                if model.appsScanning {
                    HStack { ProgressView().controlSize(.small); Text("Measuring apps…").foregroundStyle(.secondary) }
                }
                VStack(spacing: 0) {
                    ForEach(apps) { app in
                        HStack(spacing: 12) {
                            Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable().frame(width: 34, height: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(app.name).font(.headline)
                                Text([app.version.map { "v\($0)" }, app.lastUsed.map { "used " + Self.dateFmt.localizedString(for: $0, relativeTo: Date()) }]
                                        .compactMap { $0 }.joined(separator: " · "))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if app.leftoverSize > 0 {
                                Text("+\(bytes(app.leftoverSize)) data").font(.caption).foregroundStyle(.secondary)
                            }
                            Text(bytes(app.size)).monospacedDigit().frame(width: 80, alignment: .trailing)
                            Button { AppModel.reveal(app.path) } label: { Image(systemName: "magnifyingglass") }
                                .buttonStyle(.borderless)
                            Button("Uninstall") { pending = app }
                                .disabled(app.isApple)
                                .help(app.isApple ? "Apple apps are part of macOS" : "Move to Trash")
                        }
                        .padding(.vertical, 8)
                        Divider().opacity(0.3)
                    }
                }
                .padding(.horizontal, apps.isEmpty ? 0 : 14)
                .background(RoundedRectangle(cornerRadius: 14).fill(apps.isEmpty ? Color.clear : Neon.panel))
            }
            .padding(24)
        }
        .onAppear { if model.apps.isEmpty { model.scanApps() } }
        .sheet(item: $pending) { app in
            UninstallSheet(app: app) { leftovers in
                model.uninstall(app, includeLeftovers: leftovers)
                pending = nil
            } cancel: { pending = nil }
        }
    }
}

struct UninstallSheet: View {
    let app: AppItem
    var confirm: (Bool) -> Void
    var cancel: () -> Void
    @State private var leftovers = true

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: app.path)).resizable().frame(width: 48, height: 48)
                VStack(alignment: .leading) {
                    Text("Uninstall \(app.name)?").font(.title2.bold())
                    Text("\(bytes(app.size + (leftovers ? app.leftoverSize : 0))) will be moved to the Trash.").foregroundStyle(.secondary)
                }
            }
            if !app.leftovers.isEmpty {
                Toggle("Also remove \(app.leftovers.count) leftover item(s) (\(bytes(app.leftoverSize)))", isOn: $leftovers)
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(app.leftovers, id: \.self) { p in
                        Text(p.replacingOccurrences(of: Scanner.home.path, with: "~"))
                            .font(.caption.monospaced()).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                    }
                }
            }
            HStack {
                Spacer()
                Button("Cancel", action: cancel).keyboardShortcut(.cancelAction)
                Button("Uninstall") { confirm(leftovers) }
                    .buttonStyle(.borderedProminent).tint(Neon.magenta)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 520)
    }
}

// MARK: - Performance

struct Ring: View {
    var fraction: Double
    var title: String
    var value: String
    var body: some View {
        VStack(spacing: 10) {
            ZStack {
                Circle().stroke(Color.white.opacity(0.08), lineWidth: 12)
                Circle()
                    .trim(from: 0, to: CGFloat(min(max(fraction, 0), 1)))
                    .stroke(Neon.rainbow, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: Neon.magenta.opacity(0.6), radius: 8)
                VStack {
                    Text("\(Int((fraction * 100).rounded()))%").font(.title.bold())
                    Text(value).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(width: 150, height: 150)
            Text(title).font(.headline)
        }
    }
}

struct PerformanceView: View {
    @EnvironmentObject var model: AppModel
    @State private var mem = Scanner.memory()
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    private var uptime: String {
        let s = Int(ProcessInfo.processInfo.systemUptime)
        let d = s / 86400, h = (s % 86400) / 3600, m = (s % 3600) / 60
        return d > 0 ? "\(d)d \(h)h" : "\(h)h \(m)m"
    }

    private var thermal: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "Normal"
        case .fair: return "Warm"
        case .serious: return "Hot"
        case .critical: return "Critical"
        @unknown default: return "Unknown"
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Performance").font(.largeTitle.bold())
                HStack(spacing: 50) {
                    Ring(fraction: mem.total > 0 ? Double(mem.used) / Double(mem.total) : 0,
                         title: "Memory",
                         value: "\(bytes(Int64(mem.used))) of \(bytes(Int64(mem.total)))")
                    if let v = model.volume, v.total > 0 {
                        Ring(fraction: Double(v.used) / Double(v.total), title: "Disk", value: "\(bytes(v.available)) free")
                    }
                }
                .frame(maxWidth: .infinity)
                .card()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 12)], spacing: 12) {
                    info("Compressed memory", bytes(Int64(mem.compressed)), "rectangle.compress.vertical")
                    info("Uptime", uptime, "clock")
                    info("Thermal state", thermal, "thermometer.medium")
                    info("CPU cores", "\(ProcessInfo.processInfo.activeProcessorCount)", "cpu")
                    info("macOS", ProcessInfo.processInfo.operatingSystemVersionString, "applelogo")
                }
                Text("Tip: if memory stays above 85%, quit apps you aren't using. A restart clears compressed memory, and an uptime of many days is a good reason to restart.")
                    .font(.callout).foregroundStyle(.secondary)
            }
            .padding(24)
        }
        .onReceive(timer) { _ in
            mem = Scanner.memory()
        }
    }

    private func info(_ title: String, _ value: String, _ symbol: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(Neon.cyan).frame(width: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.caption).foregroundStyle(.secondary)
                Text(value).font(.headline).lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer()
        }
        .card()
    }
}

// MARK: - Settings

struct SettingsView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("largeFileMB") private var largeFileMB = 100
    @AppStorage("includeHidden") private var includeHidden = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Settings").font(.largeTitle.bold())

                VStack(alignment: .leading, spacing: 12) {
                    Text("Scanning").font(.title3.bold())
                    HStack {
                        Text("Large file limit")
                        Spacer()
                        Picker("", selection: $largeFileMB) {
                            ForEach([50, 100, 250, 500, 1000, 5000], id: \.self) { mb in
                                Text(mb >= 1000 ? "\(mb / 1000) GB" : "\(mb) MB").tag(mb)
                            }
                        }
                        .labelsHidden().fixedSize()
                    }
                    Toggle("Include hidden files and folders in Storage scans", isOn: $includeHidden)
                    HStack {
                        Text("Storage scan location")
                        Spacer()
                        Text(displayPath(model.storageRoot.path)).foregroundStyle(.secondary)
                        Button("Change…") { model.chooseScanRoot() }
                    }
                }
                .card()

                VStack(alignment: .leading, spacing: 10) {
                    Text("Full Disk Access").font(.title3.bold())
                    Text("macOS protects some folders (Mail, Messages, Safari, the Trash and other apps' data). To include them, add Smart Cleaner in System Settings › Privacy & Security › Full Disk Access, then reopen the app.")
                        .foregroundStyle(.secondary)
                    Button("Open Full Disk Access Settings") { AppModel.openFullDiskAccess() }
                }
                .card()

                VStack(alignment: .leading, spacing: 6) {
                    Text("About").font(.title3.bold())
                    let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
                    Text("Smart Cleaner \(v)").foregroundStyle(.secondary)
                    Text("Cleanup and uninstall move items to the Trash, so you can put anything back until you empty it.")
                        .font(.callout).foregroundStyle(.secondary)
                }
                .card()
            }
            .padding(24)
        }
    }
}
