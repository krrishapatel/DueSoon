import Foundation
import Observation
import WidgetKit

/// Single source of truth for the app. Every mutation goes through `update` so it is
/// persisted to the App Group, widgets reload, and reminders stay in sync.
@MainActor @Observable
final class DueStore {
    static let shared = DueStore()

    private(set) var state: AppState
    var isRefreshing = false
    var lastError: String?

    static let freeFeedLimit = 1
    static let freeReminderLimit = 1

    init() {
        let args = CommandLine.arguments
        if args.contains("-demo") {
            state = DemoData.make()
        } else {
            state = SharedStorage.load()
        }
        if args.contains("-pro") { state.subscribed = true }
    }

    func update(rescheduleReminders: Bool = false, _ change: (inout AppState) -> Void) {
        change(&state)
        SharedStorage.save(state)
        WidgetCenter.shared.reloadAllTimelines()
        if rescheduleReminders {
            let snapshot = state
            Task { await NotificationScheduler.reschedule(for: snapshot) }
        }
    }

    // MARK: Feeds

    var canAddFeed: Bool { state.isPro || state.feeds.filter { $0.url != "demo" }.count < Self.freeFeedLimit }

    /// Validates by actually fetching before saving, so a bad link fails immediately.
    func addFeed(url: String, name: String? = nil) async throws {
        let feed = Feed(name: name ?? FeedFetcher.suggestedName(for: url), url: url)
        let items = try await FeedFetcher.fetch(feed)
        update(rescheduleReminders: true) { s in
            // Connecting a real feed replaces the demo semester.
            if s.feeds.contains(where: { $0.url == "demo" }) {
                s.feeds.removeAll { $0.url == "demo" }
                s.items.removeAll { $0.feedID == DemoData.feedID }
                s.done.removeAll()
                s.courses.removeAll()
            }
            s.feeds.append(feed)
            s.items.append(contentsOf: items)
            s.registerNewCourses()
            s.lastRefresh = .now
        }
    }

    func removeFeed(_ feed: Feed) {
        update(rescheduleReminders: true) { s in
            s.feeds.removeAll { $0.id == feed.id }
            s.items.removeAll { $0.feedID == feed.id }
        }
    }

    func refreshAll() async {
        let feeds = state.feeds.filter { $0.url != "demo" }   // demo data has nothing to fetch
        guard !isRefreshing, !feeds.isEmpty else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        var fresh: [UUID: [DueItem]] = [:]
        var failures: [String] = []
        await withTaskGroup(of: (Feed, Result<[DueItem], Error>).self) { group in
            for feed in feeds {
                group.addTask {
                    do { return (feed, .success(try await FeedFetcher.fetch(feed))) }
                    catch { return (feed, .failure(error)) }
                }
            }
            for await (feed, result) in group {
                switch result {
                case .success(let items): fresh[feed.id] = items
                case .failure: failures.append(feed.name)
                }
            }
        }

        lastError = failures.isEmpty ? nil : "Couldn't refresh \(failures.joined(separator: ", ")). Showing saved deadlines."
        update(rescheduleReminders: true) { s in
            // Replace only feeds that loaded; keep the last good copy of any that failed.
            s.items.removeAll { fresh[$0.feedID] != nil }
            s.items.append(contentsOf: fresh.values.flatMap { $0 })
            // Drop completion marks for items that no longer exist.
            let ids = Set(s.items.map(\.id))
            s.done = s.done.filter { ids.contains($0) }
            s.registerNewCourses()
            s.lastRefresh = .now
        }
    }

    // MARK: Items

    func toggleDone(_ item: DueItem) {
        update(rescheduleReminders: true) { s in
            if s.done.contains(item.id) { s.done.remove(item.id) } else { s.done.insert(item.id) }
        }
    }

    func isDone(_ item: DueItem) -> Bool { state.done.contains(item.id) }

    // MARK: Courses

    var courseKeys: [String] {
        Set(state.items.filter(state.shows).map(\.course)).sorted { state.displayName(for: $0) < state.displayName(for: $1) }
    }

    func setCourse(_ key: String, _ change: (inout CourseSettings) -> Void) {
        update(rescheduleReminders: true) { s in
            var c = s.settings(for: key)
            change(&c)
            s.courses[key] = c
        }
    }

    // MARK: Settings

    func setReminderOffsets(_ offsets: [Int]) {
        update(rescheduleReminders: true) { $0.reminderOffsets = Array(Set(offsets)).sorted(by: >) }
    }

    func setSubscribed(_ subscribed: Bool) {
        guard state.subscribed != subscribed else { return }
        update(rescheduleReminders: true) { s in
            s.subscribed = subscribed
            if !s.isPro && s.reminderOffsets.count > Self.freeReminderLimit {
                s.reminderOffsets = Array(s.reminderOffsets.prefix(Self.freeReminderLimit))
            }
        }
    }

    func loadDemo() {
        let wasSubscribed = state.subscribed
        update(rescheduleReminders: true) { s in
            s = DemoData.make()
            s.subscribed = wasSubscribed
        }
    }

    func resetAll() {
        update(rescheduleReminders: true) { $0 = AppState() }
    }
}
