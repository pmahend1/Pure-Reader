//
//  PDFPageExportServiceTests.swift
//  PureReaderTests
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFPageExportServiceTests: XCTestCase {
    private static let pageSize = CGSize(width: 200, height: 300)
    private static let markerSize: CGFloat = 50

    private var exportFolder: URL!
    private var service: PDFPageExportService!

    override func setUpWithError() throws {
        exportFolder = FileManager.default.temporaryDirectory.appending(path: "PDFPageExportServiceTests-\(UUID().uuidString)")
        service = PDFPageExportService(exportFolder: exportFolder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: exportFolder)
    }

    func testExportsPageAtTwiceItsPointSizeWithWhiteBackground() async throws {
        let document = try Self.makeDocument(pageCount: 1)

        let fileURLs = try await export([0], of: document)

        let image = try XCTUnwrap(UIImage(contentsOfFile: fileURLs[0].path(percentEncoded: false))?.cgImage)
        XCTAssertEqual(image.width, 400)
        XCTAssertEqual(image.height, 600)
        Self.assertRed(Self.pixel(in: image, x: 10, y: 10), "the marker drawn at the top left stays there")
        Self.assertWhite(Self.pixel(in: image, x: 390, y: 590), "the empty part of the page is white, not black")
    }

    func testRotatedPageIsExportedTheWayItIsDisplayed() async throws {
        let document = try Self.makeDocument(pageCount: 1)
        document.page(at: 0)?.rotation = 90

        let fileURLs = try await export([0], of: document)

        let image = try XCTUnwrap(UIImage(contentsOfFile: fileURLs[0].path(percentEncoded: false))?.cgImage)
        XCTAssertEqual(image.width, 600)
        XCTAssertEqual(image.height, 400)
        // A page rotated 90° clockwise moves its top-left corner to the top right.
        Self.assertRed(Self.pixel(in: image, x: 590, y: 10), "top right")
        Self.assertWhite(Self.pixel(in: image, x: 10, y: 10), "top left")
    }

    func testCroppedPageExportsOnlyTheCropBox() async throws {
        let document = try Self.makeDocument(pageCount: 1)
        let page = try XCTUnwrap(document.page(at: 0))
        // PDF coordinates start at the bottom left, so this keeps the top 100 points, where the marker is.
        page.setBounds(CGRect(x: 0, y: 200, width: 200, height: 100), for: .cropBox)

        let fileURLs = try await export([0], of: document)

        let image = try XCTUnwrap(UIImage(contentsOfFile: fileURLs[0].path(percentEncoded: false))?.cgImage)
        XCTAssertEqual(image.width, 400)
        XCTAssertEqual(image.height, 200)
        Self.assertRed(Self.pixel(in: image, x: 10, y: 10), "top left")
    }

    func testFileNamesArePaddedToTheDocumentsPageCount() async throws {
        let document = try Self.makeDocument(pageCount: 12)

        let fileURLs = try await export([0, 11], of: document)

        XCTAssertEqual(fileURLs.map(\.lastPathComponent), ["Report 01.jpg", "Report 12.jpg"])
    }

    func testNewExportReplacesThePreviousFiles() async throws {
        let document = try Self.makeDocument(pageCount: 3)

        _ = try await export([0, 1, 2], of: document)
        let fileURLs = try await export([1], of: document)

        let remaining = try FileManager.default.contentsOfDirectory(atPath: exportFolder.path(percentEncoded: false))
        XCTAssertEqual(remaining, [fileURLs[0].lastPathComponent])
    }

    private func export(_ pageIndices: [Int], of document: PDFDocument) async throws -> [URL] {
        var fileURLs = [URL]()
        for try await fileURL in service.jpegFiles(for: pageIndices, of: document, baseName: "Report") {
            fileURLs.append(fileURL)
        }
        XCTAssertEqual(fileURLs.count, pageIndices.count)
        return fileURLs
    }

    // Pages have no background fill, with a red square in the top-left corner to show orientation.
    private static func makeDocument(pageCount: Int) throws -> PDFDocument {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        let data = renderer.pdfData { context in
            for _ in 0..<pageCount {
                context.beginPage()
                UIColor.red.setFill()
                context.fill(CGRect(x: 0, y: 0, width: markerSize, height: markerSize))
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }

    private static func pixel(in image: CGImage, x: Int, y: Int) -> (red: UInt8, green: UInt8, blue: UInt8) {
        var rgba = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &rgba,
                                width: 1,
                                height: 1,
                                bitsPerComponent: 8,
                                bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        // CGContext's origin is at the bottom left, so shift the image to put pixel (x, y) from the top at (0, 0).
        context?.draw(image, in: CGRect(x: -x,
                                        y: y - image.height + 1,
                                        width: image.width,
                                        height: image.height))
        return (rgba[0], rgba[1], rgba[2])
    }

    private static func assertRed(_ pixel: (red: UInt8, green: UInt8, blue: UInt8),
                                  _ message: String,
                                  file: StaticString = #filePath,
                                  line: UInt = #line) {
        XCTAssertTrue(pixel.red > 200 && pixel.green < 60 && pixel.blue < 60,
                      "expected red, got \(pixel): \(message)",
                      file: file,
                      line: line)
    }

    private static func assertWhite(_ pixel: (red: UInt8, green: UInt8, blue: UInt8),
                                    _ message: String,
                                    file: StaticString = #filePath,
                                    line: UInt = #line) {
        XCTAssertTrue(pixel.red > 240 && pixel.green > 240 && pixel.blue > 240,
                      "expected white, got \(pixel): \(message)",
                      file: file,
                      line: line)
    }
}
