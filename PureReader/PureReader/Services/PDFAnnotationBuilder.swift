//
//  PDFAnnotationBuilder.swift
//  PureReader
//

import PDFKit
import UIKit

// Makes standard PDF annotations, so other PDF apps can show and edit them.
struct PDFAnnotationBuilder {
    static let inkLineWidth: CGFloat = 3

    // One annotation per page, however many lines are selected, so each page's markup is a single object in other apps too.
    func markupAnnotations(for selection: PDFSelection,
                           markup: PDFTextMarkup,
                           color: UIColor) -> [PDFPageAnnotation] {
        let lines = selection.selectionsByLine()
        return selection.pages.compactMap { page in
            let lineBounds = lines
                .filter { $0.pages.contains(page) }
                .map { $0.bounds(for: page) }
                .filter { $0.isEmpty == false }
            guard let firstLine = lineBounds.first else { return nil }

            let bounds = lineBounds.dropFirst().reduce(firstLine) { $0.union($1) }
            let annotation = PDFAnnotation(bounds: bounds,
                                           forType: markup.annotationSubtype,
                                           withProperties: nil)
            annotation.color = color
            annotation.quadrilateralPoints = lineBounds.flatMap { line in
                Self.corners(of: line.offsetBy(dx: -bounds.minX, dy: -bounds.minY), pageRotation: page.rotation)
                    .map { NSValue(cgPoint: $0) }
            }
            return PDFPageAnnotation(page: page, annotation: annotation)
        }
    }

    func inkAnnotation(for stroke: PDFPageStroke, color: UIColor) -> PDFPageAnnotation {
        let strokeBounds = stroke.paths.reduce(CGRect.null) { $0.union($1.bounds) }
        let bounds = strokeBounds.insetBy(dx: -Self.inkLineWidth, dy: -Self.inkLineWidth)
        let annotation = PDFAnnotation(bounds: bounds, forType: .ink, withProperties: nil)
        let border = PDFBorder()
        border.lineWidth = Self.inkLineWidth
        annotation.border = border
        annotation.color = color

        for path in stroke.paths {
            let annotationPath = UIBezierPath(cgPath: path.cgPath)
            annotationPath.apply(CGAffineTransform(translationX: -bounds.minX, y: -bounds.minY))
            annotationPath.lineCapStyle = .round
            annotationPath.lineJoinStyle = .round
            annotation.add(annotationPath)
        }
        return PDFPageAnnotation(page: stroke.page, annotation: annotation)
    }

    func signatureAnnotation(with image: CGImage, at point: CGPoint, on page: PDFPage) -> PDFPageAnnotation {
        let imageSize = CGSize(width: image.width, height: image.height)
        let bounds = PDFSignatureLayout(page: page).startBounds(for: imageSize, centeredAt: point)
        return PDFPageAnnotation(page: page,
                                 annotation: PDFSignatureAnnotation(image: image,
                                                                    bounds: bounds,
                                                                    pageRotation: page.rotation))
    }

    /*
     * PDFKit wants top left, top right, bottom left, bottom right as the reader sees the text, and underlines
     * the last two. Page coordinates ignore the page's rotation, so on a rotated page those are other corners.
     */
    private static func corners(of rect: CGRect, pageRotation: Int) -> [CGPoint] {
        let topLeft = CGPoint(x: rect.minX, y: rect.maxY)
        let topRight = CGPoint(x: rect.maxX, y: rect.maxY)
        let bottomLeft = CGPoint(x: rect.minX, y: rect.minY)
        let bottomRight = CGPoint(x: rect.maxX, y: rect.minY)
        switch pageRotation {
        case 90: return [bottomLeft, topLeft, bottomRight, topRight]
        case 180: return [bottomRight, bottomLeft, topRight, topLeft]
        case 270: return [topRight, bottomRight, topLeft, bottomLeft]
        default: return [topLeft, topRight, bottomLeft, bottomRight]
        }
    }
}
