//
//  HomeViewModel.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import Foundation
import PDFKit
import QuickLookThumbnailing
import UniformTypeIdentifiers

class HomeViewModel: BaseViewModel {
    // MARK: - Properties

    static let thumbnailSize = CGSize(width: 60, height: 90)
    private static let maximumListedFiles = 50
    private static let resourceKeys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]

    @Published var isFileImportOpen = false
    @Published var navigationPath = [PDFFile]()
    @Published private(set) var files = [HomeFile]()

    // MARK: - Methods

    // Replaces the whole stack, so a PDF sent from another app takes the place of the one already open.
    public func open(_ url: URL) {
        isFileImportOpen = false
        navigationPath = [PDFFile(url: url)]
    }

    // Keeps the loaded thumbnail and page count of files that haven't changed, so returning to Home doesn't flicker.
    public func loadFiles() {
        let loadedFiles = Dictionary(files.map { ($0.id, $0) },
                                     uniquingKeysWith: { first, _ in first })
        files = Self.readDocumentsFolder().map { file in
            guard let loadedFile = loadedFiles[file.id],
                  loadedFile.modificationDate == file.modificationDate else {
                return file
            }
            return loadedFile
        }
    }

    @MainActor
    public func loadThumbnailIfNeeded(for file: HomeFile, scale: CGFloat) async {
        guard currentFile(file.id)?.thumbnail == nil else { return }
        let request = QLThumbnailGenerator.Request(fileAt: file.url,
                                                   size: Self.thumbnailSize,
                                                   scale: scale,
                                                   representationTypes: .thumbnail)
        guard let representation = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request) else {
            return
        }
        updateFile(file.id) { $0.thumbnail = representation.uiImage }
    }

    // Opening a PDF to count its pages is slow for large files, so it runs off the main thread.
    @MainActor
    public func loadPageCountIfNeeded(for file: HomeFile) async {
        guard currentFile(file.id)?.pageCount == nil else { return }
        let url = file.url
        let pageCount = await Task.detached(priority: .utility) {
            PDFDocument(url: url)?.pageCount
        }.value
        updateFile(file.id) { $0.pageCount = pageCount }
    }

    private func currentFile(_ id: HomeFile.ID) -> HomeFile? {
        files.first { $0.id == id }
    }

    private func updateFile(_ id: HomeFile.ID, _ change: (inout HomeFile) -> Void) {
        guard let index = files.firstIndex(where: { $0.id == id }) else { return }
        change(&files[index])
    }

    private static func readDocumentsFolder() -> [HomeFile] {
        do {
            // The Documents folder is visible in Files, so it can hold folders and non-PDF files.
            let urls = try FileManager.default.contentsOfDirectory(at: URL.documentsDirectory,
                                                                   includingPropertiesForKeys: Array(resourceKeys))
            let pdfFiles = urls
                .filter { UTType(filenameExtension: $0.pathExtension)?.conforms(to: .pdf) == true }
                .map { url in
                    let values = try? url.resourceValues(forKeys: resourceKeys)
                    return HomeFile(url: url,
                                    modificationDate: values?.contentModificationDate,
                                    size: values?.fileSize)
                }
                .sorted { ($0.modificationDate ?? .distantPast) > ($1.modificationDate ?? .distantPast) }
            return Array(pdfFiles.prefix(maximumListedFiles))
        } catch {
            print(error)
            return []
        }
    }
}
