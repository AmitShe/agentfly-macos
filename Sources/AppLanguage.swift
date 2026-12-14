import Combine
import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case hebrew = "he"
    case english = "en"

    var id: String { rawValue }
    var displayName: String { self == .hebrew ? "עברית" : "English" }
    var layoutDirection: LayoutDirection { self == .hebrew ? .rightToLeft : .leftToRight }

    func text(_ hebrew: String, _ english: String) -> String { self == .hebrew ? hebrew : english }

    var appTitle: String { "Agentfly" }
    var monitorMode: String { text("מעקב אחר שיחות Codex", "Monitoring Codex conversations") }
    var pausedMode: String { text("עדכונים מושהים", "Updates paused") }
    var manuallyOff: String { text("מעקב מושהה ידנית", "Monitoring paused") }
    var waitingForCodex: String { text("ממתין ל־Codex", "Waiting for Codex") }
    var on: String { text("חידוש", "Resume") }
    var off: String { text("השהיה", "Pause") }
    var notifications: String { text("הודעות סטטוס", "Status notifications") }
    var notificationHint: String { text("התראות macOS דורשות הרשאה. כיבוין לא משהה את המעקב.", "macOS notifications require permission. Turning them off does not pause monitoring.") }
    var language: String { text("שפה", "Language") }
    var conversations: String { text("שיחות וסוכנים", "Conversations and agents") }
    var noConversations: String { text("אין שיחות פעילות", "No active conversations") }
    var offHint: String { text("השהיה נשמרת עד לחידוש ידני.", "Pause remains in effect until you resume.") }
    var menuHint: String { text("השליטה זמינה מסרגל התפריטים", "Controls are available from the menu bar") }
    var close: String { text("סגירה", "Close") }
    var closeHint: String { text("סוגר את האפליקציה; מצב ההשהיה נשמר", "Quits the app; pause state is preserved") }
    var unknownConversation: String { text("שיחה", "Conversation") }

    func limitResetDescription(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: self == .hebrew ? "he_IL" : "en_US_POSIX")
        formatter.dateFormat = self == .hebrew ? "HH:mm" : "h:mm a"
        return text("מגבלת שימוש · אפשר לנסות שוב ב־", "Usage limit · try again at ") + formatter.string(from: date)
    }
}

@MainActor
final class LanguageSettings: ObservableObject {
    static let key = "appLanguage"
    private let defaults: UserDefaults
    @Published var language: AppLanguage {
        didSet { if language != oldValue { defaults.set(language.rawValue, forKey: Self.key) } }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        language = AppLanguage(rawValue: defaults.string(forKey: Self.key) ?? "") ?? .hebrew
    }
}

@MainActor
enum SettingsMigration {
    static func copyLegacyPreferences(into current: UserDefaults, from legacy: UserDefaults) {
        for key in [LanguageSettings.key, ToastSettings.key] where current.object(forKey: key) == nil {
            if let value = legacy.object(forKey: key) { current.set(value, forKey: key) }
        }
    }
}
