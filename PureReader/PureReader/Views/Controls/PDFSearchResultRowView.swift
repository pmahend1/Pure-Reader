//
//  PDFSearchResultRowView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import SwiftUI

struct PDFSearchResultRowView: View {
    let match: PDFSearchMatch

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Page \(match.pageLabel)")
                .font(.caption)
                .foregroundStyle(.secondary)
            (Text(match.snippetPrefix) + Text(match.matchedText).bold() + Text(match.snippetSuffix))
                .font(.subheadline)
                .lineLimit(2)
        }
    }
}
