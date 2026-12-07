import CoreTransferable
import Foundation
import ImageIO
import SwiftData
import Synchronization
import Testing
import UIKit
import UniformTypeIdentifiers
@testable import Loe

@MainActor
struct ReviewShareTests {
    private let context: ModelContext
    private let directory = URL.temporaryDirectory.appending(path: "share-covers-\(UUID().uuidString)")
    private let asked = Counter()

    private let kevade = CatalogueEdition(id: 1, erbID: "b10544215", title: "Kevade", authors: "Oskar Luts; Ants Lauter", pages: 260)
    private let halo = CatalogueEdition(
        id: 0, erbID: "", title: "Halo: The Fall of Reach", authors: "Eric S. Nylund",
        openLibrary: OpenLibraryRecord(workKey: "/works/OL18626W", isbn: "9780345451323", coverID: 210_551)
    )

    init() throws {
        let container = try ModelContainer(
            for: ShelvedBook.self, Review.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        )
        context = ModelContext(container)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private nonisolated static func picture(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 60, height: 90)).image { context in
            color.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 60, height: 90))
        }
    }

    private nonisolated static let green = picture(UIColor(red: 0.2, green: 0.5, blue: 0.3, alpha: 1)).jpegData(compressionQuality: 0.9)!

    /// Covers that count every request, so a test sees that nobody was asked.
    private func covers() -> Covers {
        let asked = asked
        return Covers(directory: directory) { _ in
            asked.add()
            return (Self.green, 200)
        }
    }

    /// A cover the phone already has, as a book's page or a shelf leaves it.
    private func keep(_ art: CoverArt) throws {
        try Self.green.write(to: directory.appending(path: "\(art.fileName).jpg"))
    }

    private func reviewed(_ edition: CatalogueEdition, rating: Int? = 4) -> (ShelvedBook, Review) {
        let book = ShelvedBook(edition: edition, workKey: CatalogueWork.key(for: edition), shelf: .read)
        book.rating = rating
        context.insert(book)
        var answers = ReviewAnswers()
        answers.toggle(.moving, for: .feeling)
        answers.toggle(.yes, for: .recommend)
        let review = Review.write(about: book, answers: answers, text: "Toots, most of all.", in: context)
        return (book, review)
    }

    @Test func itShowsTheBookAndTheReview() async {
        let (book, review) = reviewed(kevade)

        let share = await ReviewShare.of(review, about: book, covers: covers(), asksESTER: true)

        #expect(share.title == "Kevade")
        #expect(share.authors == "Oskar Luts, Ants Lauter")
        #expect(share.rating == 4)
        #expect(share.answers.chosen(for: .feeling) == [.moving])
        #expect(share.answers.chosen(for: .recommend) == [.yes])
        #expect(share.text == "Toots, most of all.")
    }

    @Test func theReadersPhotoIsTheCover() async throws {
        let (book, review) = reviewed(halo)
        try keep(.id(210_551))
        let photo = try #require(CoverPhoto(Self.picture(.red)))
        book.setCover(photo)

        let share = await ReviewShare.of(review, about: book, covers: covers(), asksESTER: true)

        #expect(share.cover == photo.jpeg)
        #expect(share.credit == nil)
        #expect(share.sample == book.coverSample)
    }

    @Test func aCoverThePhoneKeepsStandsInAndIsCredited() async throws {
        let (book, review) = reviewed(halo)
        try keep(.id(210_551))

        let share = await ReviewShare.of(review, about: book, covers: covers(), asksESTER: true)

        #expect(share.cover == Self.green)
        #expect(share.credit == .openLibrary)
        #expect(share.sample != nil)
        #expect(asked.count == 0)
    }

    @Test func esterIsCreditedForItsCover() async throws {
        let (book, review) = reviewed(kevade)
        try keep(.ester(["b1054421"], title: "Kevade"))

        let share = await ReviewShare.of(review, about: book, covers: covers(), asksESTER: true)

        #expect(share.cover == Self.green)
        #expect(share.credit == .ester)
    }

    /// Sharing asks nobody: without a cover on the phone, the card stands in.
    @Test func nobodyIsAskedForACoverThePhoneDoesNotHave() async {
        let (book, review) = reviewed(halo)

        let share = await ReviewShare.of(review, about: book, covers: covers(), asksESTER: true)

        #expect(share.cover == nil)
        #expect(share.credit == nil)
        #expect(share.sample == nil)
        #expect(asked.count == 0)
    }

    @Test func esterCoversStayOffThePictureWhileESTERIsOff() async throws {
        let (book, review) = reviewed(kevade)
        try keep(.ester(["b1054421"], title: "Kevade"))

        let share = await ReviewShare.of(review, about: book, covers: covers(), asksESTER: false)

        #expect(share.cover == nil)
        #expect(share.credit == nil)
    }

    /// 1080 by 1920 pixels, the shape of a story, however long the review.
    @Test(arguments: ["Toots, most of all.", String(repeating: "Toots, most of all. ", count: 200)])
    func thePictureIsTheShapeOfAStory(text: String) async throws {
        let share = ReviewShare(title: "Kevade", authors: "Oskar Luts", rating: 4, answers: ReviewAnswers(), text: text)

        let picture = try #require(share.picture(dark: false, locale: Locale(identifier: "et")))
        let png = try await picture.exported(as: .png)
        let image = try #require(CGImageSourceCreateWithData(png as CFData, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) })

        #expect(png == picture.png)
        #expect(image.width == 1080)
        #expect(image.height == 1920)
    }

    /// Loe's paper by day and its dusk by night, as the reader has Loe.
    @Test(arguments: [(false, (0xFC, 0xF7, 0xEE)), (true, (0x1C, 0x15, 0x1B))])
    func thePictureFollowsLoesLook(dark: Bool, background: (Int, Int, Int)) throws {
        let share = ReviewShare(title: "Kevade", authors: nil, rating: nil, answers: ReviewAnswers(), text: "Toots.")

        let picture = try #require(share.picture(dark: dark, locale: Locale(identifier: "en")))
        let corner = try #require(Self.pixel(of: picture.image, x: 2, y: 1917))

        #expect(abs(corner.0 - background.0) <= 2)
        #expect(abs(corner.1 - background.1) <= 2)
        #expect(abs(corner.2 - background.2) <= 2)
    }

    /// In the language Loe shows, which can be another than the phone's.
    @Test func thePictureIsInLoesLanguage() throws {
        var answers = ReviewAnswers()
        answers.toggle(.aLittle, for: .ending)
        let share = ReviewShare(title: "Kevade", authors: nil, rating: nil, answers: answers, text: nil)

        let estonian = try #require(share.picture(dark: false, locale: Locale(identifier: "et")))
        let english = try #require(share.picture(dark: false, locale: Locale(identifier: "en")))

        #expect(estonian.png != english.png)
    }

    @Test func thePictureIsNamedForTheBook() async throws {
        let share = ReviewShare(title: "Kevade", authors: nil, rating: nil, answers: ReviewAnswers(), text: "Toots.")
        let picture = try #require(share.picture(dark: false, locale: Locale(identifier: "en")))
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let exported = try await picture.export(to: folder, contentType: .png)

        #expect(exported.lastPathComponent == "Kevade.png")
    }

    /// Without a reason to add to the photos, iOS leaves Save Image out of the share sheet.
    @Test func theShareSheetCanSaveThePictureToThePhotos() throws {
        // The Info.plist itself: a translation of the reason alone is not enough.
        let reason = try #require(Bundle(for: CatalogueStore.self).infoDictionary?["NSPhotoLibraryAddUsageDescription"] as? String)
        #expect(reason.contains("review"))
    }

    @Test(arguments: [
        ("Kevade", "Kevade"),
        ("AC/DC: Let There Be Rock", "AC DC Let There Be Rock"),
        ("Tõde ja õigus\nI", "Tõde ja õigus I"),
        ("  ", "Loe"),
        (String(repeating: "a", count: 120), String(repeating: "a", count: 80)),
    ])
    func aTitleBecomesAFileName(title: String, name: String) {
        #expect(ReviewShare(title: title, authors: nil, rating: nil, answers: ReviewAnswers(), text: nil).fileName == name)
    }

    private static func pixel(of image: UIImage, x: Int, y: Int) -> (Int, Int, Int)? {
        guard let cgImage = image.cgImage,
              let context = CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }
        context.draw(cgImage, in: CGRect(x: -x, y: y - cgImage.height + 1, width: cgImage.width, height: cgImage.height))
        guard let data = context.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        return (Int(data[0]), Int(data[1]), Int(data[2]))
    }
}

private nonisolated final class Counter: Sendable {
    private let value = Mutex(0)
    var count: Int { value.withLock { $0 } }
    func add() { value.withLock { $0 += 1 } }
}
