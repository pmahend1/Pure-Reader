//
//  PDFAnnotationViewModelTests.swift
//  PureReaderTests
//

import PDFKit
import UIKit
import XCTest
@testable import PureReader

final class PDFAnnotationViewModelTests: XCTestCase {
    private var folder: URL!
    private var document: PDFDocument!
    private var viewModel: PDFAnnotationViewModel!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "PDFAnnotationViewModelTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        document = try AnnotationSamplePDF.makeDocument()
        viewModel = PDFAnnotationViewModel(copyService: PDFCopyService(folder: folder))
        viewModel.startAnnotating()
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testMarkupNeedsASelection() {
        XCTAssertFalse(viewModel.canMarkUpSelection)

        viewModel.markUpSelection(as: .highlight)

        XCTAssertFalse(viewModel.canUndo)
        XCTAssertEqual(annotationCount, 0)
    }

    func testMarkupAcrossPagesIsUndoneAndRedoneAsOneChange() throws {
        viewModel.selection = try AnnotationSamplePDF.selectionAcrossPages(of: document)

        viewModel.markUpSelection(as: .highlight)
        XCTAssertEqual(annotationCount, 2)
        XCTAssertNil(viewModel.selection)

        viewModel.undo()
        XCTAssertEqual(annotationCount, 0)
        XCTAssertFalse(viewModel.canUndo)
        XCTAssertTrue(viewModel.canRedo)

        viewModel.redo()
        XCTAssertEqual(annotationCount, 2)
        XCTAssertFalse(viewModel.canRedo)
    }

    func testNewChangeClearsRedo() throws {
        try addStroke()
        viewModel.undo()

        try addStroke()

        XCTAssertFalse(viewModel.canRedo)
        XCTAssertEqual(annotationCount, 1)
    }

    func testUndoAndRedoWithNothingToDoAreIgnored() {
        viewModel.undo()
        viewModel.redo()

        XCTAssertFalse(viewModel.canUndo)
        XCTAssertFalse(viewModel.canRedo)
    }

    func testDrawingAndMarkupRememberTheirOwnColors() {
        viewModel.selectedColor = .green
        viewModel.toggleDrawing()
        XCTAssertEqual(viewModel.selectedColor, .red)

        viewModel.selectedColor = .blue
        viewModel.toggleDrawing()

        XCTAssertEqual(viewModel.selectedColor, .green)
        viewModel.toggleDrawing()
        XCTAssertEqual(viewModel.selectedColor, .blue)
    }

    func testStrokesAreIgnoredWhenNotDrawing() throws {
        viewModel.addDrawing(AnnotationSamplePDF.stroke, on: try XCTUnwrap(document.page(at: 0)))

        XCTAssertEqual(annotationCount, 0)
    }

    func testCancelWithoutChangesStopsRightAway() {
        viewModel.cancel()

        XCTAssertFalse(viewModel.isAnnotating)
        XCTAssertFalse(viewModel.isDiscardConfirmationPresented)
    }

    func testCancelWithChangesAsksBeforeDiscarding() throws {
        try addStroke()
        try addStroke()

        viewModel.cancel()
        XCTAssertTrue(viewModel.isAnnotating)
        XCTAssertTrue(viewModel.isDiscardConfirmationPresented)
        XCTAssertEqual(annotationCount, 2)

        viewModel.discardChanges()
        XCTAssertFalse(viewModel.isAnnotating)
        XCTAssertFalse(viewModel.isDrawing)
        XCTAssertFalse(viewModel.canRedo)
        XCTAssertEqual(annotationCount, 0)
    }

    func testSavingACopyStopsAnnotatingAndReturnsTheCopy() async throws {
        try addStroke()

        let copy = await viewModel.saveCopy(of: document, originalName: "Report")

        XCTAssertEqual(copy?.displayName, "Report (annotated)")
        XCTAssertEqual(viewModel.savedCopyName, "Report (annotated)")
        XCTAssertTrue(viewModel.isSavedAlertPresented)
        XCTAssertFalse(viewModel.isAnnotating)
        XCTAssertFalse(viewModel.isSaving)
        XCTAssertEqual(annotationCount, 1)
    }

    func testFailedSaveKeepsTheAnnotations() async throws {
        try addStroke()
        try FileManager.default.removeItem(at: folder)

        let copy = await viewModel.saveCopy(of: document, originalName: "Report")

        XCTAssertNil(copy)
        XCTAssertTrue(viewModel.isSaveFailed)
        XCTAssertTrue(viewModel.isAnnotating)
        XCTAssertTrue(viewModel.canSave)
        XCTAssertEqual(annotationCount, 1)
    }

    func testNothingIsSavedWithoutChanges() async throws {
        let copy = await viewModel.saveCopy(of: document, originalName: "Report")

        XCTAssertNil(copy)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path(percentEncoded: false)), [])
    }

    private var annotationCount: Int {
        (0..<document.pageCount).reduce(0) { $0 + (document.page(at: $1)?.annotations.count ?? 0) }
    }

    private func addStroke() throws {
        if viewModel.isDrawing == false {
            viewModel.toggleDrawing()
        }
        viewModel.addDrawing(AnnotationSamplePDF.stroke, on: try XCTUnwrap(document.page(at: 0)))
    }
}
