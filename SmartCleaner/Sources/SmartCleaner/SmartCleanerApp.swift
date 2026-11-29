import SwiftUI
import AppKit
import AVFoundation

@main
struct SmartCleanerApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup("Smart Cleaner") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 960, minHeight: 620)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

// MARK: - Theme

enum Neon {
    static let bg = Color(red: 14 / 255, green: 15 / 255, blue: 20 / 255)
    static let panel = Color(red: 0.105, green: 0.11, blue: 0.135)
    static let cyan = Color(red: 0.32, green: 0.95, blue: 1.0)
    static let magenta = Color(red: 0.95, green: 0.3, blue: 1.0)
    static let red = Color(red: 1.0, green: 0.38, blue: 0.36)
    static let green = Color(red: 0.35, green: 0.9, blue: 0.45)
    static let rainbow = AngularGradient(colors: [cyan, .blue, magenta, .pink, .orange, .yellow, .green, cyan], center: .center)
    static let bar = LinearGradient(colors: [cyan, magenta], startPoint: .leading, endPoint: .trailing)
}

struct Card: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(Neon.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.06)))
    }
}

extension View {
    func card() -> some View { modifier(Card()) }
}

// MARK: - Sidebar

enum SidebarSection: String, CaseIterable, Identifiable, Hashable {
    case smartScan = "Smart Scan"
    case cleanup = "Cleanup"
    case storage = "Storage"
    case largeFiles = "Large Files"
    case applications = "Applications"
    case performance = "Performance"
    case settings = "Settings"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .smartScan: return "wand.and.stars"
        case .cleanup: return "sparkles"
        case .storage: return "internaldrive"
        case .largeFiles: return "doc.on.doc"
        case .applications: return "square.grid.2x2"
        case .performance: return "speedometer"
        case .settings: return "gearshape"
        }
    }
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel
    @State private var section: SidebarSection? = .smartScan

    var body: some View {
        NavigationSplitView {
            List(SidebarSection.allCases, selection: $section) { s in
                NavigationLink(value: s) {
                    HStack {
                        Label(s.rawValue, systemImage: s.symbol)
                        Spacer()
                        if model.badge(for: s) {
                            Circle().fill(Neon.cyan).frame(width: 6, height: 6)
                                .shadow(color: Neon.cyan, radius: 4)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } detail: {
            ZStack {
                Neon.bg.ignoresSafeArea()
                detail
            }
            .navigationTitle(section?.rawValue ?? "Smart Cleaner")
        }
        .preferredColorScheme(.dark)
        .alert("Smart Cleaner", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
            Button("OK") { model.message = nil }
        } message: {
            Text(model.message ?? "")
        }
    }

    @ViewBuilder var detail: some View {
        switch section ?? .smartScan {
        case .smartScan: SmartScanView(goTo: { section = $0 })
        case .cleanup: CleanupView()
        case .storage: StorageView()
        case .largeFiles: LargeFilesView()
        case .applications: ApplicationsView()
        case .performance: PerformanceView()
        case .settings: SettingsView()
        }
    }
}

// MARK: - Neon orb (looping video of the spinning, electric orb)

final class OrbPlayerView: NSView {
    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private let playerLayer = AVPlayerLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer = CALayer()
        layer?.backgroundColor = NSColor.clear.cgColor
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspect
        playerLayer.backgroundColor = NSColor.clear.cgColor
        layer?.addSublayer(playerLayer)
        if let url = Bundle.main.url(forResource: "orb", withExtension: "mp4") {
            let item = AVPlayerItem(url: url)
            looper = AVPlayerLooper(player: player, templateItem: item)
            player.isMuted = true
            player.play()
        }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }

    func setFast(_ fast: Bool) {
        player.rate = fast ? 2.5 : 1.0
    }
}

struct OrbView: NSViewRepresentable {
    var fast: Bool
    func makeNSView(context: Context) -> OrbPlayerView { OrbPlayerView() }
    func updateNSView(_ nsView: OrbPlayerView, context: Context) { nsView.setFast(fast) }
}

struct NeonOrb: View {
    var fast: Bool
    var body: some View {
        OrbView(fast: fast)
            .mask(RadialGradient(colors: [.white, .white, .clear], center: .center, startRadius: 0, endRadius: 200))
    }
}
