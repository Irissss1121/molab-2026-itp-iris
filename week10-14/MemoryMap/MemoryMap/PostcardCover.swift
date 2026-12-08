import MapKit
import SwiftUI

// Home and the reader use the same cover. A memory without a photo shows its place instead.
struct PostcardCover: View {
    let memory: Memory
    let photo: PostcardPhoto?
    var showsFullPhoto = false
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        GeometryReader { frame in
            let compact = frame.size.height < 200 || frame.size.width < 225
            let stickerSize: CGFloat = compact ? 44 : 78
            VStack(alignment: .leading, spacing: 0) {
                GeometryReader { imageFrame in
                    if let photo, let image = UIImage(data: showsFullPhoto ? photo.image : photo.thumbnail) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: imageFrame.size.width, height: imageFrame.size.height).clipped()
                    } else {
                        Map(initialPosition: .region(journalRegion(memory.coordinate)), interactionModes: []) {
                            Marker(memory.placeLabel, coordinate: memory.coordinate).tint(.black)
                        }.mapStyle(.standard(emphasis: .muted, pointsOfInterest: .excludingAll))
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if let symbol = memory.moodSymbol {
                        MoodSticker(symbol: symbol, label: compact ? nil : memory.mood, size: stickerSize)
                            .padding(.trailing, 12).offset(y: compact ? 8 : 17)
                    }
                }.zIndex(1)
                VStack(alignment: .leading, spacing: 6) {
                    Text(memory.placeLabel).font(.footnote.weight(.medium))
                        .foregroundStyle(JournalStyle.secondary).lineLimit(1)
                        .padding(.trailing, memory.moodSymbol == nil ? 0 : stickerSize)
                    Text(memory.displayTitle).font(compact ? .headline : .title.weight(.bold))
                        .tracking(-0.8).lineLimit(compact || textSize.isAccessibilitySize ? 1 : 2)
                }
                .padding(.horizontal, compact ? 10 : 17).padding(.vertical, compact ? 8 : 15)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: frame.size.width, height: frame.size.height)
        }
        .foregroundStyle(JournalStyle.ink)
        .background(JournalStyle.page)
        .clipShape(JournalStyle.roundedShape)
        .overlay { JournalStyle.roundedShape.strokeBorder(JournalStyle.ink.opacity(0.10)).allowsHitTesting(false) }
    }
}
