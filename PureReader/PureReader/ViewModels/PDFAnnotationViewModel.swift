//
//  PDFAnnotationViewModel.swift
//  PureReader
//

import PDFKit
import PencilKit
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

    @Published private var appliedChanges = [PDFAnnotationChange]()
    @Published private var undoneChanges = [PDFAnnotationChange]()

    @Published private(set) var selectedSignature: PDFPageAnnotation?
    @Published var isSignatureSheetPresented = false

    @Published private(set) var savedCopyName = ""
    @Published var isSavedAlertPresented = false
    @Published var isSaveFailed = false
    @Published var isDiscardConfirmationPresented = false

    private let annotationBuilder = PDFAnnotationBuilder()
    private let signatureRenderer = SignatureImageRenderer()
    private let copyService: PDFCopyService
    private let signatureStore: SignatureStore
    private var signature: UIImage?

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
        case .sign where selectedSignature != nil:
            String(localized: "Drag to move or resize it. Tap elsewhere when done.")
        case .sign: String(localized: "Tap where you want to sign.")
        case nil: String(localized: "Tap a tool to start.")
        }
    }

    // Only signatures added since the last save can be adjusted. In the saved copy they're part of the PDF.
    private var placedSignatures: [PDFPageAnnotation] {
        appliedChanges.flatMap(\.addedAnnotations).filter { $0.annotation is PDFSignatureAnnotation }
    }

    init(copyService: PDFCopyService = PDFCopyService(), signatureStore: SignatureStore = SignatureStore()) {
        self.copyService = copyService
        self.signatureStore = signatureStore
    }

    func startAnnotating() {
        isAnnotating = true
    }

    func toggleTool(_ tappedTool: PDFAnnotationTool) {
        if tappedTool == .sign, hasSignature() == false {
            isSignatureSheetPresented = true
            return
        }
        tool = tool == tappedTool ? nil : tappedTool
        hasMissedText = false
        selectedSignature = nil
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
        add(strokes
            .filter { $0.paths.isEmpty == false }
            .map { annotationBuilder.inkAnnotation(for: $0, color: selectedColor.uiColor) })
    }

    // Selects the signature that was tapped. A tap beside the selected one only deselects it, so it can't add a second by accident.
    func tapToSign(at point: CGPoint, on page: PDFPage) {
        guard tool == .sign, let image = signature?.cgImage else { return }
        if let tappedSignature = placedSignatures.last(where: { $0.page === page && $0.annotation.bounds.contains(point) }) {
            selectedSignature = tappedSignature
        } else if selectedSignature != nil {
            selectedSignature = nil
        } else {
            let newSignature = annotationBuilder.signatureAnnotation(with: image, at: point, on: page)
            add([newSignature])
            selectedSignature = newSignature
        }
    }

    func adjustSelectedSignature(from oldBounds: CGRect, to newBounds: CGRect) {
        guard let selectedSignature, oldBounds != newBounds else { return }
        perform(.adjustment(selectedSignature.annotation, from: oldBounds, to: newBounds))
    }

    func replaceSignature() {
        selectedSignature = nil
        isSignatureSheetPresented = true
    }

    // Signatures already on the page stay there.
    func deleteSignature() {
        guard (try? signatureStore.delete()) != nil else { return }
        signature = nil
        selectedSignature = nil
        tool = nil
    }

    func finishSignature(_ drawing: PKDrawing) {
        guard let image = signatureRenderer.image(of: drawing) else { return }
        signature = image
        // If this fails, the signature still works for this PDF, and the app asks for it again next time.
        try? signatureStore.save(image)
        isSignatureSheetPresented = false
        if tool != .sign {
            toggleTool(.sign)
        }
    }

    func undo() {
        guard let change = appliedChanges.popLast() else { return }
        change.revert()
        undoneChanges.append(change)
        if change.addedAnnotations.isEmpty == false {
            selectedSignature = nil
        }
    }

    func redo() {
        guard let change = undoneChanges.popLast() else { return }
        change.apply()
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
        selectedSignature = nil
        let kind: PDFCopyKind = placedSignatures.isEmpty ? .annotated : .signed
        defer { isSaving = false }
        do {
            let copy = PDFFile(url: try await copyService.saveCopy(of: document, originalName: originalName, kind: kind))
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
        add(annotationBuilder.markupAnnotations(for: text, markup: markup, color: selectedColor.uiColor))
    }

    private func hasSignature() -> Bool {
        signature = signature ?? signatureStore.load()
        return signature != nil
    }

    private func add(_ annotations: [PDFPageAnnotation]) {
        guard annotations.isEmpty == false else { return }
        perform(.addition(annotations))
    }

    private func perform(_ change: PDFAnnotationChange) {
        change.apply()
        appliedChanges.append(change)
        undoneChanges = []
    }

    private func stopAnnotating() {
        isAnnotating = false
        tool = nil
        hasMissedText = false
        selection = nil
        selectedSignature = nil
        appliedChanges = []
        undoneChanges = []
    }
}
