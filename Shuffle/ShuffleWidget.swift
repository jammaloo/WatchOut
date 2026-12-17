import SwiftUI
import WidgetKit

extension ShuffleEntry: TimelineEntry {}

private struct ShuffleProvider: TimelineProvider {
    func placeholder(in context: Context) -> ShuffleEntry {
        let water = Counter(label: "", count: 12, icon: .water)
        if context.family == .accessoryRectangular {
            return ShuffleEntry(date: .now, counters: [
                water,
                Counter(label: "Reading", count: 5, icon: CounterIcon(rawValue: "book.fill")),
                Counter(label: "Walking", count: 8, icon: CounterIcon(rawValue: "figure.walk")),
            ])
        }
        return ShuffleEntry(date: .now, counters: [water])
    }

    func getSnapshot(in context: Context, completion: @escaping (ShuffleEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            completion(makeTimeline(for: context.family, upcomingSlots: 0).entries[0])
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ShuffleEntry>) -> Void) {
        let plan = makeTimeline(for: context.family)
        completion(Timeline(entries: plan.entries, policy: plan.reloadAfter.map { .after($0) } ?? .never))
    }

    private func makeTimeline(for family: WidgetFamily, upcomingSlots: Int = 32) -> ShuffleTimeline {
        let snapshot: CounterSnapshot?
        do {
            snapshot = try CounterRepository.shared().read()
        } catch {
            CounterRepository.report(error)
            snapshot = nil
        }
        return ShuffleTimeline(
            snapshot: snapshot,
            at: .now,
            capacity: family == .accessoryRectangular ? 3 : 1,
            upcomingSlots: upcomingSlots
        )
    }
}

struct ShuffleComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ShuffleEntry

    var body: some View {
        Group {
            if let first = entry.counters.first {
                switch family {
                case .accessoryRectangular:
                    rectangular
                case .accessoryInline:
                    inline(first)
                        .accessibilityLabel(first.displayName)
                        .accessibilityValue(first.count.formatted())
                default:
                    counterAction(first) { circular(first) }
                }
            } else if family == .accessoryCircular {
                Image(systemName: "plus.circle")
                    .accessibilityLabel("Open WatchOut")
            } else {
                Label("Open WatchOut", systemImage: "plus.circle").lineLimit(1)
            }
        }
        .containerBackground(.clear, for: .widget)
        .widgetURL(entry.counters.first.map { CounterLink.url(for: $0.id) })
    }

    private var rectangular: some View {
        HStack(spacing: 4) {
            ForEach(entry.counters) { counter in
                counterAction(counter) {
                    VStack(spacing: 2) {
                        if let icon = counter.icon {
                            Image(systemName: icon.rawValue)
                                .font(.subheadline.weight(.semibold))
                        } else {
                            Text(counter.displayName)
                                .font(.caption2.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.6)
                        }
                        count(counter).font(.title3.bold())
                    }
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                    .background(.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                    .contentShape(Rectangle())
                }
            }
        }
    }

    private func counterAction<Content: View>(_ counter: Counter, @ViewBuilder content: () -> Content) -> some View {
        Group {
            if #available(watchOS 11.0, *) {
                Button(intent: IncrementCounterIntent(counter.id), label: content)
                    .accessibilityHint("Adds one")
            } else {
                Link(destination: CounterLink.url(for: counter.id), label: content)
            }
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityLabel(counter.displayName)
        .accessibilityValue(counter.count.formatted())
    }

    @ViewBuilder
    private func inline(_ counter: Counter) -> some View {
        if let icon = counter.icon {
            Label {
                Text(counter.count, format: .number)
            } icon: {
                Image(systemName: icon.rawValue)
            }
        } else {
            Text("\(counter.displayName): \(counter.count)")
        }
    }

    private func circular(_ counter: Counter) -> some View {
        VStack(spacing: 0) {
            if let icon = counter.icon {
                Image(systemName: icon.rawValue).font(.caption2.weight(.semibold))
            }
            count(counter).font(.title3.bold())
            if counter.icon == nil {
                Text(counter.displayName).font(.system(size: 9, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 4)
        .contentShape(Rectangle())
    }

    private func count(_ counter: Counter) -> some View {
        Text(counter.count, format: .number)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.45)
            .widgetAccentable()
            .invalidatableContent()
    }
}

@main
struct ShuffleWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ShuffleComplication.kind, provider: ShuffleProvider()) { entry in
            ShuffleComplicationView(entry: entry)
        }
        .configurationDisplayName("Shuffle")
        .description("Shows up to three counters and shuffles through the rest every 15 minutes.")
        .supportedFamilies([.accessoryRectangular, .accessoryCircular, .accessoryInline])
    }
}
