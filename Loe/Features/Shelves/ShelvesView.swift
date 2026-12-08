import SwiftData
import SwiftUI

/// The reader's shelves: what they are reading first, then a row of covers for
/// each other shelf that has books on it.
struct ShelvesView: View {
    @Query(sort: \ShelvedBook.updatedAt, order: .reverse) private var books: [ShelvedBook]
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if books.isEmpty {
                    EmptyState(
                        title: "Your shelves are empty",
                        systemImage: "books.vertical",
                        description: "Find a book in Search and add it to a shelf."
                    )
                } else {
                    ScrollView {
                        ShelvesList(books: books) { book in
                            path.append(book.work)
                        } openShelf: { shelf in
                            path.append(shelf)
                        }
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                    }
                    .background(.loeBackground)
                }
            }
            .loeNavigationTitle("Shelves")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink {
                        SettingsView()
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
            }
            .navigationDestination(for: CatalogueWork.self) { BookView(work: $0) }
            .navigationDestination(for: Shelf.self) { shelf in
                ShelfListView(shelf: shelf) { book in
                    path.append(book.work)
                }
            }
        }
    }
}

/// The books being read, then a row of covers for each other shelf with books on
/// it. Opening a book or a shelf is left to the screen, so that a snapshot can draw
/// this without a navigation stack.
struct ShelvesList: View {
    let books: [ShelvedBook]
    let open: (ShelvedBook) -> Void
    let openShelf: (Shelf) -> Void

    private static let rails: [Shelf] = [.wantToRead, .read, .setAside, .didNotFinish]

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            ForEach(books.filter { $0.shelf == .reading }) { book in
                Button {
                    open(book)
                } label: {
                    ReadingCard(book: book)
                }
                .buttonStyle(.plain)
            }
            ForEach(Self.rails, id: \.self) { shelf in
                let onShelf = books.filter { $0.shelf == shelf }
                if !onShelf.isEmpty {
                    ShelfRail(shelf: shelf, books: onShelf, open: open) { openShelf(shelf) }
                }
            }
        }
    }
}

private struct ReadingCard: View {
    let book: ShelvedBook
    @Environment(\.colorScheme) private var colorScheme
    @State private var openLibraryCover: Covers.Loaded?

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            ShelvedBookCover(book: book, width: 92) { openLibraryCover = $0 }
            VStack(alignment: .leading, spacing: 4) {
                Text(Shelf.reading.name)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.loeInk)
                Text(book.title)
                    .loeHeading(.inline)
                    .foregroundStyle(.loeInk)
                if let authors = book.authors {
                    Text(authors.replacingOccurrences(of: "; ", with: ", "))
                        .foregroundStyle(.loeSecondary)
                }
                ReadingProgress(book: book)
                    .padding(.top, 8)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (book.coverSample ?? openLibraryCover?.sample).flatMap { CoverWash.color($0, dark: colorScheme == .dark, surface: .card) } ?? .loeCard,
            in: .rect(cornerRadius: 20)
        )
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.loeHairline))
        .accessibilityElement(children: .combine)
    }
}

private struct ShelfRail: View {
    let shelf: Shelf
    let books: [ShelvedBook]
    let open: (ShelvedBook) -> Void
    let openShelf: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: openShelf) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(shelf.name)
                        .loeHeading(.section)
                        .foregroundStyle(.loeInk)
                    Text(books.count, format: .number)
                        .foregroundStyle(.loeSecondary)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(.loeSecondary)
                }
                // Without a shape only the words and the arrow take a tap.
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            ScrollView(.horizontal, showsIndicators: false) {
                // Lazy, so covers are asked for only as books scroll into view.
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(books.prefix(20)) { book in
                        Button {
                            open(book)
                        } label: {
                            ShelvedBookCover(book: book, width: 96)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(book.title))
                    }
                }
            }
            .scrollClipDisabled()
        }
    }
}

/// Every book on one shelf, most recently changed first. Read lists them by the
/// year each was finished.
struct ShelfListView: View {
    let shelf: Shelf
    let open: (ShelvedBook) -> Void
    @Query private var books: [ShelvedBook]

    init(shelf: Shelf, open: @escaping (ShelvedBook) -> Void) {
        self.shelf = shelf
        self.open = open
        let name = shelf.rawValue
        _books = Query(
            filter: #Predicate<ShelvedBook> { $0.shelfName == name },
            sort: \ShelvedBook.updatedAt,
            order: .reverse
        )
    }

    var body: some View {
        ScrollView {
            Group {
                if shelf == .read {
                    ReadByYearList(books: books, open: open)
                } else {
                    ShelfGrid(books: books, open: open)
                }
            }
            .padding(20)
        }
        .background(.loeBackground)
        .loeNavigationTitle(shelf.name)
    }
}

/// The Read shelf under a heading for each year, with how many books it has.
/// Opening a book is left to the screen, so that a snapshot can draw this.
struct ReadByYearList: View {
    let books: [ShelvedBook]
    let open: (ShelvedBook) -> Void

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 28) {
            ForEach(ReadByYear.sections(of: books)) { section in
                VStack(alignment: .leading, spacing: 12) {
                    YearHeader(year: section.year, count: section.books.count)
                    ShelfGrid(books: section.books, open: open)
                }
            }
        }
    }
}

private struct YearHeader: View {
    let year: Int?
    let count: Int
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        // The count goes under the year at the largest text sizes, where beside
        // "No date" there is no room.
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 8))
        layout {
            // Verbatim, or English would write the year as "2,026".
            (year.map { Text(verbatim: String($0)) } ?? Text("No date"))
                .loeHeading(.section)
                .foregroundStyle(.loeInk)
            Text("\(count) books")
                .foregroundStyle(.loeSecondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct ShelfGrid: View {
    let books: [ShelvedBook]
    let open: (ShelvedBook) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 16, alignment: .topLeading)], spacing: 20) {
            ForEach(books) { book in
                Button {
                    open(book)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        ShelvedBookCover(book: book, width: 100)
                        Text(book.title)
                            .font(.subheadline)
                            .foregroundStyle(.loeInk)
                            .lineLimit(2)
                        if let rating = book.rating {
                            RatingStars(rating: rating, size: 11)
                        }
                    }
                    .frame(width: 100, alignment: .leading)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    ShelvesView()
        .environment(CatalogueStore())
        .modelContainer(for: [ShelvedBook.self, Taste.self, ChosenPlace.self], inMemory: true)
}
