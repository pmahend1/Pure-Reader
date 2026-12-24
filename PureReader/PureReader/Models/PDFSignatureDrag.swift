//
//  PDFSignatureDrag.swift
//  PureReader
//

import PDFKit

// One finger moving a signature, or resizing it when it came down on a corner. Points are in page coordinates.
struct PDFSignatureDrag {
    let signature: PDFPageAnnotation
    let startBounds: CGRect
    let start: CGPoint
    let corner: CGPoint?

    func bounds(whenDraggedTo point: CGPoint) -> CGRect {
        let layout = PDFSignatureLayout(page: signature.page)
        let offset = CGSize(width: point.x - start.x, height: point.y - start.y)
        if let corner {
            return layout.bounds(startBounds, resizedByDragging: corner, by: offset)
        }
        return layout.bounds(startBounds, movedBy: offset)
    }
}
