import SwiftData
import SwiftUI

struct HomeView: View {
    let memories: [Memory]
    let viewAll: () -> Void
    let read: (Memory) -> Void
    let write: () -> Void
    let about: () -> Void

    var body: some View {
        GeometryReader { viewport in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Memory Map").font(.largeTitle.weight(.bold)).tracking(-1.5)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button(action: about) {
                            Image(systemName: "info.circle").frame(width: 44, height: 44)
                        }.accessibilityLabel("About Memory Map")
                    }
                    Spacer(minLength: 20)

                    if memories.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Image(systemName: "envelope.open").font(.largeTitle)
                            Text("Your first postcard").font(.title2.weight(.bold))
                            Text("Keep a photo and a few words from a place you want to remember.")
                                .foregroundStyle(JournalStyle.secondary)
                        }.padding(22).frame(maxWidth: .infinity, alignment: .leading)
                            .background(JournalStyle.wash, in: JournalStyle.roundedShape)
                    } else {
                        VStack(spacing: 4) {
                            HStack {
                                Text("Recent postcards").font(.headline).accessibilityAddTraits(.isHeader)
                                Spacer()
                                Button(action: viewAll) {
                                    HStack(spacing: 4) {
                                        Text("View all")
                                        Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                                    }.font(.subheadline.weight(.medium)).frame(minHeight: 44)
                                }.buttonStyle(.plain).foregroundStyle(JournalStyle.secondary)
                            }
                            PostcardStack(memories: Array(memories.prefix(5)), read: read)
                                .id(memories.prefix(5).map(\.id))
                        }
                    }
                    Spacer(minLength: 22)

                    Button(action: write) {
                        HStack(spacing: 12) {
                            Image(systemName: "face.smiling")
                            Text("How are you feeling?")
                            Spacer()
                            Image(systemName: "arrow.right")
                        }.padding(.horizontal, 18)
                    }.buttonStyle(JournalButton())
                        .accessibilityHint("Start a postcard with your mood")
                }
                .padding(.horizontal, 22).padding(.vertical, 15)
                .frame(maxWidth: 580, minHeight: viewport.size.height)
                .frame(maxWidth: .infinity)
            }.scrollBounceBehavior(.basedOnSize, axes: .vertical)
        }
    }
}

// Slots keep moving in either direction. Their indices wrap around the recent postcards.
private struct PostcardStack: View {
    let memories: [Memory]
    let read: (Memory) -> Void
    @State private var frontSlot = 0
    @State private var drag: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var textSize

    private func index(at slot: Int) -> Int {
        (slot % memories.count + memories.count) % memories.count
    }

    private var direction: CGFloat { layoutDirection == .rightToLeft ? -1 : 1 }

    var body: some View {
        let index = index(at: frontSlot)
        let front = memories[index]
        GeometryReader { frame in
            let width = max(1, frame.size.width)
            // The preceding card sits just offscreen, ready for a backward swipe.
            let first = memories.count == 1 ? frontSlot : frontSlot - 1
            let last = frontSlot + min(2, memories.count - 1)
            ZStack {
                ForEach(first...last, id: \.self) { slot in
                    let memory = memories[self.index(at: slot)]
                    let position = CGFloat(slot - frontSlot) + drag
                    let depth = min(2, max(0, position))
                    let angle = depth <= 1 ? -2 * depth : -2 + 4 * (depth - 1)
                    PostcardCover(memory: memory, photo: memory.orderedPhotos.first)
                        .shadow(color: .black.opacity(0.10), radius: 3, y: 2)
                        .padding(.horizontal, 7)
                        .scaleEffect(1 - 0.045 * depth, anchor: .top)
                        .rotationEffect(.degrees(reduceMotion ? 0 : angle))
                        .offset(x: min(0, position) * width * direction, y: -15 * depth)
                        .opacity(min(1, max(0, 3 - position)))
                        .zIndex(Double(-slot))
                        .transition(.identity)
                }
            }
            .padding(.top, memories.count > 1 ? 40 : 4).padding(.bottom, 7)
            .frame(width: frame.size.width, height: frame.size.height)
            .clipped().contentShape(Rectangle())
            .onTapGesture { read(front) }
            .simultaneousGesture(DragGesture(minimumDistance: 12)
                .onChanged { value in
                    let movement = value.translation
                    guard memories.count > 1, abs(movement.width) > abs(movement.height) else { return }
                    drag = min(1, max(-1, movement.width * direction / width))
                }
                .onEnded { value in
                    let movement = value.translation
                    let predicted = value.predictedEndTranslation.width * direction
                    if abs(movement.width) > abs(movement.height), abs(drag) > 0.18 || abs(predicted) > width * 0.35 {
                        advance(by: movement.width * direction < 0 ? 1 : -1)
                    } else {
                        advance(by: 0)
                    }
                })
        }
        .aspectRatio(textSize.isAccessibilitySize ? 0.85 : 0.99, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Open postcard, " + front.displayTitle)
        .accessibilityValue("Postcard \(index + 1) of \(memories.count), \(front.placeLabel), \(front.moodCaption)")
        .accessibilityAction { read(front) }
        .accessibilityScrollAction { edge in
            if edge == .leading { advance(by: -1) }
            if edge == .trailing { advance(by: 1) }
        }
    }

    private func advance(by step: Int) {
        guard memories.count > 1 else { return }
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
            frontSlot += step
            drag = 0
        }
    }
}
