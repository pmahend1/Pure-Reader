//
//  PDFSummaryUpdate.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFSummaryUpdate {
    case progress(PDFSummaryProgress)
    // The final summary so far; each update replaces the previous one.
    case partialSummary(String)
}
