import UIKit

/// The body of a screenshot (everything below the status bar, whose clock changes by itself), to tell whether the
/// screen stayed the same while it was audited. A pixel-for-pixel comparison also failed on a screen that had not
/// changed in any way the audit could notice (a loaded runner: "Library kept changing while it was audited"), so
/// two bodies are the same screen when at least `sameShare` of their pixels are equal. A change that matters (a
/// text size, a row appearing, a sheet) moves far more than 0.1% of the pixels; anything between 99.9% and 100%
/// is attached as a diff to the result, so the tolerance is always visible.
struct ScreenBody {
    /// The least share of equal pixels for two bodies to be the same screen.
    static let sameShare = 0.999

    let width: Int
    let height: Int
    let rgba: [UInt8]

    init(rgba: [UInt8], width: Int, height: Int) {
        self.rgba = rgba
        self.width = width
        self.height = height
    }

    init?(image: CGImage) {
        let top = image.height / 12
        let area = CGRect(x: 0, y: top, width: image.width, height: image.height - top)
        guard let body = image.cropping(to: area), let pixels = Pixels.rgba(of: body) else { return nil }
        self.init(rgba: pixels, width: body.width, height: body.height)
    }

    /// The share of pixels (0...1) equal in both; 0 when the sizes differ.
    func equalShare(with other: ScreenBody) -> Double {
        guard width == other.width, height == other.height, !rgba.isEmpty else { return 0 }
        if rgba == other.rgba { return 1 }
        var different = 0
        var index = 0
        while index < rgba.count {
            if rgba[index] != other.rgba[index] || rgba[index + 1] != other.rgba[index + 1]
                || rgba[index + 2] != other.rgba[index + 2] { different += 1 }
            index += 4
        }
        return 1 - Double(different) / Double(rgba.count / 4)
    }

    /// The same screen: at least `sameShare` of the pixels are equal.
    func isSameScreen(as other: ScreenBody) -> Bool { equalShare(with: other) >= Self.sameShare }

    /// The other body drawn faded, with every pixel that differs from this one in red: where the screen changed.
    func diff(against other: ScreenBody) -> UIImage? {
        guard width == other.width, height == other.height else { return nil }
        var out = other.rgba
        var index = 0
        while index < out.count {
            let changed = rgba[index] != out[index] || rgba[index + 1] != out[index + 1] || rgba[index + 2] != out[index + 2]
            if changed {
                out[index] = 255
                out[index + 1] = 0
                out[index + 2] = 0
            } else {
                for channel in 0..<3 { out[index + channel] = UInt8((Int(out[index + channel]) + 255 * 3) / 4) }
            }
            index += 4
        }
        let data = Data(out) as CFData
        guard let provider = CGDataProvider(data: data),
              let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: image)
    }
}
