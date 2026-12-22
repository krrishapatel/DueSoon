import Foundation

/// A calendar feed the student pasted in (Canvas, Blackboard, Moodle, Brightspace, …).
struct Feed: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var name: String
    var url: String
}

/// One thing that's due (an assignment) or happening (an event), parsed from a feed.
struct DueItem: Codable, Identifiable, Hashable {
    enum Kind: String, Codable { case assignment, event }

    var id: String          // "<feedID>|<ICS UID>" — stable across refreshes
    var feedID: UUID
    var title: String
    var course: String      // raw course key, e.g. "CIS 1210 001 Fall 2026"
    var due: Date
    var isAllDay: Bool
    var link: String?
    var kind: Kind

    /// Instructors sometimes post exams as plain calendar events, so those are always shown.
    var isExam: Bool {
        title.range(of: #"\b(exam|midterm|quiz|test|final)\b"#, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Assignments get reminders, and so do exams posted as calendar events.
    var getsReminders: Bool { kind == .assignment || isExam }

    /// The time reminders count back from. An exam posted without a time would otherwise
    /// count back from 11:59 PM, so it uses 9 AM on the day.
    var reminderAnchor: Date {
        guard kind == .event, isAllDay else { return due }
        return Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: due) ?? due
    }
}

/// Per-course customization the student controls.
struct CourseSettings: Codable, Hashable {
    var displayName: String?
    var colorIndex: Int
    var muted: Bool = false     // no reminders
    var hidden: Bool = false    // not shown at all
}

/// Launch pricing. While this is true every feature is unlocked and the paywall is hidden.
/// Set it to false to bring back the free and Pro tiers.
enum Pricing {
    static let everythingFree = true
}

/// Everything the app persists. Also read by the widget via the shared App Group container.
struct AppState: Codable {
    var feeds: [Feed] = []
    var items: [DueItem] = []
    var done: Set<String> = []
    var courses: [String: CourseSettings] = [:]
    var reminderOffsets: [Int] = [1440]     // minutes before due
    var lastRefresh: Date?
    var subscribed: Bool = false
    var onboarded: Bool = false
    var showEvents: Bool = false

    init() {}

    // Tolerant decoding so adding fields in future versions never wipes user data.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        feeds = try c.decodeIfPresent([Feed].self, forKey: .feeds) ?? []
        items = try c.decodeIfPresent([DueItem].self, forKey: .items) ?? []
        done = try c.decodeIfPresent(Set<String>.self, forKey: .done) ?? []
        courses = try c.decodeIfPresent([String: CourseSettings].self, forKey: .courses) ?? [:]
        reminderOffsets = try c.decodeIfPresent([Int].self, forKey: .reminderOffsets) ?? [1440]
        lastRefresh = try c.decodeIfPresent(Date.self, forKey: .lastRefresh)
        subscribed = try c.decodeIfPresent(Bool.self, forKey: .subscribed) ?? false
        onboarded = try c.decodeIfPresent(Bool.self, forKey: .onboarded) ?? false
        showEvents = try c.decodeIfPresent(Bool.self, forKey: .showEvents) ?? false
    }

    // MARK: Derived

    var isPro: Bool { Pricing.everythingFree || subscribed }

    func settings(for course: String) -> CourseSettings {
        courses[course] ?? CourseSettings(colorIndex: course.unicodeScalars.reduce(0) { $0 &+ Int($1.value) } % Palette.count)
    }

    func displayName(for course: String) -> String {
        if let n = settings(for: course).displayName, !n.isEmpty { return n }
        return CourseNames.prettify(course)
    }

    /// Assignments and exams always count; other events only when the student turns them on.
    func shows(_ item: DueItem) -> Bool {
        showEvents || item.kind == .assignment || item.isExam
    }

    /// Items to show: not done, not hidden, events filtered per setting, sorted by due date.
    func visibleItems(includeDone: Bool = false, now: Date = .now) -> [DueItem] {
        let cutoff = now.addingTimeInterval(-7 * 86400)
        return items
            .filter { includeDone || !done.contains($0.id) }
            .filter { !settings(for: $0.course).hidden }
            .filter(shows)
            .filter { $0.due >= cutoff }
            .sorted { $0.due < $1.due }
    }

    func upcoming(limit: Int, now: Date = .now) -> [DueItem] {
        Array(visibleItems(now: now).filter { $0.due >= now }.prefix(limit))
    }

    /// Assigns a stable color to any course we haven't seen before.
    mutating func registerNewCourses() {
        let used = Set(courses.values.map(\.colorIndex))
        var next = 0
        for course in Set(items.map(\.course)).sorted() where courses[course] == nil {
            while used.contains(next % Palette.count) && next < Palette.count * 2 { next += 1 }
            courses[course] = CourseSettings(colorIndex: next % Palette.count)
            next += 1
        }
    }
}

enum CourseNames {
    /// "CIS-1210-001 202630" → "CIS 1210", "BAN_CIS-4000-001 202630" → "CIS 4000";
    /// leaves human-readable names alone.
    static func prettify(_ raw: String) -> String {
        let raw = raw.replacingOccurrences(of: #"^[A-Z]{2,4}_(?=[A-Z]{2,5}[\s\-_]?\d{3})"#, with: "", options: .regularExpression)
        let pattern = #"^([A-Z]{2,5})[\s\-_]?(\d{3,4})"#
        if let r = raw.range(of: pattern, options: .regularExpression) {
            let match = String(raw[r])
            let letters = match.prefix { $0.isLetter }
            let digits = match.filter(\.isNumber)
            return "\(letters) \(digits)"
        }
        return raw
    }
}
