import SwiftUI
import PencilKit
import UIKit

// MARK: - 手写工具类型

enum CanvasTool {
    case pen
    case eraser
}

// MARK: - PencilKit 画布封装（固定 480x360 逻辑尺寸，保证再次打开时笔迹位置一致）

struct HandwritingCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    let tool: CanvasTool
    let color: UIColor
    let lineWidth: CGFloat
    let onReady: (PKCanvasView) -> Void

    func makeUIView(context: Context) -> PKCanvasView {
        let view = PKCanvasView()
        view.drawing = drawing
        view.drawingPolicy = .anyInput
        view.backgroundColor = UIColor(red: 0.973, green: 0.965, blue: 0.941, alpha: 1)
        view.isOpaque = true
        view.delegate = context.coordinator
        view.tool = makeTool()
        context.coordinator.appliedSignature = signature
        let ready = onReady
        DispatchQueue.main.async {
            ready(view)
        }
        return view
    }

    func updateUIView(_ view: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        if !context.coordinator.isApplyingDrawing, view.drawing != drawing {
            context.coordinator.isApplyingDrawing = true
            view.drawing = drawing
            context.coordinator.isApplyingDrawing = false
        }
        if context.coordinator.appliedSignature != signature {
            view.tool = makeTool()
            context.coordinator.appliedSignature = signature
        }
    }

    private var signature: String {
        switch tool {
        case .pen:    return "pen-\(color.hashValue)-\(lineWidth)"
        case .eraser: return "eraser"
        }
    }

    private func makeTool() -> PKTool {
        switch tool {
        case .pen:
            return PKInkingTool(.pen, color: color, width: lineWidth)
        case .eraser:
            return PKEraserTool(.vector)
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: HandwritingCanvas
        var isApplyingDrawing = false
        var appliedSignature = ""

        init(_ parent: HandwritingCanvas) {
            self.parent = parent
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            if isApplyingDrawing { return }
            let d = canvasView.drawing
            if parent.drawing != d {
                parent.drawing = d
            }
        }
    }
}

// MARK: - 点阵纸纹理

struct DotPatternView: View {
    var body: some View {
        Canvas { context, size in
            let step: CGFloat = 18
            var y: CGFloat = 9
            while y < size.height {
                var x: CGFloat = 9
                while x < size.width {
                    let rect = CGRect(x: x - 0.8, y: y - 0.8, width: 1.6, height: 1.6)
                    context.fill(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.1)))
                    x += step
                }
                y += step
            }
        }
    }
}

// MARK: - 手写编辑界面（全屏，纸面按可用空间等比放大）

struct HandwritingView: View {
    let date: Date
    let existing: DayNote?
    let onBack: () -> Void
    let onSaved: (DayNote) -> Void

    @State private var drawing = PKDrawing()
    @State private var loaded = false
    @State private var tool: CanvasTool = .pen
    @State private var colorIndex = 0
    @State private var canvasRef: PKCanvasView?
    @State private var showNamePrompt = false
    @State private var draftName = ""

    private let canvasSize = CGSize(width: 480, height: 360)
    private let penWidth: CGFloat = 4
    private let penColors: [UIColor] = [
        UIColor(red: 0.122, green: 0.161, blue: 0.220, alpha: 1),   // 墨黑
        UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1),   // 红
        UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1)    // 蓝
    ]

    private var dateKey: String { DayFormat.dateKey(date) }
    private var defaultName: String {
        existing?.title ?? DayItemsStore.shared.nextNoteTitle(on: dateKey)
    }

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: existing == nil ? "手写" : "编辑手写", backTitle: "返回", onBack: onBack) {
                HStack(spacing: 10) {
                    // 原底部提示挪到右上角（保存按钮左侧）
                    Text("保存后可随时点开再次编辑 · 手写内容与当天日期绑定")
                        .font(.system(size: 11.5))
                        .foregroundColor(DayTheme.text3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Button {
                        promptSave()
                    } label: {
                        Text("保存")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(DayTheme.blue)
                            .padding(.vertical, 6)
                            .padding(.leading, 6)
                    }
                    .buttonStyle(.plain)
                }
            }
            toolbar
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 8)
            // 手写纸面铺满剩余区域：左右到屏幕两端，下方到屏幕底边
            GeometryReader { geo in
                let w = max(160, geo.size.width)
                let h = max(120, geo.size.height)
                paper(scaleX: w / canvasSize.width, scaleY: h / canvasSize.height)
                    .frame(width: w, height: h)
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear { loadIfNeeded() }
        .alert("保存手写文件", isPresented: $showNamePrompt) {
            TextField("文件名", text: $draftName)
            Button("取消", role: .cancel) { }
            Button("保存") { performSave() }
        } message: {
            Text("给这份手写起个名字（默认：\(defaultName)），保存后可以在当天手写文件列表里继续编辑。")
        }
    }

    // MARK: 工具栏

    private var toolbar: some View {
        HStack(spacing: 8) {
            toolButton("笔", active: tool == .pen) { tool = .pen }
            toolButton("橡皮", active: tool == .eraser) { tool = .eraser }
            toolbarDivider
            ForEach(Array(penColors.enumerated()), id: \.offset) { idx, c in
                Button {
                    colorIndex = idx
                    tool = .pen
                } label: {
                    Circle()
                        .fill(Color(uiColor: c))
                        .frame(width: 22, height: 22)
                        .overlay(
                            Circle().stroke(tool == .pen && colorIndex == idx
                                            ? Color(red: 0.114, green: 0.114, blue: 0.114).opacity(0.85)
                                            : Color.black.opacity(0.16),
                                            lineWidth: 2)
                        )
                }
                .buttonStyle(.plain)
            }
            toolbarDivider
            toolButton("撤销", active: false) {
                canvasRef?.undoManager?.undo()
            }
            toolButton("清空", active: false) {
                clearCanvas()
            }
            Spacer(minLength: 0)
        }
    }

    private var toolbarDivider: some View {
        Rectangle()
            .fill(Color.black.opacity(0.12))
            .frame(width: 1, height: 20)
    }

    private func toolButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(active ? DayTheme.purpleSoft : DayTheme.text2)
                .padding(.horizontal, 12)
                .frame(height: 34)
                .background(active ? DayTheme.purple.opacity(0.15) : Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(active ? DayTheme.purple.opacity(0.45) : Color.black.opacity(0.1), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: 纸面（逻辑画布 480x360，按可用空间等比缩放，保证笔迹坐标始终一致）

    /// 逻辑画布固定 480x360（保证再次打开时笔迹坐标一致），
    /// 显示时按可用空间横向/纵向铺满（等比或非等比缩放都只影响显示，不影响落笔坐标）
    private func paper(scaleX: CGFloat, scaleY: CGFloat) -> some View {
        ZStack {
            Color(red: 0.973, green: 0.965, blue: 0.941)
            ZStack {
                HandwritingCanvas(drawing: $drawing,
                                  tool: tool,
                                  color: penColors[min(max(colorIndex, 0), penColors.count - 1)],
                                  lineWidth: penWidth,
                                  onReady: { view in canvasRef = view })
                    .frame(width: canvasSize.width, height: canvasSize.height)
                DotPatternView()
                    .frame(width: canvasSize.width, height: canvasSize.height)
                    .allowsHitTesting(false)
            }
            .frame(width: canvasSize.width, height: canvasSize.height)
            .scaleEffect(x: scaleX, y: scaleY)
        }
        .frame(width: canvasSize.width * scaleX, height: canvasSize.height * scaleY)
        .clipped()
        .overlay(
            Rectangle()
                .fill(Color.black.opacity(0.12))
                .frame(height: 1)
                .allowsHitTesting(false),
            alignment: .top
        )
    }

    // MARK: 读写

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let note = existing,
              let data = try? Data(contentsOf: DayItemsStore.shared.noteDrawingURL(note)),
              let saved = try? PKDrawing(data: data) else { return }
        drawing = saved
    }

    private func clearCanvas() {
        drawing = PKDrawing()
        canvasRef?.drawing = PKDrawing()
    }

    /// 点「保存」先弹文件名输入框（预填默认名字）
    private func promptSave() {
        draftName = defaultName
        showNamePrompt = true
    }

    private func performSave() {
        let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = trimmed.isEmpty ? defaultName : trimmed
        let store = DayItemsStore.shared
        let data = drawing.dataRepresentation()
        let thumb = drawing.strokes.isEmpty ? nil : makeThumbnailPNG()
        let note = store.saveNote(title: title,
                                  drawingData: data,
                                  thumbData: thumb,
                                  existing: existing,
                                  dateKey: dateKey)
        onSaved(note)
    }

    private func makeThumbnailPNG() -> Data? {
        let size = CGSize(width: 240, height: 180)
        let scaled = drawing.image(from: CGRect(origin: .zero, size: canvasSize), scale: 0.5)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let composed = renderer.image { ctx in
            UIColor(red: 0.973, green: 0.965, blue: 0.941, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            scaled.draw(in: CGRect(origin: .zero, size: size))
        }
        return composed.pngData()
    }
}
