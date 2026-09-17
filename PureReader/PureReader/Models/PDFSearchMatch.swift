//
//  PDFSearchMatch.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/17/26.
//

import PDFKit

struct PDFSearchMatch: Identifiable, Equatable {
    let id = UUID()
    let selection: PDFSelection
    let pageIndex: Int
    let pageLabel: String
    let snippetPrefix: String
    let matchedText: String
    let snippetSuffix: String

    // PDFSelection compares by object identity, so equality is defined by the stable id instead.
    static func == (lhs: PDFSearchMatch, rhs: PDFSearchMatch) -> Bool {
        lhs.id == rhs.id
    }
}
