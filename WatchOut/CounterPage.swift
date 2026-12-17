import SwiftUI

struct CounterPage: View {
    let counter: Counter
    let increment: () -> Void

    var body: some View {
        Button(action: increment) {
            VStack(spacing: 4) {
                if let icon = counter.icon {
                    Image(systemName: icon.rawValue)
                        .font(.title2.weight(.semibold))
                } else {
                    Text(counter.displayName)
                        .font(.headline)
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .minimumScaleFactor(0.65)
                }
                Text(counter.count, format: .number)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .monospacedDigit()
                    .foregroundStyle(.mint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.4)
                Label("Tap to add", systemImage: "plus")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(counter.displayName)
        .accessibilityValue(Text(counter.count, format: .number))
        .accessibilityHint("Adds one")
    }
}
