//
//  SplashCoordinatorView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 7/24/24.
//

import SwiftUI

struct SplashCoordinatorView: View {
    @State private var isActive = false
    @State private var incomingURL: URL?

    var body: some View {
        Group {
            if isActive {
                HomeView(incomingURL: $incomingURL)
            } else {
                SplashScreen(isActive: $isActive)
            }
        }
        // Attached here rather than on HomeView, which doesn't exist yet when a PDF launches the app.
        .onOpenURL { url in
            incomingURL = url
        }
    }
}

#Preview {
    SplashCoordinatorView()
}
