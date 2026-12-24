//
//  PDFSignatureFrameView.swift
//  PureReader
//

import UIKit

// The outline and corner handles around the selected signature. It's only on screen, never in the PDF.
final class PDFSignatureFrameView: UIView {
    private static let lineWidth: CGFloat = 1.5
    private static let handleDiameter: CGFloat = 12

    private let outlineLayer = CAShapeLayer()
    private let handlesLayer = CAShapeLayer()

    init() {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        outlineLayer.fillColor = nil
        layer.addSublayer(outlineLayer)
        layer.addSublayer(handlesLayer)
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // `zoom` is how much the page is magnified, so the lines and handles can stay the same size on screen.
    func show(at newFrame: CGRect, zoom: CGFloat) {
        frame = newFrame
        let handleDiameter = Self.handleDiameter / zoom
        let handles = UIBezierPath()
        for corner in [CGPoint(x: 0, y: 0),
                       CGPoint(x: newFrame.width, y: 0),
                       CGPoint(x: 0, y: newFrame.height),
                       CGPoint(x: newFrame.width, y: newFrame.height)] {
            handles.append(UIBezierPath(ovalIn: CGRect(x: corner.x - handleDiameter / 2,
                                                       y: corner.y - handleDiameter / 2,
                                                       width: handleDiameter,
                                                       height: handleDiameter)))
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outlineLayer.path = UIBezierPath(rect: bounds).cgPath
        outlineLayer.lineWidth = Self.lineWidth / zoom
        outlineLayer.strokeColor = tintColor.cgColor
        handlesLayer.path = handles.cgPath
        handlesLayer.fillColor = tintColor.cgColor
        CATransaction.commit()
    }
}
