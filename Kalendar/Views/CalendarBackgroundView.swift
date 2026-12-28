//
//  CalendarBackgroundView.swift
//  Kalendar
//

import Foundation
import SwiftUI
import UIKit

struct CalendarBackgroundView: View {
    let theme: CalendarTheme

    @State private var cachedImage: UIImage?

    init(theme: CalendarTheme) {
        self.theme = theme
        _cachedImage = State(initialValue: theme.backgroundImageData.flatMap(UIImage.init(data:)))
    }

    var body: some View {
        backgroundContent
            .onChange(of: theme.backgroundImageData) { _, newData in
                cachedImage = newData.flatMap(UIImage.init(data:))
            }
    }

    @ViewBuilder
    private var backgroundContent: some View {
        switch theme.backgroundStyle {
        case .system:
            Color(.systemBackground)

        case .color:
            theme.backgroundColor.color

        case .image:
            if let uiImage = cachedImage {
                GeometryReader { proxy in
                    ZStack {
                        imageLayer(uiImage: uiImage, size: proxy.size)

                        if theme.backgroundDimOpacity > 0 {
                            Color.black.opacity(theme.backgroundDimOpacity)
                        }
                    }
                }
            } else {
                Color(.systemBackground)
            }
        }
    }

    @ViewBuilder
    private func imageLayer(uiImage: UIImage, size: CGSize) -> some View {
        let base = Image(uiImage: uiImage)
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)

        if theme.backgroundBlurRadius > 0 {
            base
                .blur(radius: theme.backgroundBlurRadius, opaque: true)
                .clipped()
        } else {
            base
                .clipped()
        }
    }
}

#Preview("System") {
    CalendarBackgroundView(theme: .default)
        .ignoresSafeArea()
}

#Preview("Custom Color") {
    CalendarBackgroundView(
        theme: CalendarTheme(
            backgroundStyle: .color,
            backgroundColor: ThemeColor.backgroundPresets[1].color
        )
    )
    .ignoresSafeArea()
}
