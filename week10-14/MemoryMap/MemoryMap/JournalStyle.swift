import SwiftUI
import CoreLocation

// Neutral surfaces keep the photographs and mood stickers in focus.
enum JournalStyle {
    static let roundedShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

    static let paper = adaptive(0xFAFAFA, 0x17181B)
    static let page = adaptive(0xFFFFFF, 0x242529)
    static let ink = adaptive(0x191A1D, 0xF9F9FA)
    static let secondary = adaptive(0x54565D, 0xBFC1C8)
    static let wash = adaptive(0xEEEFF2, 0x313238)

    static let accent = ink
    static let viewer = adaptive(0xF0F1F3, 0x111214)

    static let postcardPaper = Color.white
    static let printInk = Color(white: 0.1)

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

struct JournalButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(JournalStyle.paper)
            .background(JournalStyle.accent, in: JournalStyle.roundedShape)
            .opacity(configuration.isPressed ? 0.78 : 1)
    }
}

struct SmallHeading: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text).font(.subheadline.weight(.semibold)).foregroundStyle(JournalStyle.secondary)
    }
}

// Pins and the album use small stored images so the map never loads full-size photos.
struct PhotoThumbnail: View {
    let photo: PostcardPhoto
    var body: some View {
        GeometryReader { frame in
            if let image = UIImage(data: photo.thumbnail) {
                Image(uiImage: image).resizable().scaledToFill()
                    .frame(width: frame.size.width, height: frame.size.height).clipped()
            }
        }.accessibilityHidden(true)
    }
}

func coordinatesText(_ coordinate: CLLocationCoordinate2D) -> String {
    String(format: "%.4f° %@   %.4f° %@", abs(coordinate.latitude), coordinate.latitude < 0 ? "S" : "N",
           abs(coordinate.longitude), coordinate.longitude < 0 ? "W" : "E")
}
