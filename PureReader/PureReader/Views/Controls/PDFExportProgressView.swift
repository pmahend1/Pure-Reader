//
//  PDFExportProgressView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI

struct PDFExportProgressView: View {
    let progress: PDFExportProgress
    let onCancel: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            ProgressView(value: Double(progress.exportedPageCount),
                         total: Double(progress.pageCount)) {
                Text("Exporting pages…")
            } currentValueLabel: {
                Text("\(progress.exportedPageCount) of \(progress.pageCount)")
                    .monospacedDigit()
            }
            Button("Cancel", role: .cancel, action: onCancel)
        }
        .padding(24)
        .frame(maxWidth: 320)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.opacity(0.2))
    }
}
