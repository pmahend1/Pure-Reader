//
//  ContentView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel = HomeViewModel()
    @AppStorage("homeLayout") private var layout = HomeLayout.grid
    @Environment(\.displayScale) private var displayScale
    @Binding var incomingURL: URL?
    let columns = [
        GridItem(.flexible(minimum: 100, maximum: 300)),
        GridItem(.flexible(minimum: 100, maximum: 300)),
    ]
    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            ScrollView {
                VStack(alignment: .center, spacing: 20) {
                    Button {
                        viewModel.isFileImportOpen.toggle()
                    } label: {
                        Text(LocalizedStringKey("Open a PDF file"))
                    }
                    .padding(.all, 10)
                    .background(Color.accentColor, in: .rect(cornerSize: .init(width: 10.0, height: 10.0)))
                    .foregroundStyle(.white)
                    .padding(.top, 50)

                    if viewModel.files.isEmpty == false {
                        Text("Files in Documents")
                            .font(.title3)
                    }

                    switch layout {
                    case .grid:
                        fileGrid
                    case .list:
                        fileList
                    }
                }
            }
            .navigationTitle("PDF Reader")
            .navigationBarTitleDisplayMode(.automatic)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    layoutButton
                }
            }
            .navigationDestination(for: PDFFile.self) { pdfFile in
                // PDFDisplayView keeps its first file in a StateObject, so a different file needs a new view.
                PDFDisplayView(pdfFile: pdfFile)
                    .id(pdfFile)
            }
            .fileImporter(isPresented: $viewModel.isFileImportOpen,
                          allowedContentTypes: [.pdf],
                          allowsMultipleSelection: false) { result in
                do {
                    if let fileURL = try result.get().first {
                        viewModel.open(fileURL)
                    }
                } catch {
                    print("error reading file \(error.localizedDescription)")
                }
            }
            .onAppear {
                viewModel.loadFiles()
                openIncomingURL()
            }
            .onChange(of: incomingURL) {
                openIncomingURL()
            }
        }
    }

    private var fileGrid: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(viewModel.files) { file in
                NavigationLink(value: PDFFile(url: file.url)) {
                    HomeFileGridCell(file: file)
                }
                .task(id: file.modificationDate) {
                    await viewModel.loadThumbnailIfNeeded(for: file, scale: displayScale)
                }
            }
        }
        .padding(.horizontal)
    }

    private var fileList: some View {
        LazyVStack(spacing: 0) {
            ForEach(viewModel.files) { file in
                NavigationLink(value: PDFFile(url: file.url)) {
                    HomeFileRow(file: file)
                }
                .task(id: file.modificationDate) {
                    await viewModel.loadThumbnailIfNeeded(for: file, scale: displayScale)
                    await viewModel.loadPageCountIfNeeded(for: file)
                }
                Divider()
                    .padding(.leading, HomeFileRow.thumbnailSize.width + HomeFileRow.spacing)
            }
        }
        .padding(.horizontal)
    }

    private var layoutButton: some View {
        Button {
            layout = layout == .grid ? .list : .grid
        } label: {
            Image(systemName: layout == .grid ? "list.bullet" : "square.grid.2x2")
        }
        .accessibilityLabel(layout == .grid ? Text("Show as list") : Text("Show as grid"))
    }

    private func openIncomingURL() {
        guard let incomingURL else { return }
        viewModel.open(incomingURL)
        self.incomingURL = nil
    }
}

#Preview {
    HomeView(incomingURL: .constant(nil))
}
