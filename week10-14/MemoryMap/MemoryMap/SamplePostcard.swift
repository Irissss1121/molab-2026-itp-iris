import CoreLocation
import SwiftData
import UIKit

// The launch samples are ordinary memories. Readers can edit or delete them like their own cards.
struct SamplePostcard: Decodable {
    let title, place, mood, note, photo: String
    let latitude, longitude: Double
    let date: Date

    static func installIfNeeded(in container: ModelContainer) throws {
        let defaults = UserDefaults.standard
        let installedKey = "didInstallSamplePostcards"
        guard !defaults.bool(forKey: installedKey) else { return }

        // Save all four together. If a resource cannot be read, the next launch can retry.
        let context = ModelContext(container)
        context.autosaveEnabled = false
        if try context.fetchCount(FetchDescriptor<Memory>()) == 0 {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let manifest = try bundledData("sample-postcards", extension: "json")
            for sample in try decoder.decode([SamplePostcard].self, from: manifest) {
                let image = try bundledData(sample.photo, extension: "jpg")
                guard let thumbnail = UIImage(data: image)?
                    .preparingThumbnail(of: CGSize(width: 440, height: 440))?
                    .jpegData(compressionQuality: 0.80) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                let memory = Memory(at: CLLocationCoordinate2D(latitude: sample.latitude, longitude: sample.longitude))
                memory.title = sample.title
                memory.placeName = sample.place
                memory.mood = sample.mood
                memory.note = sample.note
                memory.date = sample.date
                let draft = DraftPhoto(image: image, thumbnail: thumbnail)
                memory.photos = [PostcardPhoto(draft, position: 0)]
                context.insert(memory)
            }
            try context.save()
        }
        // Remember the decision even if the reader later deletes every postcard.
        defaults.set(true, forKey: installedKey)
    }

    private static func bundledData(_ name: String, extension suffix: String) throws -> Data {
        guard let url = Bundle.main.url(forResource: name, withExtension: suffix) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }
}
