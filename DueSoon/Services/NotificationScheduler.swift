import Foundation
import UserNotifications

enum NotificationScheduler {
    /// iOS keeps at most 64 pending local notifications per app; leave some headroom.
    static let maxPending = 60

    static func requestPermission() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    /// Rebuilds every reminder from scratch. Cheap, and avoids drift when deadlines move.
    static func reschedule(for state: AppState) async {
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let now = Date()
        var pending: [(Date, DueItem, Int)] = []
        for item in state.visibleItems(now: now) where item.getsReminders && item.due > now {
            guard !state.settings(for: item.course).muted else { continue }
            for offset in state.reminderOffsets {
                let fire = item.reminderAnchor.addingTimeInterval(TimeInterval(-offset * 60))
                if fire > now { pending.append((fire, item, offset)) }
            }
        }
        pending.sort { $0.0 < $1.0 }

        for (fire, item, offset) in pending.prefix(maxPending) {
            let content = UNMutableNotificationContent()
            content.title = "\(state.displayName(for: item.course)): \(item.title)"
            // Worded for when the reminder arrives, not for when it was scheduled.
            let when = DueFormat.dueLabel(item.due, allDay: item.isAllDay, now: fire)
            content.body = item.kind == .assignment ? "Due \(when) — \(label(for: offset)) left." : "Coming up: \(when)."
            content.sound = .default
            content.threadIdentifier = item.course
            content.userInfo = ["itemID": item.id]
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: "due|\(item.id)|\(offset)", content: content, trigger: trigger))
        }
    }

    static func label(for minutes: Int) -> String {
        switch minutes {
        case ..<60: return "\(minutes) min"
        case 60: return "1 hour"
        case ..<1440: return "\(minutes / 60) hours"
        case 1440: return "1 day"
        default: return "\(minutes / 1440) days"
        }
    }

    static let offsetChoices: [Int] = [30, 60, 180, 360, 720, 1440, 2880, 4320, 10080]
}
