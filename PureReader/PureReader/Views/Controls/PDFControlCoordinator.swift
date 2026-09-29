//
//  PDFControlCoordinator.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import PDFKit

// Remembers what has already been applied to the PDFView, so updateUIView only touches what changed.
final class PDFControlCoordinator {
    var displayedDocument: PDFDocument?
    var appliedHighlights = [PDFSelection]()
    var appliedFocus: PDFSelection?
}
