//
//  PDFAnnotationColor.swift
//  PureReader
//

import UIKit

// There's no black: highlighting with it would look like a redaction while the text stays in the file.
enum PDFAnnotationColor: CaseIterable, Identifiable {
    case yellow
    case green
    case blue
    case red

    var id: Self { self }

    var uiColor: UIColor {
        switch self {
        case .yellow: UIColor(red: 1.0, green: 0.84, blue: 0.0, alpha: 1)
        case .green: UIColor(red: 0.3, green: 0.8, blue: 0.35, alpha: 1)
        case .blue: UIColor(red: 0.25, green: 0.6, blue: 1.0, alpha: 1)
        case .red: UIColor(red: 1.0, green: 0.3, blue: 0.3, alpha: 1)
        }
    }

    var displayName: String {
        switch self {
        case .yellow: String(localized: "Yellow")
        case .green: String(localized: "Green")
        case .blue: String(localized: "Blue")
        case .red: String(localized: "Red")
        }
    }
}
