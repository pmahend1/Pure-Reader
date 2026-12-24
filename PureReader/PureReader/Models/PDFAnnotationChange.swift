//
//  PDFAnnotationChange.swift
//  PureReader
//

import PDFKit

// One user action that can be undone. A mark over a page break adds an annotation to each page.
enum PDFAnnotationChange {
    case addition([PDFPageAnnotation])
    case adjustment(PDFAnnotation, from: CGRect, to: CGRect)

    var addedAnnotations: [PDFPageAnnotation] {
        switch self {
        case .addition(let annotations): annotations
        case .adjustment: []
        }
    }

    func apply() {
        switch self {
        case .addition(let annotations): annotations.forEach { $0.addToPage() }
        case .adjustment(let annotation, _, let newBounds): annotation.bounds = newBounds
        }
    }

    func revert() {
        switch self {
        case .addition(let annotations): annotations.forEach { $0.removeFromPage() }
        case .adjustment(let annotation, let oldBounds, _): annotation.bounds = oldBounds
        }
    }
}
