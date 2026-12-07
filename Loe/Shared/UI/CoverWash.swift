import SwiftUI

/// The soft wash of a cover's colour behind a book's page or the card for the
/// book being read. Grey covers get none.
enum CoverWash {
    static func color(_ sample: LoeTone.Sample, dark: Bool, surface: LoeCover.Surface) -> Color? {
        LoeCover.washRGB(hue: sample.hue, saturation: sample.saturation, dark: dark, surface: surface)
            .map { Color(.sRGB, red: $0.red, green: $0.green, blue: $0.blue) }
    }
}

/// Behind a book's page: its cover's colour at the top, fading into the page's
/// own paper or dusk halfway down. A grey cover, or none, leaves the page plain.
struct PageWash: View {
    let sample: LoeTone.Sample?

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if let wash = sample.flatMap({ CoverWash.color($0, dark: colorScheme == .dark, surface: .page) }) {
            LinearGradient(colors: [wash, .loeBackground], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.55))
        } else {
            Color.loeBackground
        }
    }
}
