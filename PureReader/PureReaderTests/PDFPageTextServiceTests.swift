//
//  PDFPageTextServiceTests.swift
//  PureReaderTests
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFPageTextServiceTests: XCTestCase {
    private var recognizedPageIndices = [Int]()

    func testPagesWithTextLayerAreNotRecognized() async throws {
        let document = try Self.makeDocument(pageTexts: ["First", "Second"])
        let service = makeService(for: document)

        let updates = await updates(from: service)

        XCTAssertEqual(updates.count, 1)
        XCTAssertEqual(Self.pageNumbers(in: updates), [1, 2])
        XCTAssertEqual(recognizedPageIndices, [])
    }

    func testMixedPagesKeepPageOrderAndProgressCountsOnlyScannedPages() async throws {
        let document = try Self.makeDocument(pageTexts: [nil, "Typed", nil])
        let service = makeService(for: document)

        let updates = await updates(from: service)

        XCTAssertEqual(Array(updates.dropLast()), [.readingScannedPage(current: 1, total: 2),
                                                   .readingScannedPage(current: 2, total: 2)])
        let pages = Self.finishedPages(in: updates)
        XCTAssertEqual(pages.map(\.pageRange), [1...1, 2...2, 3...3])
        XCTAssertEqual(pages.first?.text, "Scan 0")
        XCTAssertEqual(pages.last?.text, "Scan 2")
        XCTAssertTrue(pages[1].text.contains("Typed"))
    }

    func testPagesPastTheLimitAreNotRead() async throws {
        let document = try Self.makeDocument(pageTexts: [nil, nil, nil])
        let service = makeService(for: document)

        let updates = await updates(from: service, pageCount: 2)

        XCTAssertEqual(Self.pageNumbers(in: updates), [1, 2])
        XCTAssertEqual(recognizedPageIndices, [0, 1])
    }

    func testSecondReadUsesTheCache() async throws {
        let document = try Self.makeDocument(pageTexts: [nil, nil])
        let service = makeService(for: document)

        let firstUpdates = await updates(from: service)
        let secondUpdates = await updates(from: service)

        XCTAssertEqual(recognizedPageIndices, [0, 1])
        XCTAssertEqual(secondUpdates, [.finished(Self.finishedPages(in: firstUpdates))])
    }

    func testBlankScannedPageIsLeftOutAndNotReadAgain() async throws {
        let document = try Self.makeDocument(pageTexts: [nil])
        let service = makeService(for: document) { _ in " \n" }

        let firstUpdates = await updates(from: service)
        let secondUpdates = await updates(from: service)

        XCTAssertEqual(firstUpdates.last, .finished([]))
        XCTAssertEqual(secondUpdates, [.finished([])])
        XCTAssertEqual(recognizedPageIndices, [0])
    }

    func testFailedPageIsSkippedThenRetried() async throws {
        let document = try Self.makeDocument(pageTexts: [nil, nil])
        var isFailing = true
        let service = makeService(for: document) { pageIndex in
            if pageIndex == 0, isFailing {
                throw CocoaError(.fileReadUnknown)
            }
            return "Scan \(pageIndex)"
        }

        let firstUpdates = await updates(from: service)
        isFailing = false
        let secondUpdates = await updates(from: service)

        XCTAssertEqual(Self.pageNumbers(in: firstUpdates), [2])
        XCTAssertEqual(Self.pageNumbers(in: secondUpdates), [1, 2])
        XCTAssertEqual(recognizedPageIndices, [0, 1, 0])
    }

    func testCancellingStopsBeforeTheNextPageAndKeepsThePageAlreadyRead() async throws {
        let document = try Self.makeDocument(pageTexts: [nil, nil, nil])
        let firstPageStarted = expectation(description: "the first page is being read")
        let resumeReading = DispatchSemaphore(value: 0)
        var isFirstRead = true
        let service = makeService(for: document) { pageIndex in
            if isFirstRead {
                isFirstRead = false
                firstPageStarted.fulfill()
                resumeReading.wait()
            }
            return "Scan \(pageIndex)"
        }

        let reading = Task { for await _ in service.pageTexts(pageCount: .max) {} }
        await fulfillment(of: [firstPageStarted], timeout: 5)
        reading.cancel()
        await reading.value
        resumeReading.signal()
        let updates = await updates(from: service)

        // The queue is serial, so a cancelled read that kept going would have read pages 1 and 2 as well.
        XCTAssertEqual(updates.first, .readingScannedPage(current: 1, total: 2))
        XCTAssertEqual(recognizedPageIndices, [0, 1, 2])
        XCTAssertEqual(Self.pageNumbers(in: updates), [1, 2, 3])
    }

    func testReadsScannedPageWithTheRealRecognizer() async throws {
        let document = try ScannedPDFBuilder.makeDocument(pageTexts: ["The library opens at nine."])

        let updates = await updates(from: PDFPageTextService(document: document))

        XCTAssertEqual(updates, [.readingScannedPage(current: 1, total: 1),
                                 .finished([PDFTextChunk(text: "The library opens at nine.", pageRange: 1...1)])])
    }

    private func makeService(for document: PDFDocument,
                             recognizing recognize: @escaping (Int) throws -> String = { "Scan \($0)" }) -> PDFPageTextService {
        PDFPageTextService(document: document) { page in
            let pageIndex = document.index(for: page)
            self.recognizedPageIndices.append(pageIndex)
            return try recognize(pageIndex)
        }
    }

    private func updates(from service: PDFPageTextService, pageCount: Int = .max) async -> [PDFPageTextUpdate] {
        var updates = [PDFPageTextUpdate]()
        for await update in service.pageTexts(pageCount: pageCount) {
            updates.append(update)
        }
        return updates
    }

    private static func finishedPages(in updates: [PDFPageTextUpdate]) -> [PDFTextChunk] {
        guard case .finished(let pages) = updates.last else { return [] }
        return pages
    }

    private static func pageNumbers(in updates: [PDFPageTextUpdate]) -> [Int] {
        finishedPages(in: updates).map(\.pageRange.lowerBound)
    }

    // A nil text gives a page without a text layer.
    private static func makeDocument(pageTexts: [String?]) throws -> PDFDocument {
        let bounds = CGRect(origin: .zero, size: ScannedPDFBuilder.pageSize)
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            for text in pageTexts {
                context.beginPage()
                text?.draw(at: CGPoint(x: 60, y: 60), withAttributes: [.font: UIFont.systemFont(ofSize: 20)])
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }
}
