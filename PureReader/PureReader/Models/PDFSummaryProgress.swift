//
//  PDFSummaryProgress.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFSummaryProgress {
    case readingPages
    case readingScannedPages(current: Int, total: Int)
    case summarizingPages(ClosedRange<Int>)
    case combining
}
