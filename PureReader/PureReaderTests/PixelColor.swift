//
//  PixelColor.swift
//  PureReaderTests
//

struct PixelColor {
    let red: UInt8
    let green: UInt8
    let blue: UInt8
    let alpha: UInt8

    var isRed: Bool {
        red > 200 && blue < 60
    }

    var isBlue: Bool {
        blue > 200 && red < 60
    }
}
