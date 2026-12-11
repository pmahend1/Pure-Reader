//
//  HomeFile.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 6/22/24.
//

import UIKit

struct HomeFile: Identifiable {
    let url: URL
    let modificationDate: Date?
    let size: Int?
    var thumbnail: UIImage?
    var pageCount: Int?

    var id: URL { url }

    var displayName: String {
        url.deletingPathExtension().lastPathComponent
    }
}
