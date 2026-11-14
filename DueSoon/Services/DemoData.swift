import Foundation

/// Realistic sample semester so the app (and App Store screenshots) look alive without a real feed.
enum DemoData {
    static let feedID = UUID(uuidString: "00000000-0000-0000-0000-00000000DE70")!

    static func make(now: Date = .now) -> AppState {
        var s = AppState()
        s.feeds = [Feed(id: feedID, name: "Demo semester", url: "demo")]
        s.onboarded = true
        s.lastRefresh = now

        let cal = Calendar.current
        func at(_ dayOffset: Int, _ hour: Int, _ minute: Int) -> Date {
            let day = cal.date(byAdding: .day, value: dayOffset, to: cal.startOfDay(for: now))!
            return cal.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }
        let rows: [(String, String, Date, DueItem.Kind)] = [
            ("Problem Set 6", "MATH 2400 001", now.addingTimeInterval(-3 * 3600), .assignment),
            ("Lab Report: Enzyme Kinetics", "BIOL 1101 002", now.addingTimeInterval(2 * 3600 + 40 * 60), .assignment),
            ("Homework 4: Graph Algorithms", "CIS 1210 001", at(0, 23, 59), .assignment),
            ("Reading Response 7", "WRIT 0020 304", at(1, 12, 0), .assignment),
            ("Recitation Quiz 5", "CHEM 1012 201", at(1, 23, 59), .assignment),
            ("Midterm Review Session", "BIOL 1101 002", at(2, 18, 0), .event),
            ("Discussion Post: Week 11", "PSYC 0001 401", at(2, 23, 59), .assignment),
            ("Project Milestone 2", "CIS 1210 001", at(4, 23, 59), .assignment),
            ("Problem Set 7", "MATH 2400 001", at(5, 17, 0), .assignment),
            ("Essay Draft 2", "WRIT 0020 304", at(6, 23, 59), .assignment),
            ("Midterm 2", "CHEM 1012 201", at(8, 19, 0), .event),
            ("Homework 5: Dynamic Programming", "CIS 1210 001", at(11, 23, 59), .assignment),
            ("Final Paper Proposal", "PSYC 0001 401", at(13, 23, 59), .assignment),
        ]
        s.items = rows.enumerated().map { i, r in
            DueItem(id: "\(feedID.uuidString)|demo-\(i)", feedID: feedID, title: r.0, course: r.1,
                    due: r.2, isAllDay: false, link: "https://example.edu/courses/demo", kind: r.3)
        }
        s.done = ["\(feedID.uuidString)|demo-0"]
        s.registerNewCourses()
        return s
    }
}
