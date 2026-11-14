import Foundation

enum FeedError: LocalizedError {
    case badURL, notACalendar, http(Int)
    var errorDescription: String? {
        switch self {
        case .badURL: return "That doesn't look like a link. Copy the full calendar feed URL."
        case .notACalendar: return "That link isn't a calendar feed. Make sure you copied the Calendar Feed link, not the page URL."
        case .http(let code): return "Couldn't load the feed (error \(code)). Check the link and try again."
        }
    }
}

enum FeedFetcher {
    /// webcal:// → https://, trims whitespace, adds a scheme if missing.
    static func normalize(_ input: String) -> URL? {
        var s = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("webcal://") { s = "https://" + s.dropFirst("webcal://".count) }
        if s.lowercased().hasPrefix("webcals://") { s = "https://" + s.dropFirst("webcals://".count) }
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        guard let url = URL(string: s), url.host != nil else { return nil }
        return url
    }

    static func fetch(_ feed: Feed, timeout: TimeInterval = 20) async throws -> [DueItem] {
        guard let url = normalize(feed.url) else { throw FeedError.badURL }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        req.setValue("text/calendar, */*", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession.shared.data(for: req)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw FeedError.http(http.statusCode)
        }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1),
              text.contains("BEGIN:VCALENDAR") else { throw FeedError.notACalendar }
        return ICSParser.parse(text, feed: feed)
    }

    /// Guesses a friendly name from the URL host ("canvas.upenn.edu" → "Canvas").
    static func suggestedName(for input: String) -> String {
        let host = normalize(input)?.host?.lowercased() ?? ""
        if host.contains("instructure") || host.contains("canvas") { return "Canvas" }
        if host.contains("blackboard") || host.contains("bb") { return "Blackboard" }
        if host.contains("moodle") { return "Moodle" }
        if host.contains("d2l") || host.contains("brightspace") { return "Brightspace" }
        if host.contains("google") { return "Google Calendar" }
        return "My classes"
    }
}
