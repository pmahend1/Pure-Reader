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
        let stroke = PDFPageStroke(page: try firstPage(), paths: [path])

        let annotation = builder.inkAnnotation(for: stroke, color: .blue).annotation

        XCTAssertEqual(annotation.type, "Ink")
        XCTAssertEqual(annotation.border?.lineWidth, PDFAnnotationBuilder.inkLineWidth)
        XCTAssertTrue(annotation.bounds.contains(path.bounds))
        let inkBounds = try XCTUnwrap(annotation.paths?.first).bounds
        XCTAssertEqual(inkBounds.offsetBy(dx: annotation.bounds.minX, dy: annotation.bounds.minY), path.bounds)
    }

    func testLineAcrossAPageBreakIsSplitBetweenThePages() throws {
        let points = Self.points(from: CGPoint(x: 50, y: 60), to: CGPoint(x: 50, y: 140))
        let upperPage = CGRect(x: 0, y: 0, width: 100, height: 95)
        let lowerPage = CGRect(x: 0, y: 105, width: 100, height: 95)

        let upperPaths = PDFDrawingOverlayProvider.paths(through: points, inside: upperPage)
        let lowerPaths = PDFDrawingOverlayProvider.paths(through: points, inside: lowerPage)

        XCTAssertEqual(upperPaths.map(\.bounds), [CGRect(x: 50, y: 60, width: 0, height: 35)])
        XCTAssertEqual(lowerPaths.map(\.bounds), [CGRect(x: 50, y: 104, width: 0, height: 36)])
    }

    func testLineThatLeavesThePageAndReturnsHasTwoPaths() throws {
        let points = Self.points(from: CGPoint(x: 50, y: 80), to: CGPoint(x: 50, y: 120))
            + Self.points(from: CGPoint(x: 70, y: 120), to: CGPoint(x: 70, y: 80))
        let page = try firstPage()

        let paths = PDFDrawingOverlayProvider.paths(through: points, inside: CGRect(x: 0, y: 0, width: 100, height: 100))
        let annotation = builder.inkAnnotation(for: PDFPageStroke(page: page, paths: paths), color: .red).annotation

        XCTAssertEqual(paths.count, 2)
        XCTAssertEqual(annotation.paths?.count, 2)
    }

    func testLineOutsideThePageHasNoPaths() {
        let points = Self.points(from: CGPoint(x: 50, y: 120), to: CGPoint(x: 50, y: 140))

        let paths = PDFDrawingOverlayProvider.paths(through: points, inside: CGRect(x: 0, y: 0, width: 100, height: 100))

        XCTAssertTrue(paths.isEmpty)
    }

    func testTapLeavesADot() throws {
        let stroke = Self.makeStroke(through: [CGPoint(x: 50, y: 50)])
        let page = try firstPage()

        let paths = PDFDrawingOverlayProvider.paths(through: PDFDrawingOverlayProvider.points(along: stroke),
                                                    inside: page.bounds(for: .cropBox))
        builder.inkAnnotation(for: PDFPageStroke(page: page, paths: paths), color: .red).addToPage()

        XCTAssertEqual(paths.map(\.bounds.origin), [CGPoint(x: 50, y: 50)])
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

    private static func points(from start: CGPoint, to end: CGPoint) -> [CGPoint] {
        let step: CGFloat = end.y > start.y ? 1 : -1
        return stride(from: start.y, through: end.y, by: step).map { CGPoint(x: start.x, y: $0) }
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
