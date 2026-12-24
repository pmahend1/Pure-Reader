//
//  PDFDrawingCanvasView.swift
//  PureReader
//

import PDFKit
import PencilKit

final class PDFDrawingCanvasView: PKCanvasView {
    let page: PDFPage

    // Each stroke becomes an annotation with its own undo, so PencilKit mustn't register one for the system undo gestures.
    override var undoManager: UndoManager? { nil }

    init(page: PDFPage) {
        self.page = page
        super.init(frame: .zero)
        backgroundColor = .clear
        isOpaque = false
        drawingPolicy = .anyInput
        // PencilKit changes ink colours in dark mode, but the page stays white.
        overrideUserInterfaceStyle = .light
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
