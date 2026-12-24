//
//  PDFAnnotationTool.swift
//  PureReader
//

enum PDFAnnotationTool {
    case highlight
    case underline
    case draw
    case sign

    var textMarkup: PDFTextMarkup? {
        switch self {
        case .highlight: .highlight
        case .underline: .underline
        case .draw, .sign: nil
        }
    }
}
