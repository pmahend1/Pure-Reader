//
//  PDFPageAnnotation.swift
//  PureReader
//

import PDFKit

// PDFAnnotation.page is weak and is cleared when the annotation is removed, so undo and redo keep the page here.
struct PDFPageAnnotation {
    let page: PDFPage
    let annotation: PDFAnnotation

    func addToPage() {
        page.addAnnotation(annotation)
    }

    func removeFromPage() {
        page.removeAnnotation(annotation)
    }
}
