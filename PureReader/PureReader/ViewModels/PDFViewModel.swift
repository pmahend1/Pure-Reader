//
//  PDFViewModel.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import Foundation
import PDFKit

final class PDFViewModel: BaseViewModel {
    private static let debounceNanoseconds: UInt64 = 300_000_000

    @Published var pdfFile: PDFFile?
    @Published private(set) var document: PDFDocument?
    @Published private(set) var isLocked = false
    @Published private(set) var isPasswordRejected = false
    @Published var isOpenFailed = false
    @Published var currentPageIndex = 0
    @Published private(set) var isSearchVisible = false
    @Published var searchText = "" {
        didSet { scheduleSearch() }
    }

    @Published private(set) var matches = [PDFSearchMatch]()
    @Published private(set) var currentMatchIndex: Int?
    @Published private(set) var isSearching = false

    @Published private(set) var exportProgress: PDFExportProgress?
    @Published private(set) var exportedFileURLs = [URL]()
    @Published var isShareSheetPresented = false
    @Published var isExportFailed = false

    private let searchService = PDFSearchService()
    private var searchTask: Task<Void, Never>?
    private let exportService = PDFPageExportService()
    private var exportTask: Task<Void, Never>?
    private var securityScopedURL: URL?
    private var hasTriedLoading = false

    var currentMatch: PDFSearchMatch? {
        currentMatchIndex.map { matches[$0] }
    }

    var highlightedSelections: [PDFSelection] {
        matches.map(\.selection)
    }

    var focusedSelection: PDFSelection? {
        currentMatch?.selection
    }

    var counterText: String {
        guard let currentMatchIndex else { return "" }
        let matchCount = matches.count.formatted()
        let total = matches.count >= searchService.maximumMatches ? "\(matchCount)+" : matchCount
        return String(localized: "\((currentMatchIndex + 1).formatted()) of \(total)")
    }

    var showsNoResults: Bool {
        isSearching == false && matches.isEmpty && trimmedSearchText.isEmpty == false
    }

    // These actions have nothing to work on until the PDF is open and unlocked.
    var showsDocumentActions: Bool {
        document != nil && isLocked == false
    }

    var canExport: Bool {
        showsDocumentActions && exportProgress == nil
    }

    // Some protected PDFs open without a password but don't allow annotations.
    var canAnnotate: Bool {
        showsDocumentActions && document?.allowsCommenting == true
    }

    var currentPageLabel: String {
        document?.page(at: currentPageIndex)?.label ?? String(currentPageIndex + 1)
    }

    private var trimmedSearchText: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    init(pdfFile: PDFFile?) {
        self.pdfFile = pdfFile
    }

    deinit {
        securityScopedURL?.stopAccessingSecurityScopedResource()
    }

    func loadDocumentIfNeeded() {
        guard hasTriedLoading == false, let pdfFile else { return }
        hasTriedLoading = true
        // Files from other apps and the file importer stay outside the sandbox; PDFKit reads pages lazily, so keep access open.
        if pdfFile.url.startAccessingSecurityScopedResource() {
            securityScopedURL = pdfFile.url
        }
        // A damaged file either fails to load or loads with no pages.
        guard let loadedDocument = PDFDocument(url: pdfFile.url), loadedDocument.pageCount > 0 else {
            isOpenFailed = true
            return
        }
        document = loadedDocument
        isLocked = loadedDocument.isLocked
    }

    // The password only lives in the PDFDocument while the PDF is open; it's never stored.
    func unlock(with password: String) {
        guard let document else { return }
        isPasswordRejected = document.unlock(withPassword: password) == false
        isLocked = document.isLocked
    }

    func toggleSearch() {
        if isSearchVisible {
            closeSearch()
        } else {
            isSearchVisible = true
        }
    }

    func closeSearch() {
        isSearchVisible = false
        searchText = "" // didSet cancels the running search and clears results
    }

    func cancelSearch() {
        searchTask?.cancel()
    }

    func exportCurrentPage() {
        export(pageIndices: [currentPageIndex])
    }

    func exportAllPages() {
        guard let document else { return }
        export(pageIndices: Array(0..<document.pageCount))
    }

    func cancelExport() {
        exportTask?.cancel()
    }

    func showNextMatch() {
        guard matches.isEmpty == false else { return }
        let next = (currentMatchIndex ?? -1) + 1
        currentMatchIndex = next >= matches.count ? 0 : next
    }

    func showPreviousMatch() {
        guard matches.isEmpty == false else { return }
        let previous = (currentMatchIndex ?? 0) - 1
        currentMatchIndex = previous < 0 ? matches.count - 1 : previous
    }

    func select(_ match: PDFSearchMatch) {
        currentMatchIndex = matches.firstIndex(of: match)
    }

    private func scheduleSearch() {
        searchTask?.cancel()
        matches = []
        currentMatchIndex = nil

        let term = trimmedSearchText
        guard term.isEmpty == false, let document else {
            isSearching = false
            return
        }

        isSearching = true
        searchTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: Self.debounceNanoseconds)
            guard Task.isCancelled == false, let self else { return }

            for await batch in self.searchService.matches(for: term, in: document) {
                guard Task.isCancelled == false else { return }
                self.matches.append(contentsOf: batch)
                if self.currentMatchIndex == nil {
                    self.currentMatchIndex = 0
                }
            }

            if Task.isCancelled == false {
                self.isSearching = false
            }
        }
    }

    private func export(pageIndices: [Int]) {
        guard canExport, pageIndices.isEmpty == false, let document, let pdfFile else { return }

        let baseName = pdfFile.url.deletingPathExtension().lastPathComponent
        exportProgress = PDFExportProgress(exportedPageCount: 0, pageCount: pageIndices.count)
        exportTask = Task { @MainActor [weak self] in
            guard let self else { return }
            var fileURLs = [URL]()
            do {
                for try await fileURL in self.exportService.jpegFiles(for: pageIndices, of: document, baseName: baseName) {
                    fileURLs.append(fileURL)
                    self.exportProgress?.exportedPageCount = fileURLs.count
                }
                if Task.isCancelled == false {
                    self.finishExport(with: fileURLs)
                }
            } catch {
                self.isExportFailed = Task.isCancelled == false
            }
            self.exportProgress = nil
            self.exportTask = nil
        }
    }

    private func finishExport(with fileURLs: [URL]) {
        guard fileURLs.isEmpty == false else {
            isExportFailed = true
            return
        }
        exportedFileURLs = fileURLs
        isShareSheetPresented = true
    }
}
