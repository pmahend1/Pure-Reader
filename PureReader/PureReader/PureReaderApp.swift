//
//  PureReaderApp.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import SwiftUI

@main
struct PureReaderApp: App {
    // Unit tests run inside the app. Showing Home there would run its code, count it as covered, and vary with the simulator's files.
    private let isHostingUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    var body: some Scene {
        WindowGroup {
            if isHostingUnitTests {
                EmptyView()
            } else {
                SplashCoordinatorView()
            }
        }
    }
}
