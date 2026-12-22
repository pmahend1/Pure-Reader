//
//  ScannedPDFBuilder.swift
//  PureReaderTests
//

import PDFKit
import UIKit
import XCTest

enum ScannedPDFBuilder {
    static let pageSize = CGSize(width: 612, height: 792)

    // A nil text gives a page with an empty image. No page has a text layer.
    static func makeDocument(pageTexts: [String?]) throws -> PDFDocument {
        let bounds = CGRect(origin: .zero, size: pageSize)
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { context in
            for text in pageTexts {
                context.beginPage()
                scannedImage(of: text).draw(in: bounds)
            }
        }
        return try XCTUnwrap(PDFDocument(data: data))
    }

    // Drawing the text into a bitmap first is what keeps it out of the PDF's text layer.
    private static func scannedImage(of text: String?) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        format.opaque = true
        return UIGraphicsImageRenderer(size: pageSize, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: pageSize))
            text?.draw(in: CGRect(origin: .zero, size: pageSize).insetBy(dx: 60, dy: 60),
                       withAttributes: [.font: UIFont.systemFont(ofSize: 20), .foregroundColor: UIColor.black])
        }
    }
}
