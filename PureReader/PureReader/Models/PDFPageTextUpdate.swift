//
//  PDFPageTextUpdate.swift
//  PureReader
//

import Foundation

enum PDFPageTextUpdate: Equatable {
    // Counts only the pages that need text recognition, starting at 1.
    case readingScannedPage(current: Int, total: Int)
    // One chunk per page that has text, in page order.
    case finished([PDFTextChunk])
}
