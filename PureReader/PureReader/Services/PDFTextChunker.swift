//
//  PDFTextChunker.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/12/26.
//

import Foundation

enum PDFTextChunker {
    private static let separator = "\n\n"

    // Joins consecutive pieces into as few chunks as fit the limit, splitting any piece that's too long on its own.
    static func chunks(from pieces: [PDFTextChunk], characterLimit: Int) -> [PDFTextChunk] {
        var chunks = [PDFTextChunk]()
        var current: PDFTextChunk?

        for piece in pieces.flatMap({ split($0, characterLimit: characterLimit) }) {
            if let existing = current,
               existing.text.count + separator.count + piece.text.count <= characterLimit {
                current = PDFTextChunk(text: existing.text + separator + piece.text,
                                       pageRange: existing.pageRange.lowerBound...piece.pageRange.upperBound)
            } else {
                if let existing = current {
                    chunks.append(existing)
                }
                current = piece
            }
        }

        if let current {
            chunks.append(current)
        }
        return chunks
    }

    // Trims the piece and cuts it into parts of at most `characterLimit` characters. A blank piece gives no parts.
    static func split(_ piece: PDFTextChunk, characterLimit: Int) -> [PDFTextChunk] {
        let text = piece.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.isEmpty == false else { return [] }
        guard characterLimit > 0 else { return [PDFTextChunk(text: text, pageRange: piece.pageRange)] }

        var parts = [PDFTextChunk]()
        var remaining = Substring(text)
        while remaining.count > characterLimit {
            let head = remaining.prefix(characterLimit)
            let breakIndex = wordBreak(in: head, minimumLength: characterLimit / 2) ?? head.endIndex
            let part = remaining[..<breakIndex].trimmingCharacters(in: .whitespacesAndNewlines)
            parts.append(PDFTextChunk(text: part, pageRange: piece.pageRange))
            remaining = remaining[breakIndex...].drop(while: \.isWhitespace)
        }
        if remaining.isEmpty == false {
            parts.append(PDFTextChunk(text: String(remaining), pageRange: piece.pageRange))
        }
        return parts
    }

    // The last whitespace in `head`, so words stay whole, unless it would leave a part shorter than `minimumLength`.
    private static func wordBreak(in head: Substring, minimumLength: Int) -> Substring.Index? {
        guard let index = head.lastIndex(where: \.isWhitespace),
              head.distance(from: head.startIndex, to: index) >= minimumLength else { return nil }
        return index
    }
}
