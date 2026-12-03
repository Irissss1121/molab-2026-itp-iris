import SwiftUI
import SwiftData
import MapKit

struct ContentView: View {
    var body: some View { JournalHome() }
}

private enum JournalTab { case home, map }
private enum JournalSheet: Identifiable, Hashable {
    case write
    case about
    case find
    var id: Self { self }
}

private struct Reading: Identifiable {
    let memory: Memory
    var invite = false
    let atPlace: Bool
    var id: PersistentIdentifier { memory.persistentModelID }
}

private struct JournalHome: View {
    private static let dockHeight: CGFloat = 64
    private static let dockBottomSpacing: CGFloat = 9

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var dockSelection
    @Query(sort: \Memory.date, order: .reverse) private var memories: [Memory]
    @StateObject private var locator = LocationManager()
    @State private var tab: JournalTab = .home
    @State private var reading: Reading?
    @State private var sheet: JournalSheet?
    @State private var framedMap = false
    @State private var savedPostcard: Reading?
    @State private var camera: MapCameraPosition = .automatic
    @State private var showingArchive = false

    private var needsLocation: Bool {
        scenePhase == .active && (tab == .map || sheet == .write)
    }

    var body: some View {
        VStack(spacing: 0) {
            switch tab {
            case .home:
                NavigationStack {
                    HomeView(memories: memories, viewAll: { showingArchive = true },
                             read: { reading = Reading(memory: $0, atPlace: false) },
                             write: { sheet = .write }, about: { sheet = .about })
                        .toolbar(.hidden, for: .navigationBar)
                        .navigationDestination(isPresented: $showingArchive) {
                            JournalList(memories: memories, mode: .archive, write: { sheet = .write },
                                        read: { reading = Reading(memory: $0, atPlace: false) })
                                .navigationTitle("All postcards")
                                .navigationBarTitleDisplayMode(.inline)
                                .toolbar(.visible, for: .navigationBar)
                        }
                }
                .padding(.bottom, Self.dockHeight + Self.dockBottomSpacing)
            case .map:
                mapPage
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) { navigationBar }
        .background(JournalStyle.paper.ignoresSafeArea())
        .foregroundStyle(JournalStyle.ink)
        .tint(JournalStyle.accent)
        .task(id: scenePhase) {
            guard scenePhase == .active else { return }
            while !Task.isCancelled {
                for memory in memories where memory.needsShareSync {
                    if Task.isCancelled { return }
                    try? await PostcardSharing.sync(memory)
                }
                do { try await Task.sleep(for: .seconds(8)) } catch { return }
            }
        }
        .onChange(of: needsLocation, initial: true) { _, needed in
            if needed { locator.start(requestPermission: sheet == .write) } else { locator.stop() }
        }
        .onChange(of: sheet) { _, next in
            if next == .write { locator.start(requestPermission: true) }
        }
        .sheet(item: $sheet, onDismiss: {
            // Present the finished postcard as soon as the writing sheet has closed.
            if let item = savedPostcard {
                savedPostcard = nil
                reading = item
            }
        }) { item in
            switch item {
            case .about:
                WelcomeView(photo: memories.lazy.compactMap { $0.orderedPhotos.first }.first) { sheet = nil }
            case .find:
                NavigationStack {
                    JournalList(memories: memories, mode: .mapSearch, write: { sheet = .write },
                                read: { savedPostcard = Reading(memory: $0, atPlace: true); sheet = nil })
                        .navigationTitle("Find a postcard")
                        .toolbar { Button("Done") { sheet = nil } }
                }
            case .write:
                MemoryEditor(memory: nil, locator: locator, cancel: { sheet = nil }) { memory, invite in
                    frame(memory)
                    savedPostcard = Reading(memory: memory, invite: invite, atPlace: true)
                    sheet = nil
                }
            }
        }
        .fullScreenCover(item: $reading) { item in
            let visits = item.atPlace ? memories.filter { $0.pinPlace == item.memory.pinPlace } : [item.memory]
            PostcardReader(initial: item.memory, visits: visits, startsInviting: item.invite, locator: locator, close: { reading = nil }) { selected in
                frame(selected)
                reading = nil
            }
        }
    }

    private func frame(_ memory: Memory) {
        camera = .region(journalRegion(memory.coordinate))
        framedMap = true
        tab = .map
    }

    private var navigationBar: some View {
        let controls = HStack(spacing: 0) {
            tabButton(.home, "Home", "house")
            tabButton(.map, "Map", "map")
            Button { sheet = .write } label: {
                navigationIcon("Write a postcard", symbol: "plus", selected: false)
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .frame(maxWidth: 270)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: tab)

        return Group {
            if reduceTransparency {
                controls.background(JournalStyle.page, in: Capsule())
                    .overlay { Capsule().strokeBorder(JournalStyle.secondary.opacity(0.5)).allowsHitTesting(false) }
            } else if #available(iOS 26.0, *) {
                controls.glassEffect(.regular.tint(Color.gray.opacity(0.12)), in: Capsule())
            } else {
                controls.background(.regularMaterial, in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.55)).allowsHitTesting(false) }
                    .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, Self.dockBottomSpacing)
    }

    private func tabButton(_ value: JournalTab, _ title: String, _ symbol: String) -> some View {
        Button {
            if value == .home { showingArchive = false }
            tab = value
        } label: {
            navigationIcon(title, symbol: tab == value ? symbol + ".fill" : symbol, selected: tab == value)
        }.accessibilityAddTraits(tab == value ? .isSelected : [])
    }

    private func navigationIcon(_ title: String, symbol: String, selected: Bool) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 23, weight: selected ? .semibold : .medium))
            .foregroundStyle(selected ? (reduceTransparency ? JournalStyle.paper : JournalStyle.printInk) : JournalStyle.ink)
            .frame(maxWidth: .infinity, minHeight: Self.dockHeight)
            .background {
                if selected {
                    Circle()
                        .fill(reduceTransparency ? JournalStyle.accent : JournalStyle.postcardPaper)
                        .frame(width: 48, height: 48)
                        .matchedGeometryEffect(id: "selectedTab", in: dockSelection)
                }
            }
            .contentShape(Rectangle())
            .accessibilityLabel(title)
            .accessibilityShowsLargeContentViewer { Label(title, systemImage: symbol) }
    }

    private var mapPage: some View {
        VStack(alignment: .leading, spacing: 0) {
            Map(position: $camera) {
                UserAnnotation()
                ForEach(places) { place in
                    Annotation(place.featured.placeName ?? place.featured.displayTitle,
                               coordinate: place.featured.coordinate, anchor: .bottom) {
                        Button { reading = Reading(memory: place.featured, atPlace: true) } label: {
                            PostcardPin(place: place)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(place.count > 1 ? "\(place.count) postcards at \(place.featured.placeLabel)" : place.featured.displayTitle)
                        .accessibilityValue(place.moodDescription)
                        .accessibilityIdentifier("postcardPin")
                    }
                    .annotationTitles(.hidden)
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .mapControls { MapCompass(); MapUserLocationButton() }
            .overlay(alignment: .topLeading) {
                HStack(spacing: 8) {
                Button {
                    if memories.isEmpty { sheet = .write } else { withAnimation { fitAllPlaces() } }
                } label: {
                    Label(places.isEmpty ? "First postcard" : (places.count == 1 ? "1 place" : "\(places.count) places"),
                          systemImage: places.isEmpty ? "plus" : "viewfinder")
                        .font(.subheadline.weight(.medium)).padding(.horizontal, 13).frame(minHeight: 40)
                        .background(.regularMaterial, in: JournalStyle.roundedShape)
                }.buttonStyle(.plain)
                    .accessibilityLabel(places.isEmpty ? "Write your first postcard" : "Show all places")
                    Button { sheet = .find } label: {
                        Image(systemName: "magnifyingglass").frame(width: 44, height: 44)
                            .background(.regularMaterial, in: JournalStyle.roundedShape)
                    }.buttonStyle(.plain).accessibilityLabel("Find a postcard")
                }.padding(.leading, 14).padding(.top, 12)
            }
        }
        .onAppear {
            guard !framedMap else { return }
            framedMap = true
            fitAllPlaces()
        }
    }

    private func fitAllPlaces() {
        let pins = places
        guard let first = pins.first else {
            let fallback = MKCoordinateRegion(center: .init(latitude: 40.7295, longitude: -73.9935),
                                              latitudinalMeters: 6500, longitudinalMeters: 6500)
            camera = .userLocation(fallback: .region(fallback))
            return
        }
        guard pins.count > 1 else { camera = .region(journalRegion(first.featured.coordinate)); return }
        let bounds = pins.reduce(MKMapRect.null) { rect, pin in
            let point = MKMapPoint(pin.featured.coordinate)
            return rect.union(MKMapRect(x: point.x, y: point.y, width: 1, height: 1))
        }
        camera = .rect(bounds.insetBy(dx: -max(1100, bounds.width * 0.21), dy: -max(1100, bounds.height * 0.26)))
    }

    private var places: [PlacePin] {
        Dictionary(grouping: memories, by: \.pinPlace).values.compactMap { visits in
            guard let latest = visits.first else { return nil }
            // Visits arrive newest first. The face on the pin belongs to the card it opens.
            let featured = visits.first { $0.pinSymbol != nil }
                ?? visits.first { !$0.orderedPhotos.isEmpty } ?? latest
            let otherMood = visits.first { $0.pinSymbol != nil && $0.pinSymbol != featured.pinSymbol }
            return PlacePin(featured: featured, otherMood: otherMood, count: visits.count)
        }.sorted { $0.featured.date > $1.featured.date }
    }
}

// Nearby repeat visits share a pin. Each visit still has its original coordinates and date.
private struct PinPlace: Hashable {
    let latitude: Int
    let longitude: Int
}

private extension Memory {
    var pinPlace: PinPlace {
        PinPlace(latitude: Int((latitude * 10000).rounded()), longitude: Int((longitude * 10000).rounded()))
    }
}

private struct PlacePin: Identifiable {
    let featured: Memory
    let otherMood: Memory?
    let count: Int
    var id: PinPlace { featured.pinPlace }

    var moodDescription: String {
        [featured.moodCaption, featured.friendMood.map { (featured.friendSymbol ?? "") + " " + $0 } ?? "", otherMood?.moodCaption ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
    }
}

private struct PostcardPin: View {
    let place: PlacePin
    private var memory: Memory { place.featured }

    var body: some View {
        VStack(spacing: 0) {
            Group {
                if let symbol = memory.pinSymbol {
                    VStack(spacing: 0) {
                        HStack(spacing: 1) {
                            MoodSticker(symbol: symbol, size: 39)
                            if let second = (memory.moodSymbol == nil ? nil : memory.friendSymbol) ?? place.otherMood?.pinSymbol {
                                MoodSticker(symbol: second, size: 31)
                            } else if let photo = memory.orderedPhotos.first {
                                PhotoThumbnail(photo: photo).frame(width: 26, height: 26).clipShape(Circle())
                            }
                        }
                        if place.count > 1 {
                            Text("\(place.count) visits")
                        } else if memory.friendName != nil {
                            Text("Together")
                        } else if memory.mood != symbol {
                            Text(memory.mood)
                        }
                    }
                    .font(.caption2.weight(.semibold)).foregroundStyle(JournalStyle.ink)
                    .lineLimit(1).frame(width: 76).padding(.bottom, 4)
                    .background(JournalStyle.page, in: JournalStyle.roundedShape)
                    .overlay { JournalStyle.roundedShape.strokeBorder(JournalStyle.ink.opacity(0.15)) }
                } else if let photo = memory.orderedPhotos.first {
                    PhotoThumbnail(photo: photo)
                        .frame(width: 59, height: 44)
                        .clipShape(JournalStyle.roundedShape)
                        .overlay { JournalStyle.roundedShape.strokeBorder(.white, lineWidth: 2) }
                } else {
                    Image(systemName: "text.alignleft").font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(JournalStyle.ink).padding(7)
                        .background(JournalStyle.page, in: JournalStyle.roundedShape)
                }
            }
            .shadow(color: .black.opacity(0.20), radius: 2, y: 1)
            .overlay(alignment: .topTrailing) {
                if memory.pinSymbol == nil && place.count > 1 {
                    Text("\(place.count)").font(.caption2.bold()).foregroundStyle(.white)
                        .frame(minWidth: 18, minHeight: 18).background(JournalStyle.printInk, in: Capsule())
                        .offset(x: 6, y: -6)
                }
            }
            Rectangle().fill(JournalStyle.printInk).frame(width: 1.5, height: 4)
            Circle().fill(JournalStyle.printInk).frame(width: 5, height: 5)
        }
        .frame(minWidth: 44, minHeight: 44, alignment: .bottom)
        .padding(.top, 6).contentShape(Rectangle())
    }
}

func journalRegion(_ coordinate: CLLocationCoordinate2D) -> MKCoordinateRegion {
    MKCoordinateRegion(center: coordinate, latitudinalMeters: 800, longitudinalMeters: 800)
}
