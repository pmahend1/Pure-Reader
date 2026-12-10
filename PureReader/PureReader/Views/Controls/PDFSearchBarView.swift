//
//  PDFSearchBarView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import SwiftUI

struct PDFSearchBarView: View {
    @ObservedObject var viewModel: PDFViewModel
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        HStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search", text: $viewModel.searchText)
                    .focused($isFieldFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .onSubmit { viewModel.showNextMatch() }
                if viewModel.isSearching {
                    ProgressView()
                }
            }
            .padding(8)
            .background(Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 10))

            Text(viewModel.counterText)
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)

            Button { viewModel.showPreviousMatch() } label: {
                Image(systemName: "chevron.up")
            }
            .accessibilityLabel("Previous match")
            .disabled(viewModel.matches.isEmpty)

            Button { viewModel.showNextMatch() } label: {
                Image(systemName: "chevron.down")
            }
            .accessibilityLabel("Next match")
            .disabled(viewModel.matches.isEmpty)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .onAppear { isFieldFocused = true }
    }
}
