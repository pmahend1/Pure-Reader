//
//  HomeFileRow.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 12/10/26.
//

import SwiftUI

struct HomeFileRow: View {
    static let thumbnailSize = CGSize(width: 40, height: 60)
    static let spacing: CGFloat = 12

    let file: HomeFile

    var body: some View {
        HStack(spacing: Self.spacing) {
            HomeFileThumbnail(image: file.thumbnail, size: Self.thumbnailSize)
            VStack(alignment: .leading, spacing: 2) {
                Text(file.displayName)
                    .foregroundStyle(Color.primary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .multilineTextAlignment(.leading)
                if details.isEmpty == false {
                    Text(details)
                        .font(.footnote)
                        .foregroundStyle(Color.secondary)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(uiColor: .tertiaryLabel))
                .accessibilityHidden(true)
        }
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    private var details: String {
        var parts = [String]()
        if let modificationDate = file.modificationDate {
            parts.append(modificationDate.formatted(date: .abbreviated, time: .omitted))
        }
        if let size = file.size {
            parts.append(Int64(size).formatted(.byteCount(style: .file)))
        }
        if let pageCount = file.pageCount, pageCount > 0 {
            parts.append(String(localized: "\(pageCount) pages"))
        }
        return parts.joined(separator: " · ")
    }
}
