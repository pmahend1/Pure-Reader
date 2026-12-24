//
//  SignatureImageRenderer.swift
//  PureReader
//

import PencilKit
import UIKit

// Turns a drawn signature into a picture with a clear background, cropped to the ink.
struct SignatureImageRenderer {
    private static let scale: CGFloat = 3
    // A soft pen line reaches slightly past the bounds PencilKit reports.
    private static let margin: CGFloat = 4

    func image(of drawing: PKDrawing) -> UIImage? {
        guard drawing.strokes.isEmpty == false else { return nil }
        let bounds = drawing.bounds.insetBy(dx: -Self.margin, dy: -Self.margin)
        var image: UIImage?
        // In dark mode PencilKit would turn black ink white.
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: bounds, scale: Self.scale)
        }
        return image
    }
}
