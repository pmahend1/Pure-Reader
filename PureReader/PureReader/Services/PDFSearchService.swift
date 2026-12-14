//
//  PDFSearchService.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import PDFKit

public final class PDFSearchService {
    // A safety limit, not a display limit: a single letter in a long, text-heavy PDF can match millions of times.
    static let defaultMaximumMatches = 50_000
    private static let firstBatchSize = 20
    // Each batch redraws the results list and every highlight, so later batches go out on a timer instead of a count.
    private static let batchIntervalNanoseconds: UInt64 = 250_000_000
    private static let snippetRadius = 40

    let maximumMatches: Int
    private let queue = DispatchQueue(label: "com.PrateekMahendrakar.PureReader.search",
                                      qos: .userInitiated)

    init(maximumMatches: Int = defaultMaximumMatches) {
        self.maximumMatches = maximumMatches
    }

    func matches(for term: String, in document: PDFDocument) -> AsyncStream<[PDFSearchMatch]> {
        AsyncStream { continuation in
            let cancellation = CancellationFlag()
            continuation.onTermination = { _ in cancellation.cancel() }

            queue.async { [maximumMatches] in
                var pageTextCache = [Int: NSString]()
                var batch = [PDFSearchMatch]()
                var previous: PDFSelection?
                var total = 0
                var hasYielded = false
                var lastYieldTime = DispatchTime.now().uptimeNanoseconds

                while cancellation.isCancelled == false, total < maximumMatches {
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

                    let now = DispatchTime.now().uptimeNanoseconds
                    let isFirstBatchFull = hasYielded == false && batch.count == Self.firstBatchSize
                    let isBatchDue = now - lastYieldTime >= Self.batchIntervalNanoseconds
                    if isFirstBatchFull || isBatchDue {
                        continuation.yield(batch)
                        batch.removeAll(keepingCapacity: true)
                        hasYielded = true
                        lastYieldTime = now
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

        let prefixStart = wordAlignedStart(max(0, matchRange.location - snippetRadius),
                                           before: matchRange.location,
                                           in: pageText)
        let suffixEnd = wordAlignedEnd(min(pageText.length, NSMaxRange(matchRange) + snippetRadius),
                                       after: NSMaxRange(matchRange),
                                       in: pageText)
        let prefixRange = NSRange(location: prefixStart, length: matchRange.location - prefixStart)
        let suffixRange = NSRange(location: NSMaxRange(matchRange), length: suffixEnd - NSMaxRange(matchRange))

        return PDFSearchMatch(selection: selection,
                              pageIndex: pageIndex,
                              pageLabel: page.label ?? String(pageIndex + 1),
                              snippetPrefix: collapsedWhitespace(pageText.substring(with: prefixRange)),
                              matchedText: collapsedWhitespace(pageText.substring(with: matchRange)),
                              snippetSuffix: collapsedWhitespace(pageText.substring(with: suffixRange)))
    }

    // A snippet cut inside a word starts at the next whole word instead, unless the cut word is all there is.
    private static func wordAlignedStart(_ start: Int, before end: Int, in text: NSString) -> Int {
        guard start > 0, isWhitespace(at: start - 1, in: text) == false else { return start }
        let space = text.rangeOfCharacter(from: .whitespacesAndNewlines,
                                          options: [],
                                          range: NSRange(location: start, length: end - start))
        return space.location == NSNotFound ? start : NSMaxRange(space)
    }

    private static func wordAlignedEnd(_ end: Int, after start: Int, in text: NSString) -> Int {
        guard end < text.length, isWhitespace(at: end, in: text) == false else { return end }
        let space = text.rangeOfCharacter(from: .whitespacesAndNewlines,
                                          options: .backwards,
                                          range: NSRange(location: start, length: end - start))
        return space.location == NSNotFound ? end : space.location
    }

    private static func isWhitespace(at index: Int, in text: NSString) -> Bool {
        let range = NSRange(location: index, length: 1)
        return text.rangeOfCharacter(from: .whitespacesAndNewlines, options: [], range: range).location != NSNotFound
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
