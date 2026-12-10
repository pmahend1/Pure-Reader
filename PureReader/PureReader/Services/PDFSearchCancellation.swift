//
//  PDFSearchCancellation.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 9/28/26.
//

import Foundation

final class PDFSearchCancellation {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock()
        defer { lock.unlock() }
        cancelled = true
    }
}
