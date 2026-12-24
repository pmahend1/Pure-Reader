//
//  PDFSignatureAnnotationTests.swift
//  PureReaderTests
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFSignatureAnnotationTests: XCTestCase {
    private static let center = CGPoint(x: 200, y: 250)

    // The app reads its own copy back as a plain stamp, so what shows is what's in the file, as in other PDF apps.
    func testSignatureInTheSavedFileIsUprightOnEveryPageRotation() throws {
        let image = try XCTUnwrap(SignatureSample.image.cgImage)
        for rotation in [0, 90, 180, 270] {
            let document = try AnnotationSamplePDF.makeDocument()
            let page = try XCTUnwrap(document.page(at: 0))
            page.rotation = rotation
            PDFAnnotationBuilder().signatureAnnotation(with: image, at: Self.center, on: page).addToPage()

            let savedDocument = try XCTUnwrap(PDFDocument(data: XCTUnwrap(document.dataRepresentation())))

            let savedPage = try XCTUnwrap(savedDocument.page(at: 0))
            let annotation = try XCTUnwrap(savedPage.annotations.first)
            XCTAssertEqual(annotation.type, "Stamp")
            XCTAssertFalse(annotation is PDFSignatureAnnotation)
            let pixels = try thumbnailPixels(of: savedPage)
            XCTAssertTrue(pixels.reader.color(x: pixels.centerX - 30, y: pixels.centerY).isRed, "rotation \(rotation)")
            XCTAssertTrue(pixels.reader.color(x: pixels.centerX + 30, y: pixels.centerY).isBlue, "rotation \(rotation)")
        }
    }

    func testSignatureIsStillThereAfterSavingTheCopyAgain() throws {
        let document = try AnnotationSamplePDF.makeDocument()
        let page = try XCTUnwrap(document.page(at: 0))
        PDFAnnotationBuilder()
            .signatureAnnotation(with: try XCTUnwrap(SignatureSample.image.cgImage), at: Self.center, on: page)
            .addToPage()

        let copy = try XCTUnwrap(PDFDocument(data: XCTUnwrap(document.dataRepresentation())))
        let secondCopy = try XCTUnwrap(PDFDocument(data: XCTUnwrap(copy.dataRepresentation())))

        let pixels = try thumbnailPixels(of: XCTUnwrap(secondCopy.page(at: 0)))
        XCTAssertTrue(pixels.reader.color(x: pixels.centerX - 30, y: pixels.centerY).isRed)
    }

    // The signature sits in the middle of the page, so its place in the picture doesn't depend on the rotation.
    private func thumbnailPixels(of page: PDFPage) throws -> (reader: PixelReader, centerX: Int, centerY: Int) {
        let isSideways = page.rotation % 180 != 0
        let pageSize = AnnotationSamplePDF.pageSize
        let size = isSideways ? CGSize(width: pageSize.height, height: pageSize.width) : pageSize
        let image = try XCTUnwrap(page.thumbnail(of: size, for: .cropBox).cgImage)
        XCTAssertEqual(CGFloat(image.width), size.width, accuracy: 1)
        return (try XCTUnwrap(PixelReader(image: image)), image.width / 2, image.height / 2)
    }
}
