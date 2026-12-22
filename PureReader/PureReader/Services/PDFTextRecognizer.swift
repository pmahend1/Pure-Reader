//
//  PDFTextRecognizer.swift
//  PureReader
//

import PDFKit
import Vision

final class PDFTextRecognizer {
    private static let renderScale: CGFloat = 2
    // Keeps poster-sized pages from allocating hundreds of megabytes per bitmap.
    private static let maximumPixelLength: CGFloat = 4096
    // PDFView shows the crop box, so read what the reader sees rather than the full media box.
    private static let displayBox = PDFDisplayBox.cropBox

    // Blocks the calling thread, often for a second or more; call it from a background queue.
    func recognizedText(on page: PDFPage) throws -> String {
        guard let image = Self.image(of: page) else { return "" }

        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        try VNImageRequestHandler(cgImage: image).perform([request])

        return (request.results ?? [])
            .compactMap { $0.topCandidates(1).first?.string }
            .joined(separator: "\n")
    }

    private static func image(of page: PDFPage) -> CGImage? {
        let pageSize = page.bounds(for: displayBox).size
        let longestSide = max(pageSize.width, pageSize.height)
        guard longestSide > 0 else { return nil }

        // The thumbnail is fitted inside this square, so a page rotated sideways keeps its full resolution.
        let pixelLength = min(longestSide * renderScale, maximumPixelLength)
        return page.thumbnail(of: CGSize(width: pixelLength, height: pixelLength), for: displayBox).cgImage
    }
}
