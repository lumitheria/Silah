import SwiftData
import SwiftUI

@main
struct SilahApp: App {
    private let container: ModelContainer
    private let isStorageTemporary: Bool
    @State private var queue: QueueViewModel
    @State private var root = RootViewModel()
    @State private var settings: AppSettings

    init() {
        let (container, isTemporary) = Self.makeContainer()
        self.container = container
        isStorageTemporary = isTemporary
        _settings = State(initialValue: AppSettings.shared)
        _queue = State(initialValue: QueueViewModel(settings: .shared))
    }

    var body: some Scene {
        WindowGroup {
            RootView(isStorageTemporary: isStorageTemporary)
                .environment(queue)
                .environment(root)
                .environment(settings)
        }
        .modelContainer(container)
    }

    /// Syncs through the user's private iCloud database. Falls back to this iPhone only,
    /// then to memory, so a storage problem never stops the user from hearing their call.
    private static func makeContainer() -> (ModelContainer, Bool) {
        let schema = Schema([Phrase.self, SavedName.self])
        let cloud = ModelConfiguration(schema: schema, cloudKitDatabase: .automatic)
        if let container = try? ModelContainer(for: schema, configurations: [cloud]) {
            return (container, false)
        }
        let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        if let container = try? ModelContainer(for: schema, configurations: [local]) {
            return (container, false)
        }
        let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        do {
            return (try ModelContainer(for: schema, configurations: [memory]), true)
        } catch {
            fatalError("Could not create a data store: \(error)")
        }
    }
}
