//
//  PDFCopyKind.swift
//  PureReader
//

import Foundation

// What the end of a saved copy's name says about it, as in "Report_signed".
enum PDFCopyKind: CaseIterable {
    case annotated
    case signed

    var suffix: String {
        switch self {
        case .annotated: "_" + String(localized: "annotated")
        case .signed: "_" + String(localized: "signed")
        }
    }
}
