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
            .navigationTitle(pdfFile.fileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    exportMenu
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { viewModel.toggleSearch() } label: {
                        Image(systemName: viewModel.isSearchVisible ? "xmark.circle" : "magnifyingglass")
                    }
                    .accessibilityLabel(viewModel.isSearchVisible ? "Close search" : "Search")
                    .disabled(viewModel.isLocked)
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
            .alert("Couldn't export the pages", isPresented: $viewModel.isExportFailed) {}
            .onAppear { viewModel.loadDocumentIfNeeded() }
            .onDisappear {
                viewModel.cancelSearch()
                viewModel.cancelExport()
            }
        } else {
            Text("Invalid URL")
        }
    }

    private var exportMenu: some View {
        Menu {
            Section("Export as JPEG") {
                Button("Page \(viewModel.currentPageLabel)") { viewModel.exportCurrentPage() }
                Button("All Pages") { viewModel.exportAllPages() }
            }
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
