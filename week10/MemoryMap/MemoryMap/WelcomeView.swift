import SwiftUI

struct WelcomeView: View {
    let photo: PostcardPhoto?
    let close: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let photo, let image = UIImage(data: photo.image) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(JournalStyle.roundedShape)
                        .accessibilityLabel("Photo from your journal")
                }
                Text("Memory Map").font(.largeTitle.weight(.semibold)).tracking(-1)
                Text("A personal diary of the places you’ve been. Tap a pin to see the photo. Turn the card over to read what you wrote there.")
                    .font(.body).lineSpacing(4)
                Text("Your postcards are private until you choose to invite someone to a card.")
                    .font(.footnote).foregroundStyle(JournalStyle.secondary)
                Button("Done", action: close).buttonStyle(JournalButton())
            }.padding(24).frame(maxWidth: 560).frame(maxWidth: .infinity)
        }.background(JournalStyle.paper.ignoresSafeArea()).foregroundStyle(JournalStyle.ink)
    }
}
