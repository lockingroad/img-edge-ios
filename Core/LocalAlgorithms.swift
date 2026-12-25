import CoreGraphics
import CoreImage
import UIKit

struct PixelImage {
    let width: Int
    let height: Int
    var rgba: [UInt8]

    init?(_ image: UIImage, maxSide: CGFloat = 768) {
        guard let cgImage = image.cgImage else { return nil }
        let ratio = min(1, maxSide / CGFloat(max(cgImage.width, cgImage.height)))
        width = max(1, Int(CGFloat(cgImage.width) * ratio))
        height = max(1, Int(CGFloat(cgImage.height) * ratio))
        rgba = [UInt8](repeating: 0, count: width * height * 4)
        let w = width, h = height
        let success = rgba.withUnsafeMutableBytes { bytes -> Bool in
            guard let base = bytes.baseAddress,
                  let context = CGContext(data: base, width: w, height: h,
                                          bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue |
                                              CGBitmapInfo.byteOrder32Big.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.translateBy(x: 0, y: CGFloat(h))
            context.scaleBy(x: 1, y: -1)
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        if !success { return nil }
    }

    func image() -> UIImage? {
        let data = Data(rgba)
        guard let provider = CGDataProvider(data: data as CFData),
              let output = CGImage(width: width, height: height, bitsPerComponent: 8,
                                   bitsPerPixel: 32, bytesPerRow: width * 4,
                                   space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue |
                                       CGBitmapInfo.byteOrder32Big.rawValue),
                                   provider: provider, decode: nil, shouldInterpolate: true,
                                   intent: .defaultIntent) else { return nil }
        return UIImage(cgImage: output)
    }

    func luminosity(_ x: Int, _ y: Int) -> Double {
        let i = (y * width + x) * 4
        return 0.299 * Double(rgba[i]) + 0.587 * Double(rgba[i+1]) + 0.114 * Double(rgba[i+2])
    }
}

enum LocalAlgorithms {
    static func pointCutout(_ image: UIImage, at point: CGPoint, tolerance: Double) -> UIImage? {
        guard var pixels = PixelImage(image) else { return nil }
        let w = pixels.width, h = pixels.height
        let sx = min(w-1, max(0, Int(point.x * CGFloat(w))))
        let sy = min(h-1, max(0, Int(point.y * CGFloat(h))))
        let seed = (sy * w + sx) * 4
        let ref = (0..<3).map { Int(pixels.rgba[seed+$0]) }
        let threshold = pow(max(0.03, tolerance) * 160, 2)
        var visited = [Bool](repeating: false, count: w * h)
        var retained = [Bool](repeating: false, count: w * h)
        var queue = [Int](); queue.reserveCapacity(w * h / 8)
        let start = sy * w + sx
        queue.append(start); visited[start] = true
        var head = 0
        while head < queue.count && head < w * h * 72 / 100 {
            let index = queue[head]; head += 1
            retained[index] = true
            let x = index % w, y = index / w
            let neighbors = [x > 0 ? index - 1 : -1, x+1 < w ? index + 1 : -1,
                             y > 0 ? index - w : -1, y+1 < h ? index + w : -1]
            for neighbor in neighbors where neighbor >= 0 && !visited[neighbor] {
                visited[neighbor] = true
                let offset = neighbor * 4
                let distance = (0..<3).reduce(0) { sum, channel in
                    let delta = Int(pixels.rgba[offset+channel]) - ref[channel]
                    return sum + delta * delta
                }
                if Double(distance) <= threshold { queue.append(neighbor) }
            }
        }
        for index in 0..<(w*h) where !retained[index] { pixels.rgba[index*4+3] = 0 }
        return pixels.image()
    }

    static func inpaint(_ image: UIImage, strokes: [[CGPoint]], brush: Double) -> UIImage? {
        guard var pixels = PixelImage(image) else { return nil }
        let w = pixels.width, h = pixels.height
        var mask = [Bool](repeating: false, count: w*h)
        let radius = max(3, Int(brush * Double(min(w, h)) * 0.12))
        func mark(_ point: CGPoint) {
            let cx = min(w-1, max(0, Int(point.x * CGFloat(w))))
            let cy = min(h-1, max(0, Int(point.y * CGFloat(h))))
            for y in max(0, cy-radius)...min(h-1,cy+radius) {
                for x in max(0,cx-radius)...min(w-1,cx+radius) where (x-cx)*(x-cx)+(y-cy)*(y-cy) <= radius*radius {
                    mask[y*w+x] = true
                }
            }
        }
        for stroke in strokes {
            guard let first = stroke.first else { continue }
            mark(first)
            for (a,b) in zip(stroke, stroke.dropFirst()) {
                let steps = max(1, Int(hypot((b.x-a.x)*CGFloat(w), (b.y-a.y)*CGFloat(h)) / CGFloat(max(1,radius/2))))
                for step in 0...steps {
                    let t = CGFloat(step)/CGFloat(steps)
                    mark(CGPoint(x:a.x+(b.x-a.x)*t, y:a.y+(b.y-a.y)*t))
                }
            }
        }
        guard mask.contains(true) else { return nil }
        var colors = (0..<(w*h*3)).map { Double(pixels.rgba[($0/3)*4+$0%3]) }
        var next = colors
        for _ in 0..<35 {
            for y in 1..<(h-1) {
                for x in 1..<(w-1) where mask[y*w+x] {
                    let index = y*w+x
                    for channel in 0..<3 {
                        next[index*3+channel] = (colors[(index-1)*3+channel] + colors[(index+1)*3+channel]
                            + colors[(index-w)*3+channel] + colors[(index+w)*3+channel]) / 4
                    }
                }
            }
            swap(&colors, &next)
        }
        for index in 0..<(w*h) where mask[index] {
            for channel in 0..<3 { pixels.rgba[index*4+channel] = UInt8(clamping: Int(colors[index*3+channel])) }
        }
        return pixels.image()
    }

    static func bodyWarp(_ image: UIImage, strength: Double, lockedMask: CVPixelBuffer?) -> UIImage? {
        guard let source = PixelImage(image) else { return nil }
        var result = source
        let w = source.width, h = source.height
        if let lockedMask { CVPixelBufferLockBaseAddress(lockedMask, .readOnly) }
        defer { if let lockedMask { CVPixelBufferUnlockBaseAddress(lockedMask, .readOnly) } }
        for y in 0..<h {
            let waist = exp(-pow((Double(y)/Double(h)-0.5)/0.24, 2)*1.6)
            let t = max(0, (Double(y)/Double(h)-0.56)/0.44)
            let sy = y <= Int(Double(h)*0.56) ? y : min(h-1, max(0, Int((0.56 + 0.44*pow(t, 1+strength*0.42))*Double(h))))
            for x in 0..<w {
                let maskWeight: Double
                if let lockedMask, let base = CVPixelBufferGetBaseAddress(lockedMask) {
                    let mx = min(CVPixelBufferGetWidth(lockedMask)-1, x*CVPixelBufferGetWidth(lockedMask)/w)
                    let my = min(CVPixelBufferGetHeight(lockedMask)-1, y*CVPixelBufferGetHeight(lockedMask)/h)
                    maskWeight = Double(base.assumingMemoryBound(to: UInt8.self)[my*CVPixelBufferGetBytesPerRow(lockedMask)+mx])/255
                } else { maskWeight = 1 }
                let dx = (Double(x)/Double(w)-0.5)/0.34
                let radial = exp(-dx*dx*1.4)
                let shift = (Double(x)-Double(w)*0.5)*strength*0.28*waist*radial*maskWeight
                let sx = min(w-1,max(0,Int(Double(x)+shift)))
                let blend = lockedMask == nil ? 1 : maskWeight
                for channel in 0..<4 {
                    let original = Double(source.rgba[(y*w+x)*4+channel])
                    let warped = Double(source.rgba[(sy*w+sx)*4+channel])
                    result.rgba[(y*w+x)*4+channel] = UInt8(clamping: Int(original*(1-blend)+warped*blend))
                }
            }
        }
        return result.image()
    }

    static func skyColor(_ image: UIImage, strength: Double) -> UIImage? {
        guard var pixels = PixelImage(image) else { return nil }
        for y in 0..<pixels.height/2 {
            let altitude = Double(pixels.height/2-y)/Double(pixels.height/2)
            for x in 0..<pixels.width {
                let index = (y*pixels.width+x)*4
                let red = Double(pixels.rgba[index]), green = Double(pixels.rgba[index+1]), blue = Double(pixels.rgba[index+2])
                let skyLike = blue > red*1.06 && blue > green*0.95 && blue > 75 && (blue-red) > 10
                if skyLike {
                    pixels.rgba[index] = UInt8(clamping: Int(red + strength * (35+altitude*30)))
                    pixels.rgba[index+1] = UInt8(clamping: Int(green + strength * 12))
                    pixels.rgba[index+2] = UInt8(clamping: Int(blue - strength * altitude * 28))
                }
            }
        }
        return pixels.image()
    }

    static func quality(_ image: UIImage) -> [String] {
        guard let p = PixelImage(image, maxSide: 160), p.width > 2, p.height > 2 else { return [] }
        let w = p.width,h = p.height
        let luminance = (0..<(w*h)).map { p.luminosity($0%w,$0/w) }
        let mean = luminance.reduce(0,+)/Double(luminance.count)
        let variance = luminance.reduce(0) { $0+pow($1-mean,2) }/Double(luminance.count)
        var sharp = 0.0, edge = 0.001, thirds = 0.0
        for y in 1..<(h-1) {
            for x in 1..<(w-1) {
                let i = y*w+x
                sharp += abs(4*luminance[i]-luminance[i-1]-luminance[i+1]-luminance[i-w]-luminance[i+w])
                let gradient = abs(luminance[i+1]-luminance[i-1])+abs(luminance[i+w]-luminance[i-w])
                edge += gradient
                if abs(Double(x)/Double(w)-1.0/3.0)<0.1 || abs(Double(x)/Double(w)-2.0/3.0)<0.1 ||
                    abs(Double(y)/Double(h)-1.0/3.0)<0.1 || abs(Double(y)/Double(h)-2.0/3.0)<0.1 { thirds += gradient }
            }
        }
        let clarity = min(98,max(20,Int(sharp/Double((w-2)*(h-2))*4.5)))
        let exposure = min(98,max(25,Int(100-abs(mean-126)*0.72)))
        let contrast = min(97,max(25,Int(sqrt(variance)*1.48)))
        let composition = min(96,max(45,Int(thirds/edge*165)))
        let overall = Int(Double(clarity)*0.35+Double(exposure)*0.27+Double(contrast)*0.22+Double(composition)*0.16)
        return ["本地图像启发式评分：\(overall)/100（非 NIMA 模型）", "清晰度 \(clarity) · 曝光 \(exposure) · 对比度 \(contrast) · 构图 \(composition)"]
    }

    static func similarity(_ image: UIImage, samples: [(String,UIImage)]) -> [String] {
        guard let query = descriptor(image) else { return [] }
        return samples.compactMap { name, sample -> (String,Double)? in
            guard let candidate = descriptor(sample) else { return nil }
            return (name, zip(query,candidate).reduce(0) { $0+$1.0*$1.1 })
        }.sorted { $0.1 > $1.1 }.map { "\($0.0)：色彩与空间亮度相似度 \(Int($0.1*100))%" }
    }

    private static func descriptor(_ image: UIImage) -> [Double]? {
        guard let p = PixelImage(image, maxSide: 32) else { return nil }
        var vector = [Double](repeating: 0, count: 64)
        for y in 0..<p.height {
            for x in 0..<p.width {
                let i = (y*p.width+x)*4
                let color = UIColor(red: CGFloat(p.rgba[i])/255, green: CGFloat(p.rgba[i+1])/255,
                                    blue: CGFloat(p.rgba[i+2])/255, alpha: 1)
                var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
                color.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
                vector[min(23,Int(hue*24))] += 1
                vector[24+min(7,Int(saturation*8))] += 1
                vector[32+min(7,Int(brightness*8))] += 1
                let quadrant = (y>=p.height/2 ? 2 : 0)+(x>=p.width/2 ? 1 : 0)
                vector[40+quadrant*6+min(5,Int(brightness*5))] += 0.6
            }
        }
        let norm = sqrt(vector.reduce(0) { $0+$1*$1 })
        return vector.map { $0/max(norm,0.00001) }
    }
}
