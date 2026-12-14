//
//  PDFFile.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import Foundation

struct PDFFile: Hashable {
    var displayName: String {
        url.deletingPathExtension().lastPathComponent
    }
    var url: URL

    init(url: URL) {
        self.url = url
    }
}
