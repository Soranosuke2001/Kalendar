//
//  CalendarBackgroundView.swift
//  Kalendar
//

import Foundation
import SwiftUI
import UIKit

struct CalendarBackgroundView: View {
    let theme: CalendarTheme

    var body: some View {
        switch theme.backgroundStyle {
        case .system:
            Color(.systemBackground)

        case .color:
            theme.backgroundColor.color

        case .image:
            if let data = theme.backgroundImageData,
               let uiImage = UIImage(data: data) {
                GeometryReader { proxy in
                    ZStack {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                            .frame(width: proxy.size.width, height: proxy.size.height)
                            .blur(radius: theme.backgroundBlurRadius, opaque: true)
                            .clipped()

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
