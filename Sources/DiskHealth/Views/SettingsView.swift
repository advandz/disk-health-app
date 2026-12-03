//
//  SettingsView.swift
//  Disk Health
//
//  Copyright © 2026 Advandz Technologies, LLC.
//

import SwiftUI

/// App settings, presented as a sheet on the main window (⌘,). The pane switcher mimics the icon
/// toolbar of a macOS Settings window.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pane: Pane = .monitoring

    /// The settings panes, in toolbar order.
    enum Pane: CaseIterable, Identifiable {
        case monitoring, display, updates
        var id: Self { self }
        var symbol: String {
            switch self {
            case .monitoring: "waveform.path.ecg"
            case .display: "thermometer.medium"
            case .updates: "arrow.triangle.2.circlepath"
            }
        }
        var title: LocalizedStringKey {
            switch self {
            case .monitoring: "Monitoring"
            case .display: "Display"
            case .updates: "Updates"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                ForEach(Pane.allCases) { item in
                    paneButton(item)
                }
            }
            .padding(.top, 14)
            .padding(.bottom, 8)
            Divider()
            Group {
                switch pane {
                case .monitoring: MonitoringSettings()
                case .display: DisplaySettings()
                case .updates: UpdateSettings()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }
                    .buttonStyle(.glassProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 540, height: 360)
        .onExitCommand { dismiss() }
    }

    /// One toolbar button: the pane's symbol above its title, in the accent colour when selected.
    private func paneButton(_ item: Pane) -> some View {
        Button { pane = item } label: {
            VStack(spacing: 3) {
                Image(systemName: item.symbol)
                    .font(.system(size: 20))
                    .frame(height: 24)
                Text(item.title).font(.caption)
            }
            .frame(minWidth: 72)
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .foregroundStyle(pane == item ? Color.accentColor : Color.secondary)
            .background(pane == item ? Color.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        // Plain buttons with our own selection highlight and no focus ring, to look like the native
        // Settings toolbar.
        .buttonStyle(.plain)
        .focusEffectDisabled()
        .accessibilityAddTraits(pane == item ? .isSelected : [])
    }
}

// MARK: - Panes

/// How often drives are read, and whether a worsening drive posts a notification.
private struct MonitoringSettings: View {
    @Environment(DriveStore.self) private var store

    var body: some View {
        @Bindable var store = store
        Form {
            Section {
                Picker("Refresh automatically", selection: $store.refreshInterval) {
                    Text("Off").tag(0.0)
                    Text("Every minute").tag(60.0)
                    Text("Every 5 minutes").tag(300.0)
                    Text("Every 15 minutes").tag(900.0)
                    Text("Every hour").tag(3600.0)
                }
                Toggle("Notify when a drive's health gets worse", isOn: $store.notificationsEnabled)
            } footer: {
                Text("Health history is stored locally in ~/Library/Application Support/DiskHealth. Nothing leaves this Mac.")
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
    }
}

/// Temperature unit and the simulated sample drives.
private struct DisplaySettings: View {
    @Environment(DriveStore.self) private var store
    @AppStorage("temperatureUnit") private var unitRaw = TemperatureUnit.celsius.rawValue

    var body: some View {
        @Bindable var store = store
        Form {
            Picker("Temperature unit", selection: $unitRaw) {
                ForEach(TemperatureUnit.allCases) { Text($0.label).tag($0.rawValue) }
            }
            Toggle("Show sample drives (simulated failure states)", isOn: $store.showSamples)
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
    }
}

/// Automatic update checks, the current version and when the last check happened.
private struct UpdateSettings: View {
    @AppStorage(Updater.Keys.checkAutomatically) private var checksForUpdates = true
    @AppStorage(Updater.Keys.lastCheck) private var lastUpdateCheck = 0.0

    var body: some View {
        Form {
            Toggle("Check for updates automatically", isOn: $checksForUpdates)
            LabeledContent {
                Button("Check Now") { Updater.shared.check(userInitiated: true) }
                    .disabled(!Updater.isAvailable)
            } label: {
                Text(verbatim: "Disk Health \(AppVersion.current)")
                Text(lastCheckedDescription)
            }
        }
        .formStyle(.grouped)
        .scrollDisabled(true)
    }

    private var lastCheckedDescription: String {
        guard lastUpdateCheck > 0 else { return String(localized: "Not checked yet") }
        let date = Date(timeIntervalSince1970: lastUpdateCheck)
        return String(localized: "Last checked \(date.formatted(.relative(presentation: .named)))")
    }
}
