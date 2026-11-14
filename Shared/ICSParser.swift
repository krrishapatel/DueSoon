import Foundation

/// Minimal, dependency-free iCalendar (RFC 5545) parser tuned for LMS feeds.
/// Canvas, Blackboard, Moodle and Brightspace all export assignment due dates as VEVENTs.
enum ICSParser {
    struct RawEvent {
        var uid: String?
        var summary: String?
        var description: String?
        var url: String?
        var start: Date?
        var isAllDay = false
        var categories: String?
    }

    static func parse(_ text: String, feed: Feed) -> [DueItem] {
        events(in: text).compactMap { item(from: $0, feed: feed) }
    }

    static func events(in text: String) -> [RawEvent] {
        var result: [RawEvent] = []
        var current: RawEvent?
        for line in unfold(text) {
            if line == "BEGIN:VEVENT" { current = RawEvent(); continue }
            if line == "END:VEVENT" { if let c = current { result.append(c) }; current = nil; continue }
            guard current != nil, let colon = firstUnquotedColon(line) else { continue }

            let head = String(line[..<colon])
            let value = String(line[line.index(after: colon)...])
            var parts = head.split(separator: ";").map(String.init)
            let name = parts.removeFirst().uppercased()
            var params: [String: String] = [:]
            for p in parts {
                let kv = p.split(separator: "=", maxSplits: 1).map(String.init)
                if kv.count == 2 { params[kv[0].uppercased()] = kv[1].trimmingCharacters(in: CharacterSet(charactersIn: "\"")) }
            }

            switch name {
            case "UID": current?.uid = value
            case "SUMMARY": current?.summary = unescape(value)
            case "DESCRIPTION": current?.description = unescape(value)
            case "URL": current?.url = value
            case "CATEGORIES": current?.categories = unescape(value)
            case "DTSTART":
                let allDay = params["VALUE"] == "DATE" || (value.count == 8 && !value.contains("T"))
                current?.isAllDay = allDay
                current?.start = parseDate(value, tzid: params["TZID"], allDay: allDay)
            case "DUE": // VTODO-style feeds
                if current?.start == nil { current?.start = parseDate(value, tzid: params["TZID"], allDay: false) }
            default: break
            }
        }
        return result
    }

    static func item(from e: RawEvent, feed: Feed) -> DueItem? {
        guard let start = e.start, var title = e.summary?.trimmingCharacters(in: .whitespaces), !title.isEmpty else { return nil }
        let uid = e.uid ?? "\(title)-\(start.timeIntervalSince1970)"

        // Canvas: "HW 4 [CIS 1210 001 Fall 2026]" — course in trailing brackets.
        var course = e.categories ?? feed.name
        if let open = title.lastIndex(of: "["), title.hasSuffix("]") {
            let inner = title[title.index(after: open)..<title.index(before: title.endIndex)]
            if !inner.isEmpty {
                course = String(inner).trimmingCharacters(in: .whitespaces)
                title = String(title[..<open]).trimmingCharacters(in: .whitespaces)
            }
        }

        // Canvas marks calendar events (lectures, office hours) with "calendar-event" UIDs;
        // everything else in an LMS feed is treated as something due.
        let kind: DueItem.Kind = uid.lowercased().contains("calendar-event") ? .event : .assignment

        var link = e.url
        if link == nil, let d = e.description, let r = d.range(of: #"https?://\S+"#, options: .regularExpression) {
            link = String(d[r])
        }

        // All-day items are "due" at the end of that day, which is what students expect.
        let due = e.isAllDay ? Calendar.current.date(bySettingHour: 23, minute: 59, second: 0, of: start) ?? start : start

        return DueItem(id: "\(feed.id.uuidString)|\(uid)", feedID: feed.id, title: title,
                       course: course, due: due, isAllDay: e.isAllDay, link: link, kind: kind)
    }

    // MARK: Helpers

    /// RFC 5545 line unfolding: CRLF followed by a space/tab continues the previous line.
    static func unfold(_ text: String) -> [String] {
        var lines: [String] = []
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for raw in normalized.split(separator: "\n", omittingEmptySubsequences: false) {
            if let first = raw.first, (first == " " || first == "\t"), !lines.isEmpty {
                lines[lines.count - 1] += raw.dropFirst()
            } else {
                lines.append(String(raw))
            }
        }
        return lines.filter { !$0.isEmpty }
    }

    private static func firstUnquotedColon(_ s: String) -> String.Index? {
        var inQuotes = false
        for i in s.indices {
            if s[i] == "\"" { inQuotes.toggle() }
            if s[i] == ":" && !inQuotes { return i }
        }
        return nil
    }

    static func unescape(_ s: String) -> String {
        s.replacingOccurrences(of: "\\n", with: "\n")
            .replacingOccurrences(of: "\\N", with: "\n")
            .replacingOccurrences(of: "\\,", with: ",")
            .replacingOccurrences(of: "\\;", with: ";")
            .replacingOccurrences(of: "\\\\", with: "\\")
    }

    static func parseDate(_ value: String, tzid: String?, allDay: Bool) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        if allDay {
            f.dateFormat = "yyyyMMdd"
            f.timeZone = .current
            return f.date(from: String(value.prefix(8)))
        }
        if value.hasSuffix("Z") {
            f.timeZone = TimeZone(identifier: "UTC")
            f.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
        } else {
            f.timeZone = tzid.flatMap(TimeZone.init(identifier:)) ?? .current
            f.dateFormat = "yyyyMMdd'T'HHmmss"
        }
        return f.date(from: value)
    }
}
