import UIKit

/// 图片文件工具（移植自 Android 版 ImageFiles.kt）：
/// 把相册选中的图片或裁剪后的位图压缩保存到本地 Application Support/xijian/images/，返回本地路径字符串。
enum ImageFiles {
    private static let cache = NSCache<NSString, UIImage>()

    static var directory: URL {
        let dir = LocalJSON.directory.appendingPathComponent("images", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    /// 按最大宽度等比缩小（不放大），返回新图。
    static func downscale(_ image: UIImage, maxWidth: CGFloat) -> UIImage {
        let width = image.size.width * image.scale
        let height = image.size.height * image.scale
        if width <= maxWidth || width <= 0 { return image }
        let ratio = maxWidth / width
        let newSize = CGSize(width: maxWidth, height: (height * ratio).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }

    /// 保存图片到本地，返回绝对路径；失败返回 nil。
    static func saveImage(_ image: UIImage, prefix: String, maxWidth: CGFloat = 1440) -> String? {
        let resized = downscale(image, maxWidth: maxWidth)
        guard let data = resized.jpegData(compressionQuality: 0.86) else { return nil }
        let safePrefix = prefix.replacingOccurrences(of: "/", with: "_")
        let url = directory.appendingPathComponent("\(safePrefix)_\(Int(Date().timeIntervalSince1970 * 1000)).jpg")
        do {
            try data.write(to: url, options: .atomic)
            cache.setObject(resized, forKey: url.path as NSString)
            return url.path
        } catch {
            return nil
        }
    }

    static func delete(_ path: String) {
        guard !path.isEmpty else { return }
        cache.removeObject(forKey: path as NSString)
        try? FileManager.default.removeItem(atPath: path)
    }

    static func load(_ path: String) -> UIImage? {
        guard !path.isEmpty else { return nil }
        if let cached = cache.object(forKey: path as NSString) { return cached }
        guard let image = UIImage(contentsOfFile: path) else { return nil }
        cache.setObject(image, forKey: path as NSString)
        return image
    }

    static func exists(_ path: String) -> Bool {
        !path.isEmpty && FileManager.default.fileExists(atPath: path)
    }
}
