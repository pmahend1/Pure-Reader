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
                               focusedSelection: viewModel.focusedSelection)
            }
            .navigationTitle(pdfFile.fileName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { viewModel.toggleSearch() } label: {
                        Image(systemName: viewModel.isSearchVisible ? "xmark.circle" : "magnifyingglass")
                    }
                    .accessibilityLabel(viewModel.isSearchVisible ? "Close search" : "Search")
                }
            }
            .onAppear { viewModel.loadDocumentIfNeeded() }
            .onDisappear { viewModel.cancelSearch() }
        } else {
            Text("Invalid URL")
        }
    }
}

#Preview {
    PDFDisplayView(pdfFile: PDFFile(url: URL(filePath: "somepath")))
}
