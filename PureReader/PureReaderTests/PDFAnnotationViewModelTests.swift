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

    func testTappingAToolTurnsItOnAndOff() {
        let idleHint = viewModel.hint

        viewModel.toggleTool(.underline)
        XCTAssertEqual(viewModel.tool, .underline)
        XCTAssertNotEqual(viewModel.hint, idleHint)

        viewModel.toggleTool(.highlight)
        XCTAssertEqual(viewModel.tool, .highlight)

        viewModel.toggleTool(.highlight)
        XCTAssertNil(viewModel.tool)
        XCTAssertFalse(viewModel.canUndo)
    }

    func testToolStaysOnToMarkUpSeveralTexts() throws {
        let text = try AnnotationSamplePDF.selection(on: XCTUnwrap(document.page(at: 0)))
        viewModel.toggleTool(.underline)

        viewModel.finishTextDrag(over: text)
        viewModel.finishTextDrag(over: text)

        XCTAssertEqual(annotationCount, 2)
        XCTAssertEqual(viewModel.tool, .underline)
    }

    func testTextIsNotMarkedUpWithoutAMarkupTool() throws {
        let text = try AnnotationSamplePDF.selection(on: XCTUnwrap(document.page(at: 0)))

        viewModel.finishTextDrag(over: text)
        viewModel.toggleTool(.draw)
        viewModel.finishTextDrag(over: text)

        XCTAssertEqual(annotationCount, 0)
    }

    func testDragWithoutTextExplainsWhyUntilTheNextAction() throws {
        let text = try AnnotationSamplePDF.selection(on: XCTUnwrap(document.page(at: 0)))
        viewModel.toggleTool(.highlight)
        let toolHint = viewModel.hint

        viewModel.finishTextDrag(over: nil)
        XCTAssertNotEqual(viewModel.hint, toolHint)
        XCTAssertFalse(viewModel.canUndo)

        viewModel.finishTextDrag(over: text)
        XCTAssertEqual(viewModel.hint, toolHint)

        viewModel.finishTextDrag(over: nil)
        viewModel.toggleTool(.draw)
        XCTAssertFalse(viewModel.hasMissedText)
    }

    func testMarkupAcrossPagesIsUndoneAndRedoneAsOneChange() throws {
        viewModel.selection = try AnnotationSamplePDF.selectionAcrossPages(of: document)

        viewModel.toggleTool(.highlight)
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

    func testLineAcrossPagesIsUndoneAndRedoneAsOneChange() throws {
        viewModel.toggleTool(.draw)

        viewModel.addDrawing([try stroke(onPage: 0), try stroke(onPage: 1)])
        XCTAssertEqual(annotationCount, 2)

        viewModel.undo()
        XCTAssertEqual(annotationCount, 0)
        XCTAssertFalse(viewModel.canUndo)

        viewModel.redo()
        XCTAssertEqual(annotationCount, 2)
    }

    func testPagesTheLineMissedGetNoAnnotation() throws {
        let missedPage = PDFPageStroke(page: try XCTUnwrap(document.page(at: 1)), paths: [])
        viewModel.toggleTool(.draw)

        viewModel.addDrawing([missedPage])
        XCTAssertFalse(viewModel.canUndo)

        viewModel.addDrawing([try stroke(onPage: 0), missedPage])
        XCTAssertEqual(annotationCount, 1)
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

    func testEachToolRemembersItsOwnColor() {
        viewModel.toggleTool(.highlight)
        XCTAssertEqual(viewModel.selectedColor, .yellow)
        viewModel.selectedColor = .green

        viewModel.toggleTool(.underline)
        XCTAssertEqual(viewModel.selectedColor, .red)
        viewModel.selectedColor = .blue

        viewModel.toggleTool(.draw)
        XCTAssertEqual(viewModel.selectedColor, .red)
        viewModel.toggleTool(.highlight)
        XCTAssertEqual(viewModel.selectedColor, .green)
        viewModel.toggleTool(.underline)
        XCTAssertEqual(viewModel.selectedColor, .blue)
    }

    func testStrokesAreIgnoredWhenNotDrawing() throws {
        viewModel.addDrawing([try stroke(onPage: 0)])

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

    private func stroke(onPage index: Int) throws -> PDFPageStroke {
        PDFPageStroke(page: try XCTUnwrap(document.page(at: index)), paths: [AnnotationSamplePDF.stroke])
    }

    private func addStroke() throws {
        if viewModel.isDrawing == false {
            viewModel.toggleTool(.draw)
        }
        viewModel.addDrawing([try stroke(onPage: 0)])
    }
}
