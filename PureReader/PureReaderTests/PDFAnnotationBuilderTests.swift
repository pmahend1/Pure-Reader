//
//  PDFAnnotationBuilderTests.swift
//  PureReaderTests
//

import PDFKit
import PencilKit
import UIKit
import XCTest
@testable import PureReader

final class PDFAnnotationBuilderTests: XCTestCase {
    private let builder = PDFAnnotationBuilder()
    private var document: PDFDocument?

    func testMultilineMarkupIsOneAnnotationWithAQuadPerLine() throws {
        let page = try firstPage()
        let selection = try AnnotationSamplePDF.selection(on: page)
        let lineCount = selection.selectionsByLine().count
        XCTAssertGreaterThan(lineCount, 1)

        let annotations = builder.markupAnnotations(for: selection, markup: .highlight, color: .yellow)

        XCTAssertEqual(annotations.count, 1)
        let annotation = try XCTUnwrap(annotations.first?.annotation)
        XCTAssertEqual(annotation.type, "Highlight")
        XCTAssertEqual(annotation.quadrilateralPoints?.count, lineCount * 4)
        XCTAssertTrue(annotation.bounds.insetBy(dx: -1, dy: -1).contains(selection.bounds(for: page)))
    }

    func testSelectionAcrossPagesGivesOneAnnotationPerPage() throws {
        let document = try AnnotationSamplePDF.makeDocument()
        let selection = try AnnotationSamplePDF.selectionAcrossPages(of: document)

        let annotations = builder.markupAnnotations(for: selection, markup: .underline, color: .red)

        XCTAssertEqual(annotations.map(\.annotation.type), ["Underline", "Underline"])
        XCTAssertEqual(annotations.map { document.index(for: $0.page) }, [0, 1])
    }

    // The underline runs along each quad's last two points, so they must be the reader's bottom edge.
    func testMarkupQuadsFollowThePageRotation() throws {
        let page = try firstPage()
        let lineBounds = try XCTUnwrap(AnnotationSamplePDF.selection(on: page).selectionsByLine().first).bounds(for: page)
        let expectedBottomEdges = [
            0: [CGPoint(x: lineBounds.minX, y: lineBounds.minY), CGPoint(x: lineBounds.maxX, y: lineBounds.minY)],
            90: [CGPoint(x: lineBounds.maxX, y: lineBounds.minY), CGPoint(x: lineBounds.maxX, y: lineBounds.maxY)],
            180: [CGPoint(x: lineBounds.maxX, y: lineBounds.maxY), CGPoint(x: lineBounds.minX, y: lineBounds.maxY)],
            270: [CGPoint(x: lineBounds.minX, y: lineBounds.maxY), CGPoint(x: lineBounds.minX, y: lineBounds.minY)]
        ]

        for (rotation, expectedBottomEdge) in expectedBottomEdges {
            page.rotation = rotation
            let selection = try XCTUnwrap(AnnotationSamplePDF.selection(on: page).selectionsByLine().first)
            let annotation = try XCTUnwrap(builder.markupAnnotations(for: selection,
                                                                     markup: .underline,
                                                                     color: .red).first?.annotation)
            let bottomEdge = try XCTUnwrap(annotation.quadrilateralPoints).suffix(2).map(\.cgPointValue)
            for (point, expectedPoint) in zip(bottomEdge, expectedBottomEdge) {
                XCTAssertEqual(point.x + annotation.bounds.minX, expectedPoint.x, accuracy: 0.01, "rotation \(rotation)")
                XCTAssertEqual(point.y + annotation.bounds.minY, expectedPoint.y, accuracy: 0.01, "rotation \(rotation)")
            }
        }
    }

    func testInkKeepsItsPlaceOnThePage() throws {
        let path = AnnotationSamplePDF.stroke

        let annotation = builder.inkAnnotation(for: path, on: try firstPage(), color: .blue).annotation

        XCTAssertEqual(annotation.type, "Ink")
        XCTAssertEqual(annotation.border?.lineWidth, PDFAnnotationBuilder.inkLineWidth)
        XCTAssertTrue(annotation.bounds.contains(path.bounds))
        let inkBounds = try XCTUnwrap(annotation.paths?.first).bounds
        XCTAssertEqual(inkBounds.offsetBy(dx: annotation.bounds.minX, dy: annotation.bounds.minY), path.bounds)
    }

    func testStrokePathUsesConvertedPoints() {
        let stroke = Self.makeStroke(through: [CGPoint(x: 10, y: 10), CGPoint(x: 60, y: 10), CGPoint(x: 110, y: 10)])

        let path = PDFDrawingOverlayProvider.path(through: stroke) { CGPoint(x: $0.x, y: 100 - $0.y) }

        XCTAssertEqual(path.bounds.minY, 90, accuracy: 0.01)
        XCTAssertEqual(path.bounds.height, 0, accuracy: 0.01)
        XCTAssertGreaterThan(path.bounds.width, 60)
    }

    func testTapLeavesADot() throws {
        let stroke = Self.makeStroke(through: [CGPoint(x: 50, y: 50)])
        let page = try firstPage()

        let path = PDFDrawingOverlayProvider.path(through: stroke) { $0 }
        builder.inkAnnotation(for: path, on: page, color: .red).addToPage()

        XCTAssertFalse(path.isEmpty)
        XCTAssertEqual(path.bounds.origin, CGPoint(x: 50, y: 50))
        let thumbnail = page.thumbnail(of: AnnotationSamplePDF.pageSize, for: .cropBox)
        let dotColor = try color(at: CGPoint(x: 50, y: AnnotationSamplePDF.pageSize.height - 50), in: thumbnail)
        XCTAssertGreaterThan(dotColor.red, 200)
        XCTAssertLessThan(dotColor.green, 100)
    }

    private func color(at point: CGPoint, in image: UIImage) throws -> (red: UInt8, green: UInt8) {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = try XCTUnwrap(CGContext(data: &pixel,
                                              width: 1,
                                              height: 1,
                                              bitsPerComponent: 8,
                                              bytesPerRow: 4,
                                              space: CGColorSpaceCreateDeviceRGB(),
                                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.translateBy(x: -point.x, y: point.y - image.size.height)
        context.draw(try XCTUnwrap(image.cgImage), in: CGRect(origin: .zero, size: image.size))
        return (pixel[0], pixel[1])
    }

    private static func makeStroke(through locations: [CGPoint]) -> PKStroke {
        let points = locations.map { location in
            PKStrokePoint(location: location,
                          timeOffset: 0,
                          size: CGSize(width: 3, height: 3),
                          opacity: 1,
                          force: 1,
                          azimuth: 0,
                          altitude: 0)
        }
        return PKStroke(ink: PKInk(.monoline, color: .red),
                        path: PKStrokePath(controlPoints: points, creationDate: .now))
    }

    private func firstPage() throws -> PDFPage {
        // The page only keeps a weak reference to its document, and text selection needs the document.
        document = try AnnotationSamplePDF.makeDocument()
        return try XCTUnwrap(document?.page(at: 0))
    }
}
