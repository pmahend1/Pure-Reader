//
//  PDFViewModelTests.swift
//  PureReaderTests
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFViewModelTests: XCTestCase {
    private static let password = "test"

    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "PDFViewModelTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testDamagedFileFailsToOpenAndHidesDocumentActions() throws {
        let url = folder.appending(path: "Broken.pdf")
        try Data("not a pdf".utf8).write(to: url)
        let viewModel = PDFViewModel(pdfFile: PDFFile(url: url))

        viewModel.loadDocumentIfNeeded()

        XCTAssertTrue(viewModel.isOpenFailed)
        XCTAssertNil(viewModel.document)
        XCTAssertFalse(viewModel.showsDocumentActions)
    }

    func testDismissedOpenFailureIsNotShownAgain() throws {
        let url = folder.appending(path: "Broken.pdf")
        try Data("not a pdf".utf8).write(to: url)
        let viewModel = PDFViewModel(pdfFile: PDFFile(url: url))
        viewModel.loadDocumentIfNeeded()

        viewModel.isOpenFailed = false
        viewModel.loadDocumentIfNeeded()

        XCTAssertFalse(viewModel.isOpenFailed)
    }

    func testLockedPDFHidesDocumentActionsUntilUnlocked() throws {
        let url = try writePDF(named: "Locked.pdf", password: Self.password)
        let viewModel = PDFViewModel(pdfFile: PDFFile(url: url))

        viewModel.loadDocumentIfNeeded()
        XCTAssertTrue(viewModel.isLocked)
        XCTAssertFalse(viewModel.showsDocumentActions)
        XCTAssertFalse(viewModel.isOpenFailed)

        viewModel.unlock(with: "wrong")
        XCTAssertTrue(viewModel.isLocked)
        XCTAssertTrue(viewModel.isPasswordRejected)
        XCTAssertFalse(viewModel.showsDocumentActions)

        viewModel.unlock(with: Self.password)
        XCTAssertFalse(viewModel.isLocked)
        XCTAssertFalse(viewModel.isPasswordRejected)
        XCTAssertTrue(viewModel.showsDocumentActions)
    }

    func testReadablePDFShowsDocumentActions() throws {
        let url = try writePDF(named: "Plain.pdf", password: nil)
        let viewModel = PDFViewModel(pdfFile: PDFFile(url: url))

        viewModel.loadDocumentIfNeeded()

        XCTAssertFalse(viewModel.isOpenFailed)
        XCTAssertFalse(viewModel.isLocked)
        XCTAssertTrue(viewModel.showsDocumentActions)
    }

    private func writePDF(named name: String, password: String?) throws -> URL {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 300))
        let data = renderer.pdfData { context in
            context.beginPage()
        }
        let document = try XCTUnwrap(PDFDocument(data: data))
        let url = folder.appending(path: name)
        var options = [PDFDocumentWriteOption: Any]()
        if let password {
            options[.userPasswordOption] = password
            options[.ownerPasswordOption] = "owner"
        }
        XCTAssertTrue(document.write(to: url, withOptions: options))
        return url
    }
}
