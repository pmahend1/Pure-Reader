//
//  PDFSignatureLayoutTests.swift
//  PureReaderTests
//

import CoreGraphics
import XCTest
@testable import PureReader

final class PDFSignatureLayoutTests: XCTestCase {
    private let layout = PDFSignatureLayout(pageBounds: CGRect(x: 0, y: 0, width: 600, height: 800))
    private let bounds = CGRect(x: 100, y: 100, width: 200, height: 80)

    func testStartsCenteredOnTheTapWithTheImagesShape() {
        let start = layout.startBounds(for: CGSize(width: 1000, height: 400), centeredAt: CGPoint(x: 300, y: 400))

        XCTAssertEqual(start, CGRect(x: 200, y: 360, width: 200, height: 80))
    }

    func testStartNearAnEdgeStaysOnThePage() {
        let start = layout.startBounds(for: CGSize(width: 1000, height: 400), centeredAt: CGPoint(x: 595, y: 5))

        XCTAssertEqual(start, CGRect(x: 400, y: 0, width: 200, height: 80))
    }

    func testSidewaysPageSwapsWidthAndHeight() {
        let sidewaysLayout = PDFSignatureLayout(pageBounds: layout.pageBounds, pageRotation: 90)

        let start = sidewaysLayout.startBounds(for: CGSize(width: 1000, height: 400), centeredAt: CGPoint(x: 300, y: 400))

        XCTAssertEqual(start, CGRect(x: 260, y: 300, width: 80, height: 200))
    }

    func testCroppedPageKeepsTheSignatureInsideTheCrop() {
        let croppedLayout = PDFSignatureLayout(pageBounds: CGRect(x: 50, y: 60, width: 500, height: 600))

        let start = croppedLayout.startBounds(for: CGSize(width: 100, height: 40), centeredAt: .zero)

        XCTAssertEqual(start.origin, CGPoint(x: 50, y: 60))
    }

    func testMoveStopsAtThePageEdge() {
        XCTAssertEqual(layout.bounds(bounds, movedBy: CGSize(width: 10, height: -20)),
                       CGRect(x: 110, y: 80, width: 200, height: 80))
        XCTAssertEqual(layout.bounds(bounds, movedBy: CGSize(width: 900, height: 900)),
                       CGRect(x: 400, y: 720, width: 200, height: 80))
    }

    func testEachCornerResizesAwayFromTheOppositeOne() {
        let expectedBounds = [
            (CGPoint(x: 100, y: 100), CGSize(width: 100, height: 40), CGRect(x: 200, y: 140, width: 100, height: 40)),
            (CGPoint(x: 300, y: 100), CGSize(width: -100, height: 40), CGRect(x: 100, y: 140, width: 100, height: 40)),
            (CGPoint(x: 100, y: 180), CGSize(width: 100, height: -40), CGRect(x: 200, y: 100, width: 100, height: 40)),
            (CGPoint(x: 300, y: 180), CGSize(width: -100, height: -40), CGRect(x: 100, y: 100, width: 100, height: 40))
        ]

        for (corner, offset, expected) in expectedBounds {
            assertEqual(layout.bounds(bounds, resizedByDragging: corner, by: offset), expected)
        }
    }

    func testResizeStopsAtThePageEdgeAndAtTheSmallestSize() {
        let corner = CGPoint(x: 300, y: 180)

        assertEqual(layout.bounds(bounds, resizedByDragging: corner, by: CGSize(width: 2000, height: 800)),
                    CGRect(x: 100, y: 100, width: 500, height: 200))
        assertEqual(layout.bounds(bounds, resizedByDragging: corner, by: CGSize(width: -900, height: -900)),
                    CGRect(x: 100, y: 100, width: 40, height: 16))
    }

    private func assertEqual(_ rect: CGRect, _ expected: CGRect, line: UInt = #line) {
        XCTAssertEqual(rect.minX, expected.minX, accuracy: 0.01, line: line)
        XCTAssertEqual(rect.minY, expected.minY, accuracy: 0.01, line: line)
        XCTAssertEqual(rect.width, expected.width, accuracy: 0.01, line: line)
        XCTAssertEqual(rect.height, expected.height, accuracy: 0.01, line: line)
    }
}
