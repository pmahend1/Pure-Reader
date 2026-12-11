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
    @Published private(set) var isSearchVisible = false
    @Published var searchText = "" {
        didSet { scheduleSearch() }
    }

    @Published private(set) var matches = [PDFSearchMatch]()
    @Published private(set) var currentMatchIndex: Int?
    @Published private(set) var isSearching = false

    private let searchService = PDFSearchService()
    private var searchTask: Task<Void, Never>?
    private var securityScopedURL: URL?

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
        let total = matches.count >= PDFSearchService.maximumMatches ? "\(matches.count)+" : "\(matches.count)"
        return String(localized: "\(currentMatchIndex + 1) of \(total)")
    }

    var showsNoResults: Bool {
        isSearching == false && matches.isEmpty && trimmedSearchText.isEmpty == false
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
        guard document == nil, let pdfFile else { return }
        // Files from other apps and the file importer stay outside the sandbox; PDFKit reads pages lazily, so keep access open.
        if pdfFile.url.startAccessingSecurityScopedResource() {
            securityScopedURL = pdfFile.url
        }
        document = PDFDocument(url: pdfFile.url)
    }

    func toggleSearch() {
        isSearchVisible.toggle()
        if isSearchVisible == false {
            searchText = "" // didSet cancels the running search and clears results
        }
    }

    func cancelSearch() {
        searchTask?.cancel()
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
}
