//
//  PDFDrawingOverlayProvider.swift
//  PureReader
//

import PDFKit
import PencilKit

// Puts a canvas over each visible page while drawing, and hands every finished stroke over, split by page.
final class PDFDrawingOverlayProvider: NSObject, PDFPageOverlayViewProvider, PKCanvasViewDelegate {
    private static let pointSpacing: CGFloat = 2
    // PencilKit draws a monoline twice as thick as its tool's width, so half matches the finished line.
    private static let canvasInkWidth = PDFAnnotationBuilder.inkLineWidth / 2

    var onStroke: (([PDFPageStroke]) -> Void)?
    var onOverlayLayout: ((PDFDrawingOverlayView) -> Void)?
    var inkColor = UIColor.red {
        didSet {
            overlays.allObjects.forEach { $0.canvas?.tool = inkingTool }
        }
    }

    var isDrawing = false {
        didSet {
            for overlay in overlays.allObjects {
                if isDrawing {
                    showCanvas(on: overlay)
                } else {
                    overlay.removeCanvas()
                    overlay.clearPreview()
                }
            }
        }
    }

    private weak var pdfView: PDFView?
    private let overlays = NSHashTable<PDFDrawingOverlayView>.weakObjects()

    private var inkingTool: PKInkingTool {
        PKInkingTool(.monoline, color: inkColor, width: Self.canvasInkWidth)
    }

    func pdfView(_ view: PDFView, overlayViewFor page: PDFPage) -> UIView? {
        pdfView = view
        let overlay = PDFDrawingOverlayView(page: page)
        overlay.onLayout = { [weak self] in self?.onOverlayLayout?($0) }
        overlays.add(overlay)
        if isDrawing {
            showCanvas(on: overlay)
        }
        return overlay
    }

    // PDFView throws overlays away as pages scroll off, and may briefly keep an old one.
    func overlay(for page: PDFPage) -> PDFDrawingOverlayView? {
        overlays.allObjects.first { $0.page === page && $0.window != nil }
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard let canvas = canvasView as? PDFDrawingCanvasView,
              let pdfView,
              canvas.drawing.strokes.isEmpty == false else { return }
        let strokes = canvas.drawing.strokes
        canvas.drawing = PKDrawing()
        clearPreviews()
        for stroke in strokes {
            let points = Self.points(along: stroke).map { canvas.convert($0, to: pdfView) }
            onStroke?(pdfView.visiblePages.map { page in
                PDFPageStroke(page: page,
                              paths: Self.paths(through: points.map { pdfView.convert($0, to: page) },
                                                inside: page.bounds(for: pdfView.displayBox)))
            })
        }
    }

    static func points(along stroke: PKStroke) -> [CGPoint] {
        stroke.path
            .interpolatedPoints(by: .distance(pointSpacing))
            .map { $0.location.applying(stroke.transform) }
    }

    // Each path runs one point past the edge, so the line reaches the edge on both pages.
    static func paths(through points: [CGPoint], inside bounds: CGRect) -> [UIBezierPath] {
        var paths = [UIBezierPath]()
        var previousPoint: CGPoint?
        var isInside = false
        for point in points {
            let wasInside = isInside
            isInside = bounds.contains(point)
            if isInside && wasInside == false {
                let path = UIBezierPath()
                path.move(to: previousPoint ?? point)
                paths.append(path)
            }
            // A tap has a single point; a line back to it still draws a round dot.
            if isInside || wasInside {
                paths.last?.addLine(to: point)
            }
            previousPoint = point
        }
        return paths
    }

    private func showCanvas(on overlay: PDFDrawingOverlayView) {
        overlay.showCanvas(tool: inkingTool, delegate: self)
        let tracker = PDFStrokeTouchTracker()
        tracker.onStart = { [weak self] in self?.clearPreviews() }
        tracker.onMove = { [weak self, weak overlay] touch in self?.extendPreviews(to: touch, startedOn: overlay) }
        tracker.onCancel = { [weak self] in self?.clearPreviews() }
        overlay.canvas?.addGestureRecognizer(tracker)
    }

    // A canvas shows its line only on its own page, so the other pages draw their part until the finger lifts.
    private func extendPreviews(to touch: UITouch, startedOn firstOverlay: PDFDrawingOverlayView?) {
        for overlay in overlays.allObjects where overlay !== firstOverlay {
            overlay.extendPreview(to: touch.location(in: overlay), color: inkColor)
        }
    }

    private func clearPreviews() {
        overlays.allObjects.forEach { $0.clearPreview() }
    }
}
