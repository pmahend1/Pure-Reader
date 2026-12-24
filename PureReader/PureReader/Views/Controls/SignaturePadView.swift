//
//  SignaturePadView.swift
//  PureReader
//

import PencilKit
import SwiftUI

struct SignaturePadView: UIViewRepresentable {
    // The signature is shrunk to fit the page, so a normal pen width would look faint there.
    private static let inkWidth: CGFloat = 7

    @Binding var drawing: PKDrawing

    func makeCoordinator() -> SignaturePadCoordinator {
        SignaturePadCoordinator(drawing: $drawing)
    }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.tool = PKInkingTool(.pen, color: .black, width: Self.inkWidth)
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        // The pad is white in dark mode too, so the ink has to stay black.
        canvas.overrideUserInterfaceStyle = .light
        canvas.delegate = context.coordinator
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.drawing = $drawing
        if drawing.strokes.isEmpty && canvas.drawing.strokes.isEmpty == false {
            canvas.drawing = PKDrawing()
        }
    }
}
