//
//  PDFView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import SwiftUI

struct PDFDisplayView: View {
    private static let resultsPanelMaxHeight: CGFloat = 280

    @StateObject private var viewModel: PDFViewModel
    @StateObject private var summaryViewModel = PDFSummaryViewModel()
    @Environment(\.dismiss) private var dismiss

    init(pdfFile: PDFFile?) {
        _viewModel = StateObject(wrappedValue: .init(pdfFile: pdfFile))
    }

    var body: some View {
        if let pdfFile = viewModel.pdfFile {
            VStack(spacing: 0) {
                if viewModel.isLocked {
                    PDFPasswordView(viewModel: viewModel)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    if viewModel.isSearchVisible {
                        PDFSearchBarView(viewModel: viewModel)
                        if viewModel.searchText.isEmpty == false {
                            PDFSearchResultsView(viewModel: viewModel)
                                .frame(maxHeight: Self.resultsPanelMaxHeight)
                        }
                        Divider()
                    }
                    PDFControlView(pdfDocument: viewModel.document,
                                   highlightedSelections: viewModel.highlightedSelections,
                                   focusedSelection: viewModel.focusedSelection,
                                   currentPageIndex: $viewModel.currentPageIndex)
                }
            }
            .navigationTitle(pdfFile.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if viewModel.showsDocumentActions {
                    if summaryViewModel.isOffered {
                        ToolbarItem(placement: .topBarTrailing) {
                            summarizeButton
                        }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        exportMenu
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        Button { viewModel.toggleSearch() } label: {
                            Image(systemName: viewModel.isSearchVisible ? "xmark.circle" : "magnifyingglass")
                        }
                        .accessibilityLabel(viewModel.isSearchVisible ? "Close search" : "Search")
                    }
                }
            }
            .overlay {
                // A single page renders too quickly for a progress card to be more than a flash.
                if let progress = viewModel.exportProgress, progress.pageCount > 1 {
                    PDFExportProgressView(progress: progress) { viewModel.cancelExport() }
                }
            }
            .sheet(isPresented: $viewModel.isShareSheetPresented) {
                ShareSheet(activityItems: viewModel.exportedFileURLs)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $summaryViewModel.isSheetPresented) {
                PDFSummaryView(viewModel: summaryViewModel)
            }
            .alert("Couldn't export the pages", isPresented: $viewModel.isExportFailed) {}
            // There's nothing to show behind a PDF that can't be opened, so OK goes back.
            .alert("Can't open this PDF", isPresented: $viewModel.isOpenFailed) {
                Button("OK", role: .cancel) { dismiss() }
            } message: {
                Text("The file may be damaged, or it isn't a PDF.")
            }
            .onAppear { viewModel.loadDocumentIfNeeded() }
            .onDisappear {
                viewModel.cancelSearch()
                viewModel.cancelExport()
                summaryViewModel.cancel()
            }
        } else {
            Text("Invalid URL")
        }
    }

    private var summarizeButton: some View {
        Button {
            if let document = viewModel.document {
                summaryViewModel.showSummary(of: document)
            }
        } label: {
            Image(systemName: "sparkles")
        }
        .accessibilityLabel("Summarize")
    }

    private var exportMenu: some View {
        Menu {
            Button("Export Page \(viewModel.currentPageLabel) as JPG") { viewModel.exportCurrentPage() }
            Button("Export All Pages as JPG") { viewModel.exportAllPages() }
        } label: {
            Image(systemName: "square.and.arrow.up")
        }
        .accessibilityLabel("Export")
        .disabled(viewModel.canExport == false)
    }
}

#Preview {
    PDFDisplayView(pdfFile: PDFFile(url: URL(filePath: "somepath")))
}
