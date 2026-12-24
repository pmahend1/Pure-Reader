//
//  SignatureSample.swift
//  PureReaderTests
//

import PencilKit
import UIKit

enum SignatureSample {
    // Red on the left half and blue on the right, so tests can tell which way up it's drawn.
    static var image: UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 200, height: 80), format: format).image { context in
            UIColor.red.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 100, height: 80))
            UIColor.blue.setFill()
            context.fill(CGRect(x: 100, y: 0, width: 100, height: 80))
        }
    }

    static var drawing: PKDrawing {
        let points = [CGPoint(x: 100, y: 100), CGPoint(x: 180, y: 60), CGPoint(x: 300, y: 120)].map { location in
            PKStrokePoint(location: location,
                          timeOffset: 0,
                          size: CGSize(width: 4, height: 4),
                          opacity: 1,
                          force: 1,
                          azimuth: 0,
                          altitude: 0)
        }
        return PKDrawing(strokes: [PKStroke(ink: PKInk(.pen, color: .black),
                                            path: PKStrokePath(controlPoints: points, creationDate: .now))])
    }
}
