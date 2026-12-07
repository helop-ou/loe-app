import SwiftUI

/// The picture of the reader's review to look at before it goes anywhere, and the
/// system's share sheet to send it. Loe makes the picture on the phone and sends
/// it nowhere itself.
struct ReviewShareSheet: View {
    let book: ShelvedBook
    let review: Review
    var covers = Covers.live

    @Environment(\.asksESTER) private var asksESTER
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var share: ReviewShare?
    @State private var picture: ReviewPicture?

    /// The picture follows Loe's look and language, should either change while it shows.
    private struct Look: Equatable {
        let dark: Bool
        let locale: Locale
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                GeometryReader { proxy in
                    if let share {
                        let size = ReviewShareCard.size
                        let scale = min(proxy.size.width / size.width, proxy.size.height / size.height)
                        ReviewShareCard(share: share)
                            .scaleEffect(scale)
                            .frame(width: size.width * scale, height: size.height * scale)
                            .clipShape(.rect(cornerRadius: 16))
                            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.loeHairline))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                if let share, let picture {
                    ShareLink(item: picture, preview: SharePreview(Text(verbatim: share.title), image: Image(uiImage: picture.image))) {
                        Label("Share", systemImage: "square.and.arrow.up")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.loeOnAccent)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(.loeAccent, in: .capsule)
                    }
                    // The page's own Share button is behind the sheet, so a journey asks for this one by its ID.
                    .accessibilityIdentifier("review.picture.share")
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                Text("Loe makes the picture on this phone. It goes only where you send it.")
                    .font(.footnote)
                    .foregroundStyle(.loeSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 12)
            .background(.loeBackground)
            .loeNavigationTitle("Share your review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task(id: Look(dark: colorScheme == .dark, locale: locale)) {
                let share = await ReviewShare.of(review, about: book, covers: covers, asksESTER: asksESTER)
                guard !Task.isCancelled else { return }
                self.share = share
                picture = share.picture(dark: colorScheme == .dark, locale: locale)
            }
        }
    }
}
