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
    @StateObject private var annotationViewModel = PDFAnnotationViewModel()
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
                                   annotationTool: annotationViewModel.tool,
                                   annotationColor: annotationViewModel.selectedColor.uiColor,
                                   onStroke: annotationViewModel.addDrawing,
                                   onTextDragEnded: annotationViewModel.finishTextDrag,
                                   selectedSignature: annotationViewModel.selectedSignature,
                                   onSignatureTap: annotationViewModel.tapToSign,
                                   onSignatureAdjusted: annotationViewModel.adjustSelectedSignature,
                                   selection: $annotationViewModel.selection,
                                   currentPageIndex: $viewModel.currentPageIndex)
                    if annotationViewModel.isAnnotating {
                        Divider()
                        PDFAnnotationBarView(viewModel: annotationViewModel)
                    }
                }
            }
            .navigationTitle(pdfFile.displayName)
            .navigationBarTitleDisplayMode(.inline)
            // Cancel takes the place of Back, so leaving can't silently lose unsaved annotations.
            .navigationBarBackButtonHidden(annotationViewModel.isAnnotating)
            .toolbar {
                if annotationViewModel.isAnnotating {
                    ToolbarItem(placement: .cancellationAction) {
                        cancelAnnotatingButton
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        saveCopyButton(for: pdfFile)
                    }
                } else if viewModel.showsDocumentActions {
                    if summaryViewModel.isOffered {
                        ToolbarItem(placement: .topBarTrailing) {
                            summarizeButton
                        }
                    }
                    if viewModel.canAnnotate {
                        ToolbarItem(placement: .topBarTrailing) {
                            annotateButton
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
            .overlay {
                if annotationViewModel.isSaving {
                    savingOverlay
                }
            }
            .sheet(isPresented: $viewModel.isShareSheetPresented) {
                ShareSheet(activityItems: viewModel.exportedFileURLs)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $summaryViewModel.isSheetPresented) {
                PDFSummaryView(viewModel: summaryViewModel)
            }
            .sheet(isPresented: $annotationViewModel.isSignatureSheetPresented) {
                SignatureSheetView(onDone: annotationViewModel.finishSignature)
            }
            .alert("Couldn't export the pages", isPresented: $viewModel.isExportFailed) {}
            .alert("Saved a copy", isPresented: $annotationViewModel.isSavedAlertPresented) {} message: {
                Text("“\(annotationViewModel.savedCopyName)” is on the Home screen. The original PDF wasn't changed.")
            }
            .alert("Couldn't save the copy", isPresented: $annotationViewModel.isSaveFailed) {} message: {
                Text("Your annotations are still here. Check that your device has free space, then try again.")
            }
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

    private var annotateButton: some View {
        Button {
            viewModel.closeSearch()
            annotationViewModel.startAnnotating()
        } label: {
            Image(systemName: "pencil.tip.crop.circle")
        }
        .accessibilityLabel("Annotate")
        .disabled(viewModel.canExport == false)
    }

    private var cancelAnnotatingButton: some View {
        Button("Cancel") { annotationViewModel.cancel() }
            .disabled(annotationViewModel.isSaving)
            .confirmationDialog("Discard your annotations?",
                                isPresented: $annotationViewModel.isDiscardConfirmationPresented,
                                titleVisibility: .visible) {
                Button("Discard", role: .destructive) { annotationViewModel.discardChanges() }
                Button("Keep Annotating", role: .cancel) {}
            }
    }

    private func saveCopyButton(for pdfFile: PDFFile) -> some View {
        Button("Save a Copy") {
            guard let document = viewModel.document else { return }
            Task {
                // The open document already matches the copy, so only its name changes, for the title and later saves.
                if let copy = await annotationViewModel.saveCopy(of: document, originalName: pdfFile.displayName) {
                    viewModel.pdfFile = copy
                }
            }
        }
        .disabled(annotationViewModel.canSave == false)
    }

    private var savingOverlay: some View {
        ProgressView("Saving…")
            .padding(24)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.2))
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
