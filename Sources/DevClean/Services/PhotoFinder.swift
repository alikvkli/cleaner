import CoreGraphics
import Foundation
import ImageIO

// MARK: - Benzer Fotoğraf Bulucu
// Yalnızca klasörlerdeki dosyalar. Fotoğraflar uygulamasının kitaplığına girilmez.

enum PhotoFinder {
    static let folders = ["Desktop", "Documents", "Downloads", "Pictures"]
    static let extensions: Set<String> = ["jpg", "jpeg", "heic", "heif", "png", "tif", "tiff", "webp"]
    static let minSize: Int64 = 50_000
    private static let workers = 4

    static func groups(_ files: [DuplicateFile], progress: @escaping @Sendable (Int, Int) -> Void) async -> [DuplicateGroup] {
        var photos: [(file: DuplicateFile, print: PhotoPrint)] = []
        await withTaskGroup(of: (DuplicateFile, PhotoPrint)?.self) { group in
            var next = 0, done = 0
            func add() {
                guard next < files.count, !Task.isCancelled else { return }
                let file = files[next]
                next += 1
                group.addTask { autoreleasepool { fingerprint(file.path) }.map { (file, $0) } }
            }
            for _ in 0..<workers { add() }
            while let result = await group.next() {
                done += 1
                if done % 10 == 0 || done == files.count { progress(done, files.count) }
                if case (var file, let found)? = result, found.hasDetail {
                    file.pixels = found.pixels
                    photos.append((file, found))
                }
                add()
            }
        }
        return Task.isCancelled ? [] : PhotoPrint.group(photos)
    }

    private static func fingerprint(_ path: String) -> PhotoPrint? {
        guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil),
              let info = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = info[kCGImagePropertyPixelWidth] as? Int, let height = info[kCGImagePropertyPixelHeight] as? Int,
              let image = thumbnail(source, maxPixel: 128) else { return nil }
        var luma = [UInt8](repeating: 0, count: PhotoPrint.width * PhotoPrint.height)
        let drawn = luma.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: PhotoPrint.width, height: PhotoPrint.height, bitsPerComponent: 8,
                bytesPerRow: PhotoPrint.width, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
            ) else { return false }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: PhotoPrint.width, height: PhotoPrint.height))
            return true
        }
        // Yan çekilmiş fotoğrafta en-boy, döndürülmüş küçük görselden okunur
        let isRotated = (image.width < image.height) != (width < height)
        return drawn ? PhotoPrint(luma: luma, pixelWidth: isRotated ? height : width, pixelHeight: isRotated ? width : height) : nil
    }

    static func thumbnail(_ path: String, maxPixel: Int) -> CGImage? {
        CGImageSourceCreateWithURL(URL(fileURLWithPath: path) as CFURL, nil).flatMap { thumbnail($0, maxPixel: maxPixel) }
    }

    private static func thumbnail(_ source: CGImageSource, maxPixel: Int) -> CGImage? {
        let options: [CFString: Any] = [
            // Dosyaya gömülü küçük görselde siyah şerit olabilir
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
