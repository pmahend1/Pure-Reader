//
//  PDFPasswordView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI

struct PDFPasswordView: View {
    @ObservedObject var viewModel: PDFViewModel
    @State private var password = ""
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            VStack(spacing: 4) {
                Text("This PDF is password protected")
                    .font(.headline)
                Text("Enter the password to open it.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            // No textContentType, so iOS doesn't offer to save the PDF's password to the keychain.
            SecureField("Password", text: $password)
                .focused($isFieldFocused)
                .submitLabel(.go)
                .onSubmit(unlock)
                .padding(10)
                .background(Color(uiColor: .secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 10))

            if viewModel.isPasswordRejected {
                Text("Incorrect password. Try again.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            Button("Unlock", action: unlock)
                .buttonStyle(.borderedProminent)
                .disabled(password.isEmpty)
        }
        .padding(32)
        .frame(maxWidth: 400)
        .onAppear { isFieldFocused = true }
    }

    private func unlock() {
        guard password.isEmpty == false else { return }
        viewModel.unlock(with: password)
        password = ""
    }
}
