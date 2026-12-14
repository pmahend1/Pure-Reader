//
//  PDFSummaryView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import SwiftUI

struct PDFSummaryView: View {
    @ObservedObject var viewModel: PDFSummaryViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .navigationTitle("Summary")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                    if case .finished = viewModel.state {
                        ToolbarItem(placement: .topBarLeading) {
                            Button(viewModel.isCopied ? "Copied" : "Copy") { viewModel.copySummary() }
                        }
                    }
                }
        }
        .presentationDetents([.medium, .large])
        .onDisappear { viewModel.cancel() }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle:
            EmptyView()
        case .summarizing:
            progress
        case .writing(let summary):
            summaryText(summary, isFinished: false)
        case .finished(let summary):
            summaryText(summary, isFinished: true)
        case .unavailable(let availability):
            unavailable(availability)
        case .failed(let error):
            failure(error)
        }
    }

    private var progress: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text(viewModel.progressMessage)
                .foregroundStyle(.secondary)
            if let pageLimitNote = viewModel.pageLimitNote {
                Text(pageLimitNote)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding()
    }

    private func summaryText(_ summary: String, isFinished: Bool) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(Self.formatted(summary))
                    .textSelection(.enabled)
                if isFinished {
                    VStack(alignment: .leading, spacing: 4) {
                        Label("Generated on device by Apple Intelligence. Check important details.",
                              systemImage: "lock.shield")
                        if let pageLimitNote = viewModel.pageLimitNote {
                            Text(pageLimitNote)
                        }
                    }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private func unavailable(_ availability: PDFSummaryAvailability) -> some View {
        switch availability {
        case .appleIntelligenceOff:
            ContentUnavailableView("Apple Intelligence Is Off",
                                   systemImage: "sparkles",
                                   description: Text("Turn on Apple Intelligence in Settings to summarize PDFs."))
        case .modelDownloading:
            ContentUnavailableView {
                Label("Apple Intelligence Isn't Ready", systemImage: "sparkles")
            } description: {
                Text("Apple Intelligence is still downloading. Try again in a few minutes.")
            } actions: {
                retryButton
            }
        case .ready, .unsupported:
            ContentUnavailableView("Summaries Aren't Available",
                                   systemImage: "sparkles",
                                   description: Text("This device can't run Apple Intelligence."))
        }
    }

    @ViewBuilder
    private func failure(_ error: PDFSummaryError) -> some View {
        switch error {
        case .noText:
            ContentUnavailableView("No Text to Summarize",
                                   systemImage: "doc.text.magnifyingglass",
                                   description: Text("This PDF has no selectable text. Scanned pages can't be summarized yet."))
        case .unsupportedLanguage:
            ContentUnavailableView("Language Not Supported",
                                   systemImage: "globe",
                                   description: Text("Apple Intelligence can't summarize text in this PDF's language."))
        case .refused:
            ContentUnavailableView {
                Label("Couldn't Summarize This PDF", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Apple Intelligence wouldn't summarize some of this content.")
            } actions: {
                retryButton
            }
        case .failed:
            ContentUnavailableView {
                Label("Couldn't Summarize This PDF", systemImage: "exclamationmark.triangle")
            } description: {
                Text("Something went wrong. Try again.")
            } actions: {
                retryButton
            }
        }
    }

    private var retryButton: some View {
        Button("Try Again") { viewModel.retry() }
            .buttonStyle(.bordered)
    }

    // The model writes Markdown. Inline styles render; line breaks and "-" bullets stay as written.
    private static func formatted(_ summary: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: summary, options: options)) ?? AttributedString(summary)
    }
}
