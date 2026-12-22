//
//  PDFTextRecognizerTests.swift
//  PureReaderTests
//

import PDFKit
import XCTest
@testable import PureReader

final class PDFTextRecognizerTests: XCTestCase {
    private let recognizer = PDFTextRecognizer()

    func testReadsEnglishTextFromScannedPageInReadingOrder() throws {
        let page = try makeScannedPage("The library opens at nine.\nBring your library card.")

        let text = try recognizer.recognizedText(on: page)

        XCTAssertEqual(text, "The library opens at nine.\nBring your library card.")
    }

    func testReadsSpanishAccents() throws {
        let page = try makeScannedPage("La reunión será mañana por la tarde.\nEl niño comió una piña después de la excursión.")

        let text = try recognizer.recognizedText(on: page)

        for word in ["reunión", "mañana", "niño", "después"] {
            XCTAssertTrue(text.contains(word), "\(word) is missing from: \(text)")
        }
    }

    func testReadsRotatedPageTheWayItIsDisplayed() throws {
        let page = try makeScannedPage("The library opens at nine.")
        page.rotation = 90

        let text = try recognizer.recognizedText(on: page)

        XCTAssertTrue(text.contains("library"), "got: \(text)")
    }

    func testReadsOnlyTheCropBox() throws {
        let page = try makeScannedPage("Visible heading\n\n\n\n\n\n\n\n\n\nHidden footer")
        // PDF coordinates start at the bottom left, so this keeps the top 150 points.
        page.setBounds(CGRect(x: 0, y: ScannedPDFBuilder.pageSize.height - 150, width: 612, height: 150), for: .cropBox)

        let text = try recognizer.recognizedText(on: page)

        XCTAssertEqual(text, "Visible heading")
    }

    func testBlankPageGivesNoText() throws {
        let page = try makeScannedPage(nil)

        XCTAssertEqual(try recognizer.recognizedText(on: page), "")
    }

    private func makeScannedPage(_ text: String?) throws -> PDFPage {
        let document = try ScannedPDFBuilder.makeDocument(pageTexts: [text])
        let page = try XCTUnwrap(document.page(at: 0))
        let textLayer = (page.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        XCTAssertEqual(textLayer, "", "a scanned page has no text layer")
        return page
    }
}
