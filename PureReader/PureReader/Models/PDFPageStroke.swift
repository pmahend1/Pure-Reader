//
//  PDFPageStroke.swift
//  PureReader
//

import PDFKit
import UIKit

// The part of a drawn line that's on one page, in page coordinates. A line that leaves the page and comes back has several paths.
struct PDFPageStroke {
    let page: PDFPage
    let paths: [UIBezierPath]
}
