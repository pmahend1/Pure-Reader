//
//  HomeViewModel.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import Foundation
import QuickLookThumbnailing
import UniformTypeIdentifiers

class HomeViewModel: BaseViewModel {
    // MARK: - Properties

    private static let maximumListedFiles = 8

    @Published var isFileImportOpen = false
    @Published var navigationPath = [PDFFile]()
    @Published var thumbnails: [PDFThumbnail] = .init()

    // Replaces the whole stack, so a PDF sent from another app takes the place of the one already open.
    public func open(_ url: URL) {
        isFileImportOpen = false
        navigationPath = [PDFFile(url: url)]
    }

    public func getPdfs() -> [PDFFile] {
        do {
            // The Documents folder is visible in Files, so it can hold folders and non-PDF files.
            let urls = try FileManager.default.contentsOfDirectory(at: URL.documentsDirectory,
                                                                   includingPropertiesForKeys: nil)
            return urls
                .filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .pdf) == true }
                .prefix(Self.maximumListedFiles)
                .map { PDFFile(url: $0) }
        } catch {
            print(error)
            return []
        }
    }
}
