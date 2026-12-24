//
//  PDFTextDragSelector.swift
//  PureReader
//

import PDFKit

// Finds the text a finger was dragged over. Points are in page coordinates.
struct PDFTextDragSelector {
    private static let touchTolerance: CGFloat = 20

    // Whole words, because a fingertip is too wide to start and stop on a single letter.
    func words(from start: CGPoint, on startPage: PDFPage, to end: CGPoint, on endPage: PDFPage) -> PDFSelection? {
        let firstWord = startPage.selectionForWord(at: start)
        let lastWord = endPage.selectionForWord(at: end)
        let draggedText = startPage.document?.selection(from: startPage, at: start, to: endPage, at: end)
        guard let selection = draggedText ?? firstWord else { return nil }
        [firstWord, lastWord].compactMap { $0 }.forEach { selection.add($0) }

        guard selection.string?.isEmpty == false else { return nil }
        // PDFKit picks the nearest line even when the drag is far below the text.
        if startPage === endPage,
           Self.dragArea(from: start, to: end).intersects(selection.bounds(for: startPage)) == false {
            return nil
        }
        return selection
    }

    private static func dragArea(from start: CGPoint, to end: CGPoint) -> CGRect {
        CGRect(x: min(start.x, end.x),
               y: min(start.y, end.y),
               width: abs(end.x - start.x),
               height: abs(end.y - start.y))
            .insetBy(dx: -touchTolerance, dy: -touchTolerance)
    }
}
