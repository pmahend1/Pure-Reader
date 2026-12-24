//
//  PDFDrawingOverlayView.swift
//  PureReader
//

import PDFKit
import PencilKit

// PDFView asks for overlays only when it lays out a page, so this empty view waits there until a canvas is needed.
final class PDFDrawingOverlayView: UIView {
    let page: PDFPage
    var onLayout: ((PDFDrawingOverlayView) -> Void)?
    private(set) var canvas: PDFDrawingCanvasView?
    private let previewLayer = CAShapeLayer()
    private let previewPath = UIBezierPath()

    init(page: PDFPage) {
        self.page = page
        super.init(frame: .zero)
        // On iOS 27 an overlay that takes touches stops text selection, even outside markup mode.
        isUserInteractionEnabled = false
        clipsToBounds = true
        previewLayer.fillColor = nil
        previewLayer.lineWidth = PDFAnnotationBuilder.inkLineWidth
        previewLayer.lineCap = .round
        previewLayer.lineJoin = .round
        layer.addSublayer(previewLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?(self)
    }

    func showCanvas(tool: PKTool, delegate: PKCanvasViewDelegate) {
        guard canvas == nil else { return }
        let canvas = PDFDrawingCanvasView(page: page)
        canvas.frame = bounds
        canvas.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        canvas.tool = tool
        canvas.delegate = delegate
        addSubview(canvas)
        self.canvas = canvas
        isUserInteractionEnabled = true
    }

    func removeCanvas() {
        canvas?.removeFromSuperview()
        canvas = nil
        isUserInteractionEnabled = false
    }

    func extendPreview(to point: CGPoint, color: UIColor) {
        if previewPath.isEmpty {
            previewPath.move(to: point)
        } else {
            previewPath.addLine(to: point)
        }
        previewLayer.strokeColor = color.cgColor
        previewLayer.path = previewPath.cgPath
    }

    func clearPreview() {
        previewPath.removeAllPoints()
        previewLayer.path = nil
    }
}
