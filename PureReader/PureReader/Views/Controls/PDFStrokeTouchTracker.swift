//
//  PDFStrokeTouchTracker.swift
//  PureReader
//

import UIKit

/*
 * Follows a drawing finger from the moment it comes down, which PencilKit's own gesture reports too late.
 * It only watches: it never recognizes anything, so drawing and two-finger scrolling work as before.
 */
final class PDFStrokeTouchTracker: UIGestureRecognizer {
    var onStart: (() -> Void)?
    var onMove: ((UITouch) -> Void)?
    var onCancel: (() -> Void)?

    override func canBePrevented(by _: UIGestureRecognizer) -> Bool {
        false
    }

    override func touchesBegan(_ touches: Set<UITouch>, with _: UIEvent) {
        // A second finger means scrolling.
        guard numberOfTouches == 1, let touch = touches.first else {
            stop()
            return
        }
        onStart?()
        onMove?(touch)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let touch = touches.first else { return }
        (event.coalescedTouches(for: touch) ?? [touch]).forEach { onMove?($0) }
    }

    override func touchesEnded(_: Set<UITouch>, with _: UIEvent) {
        state = .failed
    }

    override func touchesCancelled(_: Set<UITouch>, with _: UIEvent) {
        stop()
    }

    private func stop() {
        onCancel?()
        state = .failed
    }
}
