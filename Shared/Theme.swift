import SwiftUI

enum Palette {
    static let colors: [Color] = [
        Color(red: 0.36, green: 0.42, blue: 0.98),  // indigo
        Color(red: 0.98, green: 0.45, blue: 0.35),  // coral
        Color(red: 0.16, green: 0.73, blue: 0.56),  // mint
        Color(red: 0.98, green: 0.71, blue: 0.20),  // amber
        Color(red: 0.71, green: 0.40, blue: 0.95),  // violet
        Color(red: 0.12, green: 0.66, blue: 0.90),  // sky
        Color(red: 0.95, green: 0.38, blue: 0.62),  // pink
        Color(red: 0.45, green: 0.62, blue: 0.30),  // olive
    ]
    static var count: Int { colors.count }
    static func color(_ index: Int) -> Color { colors[((index % count) + count) % count] }

    static let brand = Color(red: 0.36, green: 0.42, blue: 0.98)
    static let brandGradient = LinearGradient(
        colors: [Color(red: 0.36, green: 0.42, blue: 0.98), Color(red: 0.62, green: 0.38, blue: 0.96)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

enum DueFormat {
    /// "in 3h 20m", "in 2 days", "2h overdue"
    static func countdown(to date: Date, now: Date = .now) -> String {
        let secs = date.timeIntervalSince(now)
        let abs = Swift.abs(secs)
        let text: String
        if abs < 3600 { text = "\(max(1, Int(abs / 60)))m" }
        else if abs < 86400 {
            let h = Int(abs / 3600), m = Int(abs.truncatingRemainder(dividingBy: 3600) / 60)
            text = m > 0 && h < 6 ? "\(h)h \(m)m" : "\(h)h"
        } else {
            let d = Int((abs / 86400).rounded())
            text = d == 1 ? "1 day" : "\(d) days"
        }
        return secs >= 0 ? "in \(text)" : "\(text) overdue"
    }

    /// "Today 11:59 PM", "Tomorrow 9:00 AM", "Fri 11:59 PM", "Nov 28"
    static func dueLabel(_ date: Date, allDay: Bool = false, now: Date = .now) -> String {
        let cal = Calendar.current
        let time = allDay ? "" : " " + date.formatted(date: .omitted, time: .shortened)
        if cal.isDateInToday(date) { return "Today" + time }
        if cal.isDateInTomorrow(date) { return "Tomorrow" + time }
        if cal.isDateInYesterday(date) { return "Yesterday" + time }
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: date)).day ?? 0
        if days > 0 && days < 7 { return date.formatted(.dateTime.weekday(.abbreviated)) + time }
        return date.formatted(.dateTime.month(.abbreviated).day()) + time
    }

    static func urgency(_ date: Date, now: Date = .now) -> Color {
        let h = date.timeIntervalSince(now) / 3600
        if h < 0 { return .red }
        if h < 24 { return Color(red: 0.98, green: 0.45, blue: 0.35) }
        if h < 72 { return Color(red: 0.98, green: 0.71, blue: 0.20) }
        return .secondary
    }
}
