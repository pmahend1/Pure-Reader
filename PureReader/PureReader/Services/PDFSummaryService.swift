//
//  PDFSummaryService.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import FoundationModels
import PDFKit

@available(iOS 26.0, *)
final class PDFSummaryService {
    private static let instructions = """
        You summarize documents. Write short, factual bullet points about the main ideas. \
        Use only information from the provided text. Write in the same language as the text.
        """
    private static let partPrompt = "Summarize this part of a document in at most 5 short bullet points:"
    private static let documentPrompt = "Summarize this document in at most 8 short bullet points:"
    private static let combinePrompt = """
        These are summaries of consecutive parts of one document. \
        Combine them into one summary of at most 8 short bullet points:
        """
    // Caps a runaway answer; the prompts ask for far less, so a normal answer is never cut off.
    private static let responseTokenLimit = 800
    private static let promptTokenAllowance = 200
    // English and Spanish average 3–4 characters per token; the overflow retry covers denser scripts.
    private static let charactersPerToken = 3
    private static let minimumChunkCharacters = 500

    private let model = SystemLanguageModel(guardrails: .permissiveContentTransformations)
    private let queue = DispatchQueue(label: "com.PrateekMahendrakar.PureReader.summary",
                                      qos: .userInitiated)

    static var availability: PDFSummaryAvailability {
        switch SystemLanguageModel.default.availability {
        case .available:
            return .ready
        case .unavailable(.appleIntelligenceNotEnabled):
            return .appleIntelligenceOff
        case .unavailable(.modelNotReady):
            return .modelDownloading
        case .unavailable:
            return .unsupported
        }
    }

    // Summarizes the first `pageCount` pages. Errors are PDFSummaryError, or CancellationError.
    func summary(of document: PDFDocument, pageCount: Int) -> AsyncThrowingStream<PDFSummaryUpdate, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    try await self.summarize(document, pageCount: pageCount, continuation: continuation)
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: Self.summaryError(for: error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /*
     * The model only sees a few pages at a time, so long documents are summarized in rounds:
     * each chunk of pages gets a short summary, then those summaries are packed into chunks and
     * combined, until one chunk is left. Only that last answer is streamed to the reader.
     */
    private func summarize(_ document: PDFDocument,
                           pageCount: Int,
                           continuation: AsyncThrowingStream<PDFSummaryUpdate, Error>.Continuation) async throws {
        continuation.yield(.progress(.readingPages))
        let pages = await pageTexts(of: document, pageCount: pageCount)
        var chunks = PDFTextChunker.chunks(from: pages, characterLimit: chunkCharacterLimit)
        guard chunks.isEmpty == false else { throw PDFSummaryError.noText }

        var isFirstRound = true
        while true {
            try Task.checkCancellation()
            let prompt = isFirstRound ? Self.partPrompt : Self.combinePrompt

            if chunks.count == 1, let chunk = chunks.first {
                let finalPrompt = isFirstRound ? Self.documentPrompt : Self.combinePrompt
                continuation.yield(.progress(isFirstRound ? .summarizingPages(chunk.pageRange) : .combining))
                do {
                    try await streamSummary(of: chunk, prompt: finalPrompt, continuation: continuation)
                    return
                } catch let error where Self.isContextOverflow(error) && chunk.text.count > Self.minimumChunkCharacters {
                    chunks = PDFTextChunker.split(chunk, characterLimit: chunk.text.count / 2 + 1)
                }
            }

            var summaries = [PDFTextChunk]()
            for chunk in chunks {
                continuation.yield(.progress(isFirstRound ? .summarizingPages(chunk.pageRange) : .combining))
                summaries += try await partSummaries(of: chunk, prompt: prompt)
            }

            let packed = PDFTextChunker.chunks(from: summaries, characterLimit: chunkCharacterLimit)
            // Each round has to shrink the work, or combining would never finish.
            guard packed.count < chunks.count || packed.count == 1 else { throw PDFSummaryError.failed }
            chunks = packed
            isFirstRound = false
        }
    }

    private var chunkCharacterLimit: Int {
        let tokenBudget = model.contextSize - Self.promptTokenAllowance - Self.responseTokenLimit
        return max(tokenBudget * Self.charactersPerToken, Self.minimumChunkCharacters)
    }

    // Halves the chunk and tries again when the model says it's too long; the character estimate can't be exact.
    private func partSummaries(of chunk: PDFTextChunk, prompt: String) async throws -> [PDFTextChunk] {
        do {
            let session = LanguageModelSession(model: model, instructions: Self.instructions)
            let response = try await session.respond(to: Self.request(prompt, chunk), options: Self.options)
            return [PDFTextChunk(text: response.content, pageRange: chunk.pageRange)]
        } catch let error where Self.isContextOverflow(error) && chunk.text.count > Self.minimumChunkCharacters {
            var summaries = [PDFTextChunk]()
            for half in PDFTextChunker.split(chunk, characterLimit: chunk.text.count / 2 + 1) {
                summaries += try await partSummaries(of: half, prompt: prompt)
            }
            return summaries
        }
    }

    private func streamSummary(of chunk: PDFTextChunk,
                               prompt: String,
                               continuation: AsyncThrowingStream<PDFSummaryUpdate, Error>.Continuation) async throws {
        let session = LanguageModelSession(model: model, instructions: Self.instructions)
        for try await snapshot in session.streamResponse(to: Self.request(prompt, chunk), options: Self.options) {
            continuation.yield(.partialSummary(snapshot.content))
        }
    }

    // PDFDocument isn't safe to read from several threads at once, so pages are read on one serial queue.
    private func pageTexts(of document: PDFDocument, pageCount: Int) async -> [PDFTextChunk] {
        // PDFKit predates Sendable. Like search and export, this only reads the document on the service's queue.
        nonisolated(unsafe) let document = document
        return await withCheckedContinuation { continuation in
            queue.async {
                let pages = (0..<min(pageCount, document.pageCount)).compactMap { pageIndex -> PDFTextChunk? in
                    guard let text = document.page(at: pageIndex)?.string else { return nil }
                    let pageNumber = pageIndex + 1
                    return PDFTextChunk(text: text, pageRange: pageNumber...pageNumber)
                }
                continuation.resume(returning: pages)
            }
        }
    }

    private static var options: GenerationOptions {
        GenerationOptions(maximumResponseTokens: responseTokenLimit)
    }

    private static func request(_ prompt: String, _ chunk: PDFTextChunk) -> String {
        "\(prompt)\n\n\(chunk.text)"
    }

    // iOS 27 replaced GenerationError with LanguageModelError, so both have to be checked.
    private static func isContextOverflow(_ error: Error) -> Bool {
        if #available(iOS 27.0, *), let error = error as? LanguageModelError, case .contextSizeExceeded = error {
            return true
        }
        if let error = error as? LanguageModelSession.GenerationError, case .exceededContextWindowSize = error {
            return true
        }
        return false
    }

    private static func summaryError(for error: Error) -> Error {
        if error is CancellationError || error is PDFSummaryError {
            return error
        }
        if #available(iOS 27.0, *), let error = error as? LanguageModelError {
            switch error {
            case .guardrailViolation, .refusal:
                return PDFSummaryError.refused
            case .unsupportedLanguageOrLocale:
                return PDFSummaryError.unsupportedLanguage
            default:
                return PDFSummaryError.failed
            }
        }
        if let error = error as? LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation, .refusal:
                return PDFSummaryError.refused
            case .unsupportedLanguageOrLocale:
                return PDFSummaryError.unsupportedLanguage
            default:
                return PDFSummaryError.failed
            }
        }
        return PDFSummaryError.failed
    }
}
