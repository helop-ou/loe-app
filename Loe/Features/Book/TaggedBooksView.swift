import SwiftData
import SwiftUI

/// The books under one of a book's tags, in that book's language, the most often
/// published first. See docs/catalogue.md, "Tags".
struct TaggedBooksView: View {
    /// A heading as the bibliography spells it, and the language of the book whose tag it is.
    nonisolated struct Tag: Hashable, Identifiable, Sendable {
        let heading: String
        /// Nil lists the books in every language.
        let language: String?

        var id: Self { self }
    }

    let tag: Tag

    /// The most books the list shows.
    static let limit = 100

    @Environment(CatalogueStore.self) private var catalogue
    @Environment(\.locale) private var locale
    @Query private var shelves: [ShelvedBook]
    @State private var works: [CatalogueWork]?
    @State private var opened: CatalogueWork?

    private struct Request: Equatable {
        let tag: Tag
        let hasCatalogue: Bool
    }

    private var hasCatalogue: Bool {
        if case .ready = catalogue.state { true } else { false }
    }

    var body: some View {
        Group {
            if let works {
                ScrollView {
                    TaggedBooksList(works: works, photos: photos(of: works)) { opened = $0 }
                }
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(.loeBackground)
        .loeNavigationTitle(verbatim: HeadingName.of(tag.heading, in: locale))
        .navigationDestination(item: $opened) { BookView(work: $0) }
        // Asked again when the catalogue arrives while the screen is open.
        .task(id: Request(tag: tag, hasCatalogue: hasCatalogue)) {
            guard case .ready(let catalogue) = catalogue.state else { return }
            let found = (try? await catalogue.works(underHeading: tag.heading, language: tag.language, limit: Self.limit)) ?? []
            guard !Task.isCancelled else { return }
            works = found
        }
    }

    /// The reader's own photo of each book on a shelf.
    private func photos(of works: [CatalogueWork]) -> [CatalogueWork.ID: Data] {
        var photos: [CatalogueWork.ID: Data] = [:]
        for work in works {
            photos[work.id] = ShelvedBook.find(work, among: shelves)?.coverPhoto
        }
        return photos
    }
}

/// The books under a tag, each opening its own page. Opening one is left to the
/// screen, so that a snapshot can draw this without a navigation stack.
struct TaggedBooksList: View {
    let works: [CatalogueWork]
    /// The reader's own photos, by work, of the books on a shelf.
    let photos: [CatalogueWork.ID: Data]
    let open: (CatalogueWork) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if !works.isEmpty {
                Text("Most often published first")
                    .font(.footnote)
                    .foregroundStyle(.loeSecondary)
                    .padding(.bottom, 6)
            }
            ForEach(works) { work in
                Button { open(work) } label: {
                    HStack(spacing: 12) {
                        SearchResultRow(work: work, photo: photos[work.id])
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.loeSecondary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                if work.id != works.last?.id {
                    Divider().overlay(.loeHairline)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }
}
