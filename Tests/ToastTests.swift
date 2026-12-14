import AppKit
import Foundation

@MainActor
final class RecordingToasts: ToastPresenting {
    var shown: [ToastStatus] = []
    var visibleByID: [String: ToastStatus] = [:]
    var visible: ToastStatus? { visibleByID.values.first }
    var cancellationCount = 0
    func show(_ status: ToastStatus) { shown.append(status); visibleByID[status.subjectID] = status }
    func cancelPending() { cancellationCount += 1 }
}

@main
struct ToastTests {
    @MainActor static func main() async throws {
        let suite = "AgentflyToastTests-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = ToastSettings(defaults: defaults)
        precondition(settings.enabled)
        settings.enabled = false
        precondition(!ToastSettings(defaults: defaults).enabled)
        settings.enabled = true
        precondition(ToastSettings(defaults: defaults).enabled)
        print("PASS: toast preference defaults on and persists independently")
        let language = LanguageSettings(defaults: defaults)
        precondition(language.language == .hebrew)
        language.language = .english
        precondition(LanguageSettings(defaults: defaults).language == .english)
        precondition(AgentState.testing.label(in: .english) == "Running tests")
        precondition(language.language.appTitle == "Agentfly")
        print("PASS: language selection persists and translates status labels")

        let previous = UserDefaults(suiteName: suite + "-previous")!
        let migrated = UserDefaults(suiteName: suite + "-migrated")!
        defer {
            previous.removePersistentDomain(forName: suite + "-previous")
            migrated.removePersistentDomain(forName: suite + "-migrated")
        }
        previous.set("en", forKey: LanguageSettings.key)
        previous.set(false, forKey: ToastSettings.key)
        SettingsMigration.copyLegacyPreferences(into: migrated, from: previous)
        precondition(LanguageSettings(defaults: migrated).language == .english)
        precondition(!ToastSettings(defaults: migrated).enabled)
        migrated.set("he", forKey: LanguageSettings.key)
        SettingsMigration.copyLegacyPreferences(into: migrated, from: previous)
        precondition(LanguageSettings(defaults: migrated).language == .hebrew)
        print("PASS: Agentfly keeps existing language and notification preferences")

        let alphaNotice = NotificationPresenter.content(for: .conversation(
            ConversationStatus(id: "alpha", name: "Feature A", state: .testing, active: true), in: .english))
        let betaNotice = NotificationPresenter.content(for: .conversation(
            ConversationStatus(id: "beta", name: "Feature B", state: .finished, active: false), in: .english))
        precondition(alphaNotice.title == "🔵 Feature A" && alphaNotice.body == "Running tests")
        precondition(alphaNotice.threadIdentifier == "agentfly.alpha")
        precondition(betaNotice.title == "🟢 Feature B" && betaNotice.threadIdentifier != alphaNotice.threadIdentifier)
        precondition(NotificationPresenter.content(for: .manualOff(in: .english)).title == "⚫ Agentfly")
        precondition(NotificationPresenter.indicator(for: AgentState.error.color(at: Date(timeIntervalSince1970: 0))) == "🔴")
        precondition(NotificationPresenter.indicator(for: AgentState.waiting.color()) == "🟠")
        precondition(alphaNotice.attachments.isEmpty && betaNotice.attachments.isEmpty)
        print("PASS: native notifications keep named, colored titles without image attachments")

        let concurrentPresenter = RecordingToasts()
        let concurrent = StatusToasts(settings: settings, presenter: concurrentPresenter,
                                     settleDelay: 30_000_000)
        let alpha = ConversationStatus(id: "alpha", name: "Feature A", state: .working, active: true)
        let beta = ConversationStatus(id: "beta", name: "Feature B", state: .testing, active: true)
        concurrent.observeConversations([ToastStatus.conversation(alpha, in: .english)])
        precondition(concurrentPresenter.shown.isEmpty)
        concurrent.observeConversations([ToastStatus.conversation(alpha, in: .english),
                                         ToastStatus.conversation(beta, in: .english)])
        concurrent.observeConversations([ToastStatus.conversation(alpha, in: .english),
                                         ToastStatus.conversation(beta, in: .english)])
        try await Task.sleep(nanoseconds: 55_000_000)
        precondition(concurrentPresenter.visibleByID["beta"]?.subjectName == "Feature B")
        let alphaDone = ConversationStatus(id: "alpha", name: "Feature A", state: .finished, active: false)
        concurrent.observeConversations([ToastStatus.conversation(alphaDone, in: .english),
                                         ToastStatus.conversation(beta, in: .english)])
        try await Task.sleep(nanoseconds: 55_000_000)
        precondition(concurrentPresenter.visibleByID["alpha"]?.text == "Finished")
        precondition(concurrentPresenter.visibleByID["beta"] != nil)
        settings.enabled = false
        precondition(concurrentPresenter.cancellationCount > 0)
        precondition(concurrentPresenter.shown.count == 2)
        concurrent.stop()
        print("PASS: concurrent conversations receive independent, named, translated toasts")

        settings.enabled = true
        let pausePresenter = RecordingToasts()
        let pauseToasts = StatusToasts(settings: settings, presenter: pausePresenter,
                                     settleDelay: 30_000_000)
        pauseToasts.observeConversations([ToastStatus.conversation(alpha, in: .english)])
        pauseToasts.observeManualOff(in: .english)
        pauseToasts.observeManualOff(in: .english)
        try await Task.sleep(nanoseconds: 55_000_000)
        precondition(pausePresenter.shown.map(\.text) == ["Monitoring paused"])
        pauseToasts.stop()
        print("PASS: manual off still produces a single toast during repeated refreshes")

        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let control = AgentControl(directory: root, codexHome: root.appendingPathComponent("missing-codex"))
        settings.enabled = false
        precondition(!control.paused)
        await control.setEnabled(false)
        precondition(control.paused)
        settings.enabled = true
        precondition(control.paused)
        await control.setEnabled(true)
        precondition(!control.paused)
        print("PASS: notification preference does not change monitoring pause state")
    }
}
