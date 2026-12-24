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

    func saveCopy(of document: PDFDocument, originalName: String, kind: PDFCopyKind) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            writeInBackground(document, originalName: originalName, kind: kind) { continuation.resume(with: $0) }
        }
    }

    private func writeInBackground(_ document: PDFDocument,
                                   originalName: String,
                                   kind: PDFCopyKind,
                                   completion: @escaping (Result<URL, Error>) -> Void) {
        queue.async { [folder] in
            completion(Result { try Self.write(document, to: folder, originalName: originalName, kind: kind) })
        }
    }

    // A failed write stays in the temporary folder, so Home never lists half a PDF.
    private static func write(_ document: PDFDocument,
                              to folder: URL,
                              originalName: String,
                              kind: PDFCopyKind) throws -> URL {
        let fileManager = FileManager.default
        let temporaryURL = fileManager.temporaryDirectory.appending(path: "\(UUID().uuidString).pdf")
        defer { try? fileManager.removeItem(at: temporaryURL) }
        guard document.write(to: temporaryURL) else {
            throw CocoaError(.fileWriteUnknown)
        }
        let copyURL = availableURL(in: folder, originalName: originalName, kind: kind)
        try fileManager.moveItem(at: temporaryURL, to: copyURL)
        return copyURL
    }

    /*
     * "Report" gives "Report_annotated", then "Report_annotated_2". A copy of a copy gets one suffix, not two,
     * and a signed PDF stays "signed" when it's annotated later.
     */
    private static func availableURL(in folder: URL, originalName: String, kind: PDFCopyKind) -> URL {
        var baseName = originalName
        var suffix = kind.suffix
        for originalKind in PDFCopyKind.allCases {
            let pattern = NSRegularExpression.escapedPattern(for: originalKind.suffix) + "(_\\d+)?$"
            guard let range = originalName.range(of: pattern, options: .regularExpression) else { continue }
            baseName.removeSubrange(range)
            if originalKind == .signed {
                suffix = originalKind.suffix
            }
            break
        }

        var url = folder.appending(path: "\(baseName)\(suffix).pdf")
        var copyNumber = 2
        while FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            url = folder.appending(path: "\(baseName)\(suffix)_\(copyNumber).pdf")
            copyNumber += 1
        }
        return url
    }
}
