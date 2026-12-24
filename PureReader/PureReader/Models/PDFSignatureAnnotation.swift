//
//  PDFSignatureAnnotation.swift
//  PureReader
//

import PDFKit

// PDFKit saves what this draws inside the file, so other PDF apps show the same picture.
final class PDFSignatureAnnotation: PDFAnnotation {
    private var image: CGImage?
    private var pageRotation = 0

    convenience init(image: CGImage, bounds: CGRect, pageRotation: Int) {
        self.init(bounds: bounds, forType: .stamp, withProperties: nil)
        self.image = image
        self.pageRotation = pageRotation
    }

    // Page coordinates ignore the page's rotation, so the image is turned the other way to look upright.
    override func draw(with _: PDFDisplayBox, in context: CGContext) {
        guard let image else { return }
        let size = pageRotation % 180 == 0 ? bounds.size : CGSize(width: bounds.height, height: bounds.width)
        context.saveGState()
        context.translateBy(x: bounds.midX, y: bounds.midY)
        context.rotate(by: CGFloat(pageRotation) * .pi / 180)
        context.draw(image, in: CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height))
        context.restoreGState()
    }
}
