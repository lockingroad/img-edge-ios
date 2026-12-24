import SwiftUI

struct InteractiveImage: View {
    let image: UIImage
    let mode: Feature.Operation?
    let brushWidth: Double
    @Binding var strokes: [[CGPoint]]
    @Binding var selectedPoint: CGPoint?
    let onPointSelected: () -> Void
    let onStrokeStarted: () -> Void
    let showStrokes: Bool

    var body: some View {
        GeometryReader { geometry in
            let scale = min(geometry.size.width / max(image.size.width, 1),
                            geometry.size.height / max(image.size.height, 1))
            let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            ZStack {
                Image(uiImage: image).resizable().frame(width: size.width, height: size.height)
                if mode == .inpaint && showStrokes {
                    ForEach(strokes.indices, id: \.self) { index in
                        Path { path in
                            guard let first = strokes[index].first else { return }
                            path.move(to: CGPoint(x: first.x * size.width, y: first.y * size.height))
                            for point in strokes[index].dropFirst() {
                                path.addLine(to: CGPoint(x: point.x * size.width, y: point.y * size.height))
                            }
                            if strokes[index].count == 1 {
                                path.addLine(to: CGPoint(x: first.x * size.width+0.1, y: first.y * size.height+0.1))
                            }
                        }
                        .stroke(.red.opacity(0.7), style: StrokeStyle(lineWidth: max(8, brushWidth * min(size.width,size.height) * 0.12), lineCap: .round, lineJoin: .round))
                    }
                }
                if mode == .pointCutout, let selectedPoint {
                    Circle().strokeBorder(.orange, lineWidth: 3).frame(width: 24, height: 24)
                        .position(x: selectedPoint.x * size.width, y: selectedPoint.y * size.height)
                }
            }
            .frame(width: size.width, height: size.height)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                guard mode == .inpaint else { return }
                let point = normalize(value.location, size: size)
                if strokes.isEmpty || !isDrawing { onStrokeStarted(); strokes.append([point]); isDrawing = true }
                else { strokes[strokes.count-1].append(point) }
            }.onEnded { value in
                if mode == .pointCutout {
                    selectedPoint = normalize(value.location, size: size)
                    onPointSelected()
                }
                isDrawing = false
            })
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("图像画布")
            .accessibilityIdentifier("workbenchCanvas")
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(height: 320)
        .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
    }

    @State private var isDrawing = false

    private func normalize(_ point: CGPoint, size: CGSize) -> CGPoint {
        CGPoint(x: min(1,max(0,point.x/max(size.width,1))),
                y: min(1,max(0,point.y/max(size.height,1))))
    }
}
