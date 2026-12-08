import ImageIO
import MapKit
import SwiftData
import SwiftUI

struct PostcardReader: View {
    let initial: Memory
    let visits: [Memory]
    let startsInviting: Bool
    @ObservedObject var locator: LocationManager
    let close: () -> Void
    let showOnMap: (Memory) -> Void
    @State private var chosen: Memory?
    @State private var inviting = false
    @State private var appeared = false

    var body: some View {
        let memory = chosen ?? initial
        PostcardView(memory: memory, locator: locator, visit: visits.firstIndex(of: memory) ?? 0,
                     count: visits.count, selectVisit: { chosen = visits[$0] },
                     close: close, invite: { inviting = true }, showOnMap: { showOnMap(memory) })
            // A new visit starts on its own photo, even if the previous card was turned over.
            .id(memory.persistentModelID)
            .presentationBackground(JournalStyle.viewer)
            .onAppear {
                if !appeared { appeared = true; inviting = startsInviting }
            }
            .sheet(isPresented: $inviting) { InviteFriendView(card: memory) }
    }
}

private struct PostcardView: View {
    let memory: Memory
    @ObservedObject var locator: LocationManager
    let visit: Int
    let count: Int
    let selectVisit: (Int) -> Void
    let close: () -> Void
    let invite: () -> Void
    let showOnMap: () -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var textSize
    @State private var onBack = false
    @State private var photoIndex = 0
    @State private var editing = false
    @State private var inviteAfterEditing = false
    @State private var enlarging = false
    @State private var confirmDelete = false
    @State private var deleteError = false

    private var photos: [PostcardPhoto] { memory.orderedPhotos }
    private var photo: PostcardPhoto? { photos.indices.contains(photoIndex) ? photos[photoIndex] : photos.first }

    var body: some View {
        GeometryReader { screen in
            let size = cardSize(in: screen.size)
            VStack(spacing: 0) {
                HStack {
                    Button(action: close) { Image(systemName: "xmark").frame(width: 44, height: 44) }
                        .accessibilityLabel("Close postcard")
                    Spacer()
                    if count > 1 {
                        pageControls(number: visit, count: count, item: "visit", select: selectVisit)
                    }
                    Spacer()
                    Menu {
                        Button("Invite a friend", systemImage: "person.2") {
                            // A postcard from an older version may still need a place name.
                            if (memory.placeName ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                editing = true
                            } else {
                                invite()
                            }
                        }
                        Button("Edit postcard", systemImage: "pencil") { editing = true }
                        if photo != nil {
                            Button("View full photo", systemImage: "arrow.up.left.and.arrow.down.right") { enlarging = true }
                        }
                        Button("Show on map", systemImage: "map", action: showOnMap)
                        Button("Delete memory", systemImage: "trash", role: .destructive) { confirmDelete = true }
                    } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }
                        .accessibilityLabel("Postcard options")
                }
                .padding(.horizontal, 12)
                Spacer(minLength: 4)
                ZStack {
                    front
                        .clipShape(JournalStyle.roundedShape)
                        .modifier(CardFace(angle: onBack ? 180 : 0, reduceMotion: reduceMotion))
                        .accessibilityHidden(onBack).allowsHitTesting(!onBack)
                    PostcardBack(memory: memory)
                        .clipShape(JournalStyle.roundedShape)
                        .modifier(CardFace(angle: onBack ? 0 : -180, reduceMotion: reduceMotion))
                        .accessibilityHidden(!onBack).allowsHitTesting(onBack)
                }
                .frame(width: size.width, height: size.height)
                .shadow(color: JournalStyle.printInk.opacity(0.17), radius: 7, y: 4)
                .contentShape(JournalStyle.roundedShape)
                // A tap turns the card. Vertical drags still scroll long messages on the back.
                .simultaneousGesture(TapGesture().onEnded { turn() })
                HStack(spacing: 15) {
                    Button(action: turn) {
                        Label(onBack ? "Show front" : "Turn over", systemImage: "arrow.triangle.2.circlepath")
                    }.accessibilityHint("Turns the postcard to its other side")
                    if onBack {
                        Button { editing = true } label: { Label("Edit message", systemImage: "pencil") }
                    }
                }
                .font(.subheadline).buttonStyle(.plain).frame(minHeight: 50)
                if photos.count > 1 && !onBack {
                    pageControls(number: photoIndex, count: photos.count, item: "photo", select: { photoIndex = $0 })
                }
                Spacer(minLength: 4)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .foregroundStyle(JournalStyle.ink).tint(JournalStyle.accent).buttonStyle(.plain)
        .onChange(of: photos.map(\.photoID)) { _, ids in
            photoIndex = min(photoIndex, max(0, ids.count - 1))
        }
        .sheet(isPresented: $editing, onDismiss: {
            if inviteAfterEditing { inviteAfterEditing = false; invite() }
        }) {
            MemoryEditor(memory: memory, locator: locator, cancel: { editing = false }) { _, sendInvite in
                inviteAfterEditing = sendInvite
                editing = false
            }
        }
        .fullScreenCover(isPresented: $enlarging) { fullPhotoViewer }
        .alert("Delete this memory?", isPresented: $confirmDelete) {
            Button("Delete memory", role: .destructive) {
                Task {
                    do {
                        try await PostcardSharing.close(memory)
                        context.delete(memory)
                        try context.save()
                        close()
                    } catch { context.rollback(); deleteError = true }
                }
            }
            Button("Keep memory", role: .cancel) {}
        } message: { Text("This postcard and its saved photos will be removed from your journal.") }
        .alert("Couldn’t delete this memory", isPresented: $deleteError) { Button("OK") {} }
    }

    private var fullPhotoViewer: some View {
        VStack {
            HStack {
                Spacer()
                Button("Done") { enlarging = false }
                    .padding().accessibilityLabel("Close photo")
            }
            TabView(selection: $photoIndex) {
                ForEach(photos.indices, id: \.self) { index in
                    Group {
                        if let image = UIImage(data: photos[index].image) {
                            Image(uiImage: image).resizable().scaledToFit()
                                .accessibilityLabel("Photo \(index + 1)")
                        }
                    }.tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: photos.count > 1 ? .automatic : .never))
            if let photo { PhotoCredit(photo: photo) }
        }
        .foregroundStyle(.white).tint(.white).background(Color.black.ignoresSafeArea())
    }

    private func turn() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .easeInOut(duration: 0.52)) { onBack.toggle() }
    }

    private func cardSize(in screen: CGSize) -> CGSize {
        // Keep the two faces the same size while leaving room for the photo and visit controls.
        let availableHeight = max(110, screen.height - (photos.count > 1 ? 154 : 114))
        let width = max(1, min(520, screen.width - 32, availableHeight * 1.55))
        let height = min(availableHeight, width * (textSize.isAccessibilitySize ? 1.25 : 1.10))
        return CGSize(width: width, height: height)
    }

    private var front: some View {
        PostcardCover(memory: memory, photo: photo, showsFullPhoto: true)
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded { drag in
            let movement = drag.translation
            guard photos.count > 1, abs(movement.width) > abs(movement.height) * 1.3 else { return }
            photoIndex = min(max(0, photoIndex + (movement.width < 0 ? 1 : -1)), photos.count - 1)
        })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(photo == nil ? "Map postcard front" : "Photo postcard front")
        .accessibilityValue([memory.displayTitle, memory.placeLabel, memory.moodCaption].filter { !$0.isEmpty }.joined(separator: ", "))
        .accessibilityHint("Double-tap to read the back")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { turn() }
        .accessibilityIdentifier("postcardFront")
    }

    private func pageControls(number: Int, count: Int, item: String, select: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 3) {
            Button { select(number - 1) } label: { Image(systemName: "chevron.left").frame(width: 44, height: 44) }
                .disabled(number == 0).accessibilityLabel("Previous " + item)
            Text("\(item.capitalized) \(number + 1) of \(count)").font(.caption).monospacedDigit()
            Button { select(number + 1) } label: { Image(systemName: "chevron.right").frame(width: 44, height: 44) }
                .disabled(number + 1 >= count).accessibilityLabel("Next " + item)
        }
    }
}

// Switch which face is painted exactly as the paper passes edge-on.
private struct CardFace: AnimatableModifier {
    var angle: Double
    let reduceMotion: Bool
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        if reduceMotion {
            content.opacity(1 - min(abs(angle) / 180, 1))
        } else {
            content.opacity(abs(angle) < 90 ? 1 : 0)
                .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.52)
        }
    }
}

private struct PostcardBack: View {
    let memory: Memory
    var body: some View {
        GeometryReader { frame in
            ScrollView {
                VStack(alignment: .leading, spacing: 17) {
                    if memory.sharingID != nil {
                        Text(memory.sharingAuthor.flatMap { $0.isEmpty ? nil : $0 } ?? "Your half").font(.headline)
                    }
                    if !memory.mood.isEmpty {
                        Text(memory.moodCaption)
                            .font(.subheadline.weight(.semibold)).foregroundStyle(.black)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(StickerStyle(memory.moodSymbol).color, in: JournalStyle.roundedShape)
                            .accessibilityLabel("Mood, " + memory.mood)
                    }
                    if let title = memory.title, !title.isEmpty {
                        Text(title).font(.title3.weight(.bold)).tracking(-0.6)
                            .accessibilityAddTraits(.isHeader)
                    }
                    if !memory.note.isEmpty {
                        Text(memory.note).font(.title3).lineSpacing(3)
                    }
                    if memory.sharingID != nil {
                        Divider()
                        if let name = memory.friendName {
                            Text(name).font(.headline)
                            if let mood = memory.friendMood {
                                Text((memory.friendSymbol ?? "") + " " + mood)
                                    .font(.subheadline.weight(.semibold)).foregroundStyle(.black)
                                    .padding(.horizontal, 10).padding(.vertical, 6)
                                    .background(StickerStyle(memory.friendSymbol).color, in: JournalStyle.roundedShape)
                            }
                            if let note = memory.friendNote { Text(note).font(.title3).lineSpacing(3) }
                        } else {
                            Text(memory.inviteLink == nil ? "Invitation pending" : "Waiting for your friend’s half")
                                .font(.subheadline).foregroundStyle(JournalStyle.secondary)
                        }
                    }
                    Spacer(minLength: 6)
                    HStack(spacing: 9) {
                        RoundedRectangle(cornerRadius: 2).fill(StickerStyle(memory.moodSymbol).color).frame(width: 3)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(memory.placeLabel).font(.subheadline.weight(.semibold))
                            Text(memory.date.formatted(date: .abbreviated, time: .shortened))
                                .font(.footnote).foregroundStyle(JournalStyle.secondary)
                        }
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Postmark, " + memory.placeLabel + ", " + memory.date.formatted(date: .long, time: .shortened))
                    .accessibilityIdentifier("postalMark")
                }
                .frame(maxWidth: .infinity, minHeight: max(0, frame.size.height - 44), alignment: .topLeading)
                .padding(22)
            }.scrollBounceBehavior(.basedOnSize)
        }
        .background(JournalStyle.page).foregroundStyle(JournalStyle.ink)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("postcardBack")
    }
}

// A supplied photo credit stays with its image when the reader opens it full screen.
private struct PhotoCredit: View {
    let photo: PostcardPhoto
    var body: some View {
        if let source = CGImageSourceCreateWithData(photo.image as CFData, nil),
           let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let iptc = metadata[kCGImagePropertyIPTCDictionary] as? [CFString: Any],
           let credit = iptc[kCGImagePropertyIPTCCredit] as? String {
            if let urlText = iptc[kCGImagePropertyIPTCSource] as? String,
               let url = URL(string: urlText), url.scheme == "https" {
                Link("Photo by " + credit, destination: url).font(.footnote).tint(.white).padding(8)
            } else {
                Text("Photo by " + credit).font(.footnote).padding(8)
            }
        }
    }
}
