//
//  PDFFile.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import Foundation

struct PDFFile: Hashable {
    var fileName: String {
        get {
            return url.lastPathComponent
        }
    }
    var url: URL

    init(url: URL) {
        self.url = url
    }
}
