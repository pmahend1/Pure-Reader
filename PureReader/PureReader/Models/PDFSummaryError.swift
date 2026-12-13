//
//  PDFSummaryError.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFSummaryError: Error {
    case noText
    case unsupportedLanguage
    case refused
    case failed
}
