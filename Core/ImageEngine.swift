import CoreImage
import CoreImage.CIFilterBuiltins
import UIKit
import Vision

struct ProcessingResult {
    let image: UIImage?
    let annotation: UIImage?
    let status: String
    let details: [String]
}

enum ImageEngine {
    private static let context = CIContext()

    static func sampleImage(named name: String) -> UIImage? {
        guard let path = Bundle.main.path(forResource: "img_sample_\(name)", ofType: "jpg") else { return nil }
        return UIImage(contentsOfFile: path)
    }

    static func process(_ image: UIImage, feature: Feature, amount: Double, point: CGPoint? = nil, strokes: [[CGPoint]] = [], lockBackground: Bool = true) throws -> ProcessingResult {
        guard let cgImage = image.cgImage, let operation = feature.operation else {
            return ProcessingResult(image: nil, annotation: nil, status: "此功能需要额外模型", details: [])
        }
        switch operation {
        case .faces, .landmarks, .faceCrop:
            let request = VNDetectFaceLandmarksRequest()
            try VNImageRequestHandler(cgImage: cgImage).perform([request])
            let faces = request.results ?? []
            let overlay = drawOverlay(on: image) { ctx, size in
                ctx.setStrokeColor(UIColor.systemOrange.cgColor)
                ctx.setLineWidth(max(2, size.width / 300))
                for face in faces {
                    let box = imageRect(face.boundingBox, size: size)
                    ctx.stroke(box)
                    if operation == .landmarks, let landmarks = face.landmarks {
                        for region in [landmarks.faceContour, landmarks.leftEye, landmarks.rightEye,
                                       landmarks.nose, landmarks.outerLips, landmarks.leftEyebrow,
                                       landmarks.rightEyebrow].compactMap({ $0 }) {
                            let points = region.normalizedPoints.map {
                                CGPoint(x: box.minX + CGFloat($0.x) * box.width,
                                        y: box.maxY - CGFloat($0.y) * box.height)
                            }
                            guard let first = points.first else { continue }
                            ctx.move(to: first)
                            for point in points.dropFirst() { ctx.addLine(to: point) }
                            ctx.strokePath()
                        }
                    }
                }
            }
            if operation == .faceCrop, let first = faces.first {
                let rect = imageRect(first.boundingBox, size: image.size)
                    .insetBy(dx: -first.boundingBox.width * image.size.width * 0.12,
                             dy: -first.boundingBox.height * image.size.height * 0.12)
                    .intersection(CGRect(origin: .zero, size: image.size)).integral
                guard rect.width > 0, rect.height > 0,
                      let crop = cgImage.cropping(to: rect) else {
                    return ProcessingResult(image: nil, annotation: overlay, status: "人脸裁剪失败", details: [])
                }
                return ProcessingResult(image: UIImage(cgImage: crop), annotation: overlay,
                                        status: "已裁剪人脸，未进行身份识别", details: ["检测到 \(faces.count) 张人脸"])
            }
            return ProcessingResult(image: nil, annotation: overlay,
                                    status: "Vision 检测到 \(faces.count) 张人脸", details: [])
        case .makeup:
            let request = VNDetectFaceLandmarksRequest()
            try VNImageRequestHandler(cgImage: cgImage).perform([request])
            let faces = request.results ?? []
            let output = drawOverlay(on: image) { ctx, size in
                ctx.setFillColor(UIColor.systemPink.withAlphaComponent(CGFloat(0.25 + amount * 0.4)).cgColor)
                for face in faces {
                    guard let lips = face.landmarks?.outerLips else { continue }
                    let box = imageRect(face.boundingBox, size: size)
                    let points = lips.normalizedPoints.map {
                        CGPoint(x: box.minX + CGFloat($0.x)*box.width,
                                y: box.maxY - CGFloat($0.y)*box.height)
                    }
                    guard let first = points.first else { continue }
                    ctx.move(to: first)
                    for value in points.dropFirst() { ctx.addLine(to: value) }
                    ctx.closePath(); ctx.fillPath()
                }
            }
            return ProcessingResult(image: output, annotation: nil,
                                    status: "已按 Vision 面部轮廓着色：\(faces.count) 张脸", details: [])
        case .pointCutout:
            guard let point else { return ProcessingResult(image: nil, annotation: nil,
                status: "轻点画面任意物体以选定颜色连通区域", details: []) }
            return ProcessingResult(image: LocalAlgorithms.pointCutout(image, at: point, tolerance: amount),
                                    annotation: nil, status: "点击区域颜色连通抠图完成", details: [])
        case .sky:
            return ProcessingResult(image: LocalAlgorithms.skyColor(image, strength: amount), annotation: nil,
                                    status: "天空色彩启发式处理完成", details: [])
        case .bodyWarp:
            var mask: CVPixelBuffer?
            if lockBackground {
                let request = VNGeneratePersonSegmentationRequest()
                request.qualityLevel = .balanced
                request.outputPixelFormat = kCVPixelFormatType_OneComponent8
                try VNImageRequestHandler(cgImage: cgImage).perform([request])
                mask = request.results?.first?.pixelBuffer
            }
            return ProcessingResult(image: LocalAlgorithms.bodyWarp(image, strength: amount, lockedMask: mask),
                                    annotation: nil,
                                    status: mask == nil ? "局部像素形变完成（未锁定背景）" : "人物形变完成，已使用 Vision 掩膜保护背景",
                                    details: [])
        case .inpaint:
            guard !strokes.isEmpty else { return ProcessingResult(image: nil, annotation: nil,
                status: "请用手指涂抹要修补的区域，再点运行", details: []) }
            return ProcessingResult(image: LocalAlgorithms.inpaint(image, strokes: strokes, brush: amount),
                                    annotation: nil, status: "涂抹区域已完成本地扩散修补", details: [])
        case .quality:
            let details = LocalAlgorithms.quality(image)
            return ProcessingResult(image: nil, annotation: nil, status: details.first ?? "评分不可用",
                                    details: Array(details.dropFirst()))
        case .similarity:
            let gallery = ["人像": "portrait", "全身": "fullbody", "夜景": "night", "场景": "scene"]
                .compactMap { label, asset -> (String,UIImage)? in
                    guard let image = sampleImage(named: asset) else { return nil }
                    return (label,image)
                }
            return ProcessingResult(image: nil, annotation: nil,
                                    status: "四张示例图的颜色/亮度相似度排序", details: LocalAlgorithms.similarity(image, samples: gallery))
        case .personMask:
            let request = VNGeneratePersonSegmentationRequest()
            request.qualityLevel = .accurate
            request.outputPixelFormat = kCVPixelFormatType_OneComponent8
            try VNImageRequestHandler(cgImage: cgImage).perform([request])
            guard let mask = request.results?.first?.pixelBuffer else {
                return ProcessingResult(image: nil, annotation: nil, status: "未找到人物前景", details: [])
            }
            return maskComposite(image: image, mask: mask, status: "Vision 人物前景已分离")
        case .foregroundMask:
            if #available(iOS 17, *) {
                let request = VNGenerateForegroundInstanceMaskRequest()
                let handler = VNImageRequestHandler(cgImage: cgImage)
                try handler.perform([request])
                guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
                    return ProcessingResult(image: nil, annotation: nil, status: "未找到可分离前景", details: [])
                }
                let mask = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
                return maskComposite(image: image, mask: mask, status: "Vision 前景实例已分离")
            }
            return ProcessingResult(image: nil, annotation: nil, status: "此功能需要 iOS 17 或更新版本", details: [])
        case .pose:
            let request = VNDetectHumanBodyPoseRequest()
            do {
                try VNImageRequestHandler(cgImage: cgImage).perform([request])
            } catch {
                return ProcessingResult(image: nil, annotation: image,
                                        status: "Vision 人体姿态在当前设备不可用",
                                        details: ["此设备未提供姿态模型：\(error.localizedDescription)"])
            }
            let observations = request.results ?? []
            let overlay = drawOverlay(on: image) { ctx, size in
                ctx.setFillColor(UIColor.systemTeal.cgColor)
                for pose in observations {
                    guard let points = try? pose.recognizedPoints(.all) else { continue }
                    for point in points.values where point.confidence > 0.35 {
                        let center = CGPoint(x: point.location.x * size.width,
                                             y: (1 - point.location.y) * size.height)
                        ctx.fillEllipse(in: CGRect(x: center.x - 5, y: center.y - 5, width: 10, height: 10))
                    }
                }
            }
            return ProcessingResult(image: nil, annotation: overlay, status: "Vision 检测到 \(observations.count) 个人体姿态", details: ["不包含手指关键点"])
        case .text:
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.recognitionLanguages = ["zh-Hans", "en-US"]
            text.usesLanguageCorrection = true
            let barcodes = VNDetectBarcodesRequest()
            try VNImageRequestHandler(cgImage: cgImage).perform([text, barcodes])
            let lines = text.results ?? []
            let codes = barcodes.results ?? []
            let overlay = drawOverlay(on: image) { ctx, size in
                ctx.setLineWidth(3)
                for line in lines { ctx.setStrokeColor(UIColor.systemGreen.cgColor); ctx.stroke(imageRect(line.boundingBox, size: size)) }
                for code in codes { ctx.setStrokeColor(UIColor.systemOrange.cgColor); ctx.stroke(imageRect(code.boundingBox, size: size)) }
            }
            let details = lines.compactMap { $0.topCandidates(1).first?.string }
                + codes.compactMap { $0.payloadStringValue }
            return ProcessingResult(image: nil, annotation: overlay, status: "识别 \(lines.count) 行文字、\(codes.count) 个条码", details: details)
        case .animals:
            let request = VNRecognizeAnimalsRequest()
            try VNImageRequestHandler(cgImage: cgImage).perform([request])
            let animals = request.results ?? []
            let overlay = drawOverlay(on: image) { ctx, size in
                ctx.setStrokeColor(UIColor.systemOrange.cgColor)
                ctx.setLineWidth(3)
                for animal in animals { ctx.stroke(imageRect(animal.boundingBox, size: size)) }
            }
            return ProcessingResult(image: nil, annotation: overlay, status: "检测到 \(animals.count) 只猫/狗", details: animals.compactMap { $0.labels.first?.identifier })
        case .exposure, .night, .color, .whiteBalance, .noise, .sharpen, .upscale, .blur:
            return applyFilter(image, operation: operation, amount: amount)
        }
    }

    private static func maskComposite(image: UIImage, mask: CVPixelBuffer, status: String) -> ProcessingResult {
        guard let cgImage = image.cgImage else { return ProcessingResult(image: nil, annotation: nil, status: "图片不可用", details: []) }
        let original = CIImage(cgImage: cgImage)
        let rawMask = CIImage(cvPixelBuffer: mask)
        let transformed = rawMask.transformed(by: CGAffineTransform(scaleX: original.extent.width / rawMask.extent.width,
                                                                     y: original.extent.height / rawMask.extent.height))
        let filter = CIFilter.blendWithMask()
        filter.inputImage = original
        filter.backgroundImage = CIImage(color: .clear).cropped(to: original.extent)
        filter.maskImage = transformed
        guard let output = filter.outputImage, let result = render(output, extent: original.extent) else {
            return ProcessingResult(image: nil, annotation: nil, status: "掩膜合成失败", details: [])
        }
        return ProcessingResult(image: result, annotation: nil, status: status, details: ["透明背景可导出 PNG"])
    }

    private static func applyFilter(_ image: UIImage, operation: Feature.Operation, amount: Double) -> ProcessingResult {
        guard let cgImage = image.cgImage else { return ProcessingResult(image: nil, annotation: nil, status: "图片不可用", details: []) }
        let input = CIImage(cgImage: cgImage)
        var output = input
        let strength = Float(amount)
        switch operation {
        case .exposure:
            let filter = CIFilter.highlightShadowAdjust()
            filter.inputImage = input
            filter.shadowAmount = strength
            filter.highlightAmount = 0.7
            output = filter.outputImage ?? input
        case .night:
            let filter = CIFilter.exposureAdjust()
            filter.inputImage = input
            filter.ev = strength * 2
            output = filter.outputImage ?? input
        case .color:
            let filter = CIFilter.colorControls()
            filter.inputImage = input
            filter.saturation = 0.5 + strength * 1.5
            filter.contrast = 1 + strength * 0.2
            output = filter.outputImage ?? input
        case .whiteBalance:
            let filter = CIFilter(name: "CITemperatureAndTint", parameters: [kCIInputImageKey: input,
                "inputNeutral": CIVector(x: 6500, y: 0), "inputTargetNeutral": CIVector(x: 5000 + CGFloat(amount) * 3000, y: 0)])
            output = filter?.outputImage ?? input
        case .noise:
            let filter = CIFilter.noiseReduction()
            filter.inputImage = input
            filter.noiseLevel = 0.005 + strength * 0.06
            filter.sharpness = 0.4
            output = filter.outputImage ?? input
        case .sharpen:
            let filter = CIFilter.sharpenLuminance()
            filter.inputImage = input
            filter.sharpness = strength
            output = filter.outputImage ?? input
        case .upscale:
            let resize = CIFilter.lanczosScaleTransform()
            resize.inputImage = input
            resize.scale = 2
            resize.aspectRatio = 1
            let sharpen = CIFilter.sharpenLuminance()
            sharpen.inputImage = resize.outputImage
            sharpen.sharpness = strength * 0.7
            output = sharpen.outputImage ?? resize.outputImage ?? input
        case .blur:
            let filter = CIFilter.gaussianBlur()
            filter.inputImage = input
            filter.radius = strength * 15
            output = (filter.outputImage ?? input).cropped(to: input.extent)
        default: break
        }
        guard let rendered = render(output, extent: output.extent) else {
            return ProcessingResult(image: nil, annotation: nil, status: "图片处理失败", details: [])
        }
        return ProcessingResult(image: rendered, annotation: nil, status: "Core Image 本地处理完成", details: [])
    }

    private static func render(_ image: CIImage, extent: CGRect) -> UIImage? {
        guard let cgImage = context.createCGImage(image, from: extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private static func imageRect(_ rect: CGRect, size: CGSize) -> CGRect {
        CGRect(x: rect.minX * size.width, y: (1 - rect.maxY) * size.height,
               width: rect.width * size.width, height: rect.height * size.height)
    }

    private static func drawOverlay(on image: UIImage, draw: (CGContext, CGSize) -> Void) -> UIImage {
        UIGraphicsImageRenderer(size: image.size).image { renderer in
            image.draw(in: CGRect(origin: .zero, size: image.size))
            draw(renderer.cgContext, image.size)
        }
    }
}
