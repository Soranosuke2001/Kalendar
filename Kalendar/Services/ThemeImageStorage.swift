//
//  ThemeImageStorage.swift
//  Kalendar
//

import Foundation
import UIKit

protocol ThemeImageStoring: AnyObject {
    func loadBackgroundImageData() -> Data?
    func saveBackgroundImageData(_ data: Data) throws -> Data
    func saveBackgroundImageDataAsync(_ data: Data) async throws -> Data
    func deleteBackgroundImage()
}

extension ThemeImageStoring {
    func saveBackgroundImageDataAsync(_ data: Data) async throws -> Data {
        try saveBackgroundImageData(data)
    }
}

enum ThemeImageStorageError: LocalizedError {
    case invalidImageData
    case encodingFailed

    var errorDescription: String? {
        switch self {
        case .invalidImageData:
            return "The selected photo could not be read."
        case .encodingFailed:
            return "Unable to prepare the selected photo for storage."
        }
    }
}

final class DiskThemeImageStorage: ThemeImageStoring {
    private let fileManager: FileManager
    private let directoryURL: URL
    private let fileName: String
    private let maxPixelDimension: CGFloat
    private let compressionQuality: CGFloat

    init(
        fileManager: FileManager = .default,
        directoryURL: URL? = nil,
        fileName: String = "calendar-background.jpg",
        maxPixelDimension: CGFloat = 2048,
        compressionQuality: CGFloat = 0.82
    ) {
        self.fileManager = fileManager
        if let directoryURL {
            self.directoryURL = directoryURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            self.directoryURL = appSupport
                .appendingPathComponent("Kalendar", isDirectory: true)
                .appendingPathComponent("Theme", isDirectory: true)
        }
        self.fileName = fileName
        self.maxPixelDimension = maxPixelDimension
        self.compressionQuality = compressionQuality
    }

    var fileURL: URL {
        directoryURL.appendingPathComponent(fileName)
    }

    func loadBackgroundImageData() -> Data? {
        try? Data(contentsOf: fileURL)
    }

    @discardableResult
    func saveBackgroundImageData(_ data: Data) throws -> Data {
        let preparedData = try Self.prepareJPEGData(
            from: data,
            maxPixelDimension: maxPixelDimension,
            compressionQuality: compressionQuality
        )
        try fileManager.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        try preparedData.write(to: fileURL, options: .atomic)
        return preparedData
    }

    @discardableResult
    func saveBackgroundImageDataAsync(_ data: Data) async throws -> Data {
        let directoryURL = self.directoryURL
        let fileURL = self.fileURL
        let maxPixelDimension = self.maxPixelDimension
        let compressionQuality = self.compressionQuality

        return try await Task.detached(priority: .userInitiated) {
            let preparedData = try Self.prepareJPEGData(
                from: data,
                maxPixelDimension: maxPixelDimension,
                compressionQuality: compressionQuality
            )
            try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
            try preparedData.write(to: fileURL, options: .atomic)
            return preparedData
        }.value
    }

    func deleteBackgroundImage() {
        try? fileManager.removeItem(at: fileURL)
    }

    nonisolated static func prepareJPEGData(
        from rawData: Data,
        maxPixelDimension: CGFloat = 2048,
        compressionQuality: CGFloat = 0.82
    ) throws -> Data {
        guard let image = UIImage(data: rawData) else {
            throw ThemeImageStorageError.invalidImageData
        }

        let resized = downscaledImage(image, maxPixelDimension: maxPixelDimension)
        guard let jpegData = resized.jpegData(compressionQuality: compressionQuality) else {
            throw ThemeImageStorageError.encodingFailed
        }
        return jpegData
    }

    nonisolated private static func downscaledImage(_ image: UIImage, maxPixelDimension: CGFloat) -> UIImage {
        let pixelWidth = image.size.width * image.scale
        let pixelHeight = image.size.height * image.scale
        let maxSide = max(pixelWidth, pixelHeight)

        guard maxSide > maxPixelDimension, maxSide > 0 else {
            return image
        }

        let scaleFactor = maxPixelDimension / maxSide
        let targetSize = CGSize(
            width: (pixelWidth * scaleFactor).rounded(),
            height: (pixelHeight * scaleFactor).rounded()
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

final class InMemoryThemeImageStorage: ThemeImageStoring {
    private var storedData: Data?

    init(initialData: Data? = nil) {
        self.storedData = initialData
    }

    func loadBackgroundImageData() -> Data? {
        storedData
    }

    @discardableResult
    func saveBackgroundImageData(_ data: Data) throws -> Data {
        storedData = data
        return data
    }

    func deleteBackgroundImage() {
        storedData = nil
    }
}
