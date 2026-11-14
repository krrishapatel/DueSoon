import WidgetKit
import SwiftUI

struct DueEntry: TimelineEntry {
    let date: Date
    let items: [DueItem]
    let state: AppState
}

struct DueProvider: TimelineProvider {
    func placeholder(in context: Context) -> DueEntry {
        DueEntry(date: .now, items: Self.sample, state: AppState())
    }

    func getSnapshot(in context: Context, completion: @escaping (DueEntry) -> Void) {
        let state = SharedStorage.load()
        let items = state.upcoming(limit: 6)
        completion(DueEntry(date: .now, items: items.isEmpty && context.isPreview ? Self.sample : items, state: state))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DueEntry>) -> Void) {
        Task {
            var state = SharedStorage.load()
            // Keep the widget fresh even if the app hasn't been opened in a while.
            let stale = (state.lastRefresh ?? .distantPast).timeIntervalSinceNow < -45 * 60
            let feeds = state.feeds.filter { $0.url != "demo" }
            if stale && !feeds.isEmpty {
                var fresh: [UUID: [DueItem]] = [:]
                for feed in feeds {
                    if let items = try? await FeedFetcher.fetch(feed, timeout: 8) { fresh[feed.id] = items }
                }
                if !fresh.isEmpty {
                    state.items.removeAll { fresh[$0.feedID] != nil }
                    state.items.append(contentsOf: fresh.values.flatMap { $0 })
                    state.registerNewCourses()
                    state.lastRefresh = .now
                    SharedStorage.save(state)
                }
            }

            // One entry now, plus one at each upcoming due time so passed items drop off on schedule.
            let now = Date()
            let upcoming = state.upcoming(limit: 8, now: now)
            var dates = [now] + upcoming.prefix(4).map { $0.due.addingTimeInterval(1) }
            dates = Array(Set(dates)).sorted()
            let entries = dates.map { d in DueEntry(date: d, items: state.upcoming(limit: 6, now: d), state: state) }
            let next = min(upcoming.first?.due.addingTimeInterval(1) ?? .distantFuture, now.addingTimeInterval(60 * 60))
            completion(Timeline(entries: entries, policy: .after(next)))
        }
    }

    static let sample: [DueItem] = {
        let id = UUID()
        return [("Lab Report", "BIOL 1101", 3.0), ("Homework 4", "CIS 1210", 9.0), ("Reading Response", "WRIT 0020", 30.0)]
            .enumerated().map { i, r in
                DueItem(id: "\(i)", feedID: id, title: r.0, course: r.1, due: .now.addingTimeInterval(r.2 * 3600),
                        isAllDay: false, link: nil, kind: .assignment)
            }
    }()
}

// MARK: Views

struct DueWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DueEntry

    var body: some View {
        switch family {
        case .systemSmall: SmallView(entry: entry)
        case .systemMedium: entry.state.isPro ? AnyView(ListView(entry: entry, count: 3)) : AnyView(LockedView())
        case .systemLarge: entry.state.isPro ? AnyView(ListView(entry: entry, count: 6)) : AnyView(LockedView())
        case .accessoryRectangular: RectView(entry: entry)
        case .accessoryCircular: CircleView(entry: entry)
        case .accessoryInline: InlineView(entry: entry)
        default: SmallView(entry: entry)
        }
    }
}

private func color(_ entry: DueEntry, _ item: DueItem) -> Color {
    Palette.color(entry.state.settings(for: item.course).colorIndex)
}

struct SmallView: View {
    let entry: DueEntry
    var body: some View {
        if let next = entry.items.first {
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.state.displayName(for: next.course).uppercased())
                    .font(.caption2.weight(.bold)).foregroundStyle(color(entry, next))
                Text(next.title).font(.headline).lineLimit(3)
                Spacer(minLength: 0)
                Text(next.due, style: .relative)
                    .font(.system(.title3, design: .rounded).weight(.heavy))
                    .foregroundStyle(DueFormat.urgency(next.due, now: entry.date))
                    .minimumScaleFactor(0.7)
                Text(DueFormat.dueLabel(next.due, allDay: next.isAllDay, now: entry.date))
                    .font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            EmptyStateView()
        }
    }
}

struct ListView: View {
    let entry: DueEntry
    let count: Int
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Up Next").font(.headline)
                Spacer()
                Image(systemName: "calendar.badge.clock").foregroundStyle(Palette.brand)
            }
            if entry.items.isEmpty { EmptyStateView() }
            ForEach(entry.items.prefix(count)) { item in
                HStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: 2).fill(color(entry, item)).frame(width: 4)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title).font(.subheadline.weight(.semibold)).lineLimit(1)
                        Text(entry.state.displayName(for: item.course)).font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Text(DueFormat.countdown(to: item.due, now: entry.date))
                        .font(.caption.weight(.bold)).monospacedDigit()
                        .foregroundStyle(DueFormat.urgency(item.due, now: entry.date))
                }
                .frame(maxHeight: 36)
            }
            Spacer(minLength: 0)
        }
    }
}

struct LockedView: View {
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "lock.fill").font(.title2).foregroundStyle(Palette.brand)
            Text("Your whole week at a glance").font(.headline)
            Text("Unlock bigger widgets with DueSoon Pro").font(.caption).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }
}

struct EmptyStateView: View {
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "checkmark.seal.fill").font(.title).foregroundStyle(.green)
            Text("All caught up").font(.headline)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct RectView: View {
    let entry: DueEntry
    var body: some View {
        if let next = entry.items.first {
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.state.displayName(for: next.course)).font(.caption2.weight(.bold)).widgetAccentable()
                Text(next.title).font(.headline).lineLimit(1)
                Text(next.due, style: .relative).font(.caption)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            Label("All caught up", systemImage: "checkmark.seal")
        }
    }
}

struct CircleView: View {
    let entry: DueEntry
    var body: some View {
        let next24 = entry.items.filter { $0.due.timeIntervalSince(entry.date) < 86400 }.count
        ZStack {
            AccessoryWidgetBackground()
            VStack(spacing: 0) {
                Text("\(next24)").font(.title2.weight(.bold))
                Text("due").font(.caption2)
            }
        }
    }
}

struct InlineView: View {
    let entry: DueEntry
    var body: some View {
        if let next = entry.items.first {
            Text("\(Image(systemName: "calendar.badge.clock")) \(next.title) \(DueFormat.countdown(to: next.due, now: entry.date))")
        } else {
            Text("Nothing due")
        }
    }
}

// MARK: Widget

struct DueSoonWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "DueSoonWidget", provider: DueProvider()) { entry in
            DueWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
                .widgetURL(URL(string: "duesoon://upnext"))
        }
        .configurationDisplayName("Up Next")
        .description("Your next deadlines, counting down.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge,
                            .accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}

@main
struct DueSoonWidgetBundle: WidgetBundle {
    var body: some Widget { DueSoonWidget() }
}
