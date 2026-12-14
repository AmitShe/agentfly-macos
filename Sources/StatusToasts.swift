import Combine
import Foundation

@MainActor
final class ToastSettings: ObservableObject {
    static let key = "statusToastsEnabled"
    private let defaults: UserDefaults
    @Published var enabled: Bool {
        didSet { if enabled != oldValue { defaults.set(enabled, forKey: Self.key) } }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = defaults.object(forKey: Self.key) == nil ? true : defaults.bool(forKey: Self.key)
    }
}

struct ToastStatus: Equatable {
    let id: String
    let subjectID: String
    let subjectName: String?
    let text: String
    let color: StatusRGB
    let language: AppLanguage

    static func manualOff(in language: AppLanguage) -> ToastStatus {
        ToastStatus(id: "manual-off", subjectID: "system", subjectName: nil,
                    text: language.manuallyOff, color: StatusRGB(red: 0, green: 0, blue: 0), language: language)
    }

    static func conversation(_ conversation: ConversationStatus, in language: AppLanguage) -> ToastStatus {
        let name = conversation.name.isEmpty ? language.unknownConversation + " " + String(conversation.id.prefix(8)) : conversation.name
        return ToastStatus(id: "agent-\(conversation.state.rawValue)", subjectID: conversation.id,
                           subjectName: name, text: conversation.statusText(in: language),
                           color: conversation.state.color(at: Date(timeIntervalSince1970: 0)), language: language)
    }

}

struct ToastGate {
    enum Decision { case schedule, cancel, unchanged }
    private var baseline: ToastStatus?
    private var latest: ToastStatus?
    private var pending: ToastStatus?

    mutating func observe(_ status: ToastStatus, enabled: Bool, notifyOnFirst: Bool = false) -> Decision {
        latest = status
        guard enabled else {
            baseline = status
            pending = nil
            return .cancel
        }
        guard let baseline else {
            self.baseline = status
            if notifyOnFirst { pending = status; return .schedule }
            pending = nil
            return .cancel
        }
        if status.id == pending?.id {
            pending = status
            return .unchanged
        }
        if status.id == baseline.id {
            self.baseline = status
            pending = nil
            return .cancel
        }
        pending = status
        return .schedule
    }

    mutating func consume(enabled: Bool) -> ToastStatus? {
        defer { pending = nil }
        guard enabled, let pending else { return nil }
        baseline = pending
        return pending
    }

    mutating func silence() {
        baseline = latest
        pending = nil
    }
}

@MainActor
protocol ToastPresenting: AnyObject {
    func show(_ status: ToastStatus)
    func cancelPending()
}

@MainActor
final class StatusToasts {
    private let settings: ToastSettings
    private let presenter: ToastPresenting
    private let settleDelay: UInt64
    private var primed = false
    private var gates: [String: ToastGate] = [:]
    private var pending: [String: Task<Void, Never>] = [:]
    private var subscription: AnyCancellable?

    init(settings: ToastSettings, presenter: ToastPresenting,
         settleDelay: UInt64 = 500_000_000) {
        self.settings = settings
        self.presenter = presenter
        self.settleDelay = settleDelay
        subscription = settings.$enabled.dropFirst().sink { [weak self] enabled in
            if !enabled { self?.silence() }
        }
    }

    /// Existing conversations are silent on startup; new ones announce their first state.
    func observeConversations(_ statuses: [ToastStatus]) {
        if gates["system"] != nil { remove("system") }
        let ids = Set(statuses.map(\.subjectID))
        for id in Array(gates.keys) where !ids.contains(id) { remove(id) }
        let initial = !primed
        for status in statuses { process(status, notifyOnFirst: !initial) }
        primed = true
    }

    func observeManualOff(in language: AppLanguage) {
        process(.manualOff(in: language), notifyOnFirst: primed)
        primed = true
    }

    private func process(_ status: ToastStatus, notifyOnFirst: Bool) {
        let id = status.subjectID
        var gate = gates[id] ?? ToastGate()
        let decision = gate.observe(status, enabled: settings.enabled, notifyOnFirst: notifyOnFirst)
        gates[id] = gate
        switch decision {
        case .unchanged: return
        case .cancel:
            pending[id]?.cancel(); pending[id] = nil
        case .schedule:
            pending[id]?.cancel()
            pending[id] = Task { [weak self] in
                guard let self else { return }
                do { try await Task.sleep(nanoseconds: settleDelay) } catch { return }
                guard !Task.isCancelled, var gate = gates[id],
                      let status = gate.consume(enabled: settings.enabled) else { return }
                gates[id] = gate
                presenter.show(status)
            }
        }
    }

    private func remove(_ id: String) {
        pending[id]?.cancel(); pending[id] = nil
        gates[id] = nil
    }

    private func silence() {
        for task in pending.values { task.cancel() }
        pending.removeAll()
        for id in Array(gates.keys) { gates[id]?.silence() }
        presenter.cancelPending()
    }

    func stop() {
        silence()
        gates.removeAll()
        subscription?.cancel(); subscription = nil
    }
}
