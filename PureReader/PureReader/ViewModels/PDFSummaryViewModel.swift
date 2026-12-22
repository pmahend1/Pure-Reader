//
//  PDFSummaryViewModel.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation
import PDFKit
import UIKit

final class PDFSummaryViewModel: BaseViewModel {
    // Each chunk of pages is a separate model request, so long documents are capped to keep the wait reasonable.
    static let maximumPageCount = 50

    @Published var isSheetPresented = false
    @Published private(set) var state = PDFSummaryState.idle
    @Published private(set) var isCopied = false

    // Hidden where the device can never summarize; shown where the sheet can explain what to fix.
    let isOffered = PDFSummaryViewModel.currentAvailability != .unsupported

    private var document: PDFDocument?
    // Kept while the PDF is open, so scanned pages are only read once.
    private var pageTextService: PDFPageTextService?
    private var summaryTask: Task<Void, Never>?

    var progressMessage: String {
        guard case .summarizing(let progress) = state else { return "" }
        switch progress {
        case .readingPages:
            return String(localized: "Reading the PDF…")
        case .readingScannedPages(let current, let total):
            return String(localized: "Reading scanned pages \(current) of \(total)…")
        case .summarizingPages(let pageRange) where pageRange.count == 1:
            return String(localized: "Summarizing page \(pageRange.lowerBound)…")
        case .summarizingPages(let pageRange):
            return String(localized: "Summarizing pages \(pageRange.lowerBound)–\(pageRange.upperBound)…")
        case .combining:
            return String(localized: "Combining the summaries…")
        }
    }

    var pageLimitNote: String? {
        guard let pageCount = document?.pageCount, pageCount > Self.maximumPageCount else { return nil }
        return String(localized: "Covers the first \(Self.maximumPageCount) of \(pageCount) pages.")
    }

    private static var currentAvailability: PDFSummaryAvailability {
        if #available(iOS 26.0, *) {
            return PDFSummaryService.availability
        }
        return .unsupported
    }

    func showSummary(of document: PDFDocument) {
        if self.document !== document {
            self.document = document
            pageTextService = PDFPageTextService(document: document)
        }
        isSheetPresented = true
        if case .finished = state {
            return
        }
        summarize()
    }

    func retry() {
        summarize()
    }

    // A finished summary is kept for when the sheet opens again; an unfinished one starts over.
    func cancel() {
        summaryTask?.cancel()
        summaryTask = nil
        if case .finished = state {
            return
        }
        state = .idle
    }

    func copySummary() {
        guard case .finished(let summary) = state else { return }
        UIPasteboard.general.string = summary
        isCopied = true
    }

    private func summarize() {
        summaryTask?.cancel()
        isCopied = false

        let availability = Self.currentAvailability
        guard #available(iOS 26.0, *), availability == .ready, let pageTextService else {
            state = .unavailable(availability)
            return
        }

        state = .summarizing(.readingPages)
        let service = PDFSummaryService()
        summaryTask = Task { @MainActor [weak self] in
            var summary = ""
            do {
                for try await update in service.summary(from: pageTextService, pageCount: Self.maximumPageCount) {
                    guard let self, Task.isCancelled == false else { return }
                    switch update {
                    case .progress(let progress):
                        self.state = .summarizing(progress)
                    case .partialSummary(let partialSummary):
                        summary = partialSummary
                        self.state = .writing(partialSummary)
                    }
                }
                guard let self, Task.isCancelled == false else { return }
                let trimmedSummary = summary.trimmingCharacters(in: .whitespacesAndNewlines)
                self.state = trimmedSummary.isEmpty ? .failed(.failed) : .finished(trimmedSummary)
            } catch {
                guard let self, Task.isCancelled == false else { return }
                self.state = self.failureState(for: error)
            }
        }
    }

    // Apple Intelligence may have been turned off or started a model update mid-summary; say so rather than "failed".
    private func failureState(for error: Error) -> PDFSummaryState {
        let availability = Self.currentAvailability
        guard availability == .ready else { return .unavailable(availability) }
        return .failed(error as? PDFSummaryError ?? .failed)
    }
}
