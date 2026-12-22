import SwiftUI
import StoreKit

struct SettingsView: View {
    @Environment(DueStore.self) private var store
    @Environment(EntitlementManager.self) private var entitlements
    @State private var showPaywall = false
    @State private var showAddFeed = false
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            List {
                if !store.state.isPro {
                    Section {
                        Button { showPaywall = true } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "sparkles").font(.title2)
                                VStack(alignment: .leading) {
                                    Text("DueSoon Pro").font(.headline)
                                    Text("Bigger widgets, stacked reminders, unlimited feeds").font(.caption).opacity(0.9)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                            }
                            .foregroundStyle(.white)
                            .padding(.vertical, 6)
                        }
                        .listRowBackground(Palette.brandGradient)
                    }
                }

                Section {
                    ForEach(store.state.feeds) { feed in
                        VStack(alignment: .leading) {
                            Text(feed.name).font(.headline)
                            Text(feed.url == "demo" ? "Sample data" : feed.url)
                                .font(.caption).foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                        }
                        .swipeActions { Button("Remove", role: .destructive) { store.removeFeed(feed) } }
                    }
                    Button {
                        if store.canAddFeed { showAddFeed = true } else { showPaywall = true }
                    } label: {
                        Label(store.canAddFeed ? "Add calendar feed" : "Add another feed (Pro)", systemImage: "plus.circle.fill")
                    }
                    Button {
                        Task { await store.refreshAll() }
                    } label: {
                        HStack {
                            Label("Refresh now", systemImage: "arrow.clockwise")
                            Spacer()
                            if store.isRefreshing { ProgressView() }
                            else if let d = store.state.lastRefresh {
                                Text(d, style: .relative).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                } header: { Text("Calendar feeds") } footer: {
                    Text(store.state.isPro ? "Add as many as you like: a second school, a TA calendar, a club calendar."
                                            : "Free includes one feed. Pro adds more (a second school, a TA calendar, a club calendar).")
                }

                Section {
                    ForEach(store.state.reminderOffsets, id: \.self) { offset in
                        Text("\(NotificationScheduler.label(for: offset)) before")
                            .swipeActions {
                                if store.state.reminderOffsets.count > 1 {
                                    Button("Remove", role: .destructive) {
                                        store.setReminderOffsets(store.state.reminderOffsets.filter { $0 != offset })
                                    }
                                }
                            }
                    }
                    Menu {
                        ForEach(NotificationScheduler.offsetChoices.filter { !store.state.reminderOffsets.contains($0) }, id: \.self) { o in
                            Button("\(NotificationScheduler.label(for: o)) before") {
                                if store.state.isPro {
                                    store.setReminderOffsets(store.state.reminderOffsets + [o])
                                } else {
                                    store.setReminderOffsets([o])   // free: replace the single reminder
                                }
                            }
                        }
                    } label: {
                        Label(store.state.isPro ? "Add reminder" : "Change reminder", systemImage: "bell.badge")
                    }
                    Toggle("Show other calendar events (exams always show)", isOn: Binding(
                        get: { store.state.showEvents }, set: { v in store.update { $0.showEvents = v } }))
                } header: { Text("Reminders") } footer: {
                    Text(store.state.isPro ? "You'll be reminded about assignments and exams. Up to 60 reminders are scheduled at a time — the soonest first."
                                            : "Pro lets you stack reminders, e.g. 2 days before + morning of + 3 hours before.")
                }

                if !Pricing.everythingFree {
                    Section("Subscription") {
                        Button("Restore purchases") { Task { await entitlements.restore(store: store) } }
                        if store.state.isPro {
                            Link("Manage subscription", destination: URL(string: "https://apps.apple.com/account/subscriptions")!)
                        }
                    }
                }

                Section("Help") {
                    NavigationLink("How to find your feed link") { FeedHelpView() }
                    Button("Load demo semester") { store.loadDemo() }
                    Button("Reset everything", role: .destructive) { confirmReset = true }
                }

                Section {
                    Text("DueSoon reads only your calendar feed link. No school login, no tracking.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showAddFeed) {
                ZStack {
                    Palette.brandGradient.ignoresSafeArea()
                    ConnectFeedPage { showAddFeed = false }
                }
            }
            .confirmationDialog("Remove all feeds, deadlines and settings?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset", role: .destructive) { store.resetAll() }
            }
        }
    }
}

struct FeedHelpView: View {
    var body: some View {
        List {
            ForEach(LMS.allCases) { lms in
                Section(lms.rawValue) {
                    ForEach(Array(lms.steps.enumerated()), id: \.offset) { i, s in
                        Text("\(i + 1). \(s)")
                    }
                }
            }
            Section("Tips") {
                Text("The link usually ends in .ics. If it starts with webcal://, that's fine — paste it as is.")
                Text("Anyone with this link can see your deadlines, so don't post it publicly.")
            }
        }
        .navigationTitle("Find your feed link")
    }
}
