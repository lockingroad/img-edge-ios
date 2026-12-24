import Foundation

enum FeatureCategory: String, CaseIterable, Identifiable {
    case face = "人脸与妆容"
    case segmentation = "抠图与分割"
    case pose = "姿态与形变"
    case light = "光影与调色"
    case restore = "修复与增强"
    case detect = "检测与检索"

    var id: String { rawValue }
}

enum FeatureCapability: String {
    case native = "Vision 原生"
    case local = "本地图像算法"
    case approximate = "近似体验"
    case unavailable = "需额外模型"
}

struct Feature: Identifiable {
    let id: String
    let title: String
    let reference: String
    let category: FeatureCategory
    let capability: FeatureCapability
    let explanation: String
    let sample: String
    let operation: Operation?

    enum Operation {
        case faces, landmarks, faceCrop, makeup, personMask, foregroundMask, pointCutout, sky, bodyWarp, inpaint, pose, text, similarity, animals
        case exposure, night, color, whiteBalance, noise, sharpen, upscale, blur, quality
    }

    var isRunnable: Bool { operation != nil }
}

enum FeatureCatalog {
    // The Android titles describe candidate model families, not 26 shipped models.
    // Each iOS row names the actual operation performed and avoids model-name claims.
    static let all: [Feature] = [
        .init(id: "blazeface", title: "人脸检测", reference: "BlazeFace", category: .face, capability: .native, explanation: "Vision 人脸框检测；不是 BlazeFace 推理。", sample: "portrait", operation: .faces),
        .init(id: "face_landmarker", title: "人脸关键点", reference: "MediaPipe Face Landmarker", category: .face, capability: .native, explanation: "Vision 五官轮廓；不输出 478 点网格或表情系数。", sample: "portrait", operation: .landmarks),
        .init(id: "bisenet_face_parsing", title: "五官/妆容解析", reference: "BiSeNet Face Parsing", category: .face, capability: .approximate, explanation: "Vision 面部轮廓引导唇色与平滑；不是 19 类面部语义分割。", sample: "portrait", operation: .makeup),
        .init(id: "insightface", title: "人脸识别/聚类", reference: "InsightFace", category: .face, capability: .approximate, explanation: "仅检测并裁剪人脸，不提取身份向量，也不做人脸识别。", sample: "portrait", operation: .faceCrop),
        .init(id: "selfie_multiclass", title: "人像/皮肤分割", reference: "Selfie Multiclass", category: .segmentation, capability: .approximate, explanation: "Vision 仅生成人物前景掩膜，不区分皮肤、衣服和头发。", sample: "portrait", operation: .personMask),
        .init(id: "modnet", title: "人像抠图（发丝）", reference: "MODNet", category: .segmentation, capability: .approximate, explanation: "Vision 人物前景分离；不保证 MODNet 级发丝细节。", sample: "portrait", operation: .personMask),
        .init(id: "pp_humanseg", title: "人像分割（极轻）", reference: "PP-HumanSeg", category: .segmentation, capability: .native, explanation: "Vision 人物前景掩膜，本机离线处理。", sample: "fullbody", operation: .personMask),
        .init(id: "sam2_tiny", title: "通用/交互抠图", reference: "SAM 2.1 Tiny", category: .segmentation, capability: .approximate, explanation: "点击画面后按颜色连通区域抠图；不是 SAM 语义分割。", sample: "scene", operation: .pointCutout),
        .init(id: "u2net_birefnet", title: "通用背景移除", reference: "U²-Net / BiRefNet-Lite", category: .segmentation, capability: .approximate, explanation: "Vision 前景实例掩膜；不是 U²-Net 或 BiRefNet。", sample: "scene", operation: .foregroundMask),
        .init(id: "deeplab_sky", title: "天空/语义分割", reference: "DeepLabV3", category: .segmentation, capability: .approximate, explanation: "上半幅天空色彩启发式替换，非语义天空分割。", sample: "scene", operation: .sky),
        .init(id: "mediapipe_pose_hand", title: "姿态与手部", reference: "MediaPipe Pose / Hand", category: .pose, capability: .approximate, explanation: "Vision 人体姿态关键点；当前不检测手指。", sample: "fullbody", operation: .pose),
        .init(id: "rtmpose", title: "高精度姿态", reference: "RTMPose", category: .pose, capability: .approximate, explanation: "Vision 人体姿态，非 RTMPose 权重。", sample: "fullbody", operation: .pose),
        .init(id: "mesh_body_warp", title: "图片形变/瘦身", reference: "Pose + 网格形变", category: .pose, capability: .approximate, explanation: "人体区域局部瘦身及拉伸；可开关 Vision 人物掩膜背景保护。", sample: "fullbody", operation: .bodyWarp),
        .init(id: "fbbr", title: "端到端瘦身", reference: "FBBR", category: .pose, capability: .approximate, explanation: "像素坐标形变预览，非 FBBR 光流模型。", sample: "fullbody", operation: .bodyWarp),
        .init(id: "hdrnet", title: "局部光影/HDR", reference: "HDRNet", category: .light, capability: .approximate, explanation: "Core Image 局部对比度/曝光调整；并未运行 HDRNet。", sample: "night", operation: .exposure),
        .init(id: "zero_dce", title: "暗光增强", reference: "Zero-DCE", category: .light, capability: .local, explanation: "Core Image 曝光与阴影提升；不是 Zero-DCE 模型。", sample: "night", operation: .night),
        .init(id: "depth_anything_v2", title: "虚拟补光/景深", reference: "Depth Anything V2", category: .light, capability: .approximate, explanation: "Core Image 焦外模糊模拟；不输出深度图。", sample: "portrait", operation: .blur),
        .init(id: "seplut_3dlut", title: "调色/色彩迁移", reference: "SepLUT", category: .light, capability: .local, explanation: "Core Image 饱和度、对比度调整；不是学习式色彩迁移。", sample: "scene", operation: .color),
        .init(id: "deep_wb", title: "自动白平衡", reference: "DeepWB", category: .light, capability: .approximate, explanation: "Core Image 自动白平衡滤镜；并未运行 DeepWB。", sample: "scene", operation: .whiteBalance),
        .init(id: "migan_lama", title: "涂抹消除/修复", reference: "MI-GAN / LaMa", category: .restore, capability: .local, explanation: "手指涂抹后执行像素扩散修补；不是 MI-GAN 或 LaMa 模型。", sample: "scene", operation: .inpaint),
        .init(id: "nafnet", title: "去噪/去模糊", reference: "NAFNet", category: .restore, capability: .local, explanation: "Core Image 降噪；不恢复模型可学习的模糊细节。", sample: "night", operation: .noise),
        .init(id: "real_esrgan", title: "图像超分", reference: "Real-ESRGAN", category: .restore, capability: .approximate, explanation: "Lanczos 插值与锐化；不是模型超分，不生成真实纹理。", sample: "scene", operation: .upscale),
        .init(id: "yolo_detect", title: "目标检测", reference: "YOLO", category: .detect, capability: .approximate, explanation: "Vision 动物识别框（猫/狗），不是通用 YOLO 目标框。", sample: "scene", operation: .animals),
        .init(id: "aesthetic_quality", title: "美学/画质打分", reference: "NIMA / MUSIQ", category: .detect, capability: .local, explanation: "以清晰、曝光、对比度和三分构图启发式评分；非 NIMA/MUSIQ 模型。", sample: "scene", operation: .quality),
        .init(id: "siglip_dinov2", title: "相册检索/相似图", reference: "SigLIP / DINOv2", category: .detect, capability: .local, explanation: "计算颜色和空间亮度特征并排序四张示例图；不是 SigLIP/DINOv2 语义向量。", sample: "scene", operation: .similarity),
        .init(id: "paddleocr_mlkit", title: "OCR / 条码", reference: "PaddleOCR / ML Kit", category: .detect, capability: .native, explanation: "Vision 中英文文字识别与条码扫描；不使用 PaddleOCR。", sample: "scene", operation: .text),
    ]
}
