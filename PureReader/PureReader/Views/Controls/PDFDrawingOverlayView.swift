//
//  PDFDrawingOverlayView.swift
//  PureReader
//

import PDFKit
import PencilKit

// PDFView asks for overlays only when it lays out a page, so this empty view waits there until a canvas is needed.
final class PDFDrawingOverlayView: UIView {
    let page: PDFPage
    private(set) var canvas: PDFDrawingCanvasView?

    init(page: PDFPage) {
        self.page = page
        super.init(frame: .zero)
        // On iOS 27 an overlay that takes touches stops text selection, even outside markup mode.
        isUserInteractionEnabled = false
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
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
}
