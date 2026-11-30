import SwiftData
import SwiftUI

/// On a book's page: which shelf it is on, its rating once read, how far the
/// reader has got while reading it, and when they read it.
struct ShelfControls: View {
    let work: CatalogueWork
    let edition: CatalogueEdition
    let book: ShelvedBook?

    @Environment(\.modelContext) private var context
    @Query private var reviews: [Review]
    @State private var editingPage = false
    @State private var confirmsRemoval = false

    var body: some View {
        if let book {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    shelfMenu(current: book) {
                        HStack(spacing: 8) {
                            ShelfMark(shelf: book.shelf)
                            Text(book.shelf.name)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.loeInk)
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.loeSecondary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.loeCard, in: .capsule)
                        .overlay(Capsule().strokeBorder(.loeHairline))
                    }
                    .accessibilityLabel(Text("Shelf: \(book.shelf.name)"))
                    if book.shelf == .read || book.shelf == .didNotFinish {
                        RatingStars(rating: book.rating) { book.rate($0) }
                    }
                }
                if book.shelf == .reading {
                    ReadingProgress(book: book) { editingPage = true }
                }
                if book.readingDates.isOffered(on: book.shelf) {
                    ReadingDatesRow(book: book)
                }
            }
            .sheet(isPresented: $editingPage) {
                PageSheet(book: book)
            }
            .confirmationDialog("Remove this book?", isPresented: $confirmsRemoval, titleVisibility: .visible) {
                Button("Remove", role: .destructive) { try? ShelvedBook.remove(book, in: context) }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Its rating, page, dates, review and cover photo go too. This can't be undone.")
            }
        } else {
            shelfMenu(current: nil) {
                Text("Add to shelf")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.loeOnAccent)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(.loeAccent, in: .capsule)
            }
        }
    }

    private func shelfMenu(current: ShelvedBook?, @ViewBuilder label: () -> some View) -> some View {
        Menu {
            ForEach(Shelf.allCases, id: \.self) { shelf in
                Button {
                    _ = try? ShelvedBook.shelve(work, edition: edition, on: shelf, in: context)
                } label: {
                    if shelf == current?.shelf {
                        Label { Text(shelf.name) } icon: { Image(systemName: "checkmark") }
                    } else {
                        Text(shelf.name)
                    }
                }
            }
            if let current {
                Divider()
                Button(role: .destructive) {
                    if current.keepsSomethingOfTheReaders(among: reviews) {
                        confirmsRemoval = true
                    } else {
                        try? ShelvedBook.remove(current, in: context)
                    }
                } label: {
                    Text("Remove from shelves")
                }
            }
        } label: {
            label()
        }
    }
}

struct ReadingProgress: View {
    let book: ShelvedBook
    var onUpdate: (() -> Void)?

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ProgressView(value: book.progress ?? 0)
                .tint(.loeAccent)
            HStack {
                Text(Self.pageText(book, in: locale))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.loeSecondary)
                Spacer()
                if let onUpdate {
                    Button("Update page", action: onUpdate)
                        .font(.subheadline.weight(.semibold))
                        .tint(.loeAccent)
                }
            }
        }
    }

    static func pageText(_ book: ShelvedBook, in locale: Locale) -> String {
        switch (book.currentPage, book.pageCount) {
        case let (page?, pages?): locale.localized("p. \(page) of \(pages)")
        case let (page?, nil): locale.localized("p. \(page)")
        default: locale.localized("Not started")
        }
    }
}

private struct PageSheet: View {
    let book: ShelvedBook
    @Environment(\.dismiss) private var dismiss
    @State private var page: Int?
    @State private var pages: Int?

    var body: some View {
        NavigationStack {
            Form {
                number("Page you're on", $page)
                number("Pages in the book", $pages)
            }
            .loeNavigationTitle("Update page")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        book.setPage(page ?? 0, of: pages)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
        .onAppear {
            page = book.currentPage
            pages = book.pageCount
        }
    }

    private func number(_ label: LocalizedStringKey, _ value: Binding<Int?>) -> some View {
        LabeledContent {
            TextField(label, value: value, format: .number, prompt: Text(verbatim: "–"))
                .keyboardType(.numberPad)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .accessibilityLabel(Text(label))
        } label: {
            Text(label)
        }
    }
}
