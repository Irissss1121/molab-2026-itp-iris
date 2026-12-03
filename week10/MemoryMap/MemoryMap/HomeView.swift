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

// The scroll view handles paging. Each upcoming cover slides into its place in the pile.
private struct PostcardStack: View {
    let memories: [Memory]
    let read: (Memory) -> Void
    @State private var visibleID: Memory.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(Array(memories.enumerated()), id: \.element.id) { index, memory in
                    page(memory, index: index)
                }
            }.scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $visibleID)
        .aspectRatio(textSize.isAccessibilitySize ? 0.85 : 0.99, contentMode: .fit)
    }

    private func page(_ memory: Memory, index: Int) -> some View {
        let description = "Postcard \(index + 1) of \(memories.count), \(memory.placeLabel), \(memory.moodCaption)"
        return Button { read(memory) } label: {
            PostcardCover(memory: memory, photo: memory.orderedPhotos.first)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open postcard, " + memory.displayTitle)
        .accessibilityValue(Text(verbatim: description))
        .accessibilityHidden(memory.id != (visibleID ?? memories.first?.id))
        .padding(.horizontal, 7)
        .shadow(color: .black.opacity(0.10), radius: 3, y: 2)
        .containerRelativeFrame(.horizontal)
        .visualEffect { [layoutDirection, reduceMotion] cover, geometry in
            stacked(cover, in: geometry, direction: layoutDirection, reduceMotion: reduceMotion)
        }
        .padding(.top, memories.count > 1 ? 40 : 4)
        .padding(.bottom, 7)
        .zIndex(Double(memories.count - index))
        .id(memory.id)
    }
}

// Work in page widths so a swipe has the same feel on different screen sizes.
private nonisolated func stacked(_ cover: EmptyVisualEffect, in geometry: GeometryProxy,
                                 direction: LayoutDirection, reduceMotion: Bool) -> some VisualEffect {
    let x = geometry.frame(in: .scrollView(axis: .horizontal)).minX
    let pages = x / max(1, geometry.size.width) * (direction == .rightToLeft ? -1 : 1)
    let depth: CGFloat = min(2, max(0, pages))
    let angle: Double = depth <= 1 ? -2 * Double(depth) : -2 + 4 * Double(depth - 1)
    let scale: CGFloat = 1 - 0.045 * depth
    let opacity = Double(min(1, max(0, 3 - pages)))
    return cover.scaleEffect(scale, anchor: .top)
        .rotationEffect(.degrees(reduceMotion ? 0 : angle))
        .offset(x: pages > 0 ? -x : 0, y: -15 * depth)
        .opacity(opacity)
}
