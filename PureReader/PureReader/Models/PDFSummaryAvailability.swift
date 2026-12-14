//
//  PDFSummaryAvailability.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFSummaryAvailability {
    case ready
    case appleIntelligenceOff
    case modelDownloading
    // Older iOS, or hardware without Apple Intelligence: nothing the user can change.
    case unsupported
}
