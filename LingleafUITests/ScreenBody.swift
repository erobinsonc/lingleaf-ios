import UIKit

/// The body of a screenshot (everything below the status bar, whose clock changes by itself), to tell whether the
/// screen stayed the same while it was audited. The comparison is exact: run 46212844888 measured a tolerance of 99.9%
/// and showed it unsafe (a screen 99.995% equal still carried six bogus Dynamic Type findings, so a difference of a few
/// pixels is how a late-following screen looks). What this adds is the evidence: how much of the screen differs and
/// where, in the log, and a diff picture (changed pixels in red) kept with the result.
struct ScreenBody {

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

    /// The share of pixels (0...1) equal in both, and the box (in pixels of the body) that holds every pixel that
    /// differs; share 0 and no box when the sizes differ.
    func compare(with other: ScreenBody) -> (equalShare: Double, differing: CGRect?) {
        guard width == other.width, height == other.height, !rgba.isEmpty else { return (0, nil) }
        if rgba == other.rgba { return (1, nil) }
        var different = 0
        var minX = width, minY = height, maxX = -1, maxY = -1
        for y in 0..<height {
            for x in 0..<width {
                let index = (y * width + x) * 4
                guard rgba[index] != other.rgba[index] || rgba[index + 1] != other.rgba[index + 1]
                    || rgba[index + 2] != other.rgba[index + 2] else { continue }
                different += 1
                minX = min(minX, x)
                maxX = max(maxX, x)
                minY = min(minY, y)
                maxY = max(maxY, y)
            }
        }
        let box = maxX >= 0 ? CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1) : nil
        return (1 - Double(different) / Double(width * height), box)
    }

    /// The same screen: every pixel equal.
    func isSameScreen(as other: ScreenBody) -> Bool { rgba == other.rgba && width == other.width && height == other.height }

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
