import Darwin
import Foundation
import OSLog

struct CounterRepository {
    private static let legacyKey = "counterSnapshot"
    private static let appGroup = "group.org.watchout.counter"
    private static let logger = Logger(subsystem: "org.watchout.counter", category: "storage")

    let directory: URL

    static func shared() throws -> Self {
        guard let directory = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroup) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return Self(directory: directory)
    }

    func read() throws -> CounterSnapshot? {
        if let snapshot = try readFile() { return snapshot }
        // Until the first write, the complication can still read data from older builds.
        return try readLegacyShared()
    }

    func update(
        initial: @autoclosure () throws -> CounterSnapshot?,
        _ mutate: (inout CounterSnapshot) -> Bool
    ) throws -> (snapshot: CounterSnapshot?, changed: Bool) {
        // Lock a separate file: atomically replacing the snapshot changes its inode.
        let lock = directory.appendingPathComponent("Counters.lock")
        let descriptor = open(lock.path, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
        guard descriptor >= 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else { throw POSIXError(.init(rawValue: errno) ?? .EIO) }

        let saved = try readFile()
        guard var snapshot = try saved ?? initial() else { return (nil, false) }
        let changed = mutate(&snapshot) || saved == nil
        if changed {
            try JSONEncoder().encode(snapshot).write(to: snapshotURL, options: .atomic)
        }
        return (snapshot, changed)
    }

    func legacySnapshot(from defaults: UserDefaults?) throws -> CounterSnapshot? {
        guard let data = defaults?.data(forKey: Self.legacyKey) else { return nil }
        return try JSONDecoder().decode(CounterSnapshot.self, from: data)
    }

    func increment(_ id: Counter.ID, at now: Date = .now, schedule: ResetSchedule = ResetSchedule()) throws {
        let day = schedule.day(at: now)
        _ = try update(initial: readLegacyShared()) { $0.increment(id, on: day) }
    }

    func readLegacyShared() throws -> CounterSnapshot? {
        try legacySnapshot(from: UserDefaults(suiteName: Self.appGroup))
    }

    static func report(_ error: Error) {
        logger.error("Counter storage failed: \(error.localizedDescription, privacy: .public)")
    }

    private var snapshotURL: URL { directory.appendingPathComponent("Counters.json") }

    private func readFile() throws -> CounterSnapshot? {
        do {
            return try JSONDecoder().decode(CounterSnapshot.self, from: Data(contentsOf: snapshotURL))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
    }
}
