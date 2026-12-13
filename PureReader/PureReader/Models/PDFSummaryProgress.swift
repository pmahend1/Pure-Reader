//
//  PDFSummaryProgress.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFSummaryProgress {
    case readingPages
    case summarizingPages(ClosedRange<Int>)
    case combining
}
