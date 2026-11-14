import Foundation

/// Persists AppState as JSON in the App Group container so the widget can read it.
enum SharedStorage {
    static let appGroup = "group.com.duesoon.shared"

    static var fileURL: URL {
        let base = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("state.json")
    }

    static func load() -> AppState {
        guard let data = try? Data(contentsOf: fileURL) else { return AppState() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode(AppState.self, from: data)) ?? AppState()
    }

    static func save(_ state: AppState) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(state) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
