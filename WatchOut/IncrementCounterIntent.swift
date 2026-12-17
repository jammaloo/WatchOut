import AppIntents
import Foundation

@available(watchOS 11.0, *)
struct IncrementCounterIntent: AppIntent {
    static let title: LocalizedStringResource = "Increment Counter"
    static let isDiscoverable = false

    @Parameter(title: "Counter ID") var counterID: String

    init() {}

    init(_ id: Counter.ID) {
        counterID = id.uuidString
    }

    func perform() async throws -> some IntentResult {
        if let id = UUID(uuidString: counterID) {
            try CounterRepository.shared().increment(id)
        }
        // WidgetKit reloads the timeline after the intent finishes.
        return .result()
    }
}
