//
//  HomeFileThumbnail.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI

struct HomeFileThumbnail: View {
    private static let letterPageAspectRatio: CGFloat = 8.5 / 11

    let image: UIImage?
    let size: CGSize

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .border(Color(uiColor: .separator), width: 1)
            } else {
                Image(.pdfPlaceholder)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width * 0.6)
                    .foregroundStyle(Color.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .aspectRatio(Self.letterPageAspectRatio, contentMode: .fit)
                    .border(Color(uiColor: .separator), width: 2)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}
