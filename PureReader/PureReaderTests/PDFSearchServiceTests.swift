//
//  PDFSearchServiceTests.swift
//  PureReaderTests
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFSearchServiceTests: XCTestCase {
    private static let pageCount = 4
    private static let wordsPerPage = 300

    func testFindsEveryMatchBeyondTheOldLimitOf500() async throws {
        let document = try Self.makeDocument()

        let matches = try await Self.search("lorem", in: document, service: PDFSearchService())

        XCTAssertEqual(matches.count, Self.pageCount * Self.wordsPerPage)
        XCTAssertEqual(matches.map(\.pageIndex), matches.map(\.pageIndex).sorted())
        XCTAssertEqual(Set(matches.map(\.pageIndex)), Set(0..<Self.pageCount))
        // At a line end PDFKit's match includes the line break, which becomes a trailing space in the snippet.
        let matchedWords = Set(matches.map { $0.matchedText.trimmingCharacters(in: .whitespaces).lowercased() })
        XCTAssertEqual(matchedWords, ["lorem"])
    }

    func testSnippetsStartAndEndOnWholeWords() async throws {
        let document = try Self.makeDocument()

        let matches = try await Self.search("ipsum", in: document, service: PDFSearchService())

        let wholeWords: Set<String> = ["lorem", "ipsum"]
        for match in matches {
            let snippetWords = (match.snippetPrefix + " " + match.snippetSuffix)
                .lowercased()
                .split(separator: " ")
                .map(String.init)
            XCTAssertTrue(wholeWords.isSuperset(of: snippetWords),
                          "\(match.snippetPrefix)[\(match.matchedText)]\(match.snippetSuffix)")
        }
        XCTAssertTrue(matches.contains { $0.snippetPrefix.isEmpty == false })
        XCTAssertTrue(matches.contains { $0.snippetSuffix.isEmpty == false })
    }

    func testStopsAtTheSafetyLimit() async throws {
        let document = try Self.makeDocument()

        let matches = try await Self.search("lorem", in: document, service: PDFSearchService(maximumMatches: 100))

        XCTAssertEqual(matches.count, 100)
    }

    private static func search(_ term: String,
                               in document: PDFDocument,
                               service: PDFSearchService) async throws -> [PDFSearchMatch] {
        var matches = [PDFSearchMatch]()
        for await batch in service.matches(for: term, in: document) {
            matches.append(contentsOf: batch)
        }
        return matches
    }

    private static func makeDocument() throws -> PDFDocument {
        let pageBounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let text = String(repeating: "lorem ipsum ", count: wordsPerPage) as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 10)]
        let renderer = UIGraphicsPDFRenderer(bounds: pageBounds)
        let data = renderer.pdfData { context in
            for _ in 0..<pageCount {
                context.beginPage()
                text.draw(in: pageBounds.insetBy(dx: 36, dy: 36), withAttributes: attributes)
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }
}
