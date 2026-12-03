import SwiftUI

struct JournalList: View {
    let memories: [Memory]
    enum Mode { case archive, mapSearch }
    let mode: Mode
    @State private var search = ""
    let write: () -> Void
    let read: (Memory) -> Void
    @FocusState private var searchFocused: Bool

    private var matches: [Memory] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if query.isEmpty { return memories }
        return memories.filter { entry in
            [entry.title ?? "", entry.note, entry.moodCaption, entry.placeLabel,
             entry.friendName ?? "", entry.friendMood ?? "", entry.friendNote ?? ""]
                .contains { $0.localizedCaseInsensitiveContains(query) }
        }
    }

    private var months: [(date: Date, entries: [Memory])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: matches) { entry in
            calendar.dateInterval(of: .month, for: entry.date)?.start ?? entry.date
        }
        return grouped.map { (date: $0.key, entries: $0.value) }.sorted { $0.date > $1.date }
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: mode == .archive ? 12 : 25) {
                HStack {
                    Image(systemName: "magnifyingglass")
                    TextField("Search postcards", text: $search).focused($searchFocused)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    if !search.isEmpty {
                        Button { search = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .accessibilityLabel("Clear search")
                    }
                }
                .padding(12).background(JournalStyle.wash, in: JournalStyle.roundedShape)
                if months.isEmpty {
                    Text(memories.isEmpty ? "Your postcards will appear here." : "No matching postcards")
                        .font(.title3).foregroundStyle(JournalStyle.secondary)
                    if memories.isEmpty { Button("Write a postcard", action: write) }
                }
                ForEach(months, id: \.date) { month in
                    Section {
                        if mode == .archive {
                            ForEach(month.entries) { entry in
                                Button { read(entry) } label: { postcardRow(entry) }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(entry.displayTitle)
                                    .accessibilityValue(entry.placeLabel + ", " + entry.moodCaption + ", " + entry.date.formatted(date: .abbreviated, time: .omitted))
                                    .accessibilityIdentifier("archivePostcard")
                            }
                        } else {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], alignment: .leading, spacing: 22) {
                                ForEach(month.entries) { entry in
                                    Button { read(entry) } label: { albumEntry(entry) }
                                        .buttonStyle(.plain)
                                }
                            }
                        }
                    } header: {
                        Text(month.date.formatted(.dateTime.month(.wide).year()))
                            .font(.subheadline.weight(.medium)).foregroundStyle(JournalStyle.secondary)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            }
            .frame(maxWidth: 720).padding(18).frame(maxWidth: .infinity)
        }
        .frame(maxHeight: .infinity)
        .onAppear { if mode == .mapSearch { searchFocused = true } }
        .scrollDismissesKeyboard(.interactively)
    }

    private func postcardRow(_ entry: Memory) -> some View {
        HStack(spacing: 13) {
            Group {
                if let photo = entry.orderedPhotos.first {
                    PhotoThumbnail(photo: photo)
                } else {
                    ZStack {
                        JournalStyle.wash
                        if let symbol = entry.pinSymbol { Text(symbol).font(.title2) }
                        else { Image(systemName: "envelope").foregroundStyle(JournalStyle.secondary) }
                    }
                }
            }.frame(width: 56, height: 56).clipShape(JournalStyle.roundedShape)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.displayTitle).font(.headline).lineLimit(2)
                Text(entry.placeLabel).font(.subheadline).foregroundStyle(JournalStyle.secondary).lineLimit(1)
                Text(entry.date.formatted(.dateTime.month(.abbreviated).day()))
                    .font(.caption).foregroundStyle(JournalStyle.secondary)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(JournalStyle.secondary)
        }
        .padding(.vertical, 4).contentShape(Rectangle())
    }

    private func albumEntry(_ entry: Memory) -> some View {
        let photo = entry.orderedPhotos.first
        let excerpt = entry.note.isEmpty ? entry.displayTitle : entry.note
        return VStack(alignment: .leading, spacing: 5) {
            Color.clear.aspectRatio(1.40, contentMode: .fit)
                .overlay {
                    if let photo {
                        PhotoThumbnail(photo: photo)
                    } else {
                        VStack(alignment: .leading, spacing: 9) {
                            Image(systemName: "text.alignleft").font(.caption).foregroundStyle(JournalStyle.secondary)
                            Text(excerpt)
                                .font(.body).lineLimit(3)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .background(JournalStyle.wash)
                    }
                }.clipShape(JournalStyle.roundedShape)
            if photo != nil || excerpt != entry.displayTitle {
                Text(entry.displayTitle).font(.subheadline.weight(.medium)).lineLimit(2)
            }
            Text(entry.date.formatted(.dateTime.month(.abbreviated).day()) + (entry.mood.isEmpty ? "" : " · " + entry.moodCaption))
                .font(.caption).foregroundStyle(JournalStyle.secondary).lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())
    }
}
