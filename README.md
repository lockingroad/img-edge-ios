# img-edge-ios

原生 SwiftUI 离线图像工作台，对照 [image-slytherin Android 项目](https://github.com/lockingroad/image-slytherin) 的 26 个入口。最低 iOS 17；**不依赖云端推理，也不随包附带第三方模型权重**。入口分成 Vision 原生、本地图像算法、近似体验与需要额外模型四种，详情页明确说明实际运行的能力。

## 使用

1. 用 Xcode 15 或更新版本打开 `img-edge-ios.xcodeproj`，选择共享 `ImgEdge` scheme 和 iOS 17+ 模拟器或已配置签名的真机。
2. 运行 App；从功能目录筛选/搜索，打开示例图，或用“导入照片”选择图片，调整强度并点“运行”。开启“原图对比”可切换视图，用“分享/保存”导出图像或系统分享。
3. `Product > Test` 运行单元测试与 UI 测试。命令行：`xcodebuild test -project img-edge-ios.xcodeproj -scheme ImgEdge -destination 'platform=iOS Simulator,name=iPhone 16' CODE_SIGNING_ALLOWED=NO`。

## Android 功能对照

| Android 能力 | iOS 实现 | 边界 |
| --- | --- | --- |
| 人脸检测、关键点、入库 ROI | `VNDetectFaceLandmarksRequest`、人脸裁剪 | 无 478 点网格、身份嵌入或聚类；面部语义分割需要模型 |
| 人像与通用前景抠图 | `VNGeneratePersonSegmentationRequest`、`VNGenerateForegroundInstanceMaskRequest` | 不区分皮肤/头发/天空等类别；没有 SAM 点提示 |
| 姿态与手部 | `VNDetectHumanBodyPoseRequest` | 当前只展示人体关键点；手势和体态形变需要另行实现 |
| 光影/调色/修复增强 | Core Image 曝光、对比度、白平衡、降噪、模糊、Lanczos 放大 | 不等同 HDRNet、NAFNet、Depth Anything 或 Real-ESRGAN 模型超分；修补和瘦身入口禁用 |
| 检测与检索 | `VNRecognizeAnimalsRequest`、`VNClassifyImageRequest` | 只检测猫狗，不是通用 YOLO；图片标签不等同相似图检索或美学打分 |
| OCR 与条码 | `VNRecognizeTextRequest`（简体中文/英文）、`VNDetectBarcodesRequest` | 不使用 PaddleOCR |

所有处理使用本地图片，检测与 OCR 在设备端执行。四张示例图来自 Android 参考仓库，保留原文件名。要接入其余模型，应先核对模型授权、权重与 iOS 推理格式，再选择 Core ML 转换及性能验证；不得把近似图像算法标为模型输出。

## 构建与签名

CI 在 macOS 模拟器执行 `xcodebuild test`，并将未签名模拟器 `.app` 打包为 artifact；它只可通过 `xcrun simctl install booted ImgEdge.app` 安装到模拟器。**真机安装包/TestFlight 需要团队提供 Apple Developer Team、Bundle ID、签名证书及分发权限，并批准上架/测试人员分发。**本仓库不存放证书或密钥。Linux 上无法执行 Xcode 构建和 UI 测试。

项目文件由 `python3 generate_project.py` 生成，添加/移除源码时需同步其中的文件清单后重新生成。此脚本无需 Xcode，但不能替代 macOS 编译验证。
