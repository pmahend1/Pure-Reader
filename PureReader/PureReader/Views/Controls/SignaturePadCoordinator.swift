//
//  SignaturePadCoordinator.swift
//  PureReader
//

import PencilKit
import SwiftUI

final class SignaturePadCoordinator: NSObject, PKCanvasViewDelegate {
    var drawing: Binding<PKDrawing>

    init(drawing: Binding<PKDrawing>) {
        self.drawing = drawing
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        drawing.wrappedValue = canvasView.drawing
    }
}
