//
//  PDFTextChunk.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

struct PDFTextChunk: Equatable {
    let text: String
    // One-based page numbers, as the reader sees them.
    let pageRange: ClosedRange<Int>
}
