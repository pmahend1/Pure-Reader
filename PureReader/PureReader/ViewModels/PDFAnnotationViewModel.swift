//
//  PDFAnnotationViewModel.swift
//  PureReader
//

import PDFKit
import UIKit

final class PDFAnnotationViewModel: BaseViewModel {
    @Published private(set) var isAnnotating = false
    @Published private(set) var tool: PDFAnnotationTool?
    @Published private(set) var isSaving = false
    @Published private(set) var hasMissedText = false
    @Published var selection: PDFSelection?

    // Yellow suits a highlight but is hard to see as a line, so each tool remembers its own color.
    @Published private var colors: [PDFAnnotationTool: PDFAnnotationColor] = [.highlight: .yellow,
                                                                              .underline: .red,
                                                                              .draw: .red]

    // One entry per user action; a mark over a page break adds an annotation to each page.
    @Published private var appliedChanges = [[PDFPageAnnotation]]()
    @Published private var undoneChanges = [[PDFPageAnnotation]]()

    @Published private(set) var savedCopyName = ""
    @Published var isSavedAlertPresented = false
    @Published var isSaveFailed = false
    @Published var isDiscardConfirmationPresented = false

    private let annotationBuilder = PDFAnnotationBuilder()
    private let copyService: PDFCopyService

    var selectedColor: PDFAnnotationColor {
        get { colors[tool ?? .highlight] ?? .yellow }
        set { colors[tool ?? .highlight] = newValue }
    }

    var isDrawing: Bool {
        tool == .draw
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
        if hasMissedText {
            return String(localized: "No text here. Scroll with two fingers, or try Draw.")
        }
        return switch tool {
        case .highlight, .underline: String(localized: "Drag one finger over text. Scroll with two.")
        case .draw: String(localized: "Draw with one finger. Scroll with two.")
        case nil: String(localized: "Tap a tool, then drag on the page.")
        }
    }

    init(copyService: PDFCopyService = PDFCopyService()) {
        self.copyService = copyService
    }

    func startAnnotating() {
        isAnnotating = true
    }

    func toggleTool(_ tappedTool: PDFAnnotationTool) {
        tool = tool == tappedTool ? nil : tappedTool
        hasMissedText = false
        // Text selected before the tool was tapped is marked up right away.
        if let selection {
            markUp(selection)
        }
        selection = nil
    }

    // `text` is nil when the finger was dragged over a picture or a blank area.
    func finishTextDrag(over text: PDFSelection?) {
        hasMissedText = text == nil
        if let text {
            markUp(text)
        }
    }

    // `strokes` are the parts of one drawn line. Pages it didn't touch have no paths.
    func addDrawing(_ strokes: [PDFPageStroke]) {
        guard isDrawing else { return }
        apply(strokes
            .filter { $0.paths.isEmpty == false }
            .map { annotationBuilder.inkAnnotation(for: $0, color: selectedColor.uiColor) })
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

    private func markUp(_ text: PDFSelection) {
        guard let markup = tool?.textMarkup else { return }
        apply(annotationBuilder.markupAnnotations(for: text, markup: markup, color: selectedColor.uiColor))
    }

    private func apply(_ change: [PDFPageAnnotation]) {
        guard change.isEmpty == false else { return }
        change.forEach { $0.addToPage() }
        appliedChanges.append(change)
        undoneChanges = []
    }

    private func stopAnnotating() {
        isAnnotating = false
        tool = nil
        hasMissedText = false
        selection = nil
        appliedChanges = []
        undoneChanges = []
    }
}
