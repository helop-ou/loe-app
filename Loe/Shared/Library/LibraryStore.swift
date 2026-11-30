import CoreData
import Foundation
import SwiftData

/// The reader's shelves on disk, synced through their own iCloud when the app is
/// signed for it.
enum LibraryStore {
    static let models: [any PersistentModel.Type] = [ShelvedBook.self, Taste.self, ChosenPlace.self, Review.self]
    /// The container in Loe.entitlements, which SwiftData picks for `.automatic`.
    static let cloudKitContainer = "iCloud.ee.helop.loe"

    static func makeContainer() throws -> ModelContainer {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "initializeCloudKitSchema") {
            initializeCloudKitSchema()
        }
        // Lets a journey see what a reader sees when the library can't be opened.
        if UserDefaults.standard.bool(forKey: "libraryCannotOpen") {
            throw CocoaError(.fileReadCorruptFile)
        }
        // Journeys start from empty shelves and leave nothing behind.
        if UserDefaults.standard.bool(forKey: "inMemoryLibrary") {
            return try open(ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        }
        #endif
        return try open(ModelConfiguration(cloudKitDatabase: .automatic))
    }

    static func open(_ configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(for: Schema(models), configurations: configuration)
    }

    #if DEBUG
    /// Teaches CloudKit's Development environment every synced model and field, from
    /// a throwaway store so the reader's shelves are not touched. Deploy it to
    /// Production afterwards. See docs/release.md, "Uploading to TestFlight".
    private static func initializeCloudKitSchema() {
        let url = FileManager.default.temporaryDirectory.appending(path: "schema-\(UUID().uuidString).store")
        let description = NSPersistentStoreDescription(url: url)
        description.cloudKitContainerOptions = NSPersistentCloudKitContainerOptions(containerIdentifier: cloudKitContainer)
        description.shouldAddStoreAsynchronously = false
        guard let model = NSManagedObjectModel.makeManagedObjectModel(for: models) else {
            print("CloudKit schema: the model could not be built")
            return
        }
        let container = NSPersistentCloudKitContainer(name: "Schema", managedObjectModel: model)
        container.persistentStoreDescriptions = [description]
        var loadError: Error?
        container.loadPersistentStores { _, error in loadError = error }
        do {
            if let loadError { throw loadError }
            try container.initializeCloudKitSchema()
            print("CloudKit schema: Development now has every synced model")
        } catch {
            print("CloudKit schema: failed: \(error)")
        }
        for store in container.persistentStoreCoordinator.persistentStores {
            try? container.persistentStoreCoordinator.remove(store)
        }
        try? FileManager.default.removeItem(at: url)
    }

    /// Two records of one book, as two devices leave them when each shelves it
    /// while apart, for the journey that sees them become one.
    static func insertDuplicatesIfAsked(into context: ModelContext) {
        guard UserDefaults.standard.bool(forKey: "duplicateBooks"),
              (try? context.fetchCount(FetchDescriptor<ShelvedBook>())) == 0
        else { return }
        let edition = CatalogueEdition(id: 0, erbID: "b10544215", title: "Keisri hull", authors: "Jaan Kross", pages: 352)
        let shelved = Date(timeIntervalSince1970: 1_800_000_000)
        let later = shelved.addingTimeInterval(86_400)
        context.insert(ShelvedBook(edition: edition, workKey: CatalogueWork.key(for: edition), shelf: .wantToRead, now: shelved))
        let read = ShelvedBook(edition: edition, workKey: CatalogueWork.key(for: edition), shelf: .read, now: later)
        read.rate(5, now: later)
        context.insert(read)
    }
    #endif
}
