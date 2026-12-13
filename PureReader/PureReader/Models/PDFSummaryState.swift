//
//  PDFSummaryState.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFSummaryState {
    case idle
    case unavailable(PDFSummaryAvailability)
    case summarizing(PDFSummaryProgress)
    case writing(String)
    case finished(String)
    case failed(PDFSummaryError)
}
