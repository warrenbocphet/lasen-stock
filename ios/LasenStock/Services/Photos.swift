import SwiftUI
import UIKit
import FirebaseStorage
import LasenCore

/// Photos are stored in Firebase Storage under restaurants/{rid}/{folder}/… (see storage.rules).
enum Photos {
    /// Shrinks a picture and encodes it as JPEG. Item photos are small; invoice pages are bigger.
    static func jpeg(_ image: UIImage, maxLongEdge: Double, quality: CGFloat = 0.7) -> Data? {
        let size = ImageSizing.fit(width: image.size.width, height: image.size.height, maxLongEdge: maxLongEdge)
        guard size.width > 0 else { return nil }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: CGSize(width: size.width, height: size.height), format: format).image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: size.width, height: size.height))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    static func itemPhotoPath(restaurantId: String, itemId: String) -> String {
        "restaurants/\(restaurantId)/items/\(itemId)-\(UUID().uuidString.prefix(8)).jpg"
    }

    /// Uploads, then calls `done` with an error or nil. Tracked by the sync line, with Retry on failure.
    @MainActor
    static func upload(_ data: Data, to path: String, sync: SyncMonitor, then: @escaping @MainActor () -> Void) {
        let meta = StorageMetadata()
        meta.contentType = "image/jpeg"
        sync.write("the photo") { done in
            Storage.storage().reference(withPath: path).putData(data, metadata: meta) { _, error in
                done(error)
                if error == nil { Task { @MainActor in then() } }
            }
        }
    }
}

/// Download URLs, looked up once per path.
@MainActor
final class PhotoURLCache {
    static let shared = PhotoURLCache()
    private var urls: [String: URL] = [:]

    func url(for path: String) async -> URL? {
        if let u = urls[path] { return u }
        guard let u = try? await Storage.storage().reference(withPath: path).downloadURL() else { return nil }
        urls[path] = u
        return u
    }
}

/// An item photo, or the first-letter tile while loading / when there is none.
struct ItemPhotoView: View {
    let path: String?
    let name: String
    let section: StockSection
    var size: CGFloat = 40
    var corner: CGFloat = 10

    @State private var url: URL?

    var body: some View {
        ZStack {
            ItemThumb(name: name, section: section, size: size)
            if let url {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    }
                }
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
            }
        }
        .frame(width: size, height: size)
        .task(id: path) {
            url = nil
            if let path { url = await PhotoURLCache.shared.url(for: path) }
        }
        .accessibilityHidden(true)
    }
}

/// The system camera (UIKit). Photos from the library use SwiftUI's PhotosPicker (no permission needed).
struct CameraPicker: UIViewControllerRepresentable {
    let onPick: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    static var isAvailable: Bool { UIImagePickerController.isSourceTypeAvailable(.camera) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onPick(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
