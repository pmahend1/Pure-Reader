//
//  PDFAnnotationViewModelTests.swift
//  PureReaderTests
//

import PDFKit
import PencilKit
import UIKit
import XCTest
@testable import PureReader

final class PDFAnnotationViewModelTests: XCTestCase {
    private var folder: URL!
    private var document: PDFDocument!
    private var signatureStore: SignatureStore!
    private var viewModel: PDFAnnotationViewModel!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "PDFAnnotationViewModelTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        document = try AnnotationSamplePDF.makeDocument()
        signatureStore = SignatureStore(folder: folder.appending(path: "Signature"))
        viewModel = PDFAnnotationViewModel(copyService: PDFCopyService(folder: folder), signatureStore: signatureStore)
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

        XCTAssertEqual(copy?.displayName, "Report_annotated")
        XCTAssertEqual(viewModel.savedCopyName, "Report_annotated")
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

    func testFirstTapOnSignAsksForASignatureThenTurnsTheToolOn() {
        viewModel.toggleTool(.sign)
        XCTAssertTrue(viewModel.isSignatureSheetPresented)
        XCTAssertNil(viewModel.tool)

        viewModel.finishSignature(SignatureSample.drawing)
        XCTAssertFalse(viewModel.isSignatureSheetPresented)
        XCTAssertEqual(viewModel.tool, .sign)
        XCTAssertNotNil(signatureStore.load())
    }

    func testSavedSignatureIsUsedWithoutAsking() throws {
        try signatureStore.save(SignatureSample.image)

        viewModel.toggleTool(.sign)

        XCTAssertFalse(viewModel.isSignatureSheetPresented)
        XCTAssertEqual(viewModel.tool, .sign)
    }

    func testEmptyDrawingIsNotASignature() {
        viewModel.toggleTool(.sign)

        viewModel.finishSignature(PKDrawing())

        XCTAssertNil(viewModel.tool)
        XCTAssertNil(signatureStore.load())
    }

    func testTapBesideTheSelectedSignatureOnlyDeselectsIt() throws {
        let page = try startSigning()

        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)
        XCTAssertNotNil(viewModel.selectedSignature)
        let selectedHint = viewModel.hint

        viewModel.tapToSign(at: CGPoint(x: 200, y: 400), on: page)
        XCTAssertNil(viewModel.selectedSignature)
        XCTAssertNotEqual(viewModel.hint, selectedHint)
        XCTAssertEqual(annotationCount, 1)

        viewModel.tapToSign(at: CGPoint(x: 200, y: 400), on: page)
        XCTAssertEqual(annotationCount, 2)
    }

    func testTapOnAPlacedSignatureSelectsItAgain() throws {
        let page = try startSigning()
        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)
        let signature = try XCTUnwrap(viewModel.selectedSignature?.annotation)
        viewModel.tapToSign(at: CGPoint(x: 200, y: 400), on: page)

        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)

        XCTAssertIdentical(viewModel.selectedSignature?.annotation, signature)
        XCTAssertEqual(annotationCount, 1)
    }

    func testTapsDoNothingWithoutTheSignTool() throws {
        let page = try startSigning()
        viewModel.toggleTool(.sign)

        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)

        XCTAssertEqual(annotationCount, 0)
    }

    func testMovingASignatureIsItsOwnUndoStep() throws {
        let page = try startSigning()
        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)
        let signature = try XCTUnwrap(viewModel.selectedSignature?.annotation)
        let oldBounds = signature.bounds
        let newBounds = oldBounds.offsetBy(dx: 50, dy: 60)

        viewModel.adjustSelectedSignature(from: oldBounds, to: oldBounds)
        viewModel.adjustSelectedSignature(from: oldBounds, to: newBounds)
        XCTAssertEqual(signature.bounds, newBounds)

        viewModel.undo()
        XCTAssertEqual(signature.bounds, oldBounds)
        XCTAssertNotNil(viewModel.selectedSignature)

        viewModel.redo()
        XCTAssertEqual(signature.bounds, newBounds)

        viewModel.undo()
        viewModel.undo()
        XCTAssertEqual(annotationCount, 0)
        XCTAssertNil(viewModel.selectedSignature)
        XCTAssertFalse(viewModel.canUndo)
    }

    func testDeletingTheSignatureKeepsTheOnesOnThePage() throws {
        let page = try startSigning()
        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)

        viewModel.deleteSignature()

        XCTAssertNil(viewModel.tool)
        XCTAssertNil(viewModel.selectedSignature)
        XCTAssertNil(signatureStore.load())
        XCTAssertEqual(annotationCount, 1)
        viewModel.toggleTool(.sign)
        XCTAssertTrue(viewModel.isSignatureSheetPresented)
    }

    func testReplacingTheSignatureKeepsTheToolOn() throws {
        _ = try startSigning()
        let oldData = signatureStore.load()?.pngData()

        viewModel.replaceSignature()
        XCTAssertTrue(viewModel.isSignatureSheetPresented)
        viewModel.finishSignature(SignatureSample.drawing)

        XCTAssertEqual(viewModel.tool, .sign)
        XCTAssertNotEqual(signatureStore.load()?.pngData(), oldData)
    }

    func testSignedCopyIsNamedSignedAndItsSignatureIsFixed() async throws {
        let page = try startSigning()
        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)
        try addStroke()

        let copy = await viewModel.saveCopy(of: document, originalName: "Report")
        XCTAssertEqual(copy?.displayName, "Report_signed")
        XCTAssertNil(viewModel.selectedSignature)

        viewModel.startAnnotating()
        viewModel.toggleTool(.sign)
        viewModel.tapToSign(at: CGPoint(x: 100, y: 100), on: page)
        XCTAssertEqual(annotationCount, 3)
    }

    private func startSigning() throws -> PDFPage {
        try signatureStore.save(SignatureSample.image)
        viewModel.toggleTool(.sign)
        return try XCTUnwrap(document.page(at: 0))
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
