//
//  PDFSignatureGesture.swift
//  PureReader
//

import PDFKit
import UIKit

// Reports taps on a page, and lets one finger move the selected signature or resize it by a corner.
final class PDFSignatureGesture: NSObject, UIGestureRecognizerDelegate {
    private static let cornerTouchRadius: CGFloat = 22

    var onTap: ((CGPoint, PDFPage) -> Void)?
    var onAdjusted: ((CGRect, CGRect) -> Void)?

    var isEnabled = false {
        didSet {
            tapRecognizer.isEnabled = isEnabled
            panRecognizer.isEnabled = isEnabled
        }
    }

    private weak var pdfView: PDFView?
    private weak var overlayProvider: PDFDrawingOverlayProvider?
    private let tapRecognizer = UITapGestureRecognizer()
    private let panRecognizer = UIPanGestureRecognizer()
    private let frameView = PDFSignatureFrameView()
    private var selectedSignature: PDFPageAnnotation?
    private var drag: PDFSignatureDrag?
    private var zoomObserver: NSObjectProtocol?

    deinit {
        zoomObserver.map { NotificationCenter.default.removeObserver($0) }
    }

    func attach(to pdfView: PDFView, overlayProvider: PDFDrawingOverlayProvider) {
        self.pdfView = pdfView
        self.overlayProvider = overlayProvider
        overlayProvider.onOverlayLayout = { [weak self] overlay in
            guard overlay.page === self?.selectedSignature?.page else { return }
            self?.updateFrame()
        }
        zoomObserver = NotificationCenter.default.addObserver(forName: .PDFViewScaleChanged,
                                                              object: pdfView,
                                                              queue: .main) { [weak self] _ in self?.updateFrame() }

        panRecognizer.maximumNumberOfTouches = 1
        panRecognizer.delegate = self
        tapRecognizer.addTarget(self, action: #selector(handleTap))
        panRecognizer.addTarget(self, action: #selector(handlePan))
        for recognizer in [tapRecognizer, panRecognizer] {
            recognizer.isEnabled = false
            pdfView.addGestureRecognizer(recognizer)
        }
    }

    func showFrame(around signature: PDFPageAnnotation?) {
        selectedSignature = signature
        updateFrame()
    }

    // A drag that starts anywhere else is left to PDFView, which scrolls.
    func gestureRecognizerShouldBegin(_: UIGestureRecognizer) -> Bool {
        guard let pdfView else { return false }
        return makeDrag(from: touchDownLocation(in: pdfView)) != nil
    }

    func gestureRecognizer(_: UIGestureRecognizer,
                           shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        otherGestureRecognizer is UIPanGestureRecognizer
    }

    @objc private func handleTap() {
        guard let pdfView else { return }
        let location = tapRecognizer.location(in: pdfView)
        guard let page = pdfView.page(for: location, nearest: false) else { return }
        onTap?(pdfView.convert(location, to: page), page)
    }

    @objc private func handlePan() {
        guard let pdfView else { return }
        switch panRecognizer.state {
        case .began:
            drag = makeDrag(from: touchDownLocation(in: pdfView))
            moveSignature(in: pdfView)
        case .changed:
            moveSignature(in: pdfView)
        case .ended:
            moveSignature(in: pdfView)
            if let drag {
                onAdjusted?(drag.startBounds, drag.signature.annotation.bounds)
            }
            drag = nil
        case .cancelled, .failed:
            if let drag {
                drag.signature.annotation.bounds = drag.startBounds
                updateFrame()
            }
            drag = nil
        default:
            break
        }
    }

    // The pan starts a few points late; subtracting the translation gives where the finger came down.
    private func touchDownLocation(in pdfView: PDFView) -> CGPoint {
        let location = panRecognizer.location(in: pdfView)
        let translation = panRecognizer.translation(in: pdfView)
        return CGPoint(x: location.x - translation.x, y: location.y - translation.y)
    }

    private func makeDrag(from location: CGPoint) -> PDFSignatureDrag? {
        guard let pdfView, let selectedSignature else { return nil }
        let bounds = selectedSignature.annotation.bounds
        let frame = pdfView.convert(bounds, from: selectedSignature.page)
        let start = pdfView.convert(location, to: selectedSignature.page)
        let corners = [CGPoint(x: bounds.minX, y: bounds.minY),
                       CGPoint(x: bounds.maxX, y: bounds.minY),
                       CGPoint(x: bounds.minX, y: bounds.maxY),
                       CGPoint(x: bounds.maxX, y: bounds.maxY)]

        // Inside a small signature the corners give way, so there's always a middle to move it by.
        let isInside = frame.contains(location)
        let innerRadius = min(Self.cornerTouchRadius, min(frame.width, frame.height) / 3)
        let radius = isInside ? innerRadius : Self.cornerTouchRadius
        let corner = corners.first { corner in
            let cornerLocation = pdfView.convert(corner, from: selectedSignature.page)
            return hypot(cornerLocation.x - location.x, cornerLocation.y - location.y) <= radius
        }
        guard isInside || corner != nil else { return nil }
        return PDFSignatureDrag(signature: selectedSignature, startBounds: bounds, start: start, corner: corner)
    }

    private func moveSignature(in pdfView: PDFView) {
        guard let drag else { return }
        let point = pdfView.convert(panRecognizer.location(in: pdfView), to: drag.signature.page)
        drag.signature.annotation.bounds = drag.bounds(whenDraggedTo: point)
        updateFrame()
    }

    private func updateFrame() {
        guard let pdfView,
              let selectedSignature,
              let overlay = overlayProvider?.overlay(for: selectedSignature.page) else {
            frameView.removeFromSuperview()
            return
        }
        if frameView.superview !== overlay {
            overlay.addSubview(frameView)
        }
        let frame = pdfView.convert(selectedSignature.annotation.bounds, from: selectedSignature.page)
        let zoom = overlay.convert(CGRect(x: 0, y: 0, width: 1, height: 1), to: pdfView).width
        frameView.show(at: overlay.convert(frame, from: pdfView), zoom: max(zoom, .ulpOfOne))
    }
}
