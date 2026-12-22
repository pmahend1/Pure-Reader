//
//  PDFPageTextService.swift
//  PureReader
//

import PDFKit

// Reads one document's page texts, using text recognition for pages without a text layer.
final class PDFPageTextService {
    private let document: PDFDocument
    private let recognizeText: (PDFPage) throws -> String
    // PDFDocument isn't safe to read from several threads at once, so pages are read on one serial queue.
    private let queue = DispatchQueue(label: "com.PrateekMahendrakar.PureReader.pageText",
                                      qos: .userInitiated)
    // Only touched on `queue`.
    private var recognizedTexts = [Int: String]()

    init(document: PDFDocument,
         recognizeText: @escaping (PDFPage) throws -> String = PDFTextRecognizer().recognizedText(on:)) {
        self.document = document
        self.recognizeText = recognizeText
    }

    // Reads the first `pageCount` pages. The last update is `.finished`, unless the reader stops listening first.
    func pageTexts(pageCount: Int) -> AsyncStream<PDFPageTextUpdate> {
        AsyncStream { continuation in
            let cancellation = CancellationFlag()
            continuation.onTermination = { _ in cancellation.cancel() }

            queue.async {
                self.readPages(pageCount: pageCount, cancellation: cancellation, continuation: continuation)
                continuation.finish()
            }
        }
    }

    private func readPages(pageCount: Int,
                           cancellation: CancellationFlag,
                           continuation: AsyncStream<PDFPageTextUpdate>.Continuation) {
        var texts = [Int: String]()
        var scannedPageIndices = [Int]()
        for pageIndex in 0..<min(pageCount, document.pageCount) {
            guard cancellation.isCancelled == false else { return }
            let text = document.page(at: pageIndex)?.string ?? ""
            if Self.isBlank(text) == false {
                texts[pageIndex] = text
            } else if let recognizedText = recognizedTexts[pageIndex] {
                texts[pageIndex] = recognizedText
            } else {
                scannedPageIndices.append(pageIndex)
            }
        }

        for (offset, pageIndex) in scannedPageIndices.enumerated() {
            guard cancellation.isCancelled == false else { return }
            continuation.yield(.readingScannedPage(current: offset + 1, total: scannedPageIndices.count))
            // A page that can't be read is left out and not cached, so the next attempt tries it again.
            guard let page = document.page(at: pageIndex),
                  let text = autoreleasepool(invoking: { try? recognizeText(page) }) else { continue }
            recognizedTexts[pageIndex] = text
            texts[pageIndex] = text
        }

        let pages = texts
            .filter { Self.isBlank($0.value) == false }
            .sorted { $0.key < $1.key }
            .map { PDFTextChunk(text: $0.value, pageRange: ($0.key + 1)...($0.key + 1)) }
        continuation.yield(.finished(pages))
    }

    private static func isBlank(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}
