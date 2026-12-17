import Foundation
import Observation
import WidgetKit

@MainActor
@Observable
final class CounterStore {
    private let schedule = ResetSchedule()
    private var snapshot: CounterSnapshot?
    var storageFailed = false

    var counters: [Counter] { snapshot?.counters ?? [] }

    init() {
        _ = refresh()
    }

    func refresh(at now: Date = .now) -> Date {
        let day = schedule.day(at: now)
        modify(on: day) { $0.resetIfNeeded(on: day) }
        return schedule.nextReset(after: now)
    }

    func increment(_ id: Counter.ID) {
        let day = schedule.day(at: .now)
        modify(on: day) { $0.increment(id, on: day) }
    }

    func add(label: String, icon: CounterIcon?) -> Counter.ID? {
        let counter = Counter(label: label, icon: icon)
        return modify(on: schedule.day(at: .now)) {
            $0.counters.append(counter)
            return true
        } ? counter.id : nil
    }

    func update(_ id: Counter.ID, label: String, icon: CounterIcon?) -> Bool {
        modify(on: schedule.day(at: .now)) { snapshot in
            guard let index = snapshot.counters.firstIndex(where: { $0.id == id }),
                  snapshot.counters[index].label != label || snapshot.counters[index].icon != icon else { return false }
            snapshot.counters[index].label = label
            snapshot.counters[index].icon = icon
            return true
        }
    }

    func delete(_ id: Counter.ID) {
        modify(on: schedule.day(at: .now)) { snapshot in
            guard let index = snapshot.counters.firstIndex(where: { $0.id == id }) else { return false }
            snapshot.counters.remove(at: index)
            return true
        }
    }

    @discardableResult
    private func modify(on day: Int, _ mutate: (inout CounterSnapshot) -> Bool) -> Bool {
        do {
            let repository = try CounterRepository.shared()
            let result = try repository.update(
                initial: repository.legacySnapshot(from: .standard) ?? repository.readLegacyShared()
                    ?? CounterSnapshot(day: day, counters: [Counter(label: "Counter", icon: .tally)]),
                mutate
            )
            if snapshot != result.snapshot { snapshot = result.snapshot }
            if result.changed {
                WidgetCenter.shared.reloadTimelines(ofKind: ShuffleComplication.kind)
            }
            return true
        } catch {
            CounterRepository.report(error)
            storageFailed = true
            return false
        }
    }
}
