import Foundation
import FirebaseStorage
import LasenCore

/// Sends scanned pages even when the phone was offline at scan time (spec §7, §8):
/// pages are written to the phone first, the invoice appears as "Waiting to send", and the
/// upload is retried until it succeeds. Then the invoice is marked "queued" for the server.
@MainActor
final class InvoiceUploader {
    static let shared = InvoiceUploader()
    private var running: Set<String> = []

    private var root: URL {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("invoice-queue", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    struct Pending: Codable {
        let restaurantId: String
        let invoiceId: String
        let files: [String]          // file names in the invoice's folder
        let isPDF: Bool
    }

    /// Saves pages locally and starts sending. Returns the paths the pages will have in Storage.
    func enqueue(restaurantId: String, invoiceId: String, pages: [Data], isPDF: Bool) throws -> [String] {
        let folder = root.appendingPathComponent(invoiceId, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var names: [String] = []
        for (i, data) in pages.enumerated() {
            let name = isPDF ? "invoice.pdf" : "page-\(i + 1).jpg"
            try data.write(to: folder.appendingPathComponent(name), options: .atomic)
            names.append(name)
        }
        let pending = Pending(restaurantId: restaurantId, invoiceId: invoiceId, files: names, isPDF: isPDF)
        try JSONEncoder().encode(pending).write(to: folder.appendingPathComponent("manifest.json"), options: .atomic)
        send(pending)
        return names.map { Self.storagePath(restaurantId: restaurantId, invoiceId: invoiceId, file: $0) }
    }

    static func storagePath(restaurantId: String, invoiceId: String, file: String) -> String {
        "restaurants/\(restaurantId)/invoices/\(invoiceId)/\(file)"
    }

    /// Call on launch and when the app comes back online/foreground.
    func resumeAll() {
        guard let folders = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else { return }
        for f in folders {
            if let data = try? Data(contentsOf: f.appendingPathComponent("manifest.json")),
               let p = try? JSONDecoder().decode(Pending.self, from: data) {
                send(p)
            }
        }
    }

    private func send(_ p: Pending) {
        guard !running.contains(p.invoiceId) else { return }
        running.insert(p.invoiceId)
        let folder = root.appendingPathComponent(p.invoiceId, isDirectory: true)
        Task {
            defer { running.remove(p.invoiceId) }
            do {
                var paths: [String] = []
                for name in p.files {
                    let path = Self.storagePath(restaurantId: p.restaurantId, invoiceId: p.invoiceId, file: name)
                    let meta = StorageMetadata()
                    meta.contentType = p.isPDF ? "application/pdf" : "image/jpeg"
                    _ = try await Storage.storage().reference(withPath: path)
                        .putFileAsync(from: folder.appendingPathComponent(name), metadata: meta)
                    paths.append(path)
                }
                try await Backend.db.collection("restaurants").document(p.restaurantId)
                    .collection("invoices").document(p.invoiceId)
                    .setData(["status": InvoiceStatus.queued.rawValue, "pagePaths": paths], merge: true)
                try? FileManager.default.removeItem(at: folder)
            } catch {
                // Stays in the queue; retried on the next resume.
            }
        }
    }
}
