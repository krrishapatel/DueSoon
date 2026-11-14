import SwiftUI

struct UpNextView: View {
    @Environment(DueStore.self) private var store
    @State private var showCompleted = false
    @State private var selected: DueItem?

    private struct Section_: Identifiable { let id: String; let items: [DueItem] }

    private var sections: [Section_] {
        let now = Date()
        let cal = Calendar.current
        let items = store.state.visibleItems(includeDone: showCompleted, now: now)
        var overdue: [DueItem] = [], today: [DueItem] = [], tomorrow: [DueItem] = []
        var week: [DueItem] = [], later: [DueItem] = []
        let weekEnd = cal.date(byAdding: .day, value: 7, to: cal.startOfDay(for: now))!
        for item in items {
            if item.due < now { if item.kind == .assignment { overdue.append(item) } }
            else if cal.isDateInToday(item.due) { today.append(item) }
            else if cal.isDateInTomorrow(item.due) { tomorrow.append(item) }
            else if item.due < weekEnd { week.append(item) }
            else { later.append(item) }
        }
        return [Section_(id: "Overdue", items: overdue), Section_(id: "Today", items: today),
                Section_(id: "Tomorrow", items: tomorrow), Section_(id: "This week", items: week),
                Section_(id: "Later", items: later)].filter { !$0.items.isEmpty }
    }

    var body: some View {
        NavigationStack {
            List {
                SummaryCard()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                if let err = store.lastError {
                    Label(err, systemImage: "wifi.exclamationmark")
                        .font(.footnote).foregroundStyle(.secondary)
                }

                if sections.isEmpty {
                    ContentUnavailableView("You're all caught up",
                                           systemImage: "checkmark.seal.fill",
                                           description: Text("Nothing due right now. Enjoy it."))
                        .listRowBackground(Color.clear)
                }

                ForEach(sections) { section in
                    Section {
                        ForEach(section.items) { item in
                            DueRow(item: item)
                                .contentShape(Rectangle())
                                .onTapGesture { selected = item }
                                .swipeActions(edge: .leading) {
                                    Button { withAnimation { store.toggleDone(item) } } label: {
                                        Label(store.isDone(item) ? "Undo" : "Done",
                                              systemImage: store.isDone(item) ? "arrow.uturn.backward" : "checkmark")
                                    }.tint(.green)
                                }
                        }
                    } header: {
                        HStack {
                            Text(section.id)
                            Spacer()
                            Text("\(section.items.count)")
                        }
                        .foregroundStyle(section.id == "Overdue" ? .red : .secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Up Next")
            .refreshable { await store.refreshAll() }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { withAnimation { showCompleted.toggle() } } label: {
                        Image(systemName: showCompleted ? "eye.fill" : "eye.slash")
                    }
                    .accessibilityLabel(showCompleted ? "Hide completed" : "Show completed")
                }
            }
            .sheet(item: $selected) { ItemDetailView(item: $0) }
        }
    }
}

/// Gradient header: what's the next thing and how much is on your plate.
struct SummaryCard: View {
    @Environment(DueStore.self) private var store

    var body: some View {
        let now = Date()
        let upcoming = store.state.upcoming(limit: 100, now: now).filter { $0.kind == .assignment }
        let next48 = upcoming.filter { $0.due.timeIntervalSince(now) < 48 * 3600 }.count
        let thisWeek = upcoming.filter { $0.due.timeIntervalSince(now) < 7 * 86400 }.count

        VStack(alignment: .leading, spacing: 14) {
            if let next = upcoming.first {
                Text("NEXT UP").font(.caption.weight(.bold)).opacity(0.8)
                Text(next.title).font(.title2.weight(.bold)).lineLimit(2)
                HStack {
                    Text(store.state.displayName(for: next.course))
                    Text("•")
                    Text(DueFormat.dueLabel(next.due, allDay: next.isAllDay))
                }
                .font(.subheadline).opacity(0.9)
                Text(next.due, style: .relative)
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .monospacedDigit()
            } else {
                Text("Nothing due").font(.title2.weight(.bold))
            }
            HStack(spacing: 12) {
                stat("\(next48)", "next 48h")
                stat("\(thisWeek)", "this week")
                stat("\(store.state.done.count)", "done")
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.brandGradient, in: RoundedRectangle(cornerRadius: 24))
        .padding(.vertical, 8)
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.title3.weight(.bold)).monospacedDigit()
            Text(label).font(.caption).opacity(0.85)
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))
    }
}

struct DueRow: View {
    @Environment(DueStore.self) private var store
    let item: DueItem

    var body: some View {
        let done = store.isDone(item)
        let color = Palette.color(store.state.settings(for: item.course).colorIndex)
        HStack(spacing: 12) {
            Button { withAnimation { store.toggleDone(item) } } label: {
                Image(systemName: done ? "checkmark.circle.fill" : (item.kind == .event ? "calendar" : "circle"))
                    .font(.title2)
                    .foregroundStyle(done ? .green : color)
            }
            .buttonStyle(.plain)
            .disabled(item.kind == .event)

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(.body.weight(.medium))
                    .strikethrough(done)
                    .foregroundStyle(done ? .secondary : .primary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(store.state.displayName(for: item.course))
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(color.opacity(0.15), in: Capsule())
                        .foregroundStyle(color)
                    Text(DueFormat.dueLabel(item.due, allDay: item.isAllDay))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 4)
            if !done {
                Text(DueFormat.countdown(to: item.due))
                    .font(.caption.weight(.bold)).monospacedDigit()
                    .foregroundStyle(DueFormat.urgency(item.due))
            }
        }
        .padding(.vertical, 4)
    }
}

struct ItemDetailView: View {
    @Environment(DueStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    let item: DueItem

    var body: some View {
        let color = Palette.color(store.state.settings(for: item.course).colorIndex)
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.state.displayName(for: item.course))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(color)
                        Text(item.title).font(.title2.weight(.bold))
                        Text(item.due.formatted(date: .complete, time: item.isAllDay ? .omitted : .shortened))
                            .foregroundStyle(.secondary)
                        Text(DueFormat.countdown(to: item.due))
                            .font(.headline).foregroundStyle(DueFormat.urgency(item.due))
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    if item.kind == .assignment {
                        Button {
                            store.toggleDone(item); dismiss()
                        } label: {
                            Label(store.isDone(item) ? "Mark as not done" : "Mark as done",
                                  systemImage: store.isDone(item) ? "arrow.uturn.backward" : "checkmark.circle.fill")
                        }
                    }
                    if let link = item.link, let url = URL(string: link) {
                        Button { openURL(url) } label: { Label("Open in browser", systemImage: "safari") }
                    }
                    ShareLink(item: "\(item.title) — due \(DueFormat.dueLabel(item.due, allDay: item.isAllDay))") {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
            }
            .navigationTitle("Details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
