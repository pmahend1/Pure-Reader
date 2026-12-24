//
//  SignatureStore.swift
//  PureReader
//

import UIKit

// Keeps one signature on this device, for the next PDF. It's encrypted while the device is locked and never backed up.
final class SignatureStore {
    private let folder: URL

    private var fileURL: URL {
        folder.appending(path: "signature.png")
    }

    init(folder: URL = .applicationSupportDirectory.appending(path: "Signature", directoryHint: .isDirectory)) {
        self.folder = folder
    }

    func load() -> UIImage? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return UIImage(data: data)
    }

    func save(_ image: UIImage) throws {
        guard let data = image.pngData() else {
            throw CocoaError(.fileWriteUnknown)
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // The folder is excluded rather than the file, because each save replaces the file and its attributes.
        var folderURL = folder
        var resourceValues = URLResourceValues()
        resourceValues.isExcludedFromBackup = true
        try folderURL.setResourceValues(resourceValues)
        try data.write(to: fileURL, options: [.atomic, .completeFileProtection])
    }

    func delete() throws {
        guard FileManager.default.fileExists(atPath: fileURL.path(percentEncoded: false)) else { return }
        try FileManager.default.removeItem(at: fileURL)
    }
}
