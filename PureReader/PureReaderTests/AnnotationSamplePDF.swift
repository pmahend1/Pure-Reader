//
//  AnnotationSamplePDF.swift
//  PureReaderTests
//

import PDFKit
import UIKit
import XCTest

// Two pages, each with one sentence that wraps over several lines.
enum AnnotationSamplePDF {
    static let pageSize = CGSize(width: 400, height: 500)

    static var stroke: UIBezierPath {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 100, y: 100))
        path.addLine(to: CGPoint(x: 300, y: 200))
        return path
    }

    static func makeDocument() throws -> PDFDocument {
        let text = "The quick brown fox jumps over the lazy dog and keeps running along the forest path."
        let data = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize)).pdfData { context in
            for _ in 0..<2 {
                context.beginPage()
                text.draw(in: CGRect(x: 40, y: 60, width: 300, height: 300),
                          withAttributes: [.font: UIFont.systemFont(ofSize: 24)])
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }

    static func selection(on page: PDFPage) throws -> PDFSelection {
        let length = try XCTUnwrap(page.string).count
        return try XCTUnwrap(page.selection(for: NSRange(location: 0, length: length)))
    }

    static func selectionAcrossPages(of document: PDFDocument) throws -> PDFSelection {
        let selection = try selection(on: XCTUnwrap(document.page(at: 0)))
        selection.add(try self.selection(on: XCTUnwrap(document.page(at: 1))))
        return selection
    }
}
