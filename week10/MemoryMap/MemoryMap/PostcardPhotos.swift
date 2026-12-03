import AVFoundation
import ImageIO
import PhotosUI
import SwiftUI
import UniformTypeIdentifiers
import UIKit

// Drafts hold a private copy of the selected pictures until the user taps Save.
struct DraftPhoto: Identifiable, Sendable {
    let id: UUID
    let image: Data
    let thumbnail: Data

    init(_ photo: PostcardPhoto) {
        id = photo.photoID
        image = photo.image
        thumbnail = photo.thumbnail
    }

    nonisolated private init(image: Data, thumbnail: Data) {
        self.id = UUID()
        self.image = image
        self.thumbnail = thumbnail
    }

    // Resize off the UI thread and encode only the pixels, without the original metadata.
    @concurrent static func prepare(_ data: Data) async throws -> DraftPhoto {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        func jpeg(maxSide: Int, quality: Double) throws -> Data {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxSide
            ]
            let buffer = NSMutableData()
            guard let pixels = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
                  let output = CGImageDestinationCreateWithData(buffer, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            CGImageDestinationAddImage(output, pixels, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
            guard CGImageDestinationFinalize(output) else { throw CocoaError(.fileWriteUnknown) }
            return buffer as Data
        }
        return try DraftPhoto(image: jpeg(maxSide: 1800, quality: 0.84), thumbnail: jpeg(maxSide: 480, quality: 0.80))
    }
}

struct PhotoAttachments: View {
    @Binding var photos: [DraftPhoto]
    @Binding var loading: Bool
    @State private var selection: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var cameraData: Data?
    @State private var problem: PhotoProblem?
    @Environment(\.openURL) private var openURL

    private enum PhotoProblem: String, Identifiable {
        case unavailable = "Camera unavailable"
        case denied = "Camera access is off"
        case unreadable = "Couldn’t add a photo"
        var id: Self { self }
        var message: String {
            switch self {
            case .unavailable: "Choose a photo from the library on this device."
            case .denied: "Allow camera access in Settings, or choose a photo from your library."
            case .unreadable: "Try choosing the photo again. The rest of your draft is still here."
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SmallHeading("Photos")
            if !photos.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 10) {
                        ForEach(Array(photos.enumerated()), id: \.element.id) { index, photo in
                            ZStack(alignment: .topTrailing) {
                                if let image = UIImage(data: photo.thumbnail) {
                                    Image(uiImage: image).resizable().scaledToFill()
                                        .frame(width: 106, height: 90).clipped()
                                }
                                Button { photos.removeAll { $0.id == photo.id } } label: {
                                    Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, .black.opacity(0.75)).font(.title3)
                                        .padding(7).contentShape(Rectangle())
                                }.accessibilityLabel("Remove photo \(index + 1)")
                            }
                            .clipShape(JournalStyle.roundedShape)
                        }
                    }
                }.scrollIndicators(.hidden)
            }
            HStack(spacing: 12) {
                Button { Task { await openCamera() } } label: { Label("Camera", systemImage: "camera") }
                    .accessibilityLabel("Take a photo")
                PhotosPicker(selection: $selection, maxSelectionCount: nil, selectionBehavior: .ordered,
                             matching: .images, photoLibrary: .shared()) {
                    Label("Photo library", systemImage: "photo.on.rectangle")
                }
            }
            .buttonStyle(.borderless).font(.subheadline.weight(.medium)).controlSize(.large).disabled(loading)
            if loading { ProgressView("Adding photos…").font(.footnote) }
        }
        .onChange(of: selection) { _, items in
            guard !items.isEmpty else { return }
            loading = true
        }
        .task(id: selection) {
            guard !selection.isEmpty else { return }
            var failed = false
            for item in selection {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self) else { throw CocoaError(.fileReadUnknown) }
                    let photo = try await DraftPhoto.prepare(data)
                    try Task.checkCancellation()
                    photos.append(photo)
                } catch {
                    if Task.isCancelled { return }
                    failed = true
                }
            }
            loading = false
            selection = []
            if failed { problem = .unreadable }
        }
        .fullScreenCover(isPresented: $showCamera, onDismiss: {
            guard let data = cameraData else { return }
            cameraData = nil
            loading = true
            Task {
                do { photos.append(try await DraftPhoto.prepare(data)) }
                catch { problem = .unreadable }
                loading = false
            }
        }) {
            CameraCapture { image in
                if let image {
                    cameraData = image.jpegData(compressionQuality: 0.94)
                    if cameraData == nil { problem = .unreadable }
                }
                showCamera = false
            }.ignoresSafeArea()
        }
        .alert(item: $problem) { error in
            if error == .denied {
                return Alert(title: Text(error.rawValue), message: Text(error.message),
                             primaryButton: .default(Text("Open Settings")) {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                             }, secondaryButton: .cancel())
            }
            return Alert(title: Text(error.rawValue), message: Text(error.message), dismissButton: .default(Text("OK")))
        }
    }

    private func openCamera() async {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { problem = .unavailable; return }
        let granted: Bool
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
            granted = await AVCaptureDevice.requestAccess(for: .video)
        } else {
            granted = AVCaptureDevice.authorizationStatus(for: .video) == .authorized
        }
        if granted { showCamera = true } else { problem = .denied }
    }
}

// The system camera supplies its own shutter, retake, use-photo, and cancel controls.
private struct CameraCapture: UIViewControllerRepresentable {
    let finish: (UIImage?) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let camera = UIImagePickerController()
        camera.sourceType = .camera
        camera.cameraCaptureMode = .photo
        camera.delegate = context.coordinator
        return camera
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let finish: (UIImage?) -> Void
        init(finish: @escaping (UIImage?) -> Void) { self.finish = finish }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            finish(info[.originalImage] as? UIImage)
        }
    }
}
