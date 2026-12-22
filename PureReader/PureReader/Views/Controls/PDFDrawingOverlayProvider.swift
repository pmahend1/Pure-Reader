//
//  PDFDrawingOverlayProvider.swift
//  PureReader
//

import PDFKit
import PencilKit

// Puts a canvas over each visible page while drawing, and hands every finished stroke over as a path in page coordinates.
final class PDFDrawingOverlayProvider: NSObject, PDFPageOverlayViewProvider, PKCanvasViewDelegate {
    private static let pointSpacing: CGFloat = 2

    var onStroke: ((UIBezierPath, PDFPage) -> Void)?
    var inkColor = UIColor.red {
        didSet {
            overlays.allObjects.forEach { $0.canvas?.tool = inkingTool }
        }
    }

    var isDrawing = false {
        didSet {
            for overlay in overlays.allObjects {
                if isDrawing {
                    overlay.showCanvas(tool: inkingTool, delegate: self)
                } else {
                    overlay.removeCanvas()
                }
            }
        }
    }

    private weak var pdfView: PDFView?
    private let overlays = NSHashTable<PDFDrawingOverlayView>.weakObjects()

    private var inkingTool: PKInkingTool {
        PKInkingTool(.monoline, color: inkColor, width: PDFAnnotationBuilder.inkLineWidth)
    }

    func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
        pdfView = view
        let overlay = PDFDrawingOverlayView(page: page)
        overlays.add(overlay)
        if isDrawing {
            overlay.showCanvas(tool: inkingTool, delegate: self)
        }
        return overlay
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard let canvas = canvasView as? PDFDrawingCanvasView,
              let pdfView,
              canvas.drawing.strokes.isEmpty == false else { return }
        let strokes = canvas.drawing.strokes
        canvas.drawing = PKDrawing()
        for stroke in strokes {
            let path = Self.path(through: stroke) { point in
                pdfView.convert(canvas.convert(point, to: pdfView), to: canvas.page)
            }
            onStroke?(path, canvas.page)
        }
    }

    static func path(through stroke: PKStroke, convertingPoints convert: (CGPoint) -> CGPoint) -> UIBezierPath {
        let points = stroke.path
            .interpolatedPoints(by: .distance(pointSpacing))
            .map { convert($0.location.applying(stroke.transform)) }
        let path = UIBezierPath()
        guard let firstPoint = points.first else { return path }
        path.move(to: firstPoint)
        // A tap has a single point; a line back to it still draws a round dot.
        path.addLine(to: firstPoint)
        points.dropFirst().forEach { path.addLine(to: $0) }
        return path
    }
}
