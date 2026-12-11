//
//  HomeFileGridCell.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI

struct HomeFileGridCell: View {
    let file: HomeFile

    var body: some View {
        VStack {
            HomeFileThumbnail(image: file.thumbnail, size: HomeViewModel.thumbnailSize)
            Text(file.displayName)
                .font(.footnote)
                .foregroundStyle(Color.primary)
                .lineLimit(2)
                .truncationMode(.middle)
                .multilineTextAlignment(.center)
        }
    }
}
