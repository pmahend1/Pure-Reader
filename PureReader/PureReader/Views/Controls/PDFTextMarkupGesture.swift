//
//  PDFTextMarkupGesture.swift
//  PureReader
//

import PDFKit
import UIKit

// Lets one finger drag over text to mark it up, tinting the words on the way and reporting them when the finger lifts.
final class PDFTextMarkupGesture: NSObject {
    private static let previewOpacity: CGFloat = 0.4

    var color = UIColor.yellow
    var onTextMarked: ((PDFSelection) -> Void)?

    var isEnabled: Bool {
        get { recognizer.isEnabled }
        set { recognizer.isEnabled = newValue }
    }

    private weak var pdfView: PDFView?
    private let recognizer = UIPanGestureRecognizer()
    private let textSelector = PDFTextDragSelector()
    private var start: (page: PDFPage, point: CGPoint)?
    private var markedText: PDFSelection?

    func attach(to pdfView: PDFView) {
        self.pdfView = pdfView
        recognizer.maximumNumberOfTouches = 1
        recognizer.isEnabled = false
        recognizer.addTarget(self, action: #selector(handleDrag))
        pdfView.addGestureRecognizer(recognizer)
    }

    @objc private func handleDrag() {
        guard let pdfView else { return }
        let location = recognizer.location(in: pdfView)
        switch recognizer.state {
        case .began:
            // The pan starts a few points late; subtracting the translation gives where the finger came down.
            let translation = recognizer.translation(in: pdfView)
            start = pagePoint(at: CGPoint(x: location.x - translation.x, y: location.y - translation.y), in: pdfView)
            markText(upTo: location, in: pdfView)
        case .changed:
            markText(upTo: location, in: pdfView)
        case .ended:
            markText(upTo: location, in: pdfView)
            let text = markedText
            reset(pdfView)
            if let text {
                onTextMarked?(text)
            }
        case .cancelled, .failed:
            reset(pdfView)
        default:
            break
        }
    }

    private func markText(upTo location: CGPoint, in pdfView: PDFView) {
        guard let start, let end = pagePoint(at: location, in: pdfView) else { return }
        markedText = textSelector.words(from: start.point, on: start.page, to: end.point, on: end.page)
        markedText?.color = color.withAlphaComponent(Self.previewOpacity)
        pdfView.highlightedSelections = markedText.map { [$0] }
    }

    private func pagePoint(at location: CGPoint, in pdfView: PDFView) -> (page: PDFPage, point: CGPoint)? {
        guard let page = pdfView.page(for: location, nearest: true) else { return nil }
        return (page, pdfView.convert(location, to: page))
    }

    private func reset(_ pdfView: PDFView) {
        start = nil
        markedText = nil
        pdfView.highlightedSelections = nil
    }
}
