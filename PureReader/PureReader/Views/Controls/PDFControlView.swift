//
//  PDFView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import SwiftUI

import PDFKit
import SwiftUI

struct PDFControlView: UIViewRepresentable {
    private static let matchColor = UIColor(red: 1.0, green: 0.85, blue: 0.0, alpha: 0.35)
    private static let focusedMatchColor = UIColor(red: 1.0, green: 0.5, blue: 0.0, alpha: 0.55)
    private static let scrollMargin: CGFloat = 80

    var pdfDocument: PDFDocument?
    var highlightedSelections: [PDFSelection] = []
    var focusedSelection: PDFSelection?
    var annotationTool: PDFAnnotationTool?
    var annotationColor = UIColor.red
    var onStroke: ([PDFPageStroke]) -> Void = { _ in }
    var onTextDragEnded: (PDFSelection?) -> Void = { _ in }
    var selectedSignature: PDFPageAnnotation?
    var onSignatureTap: (CGPoint, PDFPage) -> Void = { _, _ in }
    var onSignatureAdjusted: (CGRect, CGRect) -> Void = { _, _ in }
    @Binding var selection: PDFSelection?
    @Binding var currentPageIndex: Int

    func makeCoordinator() -> PDFControlCoordinator {
        PDFControlCoordinator()
    }

    func makeUIView(context: Context) -> PDFView {
        let pdfView = PDFView()
        pdfView.autoScales = true
        // PDFView ignores a provider that's set after the document.
        pdfView.pageOverlayViewProvider = context.coordinator.drawingOverlayProvider
        context.coordinator.textMarkupGesture.attach(to: pdfView)
        context.coordinator.signatureGesture.attach(to: pdfView,
                                                    overlayProvider: context.coordinator.drawingOverlayProvider)
        context.coordinator.observePageChanges(of: pdfView)
        context.coordinator.observeSelectionChanges(of: pdfView)
        return pdfView
    }

    func updateUIView(_ pdfView: PDFView, context: Context) {
        let coordinator = context.coordinator
        coordinator.currentPageIndex = $currentPageIndex
        coordinator.selection = $selection
        coordinator.drawingOverlayProvider.onStroke = onStroke
        coordinator.textMarkupGesture.onDragEnded = onTextDragEnded
        coordinator.signatureGesture.onTap = onSignatureTap
        coordinator.signatureGesture.onAdjusted = onSignatureAdjusted

        // Assigning a document resets PDFView to page 1, so only do it when it really changed.
        let documentChanged = coordinator.displayedDocument !== pdfDocument
        if documentChanged {
            coordinator.displayedDocument = pdfDocument
            pdfView.document = pdfDocument
        }

        coordinator.setAnnotationTool(annotationTool, color: annotationColor, in: pdfView)
        coordinator.signatureGesture.showFrame(around: selectedSignature)
        coordinator.clearSelectionIfNeeded(in: pdfView)

        let highlightsChanged = highlightedSelections.elementsEqual(coordinator.appliedHighlights, by: ===) == false
        let focusChanged = coordinator.appliedFocus !== focusedSelection
        if highlightsChanged || focusChanged {
            coordinator.appliedHighlights = highlightedSelections
            applyHighlights(to: pdfView)
        }

        guard focusChanged else { return }
        coordinator.appliedFocus = focusedSelection
        guard let focusedSelection else { return }

        // Right after a document swap PDFView hasn't laid out its pages yet, so scroll on the next run loop.
        if documentChanged {
            DispatchQueue.main.async { scroll(pdfView, to: focusedSelection) }
        } else {
            scroll(pdfView, to: focusedSelection)
        }
    }

    private func applyHighlights(to pdfView: PDFView) {
        for selection in highlightedSelections {
            selection.color = Self.matchColor
        }
        focusedSelection?.color = Self.focusedMatchColor
        // highlightedSelections is a copy property; reassign it so colour changes are redrawn.
        pdfView.highlightedSelections = highlightedSelections.isEmpty ? nil : highlightedSelections
    }

    private func scroll(_ pdfView: PDFView, to selection: PDFSelection) {
        guard let page = selection.pages.first else { return }
        let target = selection.bounds(for: page).insetBy(dx: 0, dy: -Self.scrollMargin)
        pdfView.go(to: target, on: page)
    }
}
