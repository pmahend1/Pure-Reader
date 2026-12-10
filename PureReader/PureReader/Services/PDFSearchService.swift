//
//  PDFSearchService.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import PDFKit

public final class PDFSearchService {
    static let maximumMatches = 500
    private static let batchSize = 20
    private static let snippetRadius = 40

    private let queue = DispatchQueue(label: "com.PrateekMahendrakar.PureReader.search",
                                      qos: .userInitiated)

    func matches(for term: String, in document: PDFDocument) -> AsyncStream<[PDFSearchMatch]> {
        AsyncStream { continuation in
            let cancellation = PDFSearchCancellation()
            continuation.onTermination = { _ in cancellation.cancel() }

            queue.async {
                var pageTextCache = [Int: NSString]()
                var batch = [PDFSearchMatch]()
                var previous: PDFSelection?
                var total = 0

                while cancellation.isCancelled == false, total < Self.maximumMatches {
                    guard let selection = document.findString(term,
                                                              fromSelection: previous,
                                                              withOptions: .caseInsensitive) else { break }
                    // Guard against an infinite loop if PDFKit ever returns the same hit twice.
                    if let previous, Self.isSameLocation(previous, selection) {
                        break
                    }
                    previous = selection

                    guard let match = Self.makeMatch(from: selection,
                                                     in: document,
                                                     pageTextCache: &pageTextCache) else { continue }
                    batch.append(match)
                    total += 1

                    if batch.count == Self.batchSize {
                        continuation.yield(batch)
                        batch.removeAll(keepingCapacity: true)
                    }
                }

                if batch.isEmpty == false {
                    continuation.yield(batch)
                }
                continuation.finish()
            }
        }
    }

    private static func makeMatch(from selection: PDFSelection,
                                  in document: PDFDocument,
                                  pageTextCache: inout [Int: NSString]) -> PDFSearchMatch? {
        guard let page = selection.pages.first,
              selection.numberOfTextRanges(on: page) > 0 else { return nil }

        let pageIndex = document.index(for: page)
        let pageText: NSString
        if let cached = pageTextCache[pageIndex] {
            pageText = cached
        } else {
            pageText = (page.string ?? "") as NSString
            pageTextCache[pageIndex] = pageText
        }

        let matchRange = selection.range(at: 0, on: page)
        guard matchRange.location != NSNotFound,
              NSMaxRange(matchRange) <= pageText.length else { return nil }

        let prefixStart = max(0, matchRange.location - snippetRadius)
        let suffixEnd = min(pageText.length, NSMaxRange(matchRange) + snippetRadius)
        let prefixRange = NSRange(location: prefixStart, length: matchRange.location - prefixStart)
        let suffixRange = NSRange(location: NSMaxRange(matchRange), length: suffixEnd - NSMaxRange(matchRange))

        return PDFSearchMatch(selection: selection,
                              pageIndex: pageIndex,
                              pageLabel: page.label ?? String(pageIndex + 1),
                              snippetPrefix: collapsedWhitespace(pageText.substring(with: prefixRange)),
                              matchedText: collapsedWhitespace(pageText.substring(with: matchRange)),
                              snippetSuffix: collapsedWhitespace(pageText.substring(with: suffixRange)))
    }

    // Keeps a single leading/trailing space so "the" + "invoice" doesn't render as "theinvoice".
    private static func collapsedWhitespace(_ text: String) -> String {
        text.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    private static func isSameLocation(_ lhs: PDFSelection, _ rhs: PDFSelection) -> Bool {
        guard let page = lhs.pages.first, rhs.pages.first === page else { return false }
        return NSEqualRanges(lhs.range(at: 0, on: page), rhs.range(at: 0, on: page))
    }
}
