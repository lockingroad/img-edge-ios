import PhotosUI
import SwiftUI
import UIKit

struct ContentView: View {
    @State private var search = ""
    @State private var category: FeatureCategory?
    @State private var favorites: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "favorites") ?? [])
    @State private var selected: Feature?
    @State private var photo: PhotosPickerItem?
    @State private var original: UIImage?
    @State private var result: ProcessingResult?
    @State private var amount = 0.5
    @State private var busy = false
    @State private var processingID = UUID()
    @State private var error: String?
    @State private var compare = false
    @State private var showFavorites = false
    @State private var showShare = false
    @State private var strokes: [[CGPoint]] = []
    @State private var selectedPoint: CGPoint?
    @State private var backgroundLock = true

    private var filtered: [Feature] {
        FeatureCatalog.all.filter { feature in
            (category == nil || feature.category == category) &&
            (!showFavorites || favorites.contains(feature.id)) &&
            (search.isEmpty || feature.title.localizedCaseInsensitiveContains(search) ||
             feature.reference.localizedCaseInsensitiveContains(search))
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let selected {
                    workbench(selected)
                } else {
                    catalog
                }
            }
            .navigationTitle(selected == nil ? "图像端侧工作台" : "处理工作台")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if selected != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("返回") { self.selected = nil; result = nil; error = nil; compare = false }
                            .accessibilityIdentifier("backToCatalog")
                    }
                }
            }
        }
        .onChange(of: photo) { _, newItem in
            guard let newItem else { return }
            Task {
                defer { photo = nil }
                do {
                    guard let data = try await newItem.loadTransferable(type: Data.self),
                          let image = UIImage(data: data) else {
                        error = "照片导入失败，请选择可读取的图片。"
                        return
                    }
                    original = normalized(image)
                    compare = false
                    strokes = []; selectedPoint = nil
                    run()
                } catch {
                    self.error = "照片导入失败：\(error.localizedDescription)"
                }
            }
        }
        .sheet(isPresented: $showShare) {
            if !busy, let image = result?.image ?? result?.annotation {
                VStack(spacing: 0) {
                    Text("分享处理结果").accessibilityIdentifier("shareSheetTitle")
                    ActivityView(items: [image])
                }
            }
        }
    }

    private var catalog: some View {
        VStack(spacing: 0) {
            HStack {
                Text("26 个 Android 入口 · 6 类原生视觉能力")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button(showFavorites ? "全部" : "收藏") { showFavorites.toggle() }
                    .accessibilityIdentifier("favoritesFilter")
            }.padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    categoryButton("全部", category: nil)
                    ForEach(FeatureCategory.allCases) { item in categoryButton(item.rawValue, category: item) }
                }.padding(.horizontal)
            }.padding(.vertical, 8)
            .accessibilityIdentifier("categoryStrip")
            List(filtered) { feature in
                Button {
                    selected = feature
                    compare = false
                    original = ImageEngine.sampleImage(named: feature.sample)
                    result = nil
                    strokes = []; selectedPoint = nil
                    amount = 0.5
                    error = nil
                    run()
                } label: {
                    HStack(spacing: 12) {
                        Image(uiImage: ImageEngine.sampleImage(named: feature.sample) ?? UIImage())
                            .resizable().scaledToFill().frame(width: 56, height: 56)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(feature.title).font(.headline).foregroundStyle(.primary)
                            Text(feature.capability.rawValue).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            if !favorites.insert(feature.id).inserted { favorites.remove(feature.id) }
                            UserDefaults.standard.set(Array(favorites), forKey: "favorites")
                        } label: {
                            Image(systemName: favorites.contains(feature.id) ? "star.fill" : "star")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityIdentifier("favorite_\(feature.id)")
                    }
                }
                .accessibilityIdentifier("feature_\(feature.id)")
            }
        }
        .searchable(text: $search, prompt: "搜索功能或参考模型")
    }

    private func categoryButton(_ label: String, category candidate: FeatureCategory?) -> some View {
        Button(label) { category = candidate }
            .buttonStyle(.borderedProminent)
            .tint(category == candidate ? .indigo : .gray)
    }

    private func workbench(_ feature: Feature) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(feature.title).font(.title2.bold())
                    Spacer()
                    Text(feature.capability.rawValue).font(.caption)
                        .padding(7).background(.indigo.opacity(0.12), in: Capsule())
                }
                Text("Android 参考：\(feature.reference)").font(.caption).foregroundStyle(.secondary)
                Text(feature.explanation).font(.subheadline)
                    .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                    .background(.orange.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
                if let image = (compare ? original : result?.image ?? result?.annotation ?? original) {
                    InteractiveImage(image: image, mode: feature.operation, brushWidth: amount,
                                     strokes: $strokes, selectedPoint: $selectedPoint,
                                     onPointSelected: { run() }, onStrokeStarted: { result = nil },
                                     showStrokes: result == nil)
                }
                HStack {
                    Text(result?.status ?? (busy ? "正在本机处理…" : "就绪"))
                        .accessibilityIdentifier("processingStatus")
                    Spacer()
                    if busy { ProgressView() }
                }.font(.subheadline)
                if let error { Text(error).foregroundStyle(.red) }
                HStack {
                    PhotosPicker(selection: $photo, matching: .images) {
                        Label("导入照片", systemImage: "photo.on.rectangle")
                    }.accessibilityIdentifier("importPhoto")
                    Button("示例图片") {
                        original = ImageEngine.sampleImage(named: feature.sample)
                        compare = false
                        strokes = []; selectedPoint = nil
                        run()
                    }.accessibilityIdentifier("resetSample")
                    Spacer()
                }.buttonStyle(.bordered)
                if feature.isRunnable {
                    HStack {
                        Text("强度")
                        Slider(value: $amount, in: 0...1)
                            .accessibilityIdentifier("intensitySlider")
                    }
                    if feature.operation == .inpaint {
                        Button("清除涂抹") { strokes = []; result = nil }
                            .accessibilityIdentifier("clearBrush")
                    }
                    if feature.operation == .pointCutout {
                        Text("轻点画面选择需要抠出的区域").font(.caption)
                    }
                    if feature.operation == .bodyWarp {
                        Toggle("锁定背景", isOn: $backgroundLock)
                            .accessibilityIdentifier("backgroundLock")
                    }
                    Button("运行") { run() }
                        .buttonStyle(.borderedProminent)
                        .disabled(busy || original == nil)
                        .accessibilityIdentifier("runFeature")
                    HStack {
                        Toggle("原图对比", isOn: $compare).fixedSize()
                            .accessibilityIdentifier("compareToggle")
                        Spacer()
                        Button("分享/保存") { showShare = true }
                            .disabled(busy || (result?.image == nil && result?.annotation == nil))
                            .accessibilityIdentifier("shareResult")
                    }
                } else {
                    Text("暂不可运行：需经过授权的端侧模型与适配。")
                        .foregroundStyle(.secondary)
                }
                ForEach(Array((result?.details ?? []).enumerated()), id: \.offset) { _, line in
                    Text(line).font(.callout).textSelection(.enabled)
                }
            }.padding()
        }
    }

    private func run() {
        guard let original, let selected, selected.isRunnable else { return }
        let id = UUID()
        processingID = id
        busy = true
        error = nil
        result = nil
        let value = amount
        let point = selectedPoint
        let strokes = strokes
        let locked = backgroundLock
        Task.detached(priority: .userInitiated) {
            do {
                let output = try ImageEngine.process(original, feature: selected, amount: value, point: point, strokes: strokes, lockBackground: locked)
                await MainActor.run {
                    guard processingID == id else { return }
                    result = output; busy = false
                }
            } catch {
                await MainActor.run {
                    guard processingID == id else { return }
                    self.error = "处理失败：\(error.localizedDescription)"; busy = false
                }
            }
        }
    }

    private func normalized(_ image: UIImage) -> UIImage {
        UIGraphicsImageRenderer(size: image.size).image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}

private struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
