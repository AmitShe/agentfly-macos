import Combine
import Foundation

/// Display colors for Codex activity.
struct StatusRGB: Equatable, Sendable {
    let red: Int
    let green: Int
    let blue: Int

    var isOff: Bool { red == 0 && green == 0 && blue == 0 }
}

@MainActor
final class AgentControl: ObservableObject {
    @Published private(set) var paused = false
    @Published private(set) var busy = false
    @Published private(set) var error: String?
    @Published private(set) var rgb: StatusRGB?
    @Published private(set) var agentState: AgentState?
    @Published private(set) var limitResetAt: Date?
    @Published private(set) var conversations: [ConversationStatus] = []

    private let directory: URL
    private let monitor: CodexMonitor
    private var reading = false

    init(directory: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Agentfly"),
         codexHome: URL = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")) {
        self.directory = directory
        self.monitor = CodexMonitor(home: codexHome)
        refresh()
    }

    var symbolName: String { paused ? "pause.circle.fill" : "circle.fill" }

    func colorDescription(in language: AppLanguage) -> String {
        if paused { return language.manuallyOff }
        if agentState == .limited, let limitResetAt { return language.limitResetDescription(limitResetAt) }
        return agentState?.label(in: language) ?? language.waitingForCodex
    }

    func refreshColor() async {
        guard !reading else { return }
        reading = true
        defer { reading = false }
        let directory = self.directory
        let monitor = self.monitor
        let result = await Task.detached(priority: .utility) { () -> (Bool, MonitorReading?, [ConversationStatus]) in
            let paused = FileManager.default.fileExists(atPath: directory.appendingPathComponent("manual-off").path)
            guard !paused else { return (true, nil, []) }
            return (false, monitor.currentReading(), monitor.conversations())
        }.value
        refresh()
        if paused || result.0 {
            rgb = StatusRGB(red: 0, green: 0, blue: 0)
            return
        }
        agentState = result.1?.state
        limitResetAt = result.1?.resetAt
        conversations = result.2
        rgb = result.1?.state.color()
    }

    func refresh() {
        let value = FileManager.default.fileExists(atPath: directory.appendingPathComponent("manual-off").path)
        if paused != value { paused = value }
    }

    func setEnabled(_ enabled: Bool) async {
        guard !busy else { return }
        busy = true
        error = nil
        defer { busy = false }
        let directory = self.directory
        do {
            try await Task.detached(priority: .userInitiated) {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let marker = directory.appendingPathComponent("manual-off")
                if enabled {
                    if FileManager.default.fileExists(atPath: marker.path) { try FileManager.default.removeItem(at: marker) }
                } else {
                    try Data().write(to: marker, options: .atomic)
                }
            }.value
        } catch {
            self.error = error.localizedDescription
        }
        refresh()
        await refreshColor()
    }
}
