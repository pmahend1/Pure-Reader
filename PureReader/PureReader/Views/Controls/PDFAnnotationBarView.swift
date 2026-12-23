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
                .foregroundStyle(.secondary)
            HStack(spacing: 0) {
                toolButton("Highlight", systemImage: "highlighter", tool: .highlight)
                toolButton("Underline", systemImage: "underline", tool: .underline)
                toolButton("Draw", systemImage: "scribble", tool: .draw)
                colorMenu
                barButton("Undo", systemImage: "arrow.uturn.backward") { viewModel.undo() }
                    .disabled(viewModel.canUndo == false)
                barButton("Redo", systemImage: "arrow.uturn.forward") { viewModel.redo() }
                    .disabled(viewModel.canRedo == false)
            }
            .font(.title3)
            .frame(maxWidth: 480)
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
            Circle()
                .fill(Color(uiColor: viewModel.selectedColor.uiColor))
                .strokeBorder(.secondary, lineWidth: 1)
                .frame(width: 24, height: 24)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .disabled(viewModel.tool == nil)
        .accessibilityLabel("Color")
        .accessibilityValue(viewModel.selectedColor.displayName)
    }

    private func barButton(_ title: LocalizedStringKey,
                           systemImage: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(.rect)
        }
        .accessibilityLabel(title)
    }
}
