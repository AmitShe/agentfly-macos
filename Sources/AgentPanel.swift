import AppKit
import SwiftUI

extension StatusRGB {
    var screenColor: NSColor {
        guard !isOff else { return .secondaryLabelColor }
        func channel(_ value: Int) -> CGFloat { CGFloat(pow(Double(value) / 255, 1 / 2.2)) }
        return NSColor(srgbRed: channel(red), green: channel(green), blue: channel(blue), alpha: 1)
    }
}

extension AgentControl {
    var statusColor: NSColor { rgb?.screenColor ?? .secondaryLabelColor }
}

struct AgentPanel: View {
    @ObservedObject var control: AgentControl
    @ObservedObject var toastSettings: ToastSettings
    @ObservedObject var languageSettings: LanguageSettings

    private var language: AppLanguage { languageSettings.language }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: control.symbolName)
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(Color(nsColor: control.statusColor))
                    .frame(width: 46, height: 46)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
                VStack(alignment: .leading, spacing: 3) {
                    Text(language.appTitle).font(.system(size: 18, weight: .semibold))
                    Text(control.paused ? language.pausedMode : language.monitorMode)
                        .font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if control.busy { ProgressView().controlSize(.small) }
            }

            HStack(spacing: 8) {
                Circle().fill(Color(nsColor: control.statusColor)).frame(width: 8, height: 8)
                Text(control.colorDescription(in: language))
                    .font(.system(size: 13, weight: .medium))
            }

            HStack(spacing: 10) {
                Button {
                    Task { await control.setEnabled(true) }
                } label: {
                    Label(language.on, systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).tint(.accentColor)
                .accessibilityIdentifier("monitor-resume")

                Button {
                    Task { await control.setEnabled(false) }
                } label: {
                    Label(language.off, systemImage: "pause.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("monitor-pause")
            }
            .controlSize(.large)
            .disabled(control.busy)

            if !control.paused {
                Divider()
                Text(language.conversations)
                    .font(.system(size: 12, weight: .semibold))
                if control.conversations.isEmpty {
                    Text(language.noConversations)
                        .font(.system(size: 11)).foregroundStyle(.secondary)
                } else {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(control.conversations) { conversation in
                                HStack(spacing: 8) {
                                    Circle()
                                        .fill(Color(nsColor: conversation.state.color(at: Date(timeIntervalSince1970: 0)).screenColor))
                                        .frame(width: 8, height: 8)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(conversation.name)
                                            .font(.system(size: 11, weight: .medium))
                                            .lineLimit(1).truncationMode(.middle)
                                        Text(conversation.statusText(in: language))
                                            .font(.system(size: 10)).foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                }
                            }
                        }
                    }
                    .frame(maxHeight: 150)
                }
            }

            Divider()
            Text(language.text("הגדרות", "Settings"))
                .font(.system(size: 12, weight: .semibold))
            Picker(language.language, selection: $languageSettings.language) {
                ForEach(AppLanguage.allCases) { choice in
                    Text(choice.displayName).tag(choice)
                }
            }
            .pickerStyle(.menu)
            .accessibilityIdentifier("app-language")

            Toggle(language.notifications, isOn: $toastSettings.enabled)
                .toggleStyle(.switch).controlSize(.small)
                .accessibilityIdentifier("status-toasts")
            Text(language.notificationHint)
                .font(.system(size: 10)).foregroundStyle(.secondary)

            if let error = control.error {
                Text(error)
                    .font(.system(size: 11)).foregroundStyle(.red).lineLimit(4)
            } else {
                Text(language.offHint)
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }

            Divider()
            HStack {
                Text(language.menuHint)
                    .font(.system(size: 10)).foregroundStyle(.tertiary)
                Spacer()
                Button(language.close) { NSApplication.shared.terminate(nil) }
                    .buttonStyle(.plain).font(.system(size: 11)).foregroundStyle(.secondary)
                    .help(language.closeHint)
            }
        }
        .padding(20)
        .frame(width: 340)
        .environment(\.layoutDirection, language.layoutDirection)
    }
}
