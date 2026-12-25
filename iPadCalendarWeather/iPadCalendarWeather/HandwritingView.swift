import SwiftUI
import PencilKit
import UIKit

// MARK: - 手写工具类型

enum CanvasTool: Equatable {
    case pen
    case eraser
    case pan          // 拖动画纸（此时不书写）
}

// MARK: - PencilKit 画布封装（逻辑坐标固定为 A4 比例，保证再次打开时笔迹位置一致）

struct HandwritingCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    let tool: CanvasTool
    let color: UIColor
    let lineWidth: CGFloat
    let isDrawingEnabled: Bool
    let onReady: (PKCanvasView) -> Void

    func makeUIView(context: Context) -> PKCanvasView {
        let view = PKCanvasView()
        view.drawing = drawing
        view.drawingPolicy = .anyInput
        view.backgroundColor = UIColor(red: 0.973, green: 0.965, blue: 0.941, alpha: 1)
        view.isOpaque = true
        view.delegate = context.coordinator
        view.tool = makeTool()
        view.isUserInteractionEnabled = isDrawingEnabled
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
        if view.isUserInteractionEnabled != isDrawingEnabled {
            // 拖动模式下关闭画布交互，让手势作用在外层纸张上
            view.isUserInteractionEnabled = isDrawingEnabled
        }
    }

    private var signature: String {
        switch tool {
        case .pen:    return "pen-\(color.hashValue)-\(lineWidth)"
        case .eraser: return "eraser"
        case .pan:    return "pan"
        }
    }

    private func makeTool() -> PKTool {
        switch tool {
        case .pen, .pan:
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
    @State private var tool: CanvasTool = .pan
    @State private var colorIndex = 0
    @State private var canvasRef: PKCanvasView?
    @State private var showNamePrompt = false
    @State private var draftName = ""
    /// 纸张相对视口中心的位移（进入时居中为 .zero，可上下左右拖动查看整张实际大小的 A4 纸）
    @State private var panOffset: CGSize = .zero
    @State private var dragStartOffset: CGSize = .zero

    /// A4 逻辑纸张（宽 480，高 480 × 297 / 210 ≈ 679），所有手写文件共用这套坐标
    private let canvasSize = CGSize(width: 480, height: 679)
    /// 逻辑坐标 480 对应实际 210mm，笔迹约 0.85mm 粗
    private let penWidth: CGFloat = 2.0
    /// 手写区域（210mm × 297mm）外圈再留 10mm 空白，拖动时看到空白与外框就知道到了纸张边缘
    private var marginLogical: CGFloat { canvasSize.width * (10.0 / 210.0) }
    private var paperOuterSize: CGSize {
        CGSize(width: canvasSize.width + marginLogical * 2,
               height: canvasSize.height + marginLogical * 2)
    }
    /// 纸张边缘以外全部是白色
    private let deskColor = Color.white
    private let paperEdge = Color(red: 0.42, green: 0.40, blue: 0.36)
    /// 可选笔色（浅色纸面上都能清晰显示）
    private let penColors: [UIColor] = [
        UIColor(red: 0.122, green: 0.161, blue: 0.220, alpha: 1),   // 墨黑
        UIColor(red: 0.420, green: 0.447, blue: 0.502, alpha: 1),   // 深灰
        UIColor(red: 0.863, green: 0.149, blue: 0.149, alpha: 1),   // 红
        UIColor(red: 0.918, green: 0.345, blue: 0.047, alpha: 1),   // 橙
        UIColor(red: 0.792, green: 0.541, blue: 0.016, alpha: 1),   // 赭黄
        UIColor(red: 0.086, green: 0.639, blue: 0.290, alpha: 1),   // 绿
        UIColor(red: 0.145, green: 0.388, blue: 0.922, alpha: 1),   // 蓝
        UIColor(red: 0.486, green: 0.227, blue: 0.929, alpha: 1),   // 紫
        UIColor(red: 0.573, green: 0.251, blue: 0.055, alpha: 1)    // 棕
    ]

    private var dateKey: String { DayFormat.dateKey(date) }
    private var defaultName: String {
        existing?.title ?? DayItemsStore.shared.nextNoteTitle(on: dateKey)
    }

    private var hintText: String {
        if tool == .pan {
            return "当前默认拖动模式：按住可上下左右移动 A4 纸（四周留 10mm 空白到边缘）· 点「笔」开始书写"
        }
        return "A4 实际大小 · 再点一次「笔」/「橡皮」可回到拖动"
    }

    /// 本机屏幕物理像素密度（用于把 A4 的 210mm × 297mm 换算成屏幕上的真实尺寸）
    private static var screenPPI: CGFloat {
        var info = utsname()
        uname(&info)
        let machine = withUnsafePointer(to: &info.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) { String(cString: $0) }
        }
        // iPad mini 全系为 326 ppi，其余 iPad 为 264 ppi
        let miniIDs: Set<String> = [
            "iPad2,5", "iPad2,6", "iPad2,7",
            "iPad4,4", "iPad4,5", "iPad4,6",
            "iPad5,1", "iPad5,2",
            "iPad11,1", "iPad11,2",
            "iPad14,1", "iPad14,2",
            "iPad16,1", "iPad16,2"
        ]
        return miniIDs.contains(machine) ? 326 : 264
    }

    /// A4 纸在屏幕上的实际显示比例：210mm / 25.4 × 每英寸点数 ÷ 逻辑宽度 480
    private var actualA4Scale: CGFloat {
        let pointsPerInch = Self.screenPPI / max(1, UIScreen.main.scale)
        let a4WidthPoints = 210.0 / 25.4 * pointsPerInch
        return a4WidthPoints / canvasSize.width
    }

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: existing == nil ? "手写" : "编辑手写", backTitle: "返回", onBack: onBack) {
                HStack(spacing: 10) {
                    // 原底部提示挪到右上角（保存按钮左侧）
                    Text(hintText)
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
            // 纸面区域铺满剩余空间：A4 按实际物理大小（210mm × 297mm）显示，默认居中，可拖动查看整张纸
            GeometryReader { geo in
                let vw = max(160, geo.size.width)
                let vh = max(120, geo.size.height)
                let scale = actualA4Scale
                let paperW = paperOuterSize.width * scale
                let paperH = paperOuterSize.height * scale
                ZStack {
                    deskColor
                    paper(scale: scale)
                        .offset(x: panOffset.width, y: panOffset.height)
                }
                .frame(width: vw, height: vh)
                .clipped()
                .contentShape(Rectangle())
                .gesture(panGesture(viewport: CGSize(width: vw, height: vh),
                                    paper: CGSize(width: paperW, height: paperH)),
                         including: tool == .pan ? .all : .none)
                .onChange(of: geo.size) { _ in
                    // 旋转 / 尺寸变化后回到居中
                    panOffset = .zero
                    dragStartOffset = .zero
                }
                .onChange(of: tool) { newValue in
                    // 切换工具时若拖动中，结束时保持当前位置
                    if newValue != .pan { dragStartOffset = panOffset }
                }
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
            // 默认即为拖动模式（不再单独放「拖动」按钮）；再点一次已选中的「笔」/「橡皮」回到拖动
            toolButton("笔", active: tool == .pen) { tool = (tool == .pen ? .pan : .pen) }
            toolButton("橡皮", active: tool == .eraser) { tool = (tool == .eraser ? .pan : .eraser) }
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

    // MARK: 纸面（A4 比例逻辑画布，显示时等比缩放，保证笔迹坐标始终一致）

    private func paper(scale: CGFloat) -> some View {
        ZStack {
            HandwritingCanvas(drawing: $drawing,
                              tool: tool,
                              color: penColors[min(max(colorIndex, 0), penColors.count - 1)],
                              lineWidth: penWidth,
                              isDrawingEnabled: tool != .pan,
                              onReady: { view in canvasRef = view })
                .frame(width: canvasSize.width, height: canvasSize.height)
            DotPatternView()
                .frame(width: canvasSize.width, height: canvasSize.height)
                .allowsHitTesting(false)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        // 手写区域四周加 10mm 空白，作为到边缘的提示
        .padding(marginLogical)
        .background(Color(red: 0.973, green: 0.965, blue: 0.941))
        .scaleEffect(scale)
        .frame(width: paperOuterSize.width * scale, height: paperOuterSize.height * scale)
        // 纸张边缘：一圈清晰的描边，边缘外是白色桌面
        .overlay(
            Rectangle()
                .stroke(paperEdge.opacity(0.75), lineWidth: 1.5)
        )
        .overlay(
            Rectangle()
                .stroke(Color.white.opacity(0.9), lineWidth: 0.5)
                .padding(2)
        )
        .shadow(color: .black.opacity(0.20), radius: 14, y: 6)
    }

    // MARK: 拖动画纸（把位移限制在能看到纸张边缘的范围内）

    private func panGesture(viewport: CGSize, paper: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                let raw = CGSize(width: dragStartOffset.width + value.translation.width,
                                 height: dragStartOffset.height + value.translation.height)
                panOffset = clampOffset(raw, viewport: viewport, paper: paper)
            }
            .onEnded { value in
                let raw = CGSize(width: dragStartOffset.width + value.translation.width,
                                 height: dragStartOffset.height + value.translation.height)
                panOffset = clampOffset(raw, viewport: viewport, paper: paper)
                dragStartOffset = panOffset
            }
    }

    private func clampOffset(_ o: CGSize, viewport: CGSize, paper: CGSize) -> CGSize {
        // 纸比视口大时与其差的一半为界（拖到纸张边缘贴住视口）；纸比视口小时可拖到贴边
        let maxX = abs(paper.width - viewport.width) / 2
        let maxY = abs(paper.height - viewport.height) / 2
        return CGSize(width: min(max(o.width, -maxX), maxX),
                      height: min(max(o.height, -maxY), maxY))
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
        // 缩略图也按 A4 比例（240 × 340）
        let size = CGSize(width: 240, height: 340)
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
