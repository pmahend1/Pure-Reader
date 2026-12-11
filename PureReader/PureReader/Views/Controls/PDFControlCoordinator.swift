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
 * and reports the page the reader scrolls to back to SwiftUI.
 */
final class PDFControlCoordinator {
    var displayedDocument: PDFDocument?
    var appliedHighlights = [PDFSelection]()
    var appliedFocus: PDFSelection?
    var currentPageIndex: Binding<Int>?
    private var pageChangeObserver: NSObjectProtocol?

    deinit {
        if let pageChangeObserver {
            NotificationCenter.default.removeObserver(pageChangeObserver)
        }
    }

    func observePageChanges(of pdfView: PDFView) {
        pageChangeObserver = NotificationCenter.default.addObserver(forName: .PDFViewPageChanged,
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
        }
    }
}
