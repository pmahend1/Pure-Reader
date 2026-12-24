//
//  PDFTextMarkup.swift
//  PureReader
//

import PDFKit

enum PDFTextMarkup {
    case highlight
    case underline

    var annotationSubtype: PDFAnnotationSubtype {
        switch self {
        case .highlight: .highlight
        case .underline: .underline
        }
    }
}
