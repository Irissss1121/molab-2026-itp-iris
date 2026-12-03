import CoreLocation
import MapKit
import SwiftData
import SwiftUI

struct MemoryEditor: View {
    let memory: Memory?
    @ObservedObject var locator: LocationManager
    let cancel: () -> Void
    let saved: (Memory, Bool) -> Void
    @Environment(\.modelContext) private var context
    @State private var title: String
    @State private var mood: String
    @State private var pickedEmoji: String?
    @State private var note: String
    @State private var place: String
    @State private var coordinate: CLLocationCoordinate2D?
    @State private var photos: [DraftPhoto]
    @State private var loadingPhotos = false
    @State private var pickingPlace = false
    @State private var discard = false
    @State private var saveError = false
    @FocusState private var focus: Field?
    private enum Field { case title, note, place, mood }

    init(memory: Memory?, locator: LocationManager, cancel: @escaping () -> Void, saved: @escaping (Memory, Bool) -> Void) {
        self.memory = memory
        self.locator = locator
        self.cancel = cancel
        self.saved = saved
        // Edit a draft so Cancel leaves the stored entry exactly as it was.
        _title = State(initialValue: memory?.title ?? "")
        _note = State(initialValue: memory?.note ?? "")
        let storedMood = memory?.mood ?? ""
        let preset = JournalMood(rawValue: storedMood)
        _mood = State(initialValue: preset == nil ? storedMood : "")
        _pickedEmoji = State(initialValue: preset?.emoji ?? memory?.moodEmoji)
        _place = State(initialValue: memory?.placeName ?? "")
        _photos = State(initialValue: (memory?.orderedPhotos ?? []).map { DraftPhoto($0) })
        _coordinate = State(initialValue: memory?.coordinate ?? locator.location?.coordinate)
    }

    // A face is enough on its own. The optional text field starts empty so the writer can just type.
    private var moodLabel: String {
        let words = clean(mood)
        if !words.isEmpty { return words }
        return JournalMood.allCases.first(where: { $0.emoji == pickedEmoji })?.rawValue ?? ""
    }
    private var moodSymbol: String? { JournalMood.symbol(for: moodLabel, preferred: pickedEmoji) }

    private var canSave: Bool {
        coordinate != nil && !loadingPhotos && (!clean(title).isEmpty || !clean(note).isEmpty || !moodLabel.isEmpty || !photos.isEmpty)
    }

    private var hasChanges: Bool {
        let changedPlace = memory.map { coordinate?.latitude != $0.latitude || coordinate?.longitude != $0.longitude } ?? false
        return title != (memory?.title ?? "") || note != (memory?.note ?? "") ||
            moodLabel != (memory?.mood ?? "") || moodSymbol != memory?.moodSymbol || place != (memory?.placeName ?? "") || changedPlace ||
            loadingPhotos || photos.map(\.id) != (memory?.orderedPhotos ?? []).map(\.photoID)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { if hasChanges { discard = true } else { cancel() } }
                Spacer()
                Button("Save") { save(inviting: false) }
                    .font(.headline).foregroundStyle(JournalStyle.paper)
                    .padding(.horizontal, 19).padding(.vertical, 9)
                    .background(JournalStyle.ink, in: JournalStyle.roundedShape)
                    .disabled(!canSave).opacity(canSave ? 1 : 0.45)
            }.padding(.horizontal, 22).padding(.vertical, 9)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 8) {
                        SmallHeading((memory?.date ?? .now).formatted(.dateTime.month(.abbreviated).day().year()))
                        Text(memory == nil ? "New postcard" : "Edit postcard")
                            .font(.largeTitle.weight(.semibold)).tracking(-1.1)
                    }
                    Button { save(inviting: true) } label: {
                        Label("Invite a friend", systemImage: "person.2")
                    }
                    .disabled(coordinate == nil || loadingPhotos)
                    moodPicker
                    PhotoAttachments(photos: $photos, loading: $loadingPhotos)
                    VStack(alignment: .leading, spacing: 10) {
                        TextField("Title (optional)", text: $title, axis: .vertical)
                            .font(.title2.weight(.medium))
                            .focused($focus, equals: .title).lineLimit(1...3)
                            .accessibilityLabel("Entry title")
                        Divider()
                        TextField("Write a note…", text: $note, axis: .vertical)
                            .font(.body).lineSpacing(4)
                            .lineLimit(4...14).focused($focus, equals: .note)
                            .accessibilityLabel("Journal note")
                    }
                    .padding(.vertical, 4)
                    VStack(alignment: .leading, spacing: 10) {
                        SmallHeading("Place")
                        TextField("Place name (optional)", text: $place).focused($focus, equals: .place)
                            .font(.body).accessibilityLabel("Place name")
                        Button { focus = nil; pickingPlace = true } label: {
                            HStack {
                                Image(systemName: "mappin.and.ellipse").foregroundStyle(JournalStyle.ink)
                                Text(coordinate.map(coordinatesText) ?? "Choose a place on the map")
                                    .font(.system(.subheadline, design: .monospaced))
                                Spacer()
                                Image(systemName: "chevron.right").font(.caption)
                            }.padding(12).background(JournalStyle.wash, in: JournalStyle.roundedShape)
                        }.buttonStyle(.plain).accessibilityLabel("Choose location")
                        if coordinate == nil {
                            Text("A memory needs a place. You can pick one on the map.")
                                .font(.footnote).foregroundStyle(JournalStyle.secondary)
                        }
                    }
                }
                .padding(22).frame(maxWidth: 640).frame(maxWidth: .infinity)
            }.scrollDismissesKeyboard(.interactively)
        }
        .foregroundStyle(JournalStyle.ink).background(JournalStyle.paper.ignoresSafeArea())
        .tint(JournalStyle.ink)
        .interactiveDismissDisabled(hasChanges)
        .onReceive(locator.$location) { location in
            // Keep the first fix. Moving while typing must not move the memory.
            if coordinate == nil { coordinate = location?.coordinate }
        }
        .sheet(isPresented: $pickingPlace) {
            PlacePicker(initial: coordinate ?? locator.location?.coordinate) { coordinate = $0 }
        }
        .confirmationDialog("Discard your changes?", isPresented: $discard, titleVisibility: .visible) {
            Button("Discard changes", role: .destructive, action: cancel)
            Button("Keep writing", role: .cancel) {}
        }
        .alert("Couldn’t save this memory", isPresented: $saveError) {
            Button("OK", role: .cancel) {}
        } message: { Text("Your draft is still open. Try saving again.") }
    }

    private var moodPicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            SmallHeading("How did you feel?")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 8)], spacing: 8) {
                ForEach(JournalMood.allCases, id: \.self) { option in
                    let selected = moodSymbol == option.emoji
                    Button {
                        focus = nil
                        mood = ""
                        pickedEmoji = option.emoji
                    } label: {
                        VStack(spacing: 3) {
                            MoodSticker(symbol: option.emoji, size: 32)
                            Text(option.rawValue).font(.subheadline.weight(selected ? .semibold : .regular))
                        }
                        .padding(.vertical, 7).frame(maxWidth: .infinity, minHeight: 58)
                        .background(selected ? JournalStyle.wash : JournalStyle.page, in: JournalStyle.roundedShape)
                        .overlay {
                            JournalStyle.roundedShape.strokeBorder(
                                selected ? JournalStyle.accent : JournalStyle.secondary.opacity(0.18),
                                lineWidth: selected ? 2 : 1)
                        }.contentShape(JournalStyle.roundedShape)
                    }
                    .buttonStyle(.plain).accessibilityLabel(option.rawValue)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            HStack(spacing: 8) {
                Text(moodSymbol ?? "💭").accessibilityHidden(true)
                TextField("Mood in your own words", text: $mood)
                    .focused($focus, equals: .mood)
                if !moodLabel.isEmpty {
                    Button {
                        mood = ""
                        pickedEmoji = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(JournalStyle.secondary)
                            .frame(width: 44, height: 44)
                    }.accessibilityLabel("Clear mood")
                }
            }.frame(minHeight: 44)
            Divider()
        }
    }

    private func clean(_ value: String) -> String { value.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func save(inviting: Bool) {
        guard !loadingPhotos, let coordinate, canSave || inviting else { return }
        let entry = memory ?? Memory(at: coordinate)
        entry.title = clean(title).isEmpty ? nil : clean(title)
        entry.note = clean(note)
        entry.mood = moodLabel
        entry.moodEmoji = moodSymbol
        entry.placeName = clean(place).isEmpty ? nil : clean(place)
        entry.latitude = coordinate.latitude
        entry.longitude = coordinate.longitude
        if memory == nil { context.insert(entry) }

        // Only change stored photos on Save. Cancel discards the entire photo draft.
        let originals = entry.orderedPhotos
        let kept = Set(photos.map(\.id))
        entry.photos = photos.enumerated().map { index, draft in
            if let existing = originals.first(where: { $0.photoID == draft.id }) {
                existing.position = index
                return existing
            }
            return PostcardPhoto(draft, position: index)
        }
        for removed in originals where !kept.contains(removed.photoID) { context.delete(removed) }
        do {
            if entry.sharingID != nil { entry.sharingRevision = (entry.sharingRevision ?? 0) + 1 }
            try context.save()
            focus = nil
            saved(entry, inviting)
        } catch {
            context.rollback()
            saveError = true
        }
    }
}

private struct PlacePicker: View {
    @Environment(\.dismiss) private var dismiss
    @State private var camera: MapCameraPosition
    @State private var center: CLLocationCoordinate2D
    let choose: (CLLocationCoordinate2D) -> Void

    init(initial: CLLocationCoordinate2D?, choose: @escaping (CLLocationCoordinate2D) -> Void) {
        // New York is just a starting view. Nothing is selected until the user confirms.
        let start = initial ?? CLLocationCoordinate2D(latitude: 40.7295, longitude: -73.9935)
        _center = State(initialValue: start)
        _camera = State(initialValue: .region(MKCoordinateRegion(center: start,
            latitudinalMeters: initial == nil ? 6500 : 900, longitudinalMeters: initial == nil ? 6500 : 900)))
        self.choose = choose
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Choose a place").font(.title2.weight(.medium))
                Spacer()
                Button("Cancel") { dismiss() }
            }.padding()
            Text("Move the map to position the pin.").font(.subheadline)
                .foregroundStyle(JournalStyle.secondary).padding(.horizontal).padding(.bottom, 12)
            Map(position: $camera) { UserAnnotation() }
                .mapControls { MapUserLocationButton() }
                .onMapCameraChange(frequency: .continuous) { center = $0.region.center }
                .overlay {
                    Image(systemName: "mappin").font(.system(size: 36, weight: .bold))
                        .foregroundStyle(JournalStyle.printInk)
                        .shadow(color: .white, radius: 2).offset(y: -17)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            VStack(spacing: 10) {
                Text(coordinatesText(center)).font(.system(.footnote, design: .monospaced))
                Button("Use this place") { choose(center); dismiss() }.buttonStyle(JournalButton())
            }.padding().frame(maxWidth: .infinity)
        }
        .foregroundStyle(JournalStyle.ink).background(JournalStyle.paper)
    }
}
