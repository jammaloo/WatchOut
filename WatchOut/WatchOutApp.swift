import SwiftUI

@main
struct WatchOutApp: App {
    var body: some Scene {
        WindowGroup { CounterPages() }
    }
}

private struct CounterPages: View {
    private enum Page: Hashable {
        case beforeFirst
        case counter(Counter.ID)
        case afterLast
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var store = CounterStore()
    @State private var selection: Page?
    @State private var managing = false
    @State private var clockRevision = 0

    var body: some View {
        NavigationStack {
            Group {
                if let first = store.counters.first, let last = store.counters.last {
                    pager(first: first, last: last)
                } else {
                    Button("Add a Counter", systemImage: "plus") { managing = true }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Manage counters", systemImage: "ellipsis.circle") { managing = true }
                }
            }
        }
        .onOpenURL { url in
            guard let id = CounterLink.counterID(from: url),
                  store.counters.contains(where: { $0.id == id }) else { return }
            selection = .counter(id)
            managing = false
        }
        .sheet(isPresented: $managing) {
            CounterSettings(store: store, done: { managing = false }) { id in
                selection = .counter(id)
                managing = false
            }
        }
        .alert("Couldn’t save or load counters", isPresented: $store.storageFailed) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: scenePhase) { _, _ in clockRevision += 1 }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemClockDidChange)) { _ in
            clockRevision += 1
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            clockRevision += 1
        }
        .task(id: clockRevision) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                let nextReset = store.refresh()
                do {
                    try await Task.sleep(for: .seconds(nextReset.timeIntervalSinceNow))
                } catch {
                    return
                }
            }
        }
        .tint(.mint)
    }

    private func pager(first: Counter, last: Counter) -> some View {
        let counters = store.counters
        let wraps = counters.count > 1
        let selectedIndex: Int = switch selection {
        case .beforeFirst: counters.count - 1
        case .counter(let id): counters.firstIndex(where: { $0.id == id }) ?? 0
        default: 0
        }

        return TabView(selection: Binding(
            get: { selection ?? .counter(first.id) },
            set: { selection = $0 }
        )) {
            if wraps {
                page(last).tag(Page.beforeFirst)
            }
            ForEach(counters) { counter in
                page(counter).tag(Page.counter(counter.id))
            }
            if wraps {
                page(first).tag(Page.afterLast)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .onChange(of: selection) { _, newPage in
            // The extra page completes a normal swipe. Jump to its identical real page.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                switch newPage {
                case .beforeFirst: selection = .counter(last.id)
                case .afterLast: selection = .counter(first.id)
                default: break
                }
            }
        }
        .onChange(of: counters.map(\.id)) { _, ids in
            if case .counter(let id) = selection, !ids.contains(id) {
                selection = .counter(first.id)
            }
        }
        .overlay(alignment: .bottom) {
            if wraps {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        ForEach(counters.indices, id: \.self) { index in
                            Circle()
                                .fill(index == selectedIndex ? Color.primary : Color.secondary.opacity(0.5))
                                .frame(width: 4, height: 4)
                        }
                    }
                    Text("\(selectedIndex + 1) / \(counters.count)")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }

    private func page(_ counter: Counter) -> some View {
        CounterPage(counter: counter) { store.increment(counter.id) }
    }
}

private struct CounterSettings: View {
    let store: CounterStore
    let done: () -> Void
    let select: (Counter.ID) -> Void

    var body: some View {
        NavigationStack {
            List {
                NavigationLink {
                    CounterEditor(title: "New Counter", label: "", icon: .tally) { label, icon in
                        if let id = store.add(label: label, icon: icon) { select(id) }
                    }
                } label: {
                    Label("Add Counter", systemImage: "plus")
                }
                ForEach(store.counters) { counter in
                    NavigationLink {
                        CounterEditor(title: "Edit Counter", label: counter.label, icon: counter.icon) { label, icon in
                            if store.update(counter.id, label: label, icon: icon) { select(counter.id) }
                        } delete: {
                            store.delete(counter.id)
                        }
                    } label: {
                        if let icon = counter.icon {
                            Label(counter.displayName, systemImage: icon.rawValue)
                        } else {
                            Text(counter.displayName)
                        }
                    }
                }
            }
            .navigationTitle("Counters")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", action: done)
                }
            }
        }
    }
}

private struct CounterEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var label: String
    @State private var icon: CounterIcon?
    @State private var choosingIcon = false
    @State private var confirmingDelete = false
    let title: String
    let save: (String, CounterIcon?) -> Void
    let delete: (() -> Void)?

    init(title: String, label: String, icon: CounterIcon?, save: @escaping (String, CounterIcon?) -> Void, delete: (() -> Void)? = nil) {
        self.title = title
        self._label = State(initialValue: label)
        self._icon = State(initialValue: icon)
        self.save = save
        self.delete = delete
    }

    var body: some View {
        let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
        Form {
            Button {
                choosingIcon = true
            } label: {
                Label("Icon: \(icon?.name ?? "Name only")", systemImage: icon?.rawValue ?? "textformat")
            }
            TextField(icon == nil ? "Name" : "Optional name", text: $label)
            Button("Save") { save(trimmedLabel, icon) }
                .disabled(trimmedLabel.isEmpty && icon == nil)
            if let delete {
                Button("Delete Counter", role: .destructive) { confirmingDelete = true }
                    .confirmationDialog("Delete this counter?", isPresented: $confirmingDelete, titleVisibility: .visible) {
                        Button("Delete", role: .destructive) {
                            dismiss()
                            delete()
                        }
                    }
            }
        }
        .navigationTitle(title)
        .sheet(isPresented: $choosingIcon) {
            CounterIconPicker(selection: icon) { icon in
                self.icon = icon
                choosingIcon = false
            }
        }
    }
}

private struct CounterIconPicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    let selection: CounterIcon?
    let choose: (CounterIcon?) -> Void

    var body: some View {
        NavigationStack {
            List {
                if query.allSatisfy(\.isWhitespace) {
                    Button("Name only") { choose(nil) }
                        .accessibilityAddTraits(selection == nil ? .isSelected : [])

                    ForEach(CounterIcon.groups) { group in
                        NavigationLink {
                            iconGrid(group)
                        } label: {
                            Label(group.name, systemImage: group.icons[0].rawValue)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                } else {
                    let results = CounterIcon.search(query)
                    if results.isEmpty {
                        Text("No matching icons").foregroundStyle(.secondary)
                    }
                    ForEach(results, id: \.rawValue) { icon in
                        Button { choose(icon) } label: {
                            Label(icon.name, systemImage: icon.rawValue)
                        }
                        .accessibilityAddTraits(icon == selection ? .isSelected : [])
                    }
                }
            }
            .searchable(text: $query, prompt: "Search")
            .navigationTitle("Icons")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                }
            }
        }
    }

    private func iconGrid(_ group: CounterIcon.Group) -> some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                ForEach(group.icons, id: \.rawValue) { icon in
                    Button { choose(icon) } label: {
                        Image(systemName: icon.rawValue)
                            .font(.title3.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 10))
                            .foregroundStyle(icon == selection ? Color.mint : Color.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(icon.name)
                    .accessibilityAddTraits(icon == selection ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle(group.name)
    }
}
