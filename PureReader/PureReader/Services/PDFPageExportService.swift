//
//  PDFPageExportService.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import PDFKit
import UIKit

final class PDFPageExportService {
    private static let renderScale: CGFloat = 2
    // Keeps poster-sized pages from allocating hundreds of megabytes per bitmap.
    private static let maximumPixelLength: CGFloat = 4096
    private static let jpegQuality: CGFloat = 0.85
    // PDFView shows the crop box, so export what the reader sees rather than the full media box.
    private static let displayBox = PDFDisplayBox.cropBox

    private let queue = DispatchQueue(label: "com.PrateekMahendrakar.PureReader.export",
                                      qos: .userInitiated)
    private let exportFolder: URL

    init(exportFolder: URL = FileManager.default.temporaryDirectory.appending(path: "PageExports",
                                                                               directoryHint: .isDirectory)) {
        self.exportFolder = exportFolder
    }

    // Yields one JPEG file URL per exported page. Each export replaces the files of the previous one.
    func jpegFiles(for pageIndices: [Int], of document: PDFDocument, baseName: String) -> AsyncThrowingStream<URL, Error> {
        AsyncThrowingStream { continuation in
            let cancellation = CancellationFlag()
            continuation.onTermination = { _ in cancellation.cancel() }

            queue.async { [exportFolder] in
                do {
                    try Self.makeEmptyFolder(at: exportFolder)
                    let pageNumberWidth = String(document.pageCount).count

                    for pageIndex in pageIndices {
                        guard cancellation.isCancelled == false else { break }
                        guard let page = document.page(at: pageIndex),
                              let data = autoreleasepool(invoking: { Self.jpegData(for: page) }) else { continue }

                        let fileName = Self.fileName(baseName: baseName,
                                                     pageNumber: pageIndex + 1,
                                                     pageNumberWidth: pageNumberWidth)
                        let fileURL = exportFolder.appending(path: fileName)
                        try data.write(to: fileURL, options: .atomic)
                        continuation.yield(fileURL)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }

    static func fileName(baseName: String, pageNumber: Int, pageNumberWidth: Int) -> String {
        let paddedPageNumber = String(format: "%0\(pageNumberWidth)d", pageNumber)
        return "\(baseName) \(paddedPageNumber).jpg"
    }

    private static func makeEmptyFolder(at folder: URL) throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: folder.path(percentEncoded: false)) {
            try fileManager.removeItem(at: folder)
        }
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private static func jpegData(for page: PDFPage) -> Data? {
        let pageSize = displayedSize(of: page)
        let longestSide = max(pageSize.width, pageSize.height)
        guard longestSide > 0 else { return nil }

        let scale = min(renderScale, maximumPixelLength / longestSide)
        let imageSize = CGSize(width: (pageSize.width * scale).rounded(),
                               height: (pageSize.height * scale).rounded())
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: imageSize, format: format)
        return renderer.jpegData(withCompressionQuality: jpegQuality) { context in
            // JPEG has no transparency, so pages without a background would otherwise turn black.
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: imageSize))

            // PDF coordinates start at the bottom left; UIKit's start at the top left.
            let cgContext = context.cgContext
            cgContext.translateBy(x: 0, y: imageSize.height)
            cgContext.scaleBy(x: scale, y: -scale)
            page.draw(with: displayBox, to: cgContext)
        }
    }

    private static func displayedSize(of page: PDFPage) -> CGSize {
        let boxSize = page.bounds(for: displayBox).size
        let isSideways = page.rotation % 180 != 0
        return isSideways ? CGSize(width: boxSize.height, height: boxSize.width) : boxSize
    }
}
