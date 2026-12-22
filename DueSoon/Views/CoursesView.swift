import SwiftUI

struct CoursesView: View {
    @Environment(DueStore.self) private var store

    var body: some View {
        NavigationStack {
            List {
                if store.courseKeys.isEmpty {
                    ContentUnavailableView("No courses yet", systemImage: "books.vertical",
                                           description: Text("Connect a calendar feed in Settings."))
                }
                ForEach(store.courseKeys, id: \.self) { key in
                    let s = store.state.settings(for: key)
                    let open = store.state.items.filter { $0.course == key && $0.kind == .assignment && $0.due > .now && !store.state.done.contains($0.id) }
                    NavigationLink { CourseDetailView(key: key) } label: {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 6).fill(Palette.color(s.colorIndex)).frame(width: 8, height: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(store.state.displayName(for: key)).font(.headline)
                                    .foregroundStyle(s.hidden ? .secondary : .primary)
                                Text(open.isEmpty ? "Nothing upcoming" : "\(open.count) upcoming • next \(DueFormat.dueLabel(open.map(\.due).min()!))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if s.muted { Image(systemName: "bell.slash").foregroundStyle(.secondary) }
                            if s.hidden { Image(systemName: "eye.slash").foregroundStyle(.secondary) }
                        }
                    }
                }
            }
            .navigationTitle("Courses")
        }
    }
}

struct CourseDetailView: View {
    @Environment(DueStore.self) private var store
    let key: String
    @State private var name = ""

    var body: some View {
        let s = store.state.settings(for: key)
        let items = store.state.items.filter { $0.course == key && store.state.shows($0) }.sorted { $0.due < $1.due }
        List {
            Section("Name") {
                TextField(CourseNames.prettify(key), text: $name)
                    .onSubmit { store.setCourse(key) { $0.displayName = name.isEmpty ? nil : name } }
                Text(key).font(.caption).foregroundStyle(.secondary)
            }
            Section("Color") {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 8)) {
                    ForEach(0..<Palette.count, id: \.self) { i in
                        Circle().fill(Palette.color(i)).frame(width: 30, height: 30)
                            .overlay { if i == s.colorIndex { Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.white) } }
                            .onTapGesture { store.setCourse(key) { $0.colorIndex = i } }
                    }
                }
                .padding(.vertical, 4)
            }
            Section {
                Toggle("Reminders", isOn: Binding(get: { !s.muted }, set: { v in store.setCourse(key) { $0.muted = !v } }))
                Toggle("Show in Up Next & widgets", isOn: Binding(get: { !s.hidden }, set: { v in store.setCourse(key) { $0.hidden = !v } }))
            } footer: {
                Text("Hide courses you've dropped or that just clutter your feed (like club calendars).")
            }
            Section("All items (\(items.count))") {
                ForEach(items) { DueRow(item: $0) }
            }
        }
        .navigationTitle(store.state.displayName(for: key))
        .onAppear { name = s.displayName ?? "" }
        .onDisappear { store.setCourse(key) { $0.displayName = name.isEmpty ? nil : name } }
    }
}
