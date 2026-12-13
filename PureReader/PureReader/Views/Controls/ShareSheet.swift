//
//  ShareSheet.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI
import UIKit

// ShareLink needs its files before it's tapped; exported pages only exist after rendering, so present the share sheet directly.
struct ShareSheet: UIViewControllerRepresentable {
    let activityItems: [Any]
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context _: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
        // A cancelled activity (such as Save to Files) returns to the share sheet, so only close when it's done.
        controller.completionWithItemsHandler = { activityType, completed, _, _ in
            if completed || activityType == nil {
                dismiss()
            }
        }
        return controller
    }

    func updateUIViewController(_: UIActivityViewController, context _: Context) {}
}
