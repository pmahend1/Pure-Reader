//
//  SignatureStoreTests.swift
//  PureReaderTests
//

import PencilKit
import UIKit
import XCTest
@testable import PureReader

final class SignatureStoreTests: XCTestCase {
    private var folder: URL!
    private var store: SignatureStore!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "SignatureStoreTests-\(UUID().uuidString)")
        store = SignatureStore(folder: folder)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    func testSignatureIsKeptOutOfBackupsUntilDeleted() throws {
        XCTAssertNil(store.load())

        try store.save(SignatureSample.image)
        try store.save(SignatureSample.image)
        XCTAssertEqual(store.load()?.cgImage?.width, 200)
        let freshURL = URL(filePath: folder.path(percentEncoded: false))
        XCTAssertEqual(try freshURL.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup, true)

        try store.delete()
        XCTAssertNil(store.load())
        XCTAssertNoThrow(try store.delete())
    }

    func testDrawingIsCroppedToItsInkOnAClearBackground() throws {
        let drawing = SignatureSample.drawing

        let image = try XCTUnwrap(SignatureImageRenderer().image(of: drawing))

        XCTAssertLessThan(image.size.width, drawing.bounds.width + 20)
        let cornerPixel = try XCTUnwrap(PixelReader(image: XCTUnwrap(image.cgImage))).color(x: 0, y: 0)
        XCTAssertEqual(cornerPixel.alpha, 0)
    }

    func testInkStaysBlackInDarkMode() throws {
        var image: UIImage?
        UITraitCollection(userInterfaceStyle: .dark).performAsCurrent {
            image = SignatureImageRenderer().image(of: SignatureSample.drawing)
        }

        let pixels = try XCTUnwrap(PixelReader(image: XCTUnwrap(image?.cgImage)))
        let inkColors = pixels.allColors.filter { $0.alpha > 250 }

        XCTAssertFalse(inkColors.isEmpty)
        XCTAssertTrue(inkColors.allSatisfy { $0.red < 60 && $0.green < 60 && $0.blue < 60 })
    }
}
