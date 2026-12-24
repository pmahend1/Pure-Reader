//
//  PDFCopyServiceTests.swift
//  PureReaderTests
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFCopyServiceTests: XCTestCase {
    private var folder: URL!
    private var service: PDFCopyService!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "PDFCopyServiceTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        service = PDFCopyService(folder: folder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testCopyKeepsTextAndAnnotationsAndLeavesTheOriginalAlone() async throws {
        let originalURL = folder.appending(path: "Report.pdf")
        XCTAssertTrue(try AnnotationSamplePDF.makeDocument().write(to: originalURL))
        let originalData = try Data(contentsOf: originalURL)
        let document = try XCTUnwrap(PDFDocument(url: originalURL))
        let page = try XCTUnwrap(document.page(at: 0))
        let builder = PDFAnnotationBuilder()
        let selection = try AnnotationSamplePDF.selection(on: page)
        builder.markupAnnotations(for: selection, markup: .highlight, color: .yellow).forEach { $0.addToPage() }
        builder.inkAnnotation(for: PDFPageStroke(page: page, paths: [AnnotationSamplePDF.stroke]), color: .red).addToPage()

        let copyURL = try await service.saveAnnotatedCopy(of: document, originalName: "Report")

        let copy = try XCTUnwrap(PDFDocument(url: copyURL))
        XCTAssertEqual(copy.pageCount, 2)
        XCTAssertEqual(copy.page(at: 0)?.string, page.string)
        XCTAssertEqual(copy.page(at: 0)?.annotations.map(\.type), ["Highlight", "Ink"])
        XCTAssertEqual(copy.page(at: 1)?.annotations.count, 0)
        XCTAssertEqual(try Data(contentsOf: originalURL), originalData)
    }

    func testNamesNeverReplaceAnEarlierCopy() async throws {
        let document = try AnnotationSamplePDF.makeDocument()
        var names = [String]()
        for originalName in ["Report", "Report", "Report (annotated)", "Report (annotated) 2"] {
            names.append(try await service.saveAnnotatedCopy(of: document, originalName: originalName).lastPathComponent)
        }

        XCTAssertEqual(names, ["Report (annotated).pdf",
                               "Report (annotated) 2.pdf",
                               "Report (annotated) 3.pdf",
                               "Report (annotated) 4.pdf"])
    }

    func testCopyOfAPasswordProtectedPDFKeepsThePassword() async throws {
        let lockedURL = folder.appending(path: "Locked.pdf")
        XCTAssertTrue(try AnnotationSamplePDF.makeDocument().write(to: lockedURL,
                                                                   withOptions: [.userPasswordOption: "test",
                                                                                 .ownerPasswordOption: "owner"]))
        let document = try XCTUnwrap(PDFDocument(url: lockedURL))
        XCTAssertTrue(document.unlock(withPassword: "test"))

        let copyURL = try await service.saveAnnotatedCopy(of: document, originalName: "Locked")

        let copy = try XCTUnwrap(PDFDocument(url: copyURL))
        XCTAssertTrue(copy.isLocked)
        XCTAssertFalse(copy.unlock(withPassword: "wrong"))
        XCTAssertTrue(copy.unlock(withPassword: "test"))
    }
}
