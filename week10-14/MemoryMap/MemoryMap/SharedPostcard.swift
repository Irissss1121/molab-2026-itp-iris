import CoreImage.CIFilterBuiltins
import Foundation
import ImageIO
import SwiftData
import SwiftUI

// Only the invitation URL is shared. The separate write key stays with the owner's memory.
@MainActor
enum PostcardSharing {
    static var defaultServer: String {
        // Existing cards keep their saved endpoint. Honor custom endpoints for new cards, too.
        if let previous = UserDefaults.standard.string(forKey: "postcardSharingServer"),
           !previous.isEmpty, previous != "http://localhost:8769" { return previous }
        #if targetEnvironment(simulator)
        return "http://localhost:8781"
        #else
        return ""
        #endif
    }

    static func serverURL(_ text: String) -> URL? {
        guard let url = URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil, ["", "/"].contains(url.path) else { return nil }
        let local = host == "localhost" || host.hasSuffix(".local") || host == "127.0.0.1" || host == "::1"
        return url.scheme == "https" || (url.scheme == "http" && local) ? url : nil
    }

    static func isLoopback(_ url: URL) -> Bool {
        let host = url.host?.lowercased()
        return ["localhost", "127.0.0.1", "::1", "[::1]"].contains { $0 == host }
    }

    struct Guest: Decodable { let name, mood, note: String }
    struct Reply: Decodable { let link: URL; let revision: Int; let guest: Guest? }
    struct Failure: LocalizedError {
        let message: String
        var status: Int? = nil
        var errorDescription: String? { message }
    }

    private struct OwnerHalf: Encodable {
        let revision: Int
        let author, place, date, title, mood, note: String
        var cover = "", credit = "", source = ""

        init(_ card: Memory) {
            revision = card.sharingRevision ?? 1
            author = card.sharingAuthor ?? ""
            place = card.placeLabel
            date = card.date.formatted(date: .abbreviated, time: .omitted)
            title = card.title ?? ""
            mood = card.moodCaption
            note = card.note
            // Re-encode the first thumbnail to share a small cover without camera metadata.
            if let photo = card.orderedPhotos.first, let image = UIImage(data: photo.thumbnail) {
                cover = image.jpegData(compressionQuality: 0.72)?.base64EncodedString() ?? ""
                if let file = CGImageSourceCreateWithData(photo.image as CFData, nil),
                   let metadata = CGImageSourceCopyPropertiesAtIndex(file, 0, nil) as? [CFString: Any],
                   let iptc = metadata[kCGImagePropertyIPTCDictionary] as? [CFString: Any] {
                    credit = iptc[kCGImagePropertyIPTCCredit] as? String ?? ""
                    source = iptc[kCGImagePropertyIPTCSource] as? String ?? ""
                }
            }
        }
    }

    private static func request(_ card: Memory, method: String) throws -> URLRequest {
        guard let base = card.sharingServer.flatMap(serverURL), let id = card.sharingID, let key = card.sharingKey else {
            throw Failure(message: "Choose a sharing server to create an invitation.")
        }
        var request = URLRequest(url: base.appendingPathComponent("owner").appendingPathComponent(id.uuidString.lowercased()))
        request.httpMethod = method
        request.timeoutInterval = 10
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer " + key, forHTTPHeaderField: "Authorization")
        return request
    }

    private static func send(_ request: URLRequest) async throws -> Data {
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let reason = (try? JSONDecoder().decode([String: String].self, from: data))?["message"]
            throw Failure(message: reason ?? "The sharing server could not complete this request.", status: (response as? HTTPURLResponse)?.statusCode)
        }
        return data
    }

    static func sync(_ card: Memory, republish: Bool = false) async throws {
        guard let context = card.modelContext, let id = card.sharingID else { return }
        let upload = republish || card.uploadedRevision != card.sharingRevision
        var call = try request(card, method: upload ? "PUT" : "GET")
        if upload {
            call.setValue("application/json", forHTTPHeaderField: "Content-Type")
            call.httpBody = try JSONEncoder().encode(OwnerHalf(card))
        }
        let result = try JSONDecoder().decode(Reply.self, from: await send(call))
        guard card.modelContext != nil, !card.isDeleted, card.sharingID == id else { return }
        let url = result.link.absoluteString
        let newest = max(card.uploadedRevision ?? 0, result.revision)
        // A slow response from before the friend replied must not erase a saved reply.
        if let guest = result.guest {
            card.friendName = guest.name
            card.friendMood = guest.mood
            card.friendNote = guest.note
        }
        if card.inviteLink != url { card.inviteLink = url }
        if card.uploadedRevision != newest { card.uploadedRevision = newest }
        if context.hasChanges { try context.save() }
    }

    static func close(_ card: Memory) async throws {
        if card.sharingID != nil {
            _ = try await send(request(card, method: "DELETE"))
        }
    }
}

struct InviteFriendView: View {
    let card: Memory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @AppStorage("postcardInviteEndpoint") private var server = PostcardSharing.defaultServer
    @AppStorage("postcardWriterName") private var writerName = ""
    @State private var busy = false
    @State private var problem: String?
    @State private var editingServer = false
    @State private var checkedLink: URL?
    @State private var canRepublish = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text(card.placeLabel).font(.subheadline).foregroundStyle(JournalStyle.secondary)
                    Text("Write together").font(.largeTitle.bold()).tracking(-1.4)
                    if let link = checkedLink, link.absoluteString == card.inviteLink {
                        if let name = card.friendName {
                            Label(name + " added their half.", systemImage: "checkmark.circle")
                        } else if PostcardSharing.isLoopback(link) {
                            Text("Open the guest page here to try writing the other half.")
                        } else {
                            Text("Your friend can scan this code or open the link in their browser.")
                            if link.host?.lowercased().hasSuffix(".local") == true {
                                Label("Join the same Wi-Fi as the Mac.", systemImage: "wifi")
                                    .font(.subheadline).foregroundStyle(JournalStyle.secondary)
                            }
                        }
                        if !PostcardSharing.isLoopback(link) {
                            if card.friendName == nil, let code = invitationCode(for: link) {
                                Image(uiImage: code).interpolation(.none).resizable()
                                    .scaledToFit().frame(width: 176, height: 176)
                                    .padding(24).background(.white, in: JournalStyle.roundedShape)
                                    .frame(maxWidth: .infinity)
                                    .accessibilityLabel("Scan to open this postcard")
                            }
                            ShareLink(item: link) {
                                Label("Share invitation", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                            }.buttonStyle(JournalButton())
                        }
                        Button("Open guest page") { openURL(link) }
                        Button("Check for a reply") { update() }.disabled(busy)
                    } else {
                        if card.inviteLink != nil {
                            if busy {
                                ProgressView("Checking invitation…")
                            } else if canRepublish && card.friendName == nil {
                                Button("Create a new invitation link") { update(republish: true) }.buttonStyle(JournalButton())
                            } else {
                                Button("Refresh invitation") { update() }.buttonStyle(JournalButton())
                            }
                        } else {
                            Text("Invite one friend to add a mood and a few words to this postcard. Anyone with the link can see this card and its cover photo.")
                            TextField("Your name (optional)", text: $writerName)
                                .textContentType(.givenName).textFieldStyle(.roundedBorder)
                            Button(busy ? "Creating invitation…" : "Create invitation link") { update() }
                                .buttonStyle(JournalButton()).disabled(busy)
                        }
                        DisclosureGroup("Connection settings", isExpanded: $editingServer) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("In Finder, double-click Sharing/Start Sharing.command on the Mac. Keep it open while your friend replies.")
                                    .font(.footnote)
                                TextField("Mac address", text: $server)
                                    .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                                    .textFieldStyle(.roundedBorder).accessibilityLabel("Sharing server address")
                            }.padding(.vertical, 8)
                        }
                    }
                    if let problem { Text(problem).font(.footnote).foregroundStyle(.red) }
                }
                .frame(maxWidth: 550).padding(22).frame(maxWidth: .infinity)
            }
            .background(JournalStyle.paper).foregroundStyle(JournalStyle.ink).tint(JournalStyle.ink)
            .task {
                // A new demo session can give this card a new public address.
                if card.inviteLink != nil { update() }
            }
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }

    // The code contains the same guest URL as the system share button.
    private func invitationCode(for link: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(link.absoluteString.utf8)
        guard let image = filter.outputImage,
              let pixels = CIContext().createCGImage(image, from: image.extent) else { return nil }
        return UIImage(cgImage: pixels)
    }

    private func update(republish: Bool = false) {
        guard !busy else { return }
        problem = nil
        if card.inviteLink == nil {
            guard let endpoint = PostcardSharing.serverURL(server) else {
                editingServer = true
                problem = "Enter the sharing server’s HTTPS address or its local Wi-Fi name."
                return
            }
            if card.sharingServer != endpoint.absoluteString || card.sharingID == nil {
                card.sharingServer = endpoint.absoluteString
                card.sharingID = UUID()
                card.sharingKey = UUID().uuidString.lowercased()
                card.uploadedRevision = nil
                card.sharingRevision = 1
            }
        }
        if card.inviteLink == nil && card.sharingAuthor != String(writerName.prefix(80)) {
            card.sharingAuthor = String(writerName.prefix(80))
            card.sharingRevision = (card.sharingRevision ?? 0) + 1
        }
        do { try card.modelContext?.save() } catch { problem = error.localizedDescription; return }
        busy = true
        Task {
            defer { busy = false }
            do {
                try await PostcardSharing.sync(card, republish: republish)
                checkedLink = card.inviteLink.flatMap(URL.init(string:))
                canRepublish = false
            } catch {
                checkedLink = nil
                canRepublish = (error as? PostcardSharing.Failure)?.status == 404
                if canRepublish {
                    problem = "This card hasn’t been shared from this server."
                } else if error is URLError {
                    problem = "Open Sharing/Start Sharing.command on the Mac, wait for Ready, then try again."
                } else {
                    problem = error.localizedDescription
                }
            }
        }
    }
}
