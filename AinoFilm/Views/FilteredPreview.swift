//
//  FilteredPreview.swift
//  AinoFilm
//
//  Created by Andrea D'Arpa on 12/3/26.
//

import SwiftUI
import CoreGraphics

struct FilteredPreview: View {

    let image: CGImage?

    var body: some View {
        ZStack {
            Color.black

            if let image {
                Image(
                    decorative: image,
                    scale: 1.0
                )
                .resizable()
                .scaledToFill()
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .clipped()
    }
}
