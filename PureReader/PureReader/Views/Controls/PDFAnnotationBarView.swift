//
//  PDFAnnotationBarView.swift
//  PureReader
//

import SwiftUI

struct PDFAnnotationBarView: View {
    @ObservedObject var viewModel: PDFAnnotationViewModel

    var body: some View {
        VStack(spacing: 8) {
            Text(viewModel.hint)
                .font(.footnote)
                .fontWeight(viewModel.hasMissedText ? .semibold : .regular)
                .foregroundStyle(viewModel.hasMissedText ? .primary : .secondary)
                .multilineTextAlignment(.center)
            HStack(spacing: 0) {
                toolButton("Highlight", systemImage: "highlighter", tool: .highlight)
                toolButton("Underline", systemImage: "underline", tool: .underline)
                toolButton("Draw", systemImage: "scribble", tool: .draw)
                toolButton("Sign", systemImage: "signature", tool: .sign)
                if viewModel.tool == .sign {
                    signatureMenu
                } else {
                    colorMenu
                }
                barButton("Undo", systemImage: "arrow.uturn.backward") { viewModel.undo() }
                    .disabled(viewModel.canUndo == false)
                barButton("Redo", systemImage: "arrow.uturn.forward") { viewModel.redo() }
                    .disabled(viewModel.canRedo == false)
            }
            .frame(maxWidth: 480)
            // Seven names don't fit across an iPhone at the accessibility text sizes.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        }
        .padding(.vertical, 8)
        .padding(.horizontal)
        .frame(maxWidth: .infinity)
        .background(.bar)
    }

    private func toolButton(_ title: LocalizedStringKey, systemImage: String, tool: PDFAnnotationTool) -> some View {
        barButton(title, systemImage: systemImage) { viewModel.toggleTool(tool) }
            .background {
                if viewModel.tool == tool {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.accentColor.opacity(0.2))
                }
            }
            .accessibilityAddTraits(viewModel.tool == tool ? .isSelected : [])
    }

    private var colorMenu: some View {
        Menu {
            Picker("Color", selection: $viewModel.selectedColor) {
                ForEach(PDFAnnotationColor.allCases) { color in
                    Text(color.displayName)
                }
            }
        } label: {
            barLabel("Color") {
                Circle()
                    .fill(Color(uiColor: viewModel.selectedColor.uiColor))
                    .strokeBorder(.secondary, lineWidth: 1)
                    .frame(width: 22, height: 22)
            }
        }
        .disabled(viewModel.tool == nil)
        .accessibilityLabel("Color")
        .accessibilityValue(viewModel.selectedColor.displayName)
    }

    private var signatureMenu: some View {
        Menu {
            Button("New Signature…", systemImage: "square.and.pencil") { viewModel.replaceSignature() }
            Button("Delete Signature", systemImage: "trash", role: .destructive) { viewModel.deleteSignature() }
        } label: {
            barLabel("Options") { Image(systemName: "ellipsis.circle") }
        }
        .accessibilityLabel("Signature options")
    }

    private func barButton(_ title: LocalizedStringKey,
                           systemImage: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            barLabel(title) { Image(systemName: systemImage) }
        }
        .accessibilityLabel(title)
    }

    private func barLabel(_ title: LocalizedStringKey, @ViewBuilder icon: () -> some View) -> some View {
        VStack(spacing: 2) {
            icon()
                .font(.title3)
                .frame(height: 28)
            Text(title)
                .font(.caption2)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 2)
        .frame(maxWidth: .infinity, minHeight: 50)
        .contentShape(.rect)
    }
}
