//
//  PDFCopyService.swift
//  PureReader
//

import PDFKit

// Saves a document as a new PDF. It never replaces a file, and the copy keeps the original's password and restrictions.
final class PDFCopyService {
    private let queue = DispatchQueue(label: "com.PrateekMahendrakar.PureReader.copy",
                                      qos: .userInitiated)
    private let folder: URL

    init(folder: URL = .documentsDirectory) {
        self.folder = folder
    }

    func saveAnnotatedCopy(of document: PDFDocument, originalName: String) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            writeInBackground(document, originalName: originalName) { continuation.resume(with: $0) }
        }
    }

    private func writeInBackground(_ document: PDFDocument,
                                   originalName: String,
                                   completion: @escaping (Result<URL, Error>) -> Void) {
        queue.async { [folder] in
            completion(Result { try Self.write(document, to: folder, originalName: originalName) })
        }
    }

    // A failed write stays in the temporary folder, so Home never lists half a PDF.
    private static func write(_ document: PDFDocument, to folder: URL, originalName: String) throws -> URL {
        let fileManager = FileManager.default
        let temporaryURL = fileManager.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        defer { try? fileManager.removeItem(at: temporaryURL) }
        guard document.write(to: temporaryURL) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let copyURL = availableURL(in: folder, originalName: originalName)
        try fileManager.moveItem(at: temporaryURL, to: copyURL)
        return copyURL
    }

    // "Report" gives "Report (annotated)", then "Report (annotated) 2". So does "Report (annotated)" itself.
    private static func availableURL(in folder: URL, originalName: String) -> URL {
        let suffix = String(localized: "(annotated)")
        let escapedSuffix = NSRegularExpression.escapedPattern(for: suffix)
        let baseName = originalName.replacingOccurrences(of: " \(escapedSuffix)( \\d+)?$",
                                                         with: "",
                                                         options: .regularExpression)
        var url = folder.appending(path: "\(baseName) \(suffix).pdf")
        var copyNumber = 2
        while FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            url = folder.appending(path: "\(baseName) \(suffix) \(copyNumber).pdf")
            copyNumber += 1
        }
        return url
    }
}
