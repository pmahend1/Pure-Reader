//
//  PDFSearchResultsView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import SwiftUI

struct PDFSearchResultsView: View {
    @ObservedObject var viewModel: PDFViewModel

    var body: some View {
        ScrollViewReader { proxy in
            List(viewModel.matches) { match in
                Button { viewModel.select(match) } label: {
                    PDFSearchResultRowView(match: match)
                }
                .id(match.id)
                .listRowBackground(match == viewModel.currentMatch ? Color.accentColor.opacity(0.15) : nil)
            }
            .listStyle(.plain)
            .overlay {
                if viewModel.showsNoResults {
                    Text("No results")
                        .foregroundStyle(.secondary)
                }
            }
            .onChange(of: viewModel.currentMatchIndex) { _ in
                guard let id = viewModel.currentMatch?.id else { return }
                withAnimation { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }
}
