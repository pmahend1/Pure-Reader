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

        let copyURL = try await service.saveCopy(of: document, originalName: "Report", kind: .annotated)

        let copy = try XCTUnwrap(PDFDocument(url: copyURL))
        XCTAssertEqual(copy.pageCount, 2)
        XCTAssertEqual(copy.page(at: 0)?.string, page.string)
        XCTAssertEqual(copy.page(at: 0)?.annotations.map(\.type), ["Highlight", "Ink"])
        XCTAssertEqual(copy.page(at: 1)?.annotations.count, 0)
        XCTAssertEqual(try Data(contentsOf: originalURL), originalData)
    }

    func testNamesNeverReplaceAnEarlierCopy() async throws {
        let names = try await copyNames(for: ["Report", "Report", "Report_annotated", "Report_annotated_2"],
                                        kind: .annotated)

        XCTAssertEqual(names, ["Report_annotated.pdf",
                               "Report_annotated_2.pdf",
                               "Report_annotated_3.pdf",
                               "Report_annotated_4.pdf"])
    }

    func testSignedCopyOfAnAnnotatedCopyIsOnlyCalledSigned() async throws {
        let names = try await copyNames(for: ["Report", "Report_annotated", "Report_annotated_2"], kind: .signed)

        XCTAssertEqual(names, ["Report_signed.pdf", "Report_signed_2.pdf", "Report_signed_3.pdf"])
    }

    func testAnnotatingASignedCopyKeepsItCalledSigned() async throws {
        let names = try await copyNames(for: ["Report_signed", "Report_signed_2"], kind: .annotated)

        XCTAssertEqual(names, ["Report_signed.pdf", "Report_signed_2.pdf"])
    }

    func testOnlyASuffixAtTheEndOfTheNameIsReplaced() async throws {
        let names = try await copyNames(for: ["signed", "Report_signed_final", "Report_2"], kind: .annotated)

        XCTAssertEqual(names, ["signed_annotated.pdf", "Report_signed_final_annotated.pdf", "Report_2_annotated.pdf"])
    }

    func testCopyOfAPasswordProtectedPDFKeepsThePassword() async throws {
        let lockedURL = folder.appending(path: "Locked.pdf")
        XCTAssertTrue(try AnnotationSamplePDF.makeDocument().write(to: lockedURL,
                                                                   withOptions: [.userPasswordOption: "test",
                                                                                 .ownerPasswordOption: "owner"]))
        let document = try XCTUnwrap(PDFDocument(url: lockedURL))
        XCTAssertTrue(document.unlock(withPassword: "test"))

        let copyURL = try await service.saveCopy(of: document, originalName: "Locked", kind: .annotated)

        let copy = try XCTUnwrap(PDFDocument(url: copyURL))
        XCTAssertTrue(copy.isLocked)
        XCTAssertFalse(copy.unlock(withPassword: "wrong"))
        XCTAssertTrue(copy.unlock(withPassword: "test"))
    }

    private func copyNames(for originalNames: [String], kind: PDFCopyKind) async throws -> [String] {
        let document = try AnnotationSamplePDF.makeDocument()
        var names = [String]()
        for originalName in originalNames {
            let copyURL = try await service.saveCopy(of: document, originalName: originalName, kind: kind)
            names.append(copyURL.lastPathComponent)
        }
        return names
    }
}
