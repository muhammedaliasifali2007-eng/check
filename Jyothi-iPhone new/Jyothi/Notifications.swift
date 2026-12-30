import SwiftUI
import UserNotifications
import UIKit
import BackgroundTasks

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ app: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        BGTaskScheduler.shared.register(forTaskWithIdentifier: Planner.refreshID, using: .main) { task in
            Task { @MainActor in Planner.shared.handleBackground(task) }
        }
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}

@MainActor
final class Planner: ObservableObject {
    static let shared = Planner()
    static let refreshID = "app.jyothi.adb.timetable.refresh"
    static let storage = "jyothi.preferences.v1"
    @Published var preferences: Preferences {
        didSet {
            guard oldValue != preferences else { return }
            UserDefaults.standard.set(try? JSONEncoder().encode(preferences), forKey: Self.storage)
            refresh()
        }
    }
    @Published private(set) var permission: UNAuthorizationStatus = .notDetermined
    @Published private(set) var bannersOff = false
    @Published private(set) var status = "Reminders are off."
    @Published private(set) var busy = false
    @Published var testMessage = ""
    let table = Schedule.shared
    private let center = UNUserNotificationCenter.current()
    private var refreshAgain = false
    private var worker: Task<Void, Never>?
    private var failed = false

    private init() {
        let saved = UserDefaults.standard.data(forKey: Self.storage) ?? Data()
        preferences = (try? JSONDecoder().decode(Preferences.self, from: saved)) ?? Preferences()
    }

    var allowed: Bool { permission == .authorized || permission == .provisional || permission == .ephemeral }

    func enable() async {
        do {
            let granted = try await center.requestAuthorization(options: [.alert, .sound])
            preferences.enabled = granted
            refresh()
        } catch {
            status = "Permission request failed. \(error.localizedDescription)"
        }
    }

    // A single writer handles fast successive changes to the lab, sound and alert switches.
    func refresh() {
        if busy { refreshAgain = true; return }
        busy = true
        worker = Task {
            repeat {
                refreshAgain = false
                failed = false
                await reconcile()
            } while refreshAgain && !Task.isCancelled
            busy = false
        }
    }

    func handleBackground(_ task: BGTask) {
        refresh()
        guard let running = worker else { task.setTaskCompleted(success: false); return }
        task.expirationHandler = { running.cancel() }
        Task {
            await running.value
            task.setTaskCompleted(success: !running.isCancelled && !failed)
        }
    }

    // The system decides when to run this. The last local reminder is a fallback.
    private func planRefill(_ needed: Bool) {
        guard needed else {
            BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshID)
            return
        }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshID)
        request.earliestBeginDate = Date().addingTimeInterval(18 * 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    private func reconcile() async {
        let settings = await center.notificationSettings()
        permission = settings.authorizationStatus
        bannersOff = settings.alertSetting == .disabled || settings.notificationCenterSetting == .disabled
        let p = preferences
        planRefill(allowed && p.hasAlerts && (!p.usesWeekly || Date() < table.firstDay))
        let existing = await center.pendingNotificationRequests().filter { $0.identifier.hasPrefix("jec.") }
        guard allowed && p.hasAlerts else {
            center.removePendingNotificationRequests(withIdentifiers: existing.map(\.identifier))
            status = permission == .denied ? "Allow notifications in iPhone Settings." :
                (p.enabled ? "Choose at least one reminder." : "Reminders are off.")
            return
        }
        var plan = table.reminders(after: Date(), p)
        guard let last = plan.last else { status = "No classes scheduled."; return }
        if !last.weekly {
            plan.append(Reminder(id: "jec.refill", when: last.when.addingTimeInterval(60),
                                 title: "Refresh your timetable reminders",
                                 body: "Open Jyothi to schedule the next few days of alerts.", weekly: false))
        }
        let keep = Set(plan.map(\.id))
        let stale = existing.map(\.identifier).filter { !keep.contains($0) && $0 != "jec.test" }
        if !stale.isEmpty { center.removePendingNotificationRequests(withIdentifiers: stale) }
        let prior = Dictionary(uniqueKeysWithValues: existing.map { ($0.identifier, $0) })
        do {
            for item in plan {
                if refreshAgain || Task.isCancelled { return }
                let stamp = "\(item.title)|\(item.body)|\(item.components)|\(p.sound)"
                if let request = prior[item.id], (request.content.userInfo["version"] as? String) == stamp {
                    continue
                }
                let content = UNMutableNotificationContent()
                content.title = item.title
                content.body = item.body
                content.threadIdentifier = "jyothi-periods"
                content.userInfo = ["version": stamp]
                content.sound = p.sound ? .default : nil
                let trigger = UNCalendarNotificationTrigger(dateMatching: item.components, repeats: item.weekly)
                try await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: trigger))
            }
            let pending = await center.pendingNotificationRequests()
            let count = pending.filter { keep.contains($0.identifier) }.count
            guard count == plan.count else {
                failed = true
                status = "Only \(count) of \(plan.count) alerts were scheduled. Tap Refresh to retry."
                return
            }
            if last.weekly {
                status = "\(count) alerts repeat every week, Monday to Friday."
            } else {
                status = "\(count - 1) alerts through \(Campus.form(last.when, "EEE d MMM, h:mm a")) IST. Open the app every few class days to refill. We'll remind you when these run out."
            }
        } catch {
            failed = true
            status = "Couldn’t schedule every alert. \(error.localizedDescription) Tap Refresh to retry."
        }
    }

    func test() async {
        let content = UNMutableNotificationContent()
        let next = table.state(at: Date(), preferences).next
        content.title = "Test · \(next.title)"
        content.body = "\(next.label) · \(Campus.form(next.start, "EEE h:mm a")) · \(next.subject.teacher)"
        content.sound = preferences.sound ? .default : nil
        do {
            try await center.add(UNNotificationRequest(identifier: "jec.test", content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 6, repeats: false)))
            testMessage = "Test scheduled for \(Campus.form(Date().addingTimeInterval(6), "h:mm:ss a")) IST."
        } catch {
            testMessage = error.localizedDescription
        }
    }
}
