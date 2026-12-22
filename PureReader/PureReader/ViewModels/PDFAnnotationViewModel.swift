//
//  PDFAnnotationViewModel.swift
//  PureReader
//

import PDFKit
import UIKit

final class PDFAnnotationViewModel: BaseViewModel {
    @Published private(set) var isAnnotating = false
    @Published private(set) var isDrawing = false
    @Published private(set) var isSaving = false
    @Published var selection: PDFSelection?

    @Published private var markupColor = PDFAnnotationColor.yellow
    @Published private var inkColor = PDFAnnotationColor.red

    // One entry per user action; markup over a page break adds an annotation to each page.
    @Published private var appliedChanges = [[PDFPageAnnotation]]()
    @Published private var undoneChanges = [[PDFPageAnnotation]]()

    @Published private(set) var savedCopyName = ""
    @Published var isSavedAlertPresented = false
    @Published var isSaveFailed = false
    @Published var isDiscardConfirmationPresented = false

    private let annotationBuilder = PDFAnnotationBuilder()
    private let copyService: PDFCopyService

    // Drawing and markup each remember their own colour: yellow suits a highlight but is hard to see as a line.
    var selectedColor: PDFAnnotationColor {
        get { isDrawing ? inkColor : markupColor }
        set {
            if isDrawing {
                inkColor = newValue
            } else {
                markupColor = newValue
            }
        }
    }

    var canMarkUpSelection: Bool {
        isDrawing == false && selection != nil
    }

    var canUndo: Bool {
        appliedChanges.isEmpty == false
    }

    var canRedo: Bool {
        undoneChanges.isEmpty == false
    }

    var canSave: Bool {
        canUndo && isSaving == false
    }

    var hint: String {
        isDrawing
            ? String(localized: "Draw with one finger. Scroll with two.")
            : String(localized: "Select text to highlight or underline it.")
    }

    init(copyService: PDFCopyService = PDFCopyService()) {
        self.copyService = copyService
    }

    func startAnnotating() {
        isAnnotating = true
    }

    func toggleDrawing() {
        isDrawing.toggle()
        selection = nil
    }

    func markUpSelection(as markup: PDFTextMarkup) {
        guard canMarkUpSelection, let selection else { return }
        apply(annotationBuilder.markupAnnotations(for: selection, markup: markup, color: selectedColor.uiColor))
        self.selection = nil
    }

    func addDrawing(_ path: UIBezierPath, on page: PDFPage) {
        guard isDrawing else { return }
        apply([annotationBuilder.inkAnnotation(for: path, on: page, color: selectedColor.uiColor)])
    }

    func undo() {
        guard let change = appliedChanges.popLast() else { return }
        change.forEach { $0.removeFromPage() }
        undoneChanges.append(change)
    }

    func redo() {
        guard let change = undoneChanges.popLast() else { return }
        change.forEach { $0.addToPage() }
        appliedChanges.append(change)
    }

    func cancel() {
        if canUndo {
            isDiscardConfirmationPresented = true
        } else {
            stopAnnotating()
        }
    }

    func discardChanges() {
        while canUndo {
            undo()
        }
        stopAnnotating()
    }

    // Returns the saved copy, or nil if it couldn't be saved. The annotations stay on the page either way.
    @MainActor
    func saveCopy(of document: PDFDocument, originalName: String) async -> PDFFile? {
        guard canSave else { return nil }
        isSaving = true
        defer { isSaving = false }
        do {
            let copy = PDFFile(url: try await copyService.saveAnnotatedCopy(of: document, originalName: originalName))
            savedCopyName = copy.displayName
            isSavedAlertPresented = true
            stopAnnotating()
            return copy
        } catch {
            isSaveFailed = true
            return nil
        }
    }

    private func apply(_ change: [PDFPageAnnotation]) {
        guard change.isEmpty == false else { return }
        change.forEach { $0.addToPage() }
        appliedChanges.append(change)
        undoneChanges = []
    }

    private func stopAnnotating() {
        isAnnotating = false
        isDrawing = false
        selection = nil
        appliedChanges = []
        undoneChanges = []
    }
}
