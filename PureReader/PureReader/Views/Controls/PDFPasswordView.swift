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
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    // A landscape iPhone leaves about 100 points between the navigation bar and the keyboard.
    private var isHeightCompact: Bool {
        verticalSizeClass == .compact
    }

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                form
                    .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear { isFieldFocused = true }
    }

    private var form: some View {
        VStack(spacing: isHeightCompact ? 8 : 16) {
            if isHeightCompact == false {
                Image(systemName: "lock.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }

            VStack(spacing: 4) {
                Text("This PDF is password protected")
                    .font(.headline)
                if isHeightCompact == false {
                    Text("Enter the password to open it.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)

            if isHeightCompact {
                HStack(spacing: 12) {
                    passwordField
                    unlockButton
                }
            } else {
                passwordField
            }

            if viewModel.isPasswordRejected {
                Text("Incorrect password. Try again.")
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            if isHeightCompact == false {
                unlockButton
            }
        }
        .padding(.horizontal, 32)
        .padding(.vertical, isHeightCompact ? 8 : 32)
        .frame(maxWidth: 400)
    }

    // No textContentType, so iOS doesn't offer to save the PDF's password to the keychain.
    private var passwordField: some View {
        SecureField("Password", text: $password)
            .focused($isFieldFocused)
            .submitLabel(.go)
            .onSubmit(unlock)
            .padding(10)
            .background(Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 10))
    }

    private var unlockButton: some View {
        Button("Unlock", action: unlock)
            .buttonStyle(.borderedProminent)
            .disabled(password.isEmpty)
    }

    private func unlock() {
        guard password.isEmpty == false else { return }
        viewModel.unlock(with: password)
        password = ""
    }
}
