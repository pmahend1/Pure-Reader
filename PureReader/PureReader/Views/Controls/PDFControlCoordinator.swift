//
//  PDFControlCoordinator.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import PDFKit
import SwiftUI

/*
 * Remembers what has already been applied to the PDFView, so updateUIView only touches what changed,
 * and reports the page the reader scrolls to and the text they select back to SwiftUI.
 */
final class PDFControlCoordinator {
    var displayedDocument: PDFDocument?
    var appliedHighlights = [PDFSelection]()
    var appliedFocus: PDFSelection?
    var currentPageIndex: Binding<Int>?
    var selection: Binding<PDFSelection?>?
    let drawingOverlayProvider = PDFDrawingOverlayProvider()
    let textMarkupGesture = PDFTextMarkupGesture()
    let signatureGesture = PDFSignatureGesture()
    private var annotationTool: PDFAnnotationTool?
    private var hasReportedSelection = false
    private var observers = [NSObjectProtocol]()

    deinit {
        observers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    func setAnnotationTool(_ tool: PDFAnnotationTool?, color: UIColor, in pdfView: PDFView) {
        textMarkupGesture.color = color
        if drawingOverlayProvider.inkColor != color {
            drawingOverlayProvider.inkColor = color
        }
        guard annotationTool != tool else { return }
        annotationTool = tool
        textMarkupGesture.isEnabled = tool?.textMarkup != nil
        drawingOverlayProvider.isDrawing = tool == .draw
        signatureGesture.isEnabled = tool == .sign
        pdfView.isInMarkupMode = tool != nil
        // One finger marks up or draws, so scrolling takes two. Signing only needs it on the selected signature.
        let usesOneFinger = tool != nil && tool != .sign
        Self.scrollView(in: pdfView)?.panGestureRecognizer.minimumNumberOfTouches = usesOneFinger ? 2 : 1
    }

    // The view model clears its selection once it's marked up; a selection it hasn't been told about yet is left alone.
    func clearSelectionIfNeeded(in pdfView: PDFView) {
        guard hasReportedSelection, selection?.wrappedValue == nil else { return }
        hasReportedSelection = false
        pdfView.clearSelection()
    }

    func observeSelectionChanges(of pdfView: PDFView) {
        observers.append(NotificationCenter.default.addObserver(forName: .PDFViewSelectionChanged,
                                                                object: pdfView,
                                                                queue: .main) { [weak self, weak pdfView] _ in
            DispatchQueue.main.async {
                guard let self, let pdfView else { return }
                let currentSelection = pdfView.currentSelection
                let selectedText = currentSelection?.string ?? ""
                self.hasReportedSelection = selectedText.isEmpty == false
                self.selection?.wrappedValue = self.hasReportedSelection ? currentSelection : nil
            }
        })
    }

    func observePageChanges(of pdfView: PDFView) {
        observers.append(NotificationCenter.default.addObserver(forName: .PDFViewPageChanged,
                                                                object: pdfView,
                                                                queue: .main) { [weak self, weak pdfView] _ in
            guard let pdfView,
                  let page = pdfView.currentPage,
                  let document = pdfView.document else { return }
            let pageIndex = document.index(for: page)
            // PDFView also posts this while updateUIView assigns a document, when SwiftUI state can't change.
            DispatchQueue.main.async {
                guard let currentPageIndex = self?.currentPageIndex,
                      currentPageIndex.wrappedValue != pageIndex else { return }
                currentPageIndex.wrappedValue = pageIndex
            }
        })
    }

    private static func scrollView(in view: UIView) -> UIScrollView? {
        for subview in view.subviews {
            if let scrollView = subview as? UIScrollView ?? scrollView(in: subview) {
                return scrollView
            }
        }
        return nil
    }
}
