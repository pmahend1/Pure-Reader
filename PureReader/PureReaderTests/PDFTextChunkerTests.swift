//
//  PDFTextChunkerTests.swift
//  PureReaderTests
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import XCTest
@testable import PureReader

final class PDFTextChunkerTests: XCTestCase {
    func testShortPagesJoinIntoOneChunkCoveringAllPages() {
        let pages = [page(1, "First page."), page(2, "Second page."), page(3, "Third page.")]

        let chunks = PDFTextChunker.chunks(from: pages, characterLimit: 1_000)

        XCTAssertEqual(chunks, [PDFTextChunk(text: "First page.\n\nSecond page.\n\nThird page.", pageRange: 1...3)])
    }

    func testPagesStartANewChunkWhenTheLimitIsReached() {
        let pages = [page(1, String(repeating: "a", count: 60)),
                     page(2, String(repeating: "b", count: 30)),
                     page(3, String(repeating: "c", count: 60))]

        let chunks = PDFTextChunker.chunks(from: pages, characterLimit: 100)

        XCTAssertEqual(chunks.map(\.pageRange), [1...2, 3...3])
        XCTAssertTrue(chunks.allSatisfy { $0.text.count <= 100 })
    }

    func testBlankPagesAreSkipped() {
        let pages = [page(1, "  \n "), page(2, "Text."), page(3, "")]

        let chunks = PDFTextChunker.chunks(from: pages, characterLimit: 1_000)

        XCTAssertEqual(chunks, [PDFTextChunk(text: "Text.", pageRange: 2...2)])
    }

    func testAllBlankPagesGiveNoChunks() {
        let pages = [page(1, ""), page(2, " ")]

        XCTAssertTrue(PDFTextChunker.chunks(from: pages, characterLimit: 1_000).isEmpty)
    }

    func testLongPageIsSplitAtWordsWithinTheLimit() {
        let words = Array(repeating: "word", count: 50).joined(separator: " ")

        let parts = PDFTextChunker.split(page(7, words), characterLimit: 42)

        XCTAssertGreaterThan(parts.count, 1)
        XCTAssertTrue(parts.allSatisfy { $0.text.count <= 42 && $0.pageRange == 7...7 })
        XCTAssertTrue(parts.allSatisfy { $0.text.split(separator: " ").allSatisfy { $0 == "word" } })
        XCTAssertEqual(parts.map(\.text).joined(separator: " "), words)
    }

    func testTextWithoutSpacesIsSplitAtTheLimit() {
        let text = String(repeating: "x", count: 25)

        let parts = PDFTextChunker.split(page(1, text), characterLimit: 10)

        XCTAssertEqual(parts.map(\.text.count), [10, 10, 5])
    }

    private func page(_ pageNumber: Int, _ text: String) -> PDFTextChunk {
        PDFTextChunk(text: text, pageRange: pageNumber...pageNumber)
    }
}
