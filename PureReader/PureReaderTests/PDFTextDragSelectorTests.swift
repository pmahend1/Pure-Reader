//
//  PDFTextDragSelectorTests.swift
//  PureReaderTests
//

import PDFKit
import XCTest
@testable import PureReader

final class PDFTextDragSelectorTests: XCTestCase {
    private let selector = PDFTextDragSelector()
    private var document: PDFDocument!
    private var page: PDFPage!

    override func setUpWithError() throws {
        document = try AnnotationSamplePDF.makeDocument()
        page = try XCTUnwrap(document.page(at: 0))
    }

    func testDragSelectsWholeWordsInEitherDirection() throws {
        let quick = try center(of: "quick")
        let brown = try center(of: "brown")

        XCTAssertEqual(selector.words(from: quick, on: page, to: brown, on: page)?.string, "quick brown")
        XCTAssertEqual(selector.words(from: brown, on: page, to: quick, on: page)?.string, "quick brown")
    }

    func testDragWithinOneWordSelectsThatWord() throws {
        let start = try center(of: "quick")
        let end = CGPoint(x: start.x + 2, y: start.y)

        XCTAssertEqual(selector.words(from: start, on: page, to: end, on: page)?.string, "quick")
    }

    func testDragThatDriftsOffTheLineStaysOnIt() throws {
        let start = try center(of: "quick")
        let end = try center(of: "brown")

        let words = selector.words(from: start, on: page, to: CGPoint(x: end.x, y: end.y - 8), on: page)

        XCTAssertEqual(words?.string, "quick brown")
    }

    func testDragCanEndOnTheNextPage() throws {
        let nextPage = try XCTUnwrap(document.page(at: 1))

        let words = selector.words(from: try center(of: "path"), on: page, to: try center(of: "quick"), on: nextPage)

        XCTAssertEqual(words?.pages.count, 2)
    }

    func testDragFarFromTextSelectsNothing() {
        XCTAssertNil(selector.words(from: CGPoint(x: 60, y: 30), on: page, to: CGPoint(x: 200, y: 30), on: page))
    }

    private func center(of word: String) throws -> CGPoint {
        let range = (try XCTUnwrap(page.string) as NSString).range(of: word)
        let bounds = try XCTUnwrap(page.selection(for: range)).bounds(for: page)
        return CGPoint(x: bounds.midX, y: bounds.midY)
    }
}
