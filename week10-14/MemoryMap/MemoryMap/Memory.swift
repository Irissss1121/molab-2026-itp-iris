import CoreLocation
import Foundation
import SwiftData

// Each Memory represents one pin. @Model lets SwiftData save it and load it again.
@Model
final class Memory {
    var latitude: Double
    var longitude: Double
    var date: Date
    var mood = ""
    // Older postcards have only a mood label. A chosen emoji can also accompany any custom wording.
    var moodEmoji: String?
    var note = ""

    // Optional fields let SwiftData open entries created by the original prototype.
    var title: String?
    var placeName: String?

    // These are empty for private cards, including entries made before invitations existed.
    var sharingID: UUID?
    var sharingKey: String?
    var sharingServer: String?
    var sharingAuthor: String?
    var sharingRevision: Int?
    var uploadedRevision: Int?
    var inviteLink: String?
    var friendName: String?
    var friendMood: String?
    var friendNote: String?

    var friendSymbol: String? { JournalMood.symbol(for: friendMood ?? "", preferred: nil) }
    var pinSymbol: String? { moodSymbol ?? friendSymbol }
    var needsShareSync: Bool {
        sharingID != nil && (uploadedRevision != sharingRevision || friendName == nil)
    }

    // Each photo belongs to this postcard. Deleting it also removes its pictures.
    @Relationship(deleteRule: .cascade) var photos: [PostcardPhoto]?

    var orderedPhotos: [PostcardPhoto] {
        (photos ?? []).sorted { $0.position < $1.position }
    }

    var moodSymbol: String? { JournalMood.symbol(for: mood, preferred: moodEmoji) }

    var moodCaption: String {
        guard let symbol = moodSymbol, !mood.contains(symbol) else { return mood }
        return symbol + " " + mood
    }

    var displayTitle: String {
        if let title, !title.isEmpty { return title }
        if let line = note.split(whereSeparator: { $0.isNewline }).first { return String(line) }
        if !mood.isEmpty { return "Feeling " + mood.lowercased() }
        return "Memory at " + date.formatted(date: .omitted, time: .shortened)
    }

    var placeLabel: String {
        if let placeName, !placeName.isEmpty { return placeName }
        return coordinatesText(coordinate)
    }

    // MapKit needs a coordinate, so we combine the stored latitude and longitude here.
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    init(at coordinate: CLLocationCoordinate2D) {
        latitude = coordinate.latitude
        longitude = coordinate.longitude
        // Set the date when the memory is created. Later edits keep this timestamp.
        date = Date()
    }
}

@Model
final class PostcardPhoto {
    var photoID: UUID
    var position: Int
    @Attribute(.externalStorage) var image: Data
    var thumbnail: Data

    init(_ draft: DraftPhoto, position: Int) {
        photoID = draft.id
        image = draft.image
        thumbnail = draft.thumbnail
        self.position = position
    }
}

enum JournalMood: String, CaseIterable {
    case happy = "Happy", calm = "Calm", excited = "Excited"
    case sad = "Sad", stressed = "Stressed", tired = "Tired"

    var emoji: String {
        switch self {
        case .happy: "😊"
        case .calm: "😌"
        case .excited: "🤩"
        case .sad: "😢"
        case .stressed: "😣"
        case .tired: "😴"
        }
    }

    static func symbol(for words: String, preferred: String?) -> String? {
        let text = words.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        // Keep an emoji the writer typed, including multi-character emoji such as 🌤️.
        if let typed = text.first(where: { character in
            character.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.value == 0x20E3 }
        }) { return String(typed) }
        if let preset = allCases.first(where: { $0.rawValue.caseInsensitiveCompare(text) == .orderedSame }) {
            return preset.emoji
        }
        if let preferred { return preferred }
        // These names were used on the original sample postcards. Unknown wording stays neutral.
        switch text.lowercased() {
        case "curious": return "🤔"
        case "amused": return "😄"
        case "unhurried": return "😌"
        case "wistful": return "🥹"
        default: return "💭"
        }
    }
}
