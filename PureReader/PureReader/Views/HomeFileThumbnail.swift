//
//  HomeFileThumbnail.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI

struct HomeFileThumbnail: View {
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
                Image(systemName: "doc.richtext")
                    .font(.system(size: size.width / 2))
                    .foregroundStyle(Color.secondary)
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}
