//
//  ContentView.swift
//  PureReader
//
//  Created by Prateek Mahendrakar on 1/25/24.
//

import PDFKit
import QuickLookThumbnailing
import SwiftData
import SwiftUI

struct HomeView: View {
    @StateObject private var viewModel = HomeViewModel()
    @Binding var incomingURL: URL?
    let columns = [
        GridItem(.flexible(minimum: 100, maximum: 300)),
        GridItem(.flexible(minimum: 100, maximum: 300)),
    ]
    var body: some View {
        NavigationStack(path: $viewModel.navigationPath) {
            HStack(alignment: .top) {
                VStack(alignment: .center, spacing: 20) {
                    Button {
                        viewModel.isFileImportOpen.toggle()
                    } label: {
                        Text(LocalizedStringKey("Open a PDF file"))
                    }
                    .padding(.all, 10)
                    .background(Color.accentColor, in: .rect(cornerSize: .init(width: 10.0, height: 10.0)))
                    .foregroundStyle(.white)
                    .padding(.top, 50)

                    if viewModel.thumbnails.isEmpty == false {
                        Text("Files in Documents")
                            .font(.title3)
                    }

                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(viewModel.thumbnails, id: \.fileName) { pdfThumbNail in
                            NavigationLink(value: PDFFile(url: pdfThumbNail.url)) {
                                VStack {
                                    Image(uiImage: pdfThumbNail.thumbNail.uiImage)
                                        .border(Color(uiColor: .separator), width: 1)
                                    Text(pdfThumbNail.url.deletingPathExtension().lastPathComponent)
                                        .font(.footnote)
                                        .foregroundStyle(Color.primary)
                                        .lineLimit(2)
                                        .truncationMode(.middle)
                                        .multilineTextAlignment(.center)
                                }
                            }
                        }
                    }
                    .padding(.horizontal)

                    Spacer()
                }
            }

            .navigationTitle("PDF Reader")
            .navigationBarTitleDisplayMode(.automatic)
            .navigationDestination(for: PDFFile.self) { pdfFile in
                // PDFDisplayView keeps its first file in a StateObject, so a different file needs a new view.
                PDFDisplayView(pdfFile: pdfFile)
                    .id(pdfFile)
            }
            .fileImporter(isPresented: $viewModel.isFileImportOpen,
                          allowedContentTypes: [.pdf],
                          allowsMultipleSelection: false) { result in
                do {
                    if let fileURL = try result.get().first {
                        viewModel.open(fileURL)
                    }
                } catch {
                    print("error reading file \(error.localizedDescription)")
                }
            }
            .onAppear {
                generateThumbnailRepresentations()
                openIncomingURL()
            }
            .onChange(of: incomingURL) { _ in
                openIncomingURL()
            }
        }
    }

    private func openIncomingURL() {
        guard let incomingURL else { return }
        viewModel.open(incomingURL)
        self.incomingURL = nil
    }

    public func generateThumbnailRepresentations() {
        let files = viewModel.getPdfs()

        for pdfFile in files {
            let size = CGSize(width: 60, height: 90)
            let scale = UIScreen.main.scale

            // Create the thumbnail request.
            let request = QLThumbnailGenerator.Request(fileAt: pdfFile.url,
                                                       size: size,
                                                       scale: scale,
                                                       representationTypes: .all)

            // Retrieve the singleton instance of the thumbnail generator and generate the thumbnails.
            let generator = QLThumbnailGenerator.shared
            generator.generateRepresentations(for: request) { thumbnailOptional, type, error in
                DispatchQueue.main.async {
                    print("\(type)")
                    guard error == nil, let thumbNail = thumbnailOptional else { return }
                    let exists = viewModel.thumbnails.contains(where: { x in
                        x.fileName == pdfFile.fileName && x.thumbNail.type == .thumbnail
                    })

                    guard exists == false else { return }

                    let pdfThumbNail = PDFThumbnail(fileName: pdfFile.fileName,
                                                    thumbNail: thumbNail,
                                                    url: pdfFile.url)

                    viewModel.thumbnails.removeAll { $0.fileName == pdfFile.fileName }

                    viewModel.thumbnails.append(pdfThumbNail)
                }
            }
        }
    }
}

#Preview {
    HomeView(incomingURL: .constant(nil))
}
