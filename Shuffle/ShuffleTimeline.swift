import Foundation

struct ShuffleEntry {
    let date: Date
    let counters: [Counter]

    fileprivate func reset(at date: Date) -> ShuffleEntry {
        ShuffleEntry(date: date, counters: counters.map { $0.displayingResetCount(true) })
    }
}

private extension Counter {
    func displayingResetCount(_ reset: Bool) -> Counter {
        guard reset else { return self }
        var counter = self
        counter.count = 0
        return counter
    }
}

struct ShuffleTimeline {
    private static let interval: TimeInterval = 15 * 60

    let entries: [ShuffleEntry]
    let reloadAfter: Date?

    init(
        snapshot: CounterSnapshot?,
        at now: Date,
        schedule: ResetSchedule = ResetSchedule(),
        capacity: Int = 1,
        upcomingSlots: Int = 32
    ) {
        guard let snapshot, let first = snapshot.counters.first else {
            entries = [ShuffleEntry(date: now, counters: [])]
            reloadAfter = nil
            return
        }

        let counters = snapshot.counters
        let expired = schedule.day(at: now) > snapshot.day
        let nextReset = schedule.nextReset(after: now)
        let cutoff = schedule.day(at: nextReset) > snapshot.day ? nextReset : nil

        if counters.count <= capacity {
            let current = ShuffleEntry(date: now, counters: counters)
            var entries = [expired ? current.reset(at: now) : current]
            if upcomingSlots > 0, !expired, let cutoff, counters.contains(where: { $0.count != 0 }) {
                entries.append(current.reset(at: cutoff))
            }
            self.entries = entries
            reloadAfter = nextReset
            return
        }

        let seed = withUnsafeBytes(of: first.id.uuid) { $0.loadUnaligned(as: UInt64.self) }
        let firstSlot = Int(floor(now.timeIntervalSinceReferenceDate / Self.interval))
        let slotsPerCycle = (counters.count - 1) / capacity + 1
        var entries: [ShuffleEntry] = []
        entries.reserveCapacity(upcomingSlots + 2)
        var order: [Int] = []
        var previousCycle: Int?
        for slot in firstSlot...(firstSlot + upcomingSlots) {
            let remainder = slot % slotsPerCycle
            let position = remainder < 0 ? remainder + slotsPerCycle : remainder
            let cycle = (slot - position) / slotsPerCycle
            if cycle != previousCycle {
                order = Self.order(count: counters.count, cycle: cycle, seed: seed)
                previousCycle = cycle
            }
            let date = slot == firstSlot ? now : Date(timeIntervalSinceReferenceDate: Double(slot) * Self.interval)
            if !expired, let cutoff, let previous = entries.last, previous.date < cutoff, cutoff < date {
                entries.append(previous.reset(at: cutoff))
            }

            let reset = expired || cutoff.map { date >= $0 } == true
            let start = position * capacity
            // Wrap the final batch to fill all columns without duplicating a counter in the batch.
            let visible = (0..<capacity).map { offset in
                let index = order[(start + offset) % counters.count]
                return counters[index].displayingResetCount(reset)
            }
            entries.append(ShuffleEntry(date: date, counters: visible))
        }
        self.entries = entries
        reloadAfter = entries.last!.date
    }

    private static func order(count: Int, cycle: Int, seed: UInt64) -> [Int] {
        // An absolute slot and counter-derived seed keep the order stable across reloads.
        if count == 2 { return seed.isMultiple(of: 2) ? [0, 1] : [1, 0] }
        func generator(for cycle: Int) -> ShuffleRandom {
            ShuffleRandom(state: seed &+ UInt64(truncatingIfNeeded: cycle) &* 0xD1342543DE82EF95)
        }

        var random = generator(for: cycle)
        var next = generator(for: cycle + 1)
        let first = Int.random(in: 0..<count, using: &random)
        let nextFirst = Int.random(in: 0..<count, using: &next)
        var order = Array(0..<count)
        order.swapAt(0, first)
        order[1...].shuffle(using: &random)
        if order[count - 1] == nextFirst {
            order.swapAt(count - 1, Int.random(in: 1..<(count - 1), using: &random))
        }
        return order
    }
}

private struct ShuffleRandom: RandomNumberGenerator {
    // SplitMix64 lets each cycle get its own deterministic shuffle.
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var value = state
        value = (value ^ (value >> 30)) &* 0xBF58476D1CE4E5B9
        value = (value ^ (value >> 27)) &* 0x94D049BB133111EB
        return value ^ (value >> 31)
    }
}
