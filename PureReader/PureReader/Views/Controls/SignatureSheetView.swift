//
//  SignatureSheetView.swift
//  PureReader
//

import PencilKit
import SwiftUI

struct SignatureSheetView: View {
    private static let padMaximumHeight: CGFloat = 260

    let onDone: (PKDrawing) -> Void

    @State private var drawing = PKDrawing()
    @Environment(\.dismiss) private var dismiss

    private var isEmpty: Bool {
        drawing.strokes.isEmpty
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                pad
                Text("This is a picture of your signature, not a certificate-based digital signature. It's kept only on this device.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding()
            .frame(maxHeight: .infinity, alignment: .top)
            .navigationTitle("Your Signature")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { onDone(drawing) }
                        .disabled(isEmpty)
                }
            }
        }
        .presentationDetents([.medium])
        // A stroke that runs down the pad would otherwise drag the sheet closed.
        .interactiveDismissDisabled()
    }

    private var pad: some View {
        SignaturePadView(drawing: $drawing)
            .accessibilityLabel("Signature pad")
            .background(alignment: .bottom) {
                Rectangle()
                    .fill(.gray.opacity(0.5))
                    .frame(height: 1)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 48)
            }
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            .overlay {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(.gray.opacity(0.4))
            }
            .overlay(alignment: .topTrailing) {
                Button("Clear") { drawing = PKDrawing() }
                    .padding(12)
                    .disabled(isEmpty)
            }
            .frame(maxHeight: Self.padMaximumHeight)
    }
}

#Preview {
    SignatureSheetView { _ in }
}
