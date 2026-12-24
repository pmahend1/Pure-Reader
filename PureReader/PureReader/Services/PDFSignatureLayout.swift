//
//  PDFSignatureLayout.swift
//  PureReader
//

import PDFKit

// Works out where a signature goes on a page, in page coordinates. It never leaves the page or changes shape.
struct PDFSignatureLayout {
    private static let maximumStartSize = CGSize(width: 200, height: 80)
    private static let maximumStartWidthRatio: CGFloat = 0.4
    private static let minimumLongestSide: CGFloat = 40

    let pageBounds: CGRect
    let pageRotation: Int

    init(pageBounds: CGRect, pageRotation: Int = 0) {
        self.pageBounds = pageBounds
        self.pageRotation = pageRotation
    }

    init(page: PDFPage) {
        self.init(pageBounds: page.bounds(for: .cropBox), pageRotation: page.rotation)
    }

    private var isSideways: Bool {
        pageRotation % 180 != 0
    }

    func startBounds(for imageSize: CGSize, centeredAt center: CGPoint) -> CGRect {
        let displayedPageWidth = isSideways ? pageBounds.height : pageBounds.width
        let maximumWidth = min(Self.maximumStartSize.width, displayedPageWidth * Self.maximumStartWidthRatio)
        let scale = min(maximumWidth / imageSize.width, Self.maximumStartSize.height / imageSize.height)
        let displayedSize = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        let size = isSideways ? CGSize(width: displayedSize.height, height: displayedSize.width) : displayedSize
        return keptOnPage(CGRect(x: center.x - size.width / 2,
                                 y: center.y - size.height / 2,
                                 width: size.width,
                                 height: size.height))
    }

    func bounds(_ bounds: CGRect, movedBy offset: CGSize) -> CGRect {
        keptOnPage(bounds.offsetBy(dx: offset.width, dy: offset.height))
    }

    // The opposite corner stays where it is.
    func bounds(_ bounds: CGRect, resizedByDragging corner: CGPoint, by offset: CGSize) -> CGRect {
        let anchor = CGPoint(x: bounds.minX + bounds.maxX - corner.x, y: bounds.minY + bounds.maxY - corner.y)
        let diagonal = CGSize(width: corner.x - anchor.x, height: corner.y - anchor.y)
        let draggedDiagonal = CGSize(width: diagonal.width + offset.width, height: diagonal.height + offset.height)
        let squaredLength = diagonal.width * diagonal.width + diagonal.height * diagonal.height
        let draggedScale = (draggedDiagonal.width * diagonal.width + draggedDiagonal.height * diagonal.height) / squaredLength

        let widthToPageEdge = diagonal.width > 0 ? pageBounds.maxX - anchor.x : anchor.x - pageBounds.minX
        let heightToPageEdge = diagonal.height > 0 ? pageBounds.maxY - anchor.y : anchor.y - pageBounds.minY
        let maximumScale = min(widthToPageEdge / bounds.width, heightToPageEdge / bounds.height)
        let minimumScale = Self.minimumLongestSide / max(bounds.width, bounds.height)
        let scale = min(max(draggedScale, minimumScale), maximumScale)

        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        return CGRect(x: diagonal.width > 0 ? anchor.x : anchor.x - size.width,
                      y: diagonal.height > 0 ? anchor.y : anchor.y - size.height,
                      width: size.width,
                      height: size.height)
    }

    private func keptOnPage(_ bounds: CGRect) -> CGRect {
        CGRect(x: max(pageBounds.minX, min(bounds.minX, pageBounds.maxX - bounds.width)),
               y: max(pageBounds.minY, min(bounds.minY, pageBounds.maxY - bounds.height)),
               width: bounds.width,
               height: bounds.height)
    }
}
