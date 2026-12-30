import SwiftUI
import UIKit
import UserNotifications

struct SettingsPanel: View {
    @EnvironmentObject private var model: Planner
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    if model.permission == .denied {
                        Button("Allow notifications in Settings") { systemSettings() }
                    } else if !model.allowed {
                        Button {
                            Task { await model.enable() }
                        } label: {
                            Label("Enable class reminders", systemImage: "bell.badge.fill").font(.headline)
                        }
                    } else {
                        Toggle("Class reminders", isOn: $model.preferences.enabled)
                        if model.bannersOff || model.permission == .provisional {
                            Button("Check banners in iPhone Settings") { systemSettings() }
                        }
                    }
                    if model.busy {
                        HStack { ProgressView(); Text("Checking reminders…") }
                    } else {
                        Text(model.status).font(.subheadline).foregroundStyle(.secondary)
                    }
                    if model.allowed && model.preferences.hasAlerts {
                        Button("Send a test in 6 seconds") { Task { await model.test() } }
                        if !model.testMessage.isEmpty {
                            Text(model.testMessage).font(.footnote).foregroundStyle(.secondary)
                        }
                        Button("Refresh schedule") { model.refresh() }
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Allow banners and Lock Screen alerts. Focus and Scheduled Summary can delay delivery. All times follow India Standard Time.")
                }
                Section {
                    Toggle("5 minutes before the end", isOn: $model.preferences.warnings)
                    Toggle("Next class when a period ends", isOn: $model.preferences.changes)
                    Toggle("Sound", isOn: $model.preferences.sound)
                    Toggle("Combine consecutive periods", isOn: $model.preferences.weekly)
                } header: {
                    Text("Timing")
                } footer: {
                    if model.preferences.weekly {
                        Text("Repeats weekly. Each consecutive lab, skill or honour block gets one warning and one end alert when both are enabled. No alerts inside the block.")
                    } else if model.preferences.usesWeekly {
                        Text("One alert type fits in a repeating week. Turn on both for the full set of period reminders.")
                    } else {
                        Text("Both alerts fire for every period, even during labs. iOS limits pending alerts, so open the app every few class days. Combine consecutive periods to repeat the whole week automatically.")
                    }
                }
                Section {
                    lab("Monday lab", choice: $model.preferences.mondayLab)
                    lab("Tuesday lab", choice: $model.preferences.tuesdayLab)
                    Picker("Elective", selection: $model.preferences.elective) {
                        Text("Both options").tag("choice")
                        Text("Pattern Recognition").tag("pattern")
                        Text("Data Privacy & Ethics").tag("privacy")
                    }
                } header: {
                    Text("My classes")
                } footer: {
                    Text("Your selections update Today, Week, Ask and future reminders. The second elective is printed as 412 in the grid and 25ADT41N in the subject list.")
                }
                Section {
                    HStack(spacing: 12) {
                        Emblem(size: 52)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(model.table.college).font(.headline)
                            Text("Semester IV · AD B · WAB 407").font(.caption)
                            Text("2026–27 · Effective 7 Dec 2026").font(.caption)
                        }
                    }
                } footer: {
                    Text("Personal timetable based on the supplied department sheet. Weekdays repeat, including holidays. Turn reminders off during vacations. Everything stays on your iPhone.")
                }
            }
            .scrollContentBackground(.hidden)
            .background { Aurora() }
            .navigationTitle("Classes & alerts").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }.tint(Ink.mint)
    }

    private func lab(_ name: String, choice: Binding<String>) -> some View {
        Picker(name, selection: choice) {
            Text("Both options").tag("lab")
            Text("ADS Lab").tag("ads")
            Text("DBMS Lab").tag("sql")
        }
    }
    private func systemSettings() {
        if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
    }
}
