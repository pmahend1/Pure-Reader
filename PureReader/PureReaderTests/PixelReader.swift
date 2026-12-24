//
//  PixelReader.swift
//  PureReaderTests
//

import CoreGraphics

// Reads an image's pixels, counted from its top left corner.
struct PixelReader {
    private let bytes: [UInt8]
    private let width: Int

    init?(image: CGImage) {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        guard let context = CGContext(data: &bytes,
                                      width: image.width,
                                      height: image.height,
                                      bitsPerComponent: 8,
                                      bytesPerRow: image.width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        self.bytes = bytes
        width = image.width
    }

    var allColors: [PixelColor] {
        stride(from: 0, to: bytes.count, by: 4).map(color(atByte:))
    }

    func color(x: Int, y: Int) -> PixelColor {
        color(atByte: (y * width + x) * 4)
    }

    private func color(atByte index: Int) -> PixelColor {
        PixelColor(red: bytes[index], green: bytes[index + 1], blue: bytes[index + 2], alpha: bytes[index + 3])
    }
}
