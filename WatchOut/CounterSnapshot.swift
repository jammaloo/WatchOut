import Foundation

struct Counter: Codable, Equatable, Identifiable {
    var id = UUID()
    var label: String
    var count = 0
    var icon: CounterIcon?

    var displayName: String { label.isEmpty ? (icon?.name ?? "Counter") : label }
}

struct CounterSnapshot: Codable, Equatable {
    var day: Int
    var counters: [Counter]

    @discardableResult
    mutating func resetIfNeeded(on day: Int) -> Bool {
        // A clock or time-zone change backward must not reset a day twice.
        guard day > self.day else { return false }
        self.day = day
        for index in counters.indices { counters[index].count = 0 }
        return true
    }

    mutating func increment(_ id: Counter.ID, on day: Int) -> Bool {
        guard let index = counters.firstIndex(where: { $0.id == id }) else { return false }
        resetIfNeeded(on: day)
        counters[index].count += 1
        return true
    }
}

enum ShuffleComplication {
    static let kind = "WatchOut.Shuffle"
}

struct ResetSchedule {
    private static let resetHour = 4
    private let calendar: Calendar

    init(timeZone: TimeZone = .autoupdatingCurrent) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        self.calendar = calendar
    }

    func day(at date: Date) -> Int {
        let today = calendar.startOfDay(for: date)
        let reset = calendar.date(bySettingHour: Self.resetHour, minute: 0, second: 0, of: today)!
        let day = date < reset ? calendar.date(byAdding: .day, value: -1, to: today)! : today
        return calendar.ordinality(of: .day, in: .era, for: day)!
    }

    func nextReset(after date: Date) -> Date {
        let time = DateComponents(hour: Self.resetHour, minute: 0, second: 0)
        return calendar.nextDate(after: date, matching: time, matchingPolicy: .nextTime)!
    }
}

// The tap belongs to the rendered entry, not whichever counter the clock selects now.
enum CounterLink {
    static func url(for id: Counter.ID) -> URL {
        URL(string: "watchout://counter/\(id.uuidString)")!
    }

    static func counterID(from url: URL) -> Counter.ID? {
        guard url.scheme == "watchout", url.host == "counter" else { return nil }
        return UUID(uuidString: String(url.path.dropFirst()))
    }
}
