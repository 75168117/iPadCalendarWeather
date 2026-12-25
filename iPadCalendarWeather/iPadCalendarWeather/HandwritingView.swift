import SwiftUI
import PencilKit
import UIKit

// MARK: - 手写工具类型

enum CanvasTool: Equatable {
    case pen
    case eraser
    case pan          // 拖动画纸（此时不书写）
}

// MARK: - 长按进入拖动的识别器（按住不动 0.35 秒后进入拖动，不用切换工具）

final class HoldPanGestureRecognizer: UILongPressGestureRecognizer {
    /// 手指刚落下、画布还没开始落笔前回调，用于保存原始 drawing
    var onTouchDown: (() -> Void)?

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        onTouchDown?()
        super.touchesBegan(touches, with: event)
    }
}

// MARK: - PencilKit 画布封装（逻辑坐标宽度固定 480，高度按纸张比例计算，保证再次打开时笔迹位置一致）

struct HandwritingCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    let tool: CanvasTool
    let color: UIColor
    let lineWidth: CGFloat
    let isDrawingEnabled: Bool
    let onReady: (PKCanvasView) -> Void
    /// 长按不动进入拖动状态
    let onHoldPanBegan: () -> Void
    let onHoldPanChanged: (CGSize) -> Void
    let onHoldPanEnded: () -> Void

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear

        let view = PKCanvasView()
        view.drawing = drawing
        view.drawingPolicy = .anyInput
        view.backgroundColor = UIColor(red: 0.973, green: 0.965, blue: 0.941, alpha: 1)
        view.isOpaque = true
        view.delegate = context.coordinator
        view.tool = makeTool()
        view.isUserInteractionEnabled = isDrawingEnabled
        context.coordinator.appliedSignature = signature
        context.coordinator.canvasView = view

        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])

        // 长按手势挂在容器上：进入拖动时可以把画布交互关掉而不影响手势本身持续跟踪
        let hold = HoldPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleHoldPan(_:)))
        hold.minimumPressDuration = 0.35
        hold.allowableMovement = 12
        hold.cancelsTouchesInView = true
        hold.delegate = context.coordinator
        hold.isEnabled = (tool != .pan)
        hold.onTouchDown = { [weak coordinator = context.coordinator] in
            coordinator?.snapshotForHold()
        }
        container.addGestureRecognizer(hold)
        context.coordinator.holdRecognizer = hold

        let ready = onReady
        DispatchQueue.main.async {
            ready(view)
        }
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.parent = self
        guard let view = context.coordinator.canvasView else { return }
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
            // 拖动模式 / 长按进入拖动时关闭画布交互，让手势作用在外层纸张上
            view.isUserInteractionEnabled = isDrawingEnabled
        }
        let shouldEnableHold = (tool != .pan)
        if let hold = context.coordinator.holdRecognizer, hold.isEnabled != shouldEnableHold {
            hold.isEnabled = shouldEnableHold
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

    final class Coordinator: NSObject, PKCanvasViewDelegate, UIGestureRecognizerDelegate {
        var parent: HandwritingCanvas
        var isApplyingDrawing = false
        var appliedSignature = ""
        weak var canvasView: PKCanvasView?
        weak var holdRecognizer: HoldPanGestureRecognizer?
        /// 手指落下时的原始 drawing（长按进入拖动后恢复，避免误画一个点）
        private var holdSnapshot: PKDrawing?
        private var holdStartWindowPoint: CGPoint = .zero

        init(_ parent: HandwritingCanvas) {
            self.parent = parent
        }

        func snapshotForHold() {
            holdSnapshot = canvasView?.drawing
        }

        @objc func handleHoldPan(_ gr: HoldPanGestureRecognizer) {
            guard let canvas = canvasView else { return }
            switch gr.state {
            case .began:
                // 丢弃长按期间画布可能落下的笔迹，恢复到按下前
                if let snap = holdSnapshot {
                    isApplyingDrawing = true
                    canvas.drawing = snap
                    isApplyingDrawing = false
                    if parent.drawing != snap {
                        parent.drawing = snap
                    }
                }
                canvas.isUserInteractionEnabled = false
                holdStartWindowPoint = gr.location(in: nil)
                parent.onHoldPanBegan()
            case .changed:
                // 用窗口坐标算位移（屏幕点），不受画布缩放影响
                let p = gr.location(in: nil)
                parent.onHoldPanChanged(CGSize(width: p.x - holdStartWindowPoint.x,
                                               height: p.y - holdStartWindowPoint.y))
            case .ended, .cancelled, .failed:
                holdSnapshot = nil
                parent.onHoldPanEnded()
            default:
                break
            }
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            if isApplyingDrawing { return }
            let d = canvasView.drawing
            if parent.drawing != d {
                parent.drawing = d
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            true
        }
    }
}

// MARK: - 点阵纸纹理（间距按毫米换算，不同画布尺寸下格子实际大小一致）

struct DotPatternView: View {
    let step: CGFloat

    var body: some View {
        Canvas { context, size in
            let dotSize = step * 0.09
            var y: CGFloat = step / 2
            while y < size.height {
                var x: CGFloat = step / 2
                while x < size.width {
                    let rect = CGRect(x: x - dotSize / 2, y: y - dotSize / 2, width: dotSize, height: dotSize)
                    context.fill(Path(ellipseIn: rect), with: .color(Color.black.opacity(0.1)))
                    x += step
                }
                y += step
            }
        }
    }
}

// MARK: - 画布尺寸预设

struct PaperSizePreset: Identifiable, Equatable {
    let id: String
    let name: String
    let width: CGFloat   // mm
    let height: CGFloat  // mm

    var detail: String {
        "\(Self.mmText(width)) × \(Self.mmText(height)) mm"
    }

    static func mmText(_ v: CGFloat) -> String {
        if abs(v - v.rounded()) < 0.05 { return String(format: "%.0f", v) }
        return String(format: "%.1f", v)
    }
}

enum PaperSizes {
    static let defaultWidth: CGFloat = 210
    static let defaultHeight: CGFloat = 297

    static let all: [PaperSizePreset] = [
        PaperSizePreset(id: "A4", name: "A4（默认）", width: 210, height: 297),
        PaperSizePreset(id: "A3", name: "A3", width: 297, height: 420),
        PaperSizePreset(id: "A5", name: "A5", width: 148, height: 210),
        PaperSizePreset(id: "B5", name: "B5", width: 176, height: 250),
        PaperSizePreset(id: "16K", name: "16 开", width: 185, height: 260),
        PaperSizePreset(id: "Letter", name: "Letter", width: 215.9, height: 279.4)
    ]

    static func label(for width: CGFloat, height: CGFloat) -> String {
        if let p = all.first(where: { abs($0.width - width) < 0.6 && abs($0.height - height) < 0.6 }) {
            return p.id
        }
        return "自定义"
    }
}

// MARK: - 手写编辑界面（全屏，纸张按实际物理尺寸显示）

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
    @State private var showSizeSheet = false
    /// 纸张尺寸（毫米），默认 A4，可修改；修改后保存到该手写记录里
    @State private var paperWidthMM: CGFloat = PaperSizes.defaultWidth
    @State private var paperHeightMM: CGFloat = PaperSizes.defaultHeight
    /// 纸张相对视口中心的位移（进入时居中为 .zero，可上下左右拖动查看整张纸）
    @State private var panOffset: CGSize = .zero
    @State private var dragStartOffset: CGSize = .zero
    /// 书写过程中长按不动进入拖动状态
    @State private var isHoldDragging = false

    /// 逻辑画布宽度固定 480，高度按纸张实际宽高比换算；所有手写文件共用这套坐标
    private let logicalWidth: CGFloat = 480
    private var canvasSize: CGSize {
        CGSize(width: logicalWidth, height: logicalWidth * paperHeightMM / paperWidthMM)
    }
    /// 笔迹实际粗细约 0.85mm（换算成逻辑坐标）
    private var penWidth: CGFloat {
        logicalWidth * (0.85 / paperWidthMM)
    }
    /// 点阵间距实际约 8mm（换算成逻辑坐标）
    private var dotStep: CGFloat {
        logicalWidth * (8.0 / paperWidthMM)
    }
    /// 手写区域外圈再留 10mm 空白，拖动时看到空白与外框就知道到了纸张边缘
    private var marginLogical: CGFloat { logicalWidth * (10.0 / paperWidthMM) }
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
            return "按住拖动可移动纸张 · 点「笔」开始书写"
        }
        return "长按画布不动可拖动页面 · 再点一次「笔」/「橡皮」回到拖动"
    }

    /// 本机屏幕物理像素密度（用于把毫米换算成屏幕上的真实尺寸）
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

    /// 当前画布显示比例：纸张宽度（毫米）× 每毫米屏幕点数 ÷ 逻辑宽度 480
    private var displayScale: CGFloat {
        let pointsPerInch = Self.screenPPI / max(1, UIScreen.main.scale)
        let pointsPerMM = pointsPerInch / 25.4
        return pointsPerMM * paperWidthMM / logicalWidth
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
            // 纸面区域铺满剩余空间：纸张按实际物理尺寸显示，默认居中，可拖动查看整张纸
            GeometryReader { geo in
                let vw = max(160, geo.size.width)
                let vh = max(120, geo.size.height)
                let scale = displayScale
                let paperW = paperOuterSize.width * scale
                let paperH = paperOuterSize.height * scale
                ZStack {
                    deskColor
                    paper(scale: scale,
                          viewport: CGSize(width: vw, height: vh),
                          paper: CGSize(width: paperW, height: paperH))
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
        .sheet(isPresented: $showSizeSheet) {
            CanvasSizeSheet(currentWidth: paperWidthMM,
                            currentHeight: paperHeightMM,
                            onApply: { w, h in applyPaperSize(w, h) })
        }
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
            // 默认即为拖动模式；再点一次已选中的「笔」/「橡皮」回到拖动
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
            toolbarDivider
            toolButton("画布 \(PaperSizes.label(for: paperWidthMM, height: paperHeightMM))", active: false) {
                showSizeSheet = true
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
                .padding(.horizontal, 10)
                .frame(height: 34)
                .background(active ? DayTheme.purple.opacity(0.15) : Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(active ? DayTheme.purple.opacity(0.45) : Color.black.opacity(0.1), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: 纸面（逻辑画布按纸张比例计算，显示时按实际物理尺寸等比缩放，保证笔迹坐标始终一致）

    private func paper(scale: CGFloat, viewport: CGSize, paper: CGSize) -> some View {
        ZStack {
            HandwritingCanvas(drawing: $drawing,
                              tool: tool,
                              color: penColors[min(max(colorIndex, 0), penColors.count - 1)],
                              lineWidth: penWidth,
                              isDrawingEnabled: tool != .pan && !isHoldDragging,
                              onReady: { view in canvasRef = view },
                              onHoldPanBegan: {
                                  dragStartOffset = panOffset
                                  isHoldDragging = true
                              },
                              onHoldPanChanged: { translation in
                                  let raw = CGSize(width: dragStartOffset.width + translation.width,
                                                   height: dragStartOffset.height + translation.height)
                                  panOffset = clampOffset(raw, viewport: viewport, paper: paper)
                              },
                              onHoldPanEnded: {
                                  dragStartOffset = panOffset
                                  isHoldDragging = false
                              })
                .frame(width: canvasSize.width, height: canvasSize.height)
            DotPatternView(step: dotStep)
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

    // MARK: 画布尺寸

    private func applyPaperSize(_ widthMM: CGFloat, _ heightMM: CGFloat) {
        let w = min(max(widthMM, 50), 1000)
        let h = min(max(heightMM, 50), 1000)
        guard abs(w - paperWidthMM) > 0.01 || abs(h - paperHeightMM) > 0.01 else { return }
        let oldH = canvasSize.height
        let newH = logicalWidth * h / w
        if !drawing.strokes.isEmpty, oldH > 1 {
            let sy = newH / oldH
            if abs(sy - 1) > 0.0005 {
                let transform = CGAffineTransform(a: 1, b: 0, c: 0, d: sy, tx: 0, ty: 0)
                let scaled = drawing.applying(transform)
                drawing = scaled
                canvasRef?.drawing = scaled
            }
        }
        paperWidthMM = w
        paperHeightMM = h
        panOffset = .zero
        dragStartOffset = .zero
    }

    // MARK: 读写

    private func loadIfNeeded() {
        guard !loaded else { return }
        loaded = true
        guard let note = existing else { return }
        if let w = note.canvasWidthMM, let h = note.canvasHeightMM, w >= 50, h >= 50 {
            paperWidthMM = CGFloat(w)
            paperHeightMM = CGFloat(h)
        }
        guard let data = try? Data(contentsOf: DayItemsStore.shared.noteDrawingURL(note)),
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
                                  dateKey: dateKey,
                                  canvasWidthMM: Double(paperWidthMM),
                                  canvasHeightMM: Double(paperHeightMM))
        onSaved(note)
    }

    private func makeThumbnailPNG() -> Data? {
        // 缩略图宽度 240，高度按当前画布比例计算
        let ratio = canvasSize.height / max(1, canvasSize.width)
        let size = CGSize(width: 240, height: (240 * ratio).rounded())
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

// MARK: - 画布大小设置面板

struct CanvasSizeSheet: View {
    let currentWidth: CGFloat
    let currentHeight: CGFloat
    let onApply: (CGFloat, CGFloat) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var customW = ""
    @State private var customH = ""
    @State private var errorText: String?

    private var currentLabel: String {
        "\(PaperSizePreset.mmText(currentWidth)) × \(PaperSizePreset.mmText(currentHeight)) mm"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("画布大小")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Spacer(minLength: 8)
                Button {
                    dismiss()
                } label: {
                    Text("完成")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(DayTheme.blue)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(DayTheme.bg)
            Rectangle().fill(DayTheme.line).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("当前：\(currentLabel)")
                        .font(.system(size: 13))
                        .foregroundColor(DayTheme.text2)
                        .padding(.top, 4)

                    Text("标准尺寸")
                        .font(.system(size: 12, weight: .bold))
                        .kerning(0.4)
                        .foregroundColor(DayTheme.text2)

                    DayCard {
                        ForEach(Array(PaperSizes.all.enumerated()), id: \.element.id) { idx, preset in
                            presetRow(preset)
                            if idx < PaperSizes.all.count - 1 { DayDivider() }
                        }
                    }

                    Text("自定义尺寸（毫米）")
                        .font(.system(size: 12, weight: .bold))
                        .kerning(0.4)
                        .foregroundColor(DayTheme.text2)
                        .padding(.top, 4)

                    DayCard {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack(spacing: 10) {
                                Text("宽")
                                    .font(.system(size: 13))
                                    .foregroundColor(DayTheme.text2)
                                TextField("210", text: $customW)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 15))
                                    .foregroundColor(DayTheme.text)
                                    .padding(.horizontal, 10)
                                    .frame(height: 38)
                                    .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(DayTheme.cardBorder, lineWidth: 1))
                                Text("×")
                                    .font(.system(size: 14))
                                    .foregroundColor(DayTheme.text3)
                                Text("高")
                                    .font(.system(size: 13))
                                    .foregroundColor(DayTheme.text2)
                                TextField("297", text: $customH)
                                    .keyboardType(.decimalPad)
                                    .font(.system(size: 15))
                                    .foregroundColor(DayTheme.text)
                                    .padding(.horizontal, 10)
                                    .frame(height: 38)
                                    .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
                                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(DayTheme.cardBorder, lineWidth: 1))
                                Button {
                                    applyCustom()
                                } label: {
                                    Text("应用")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 16)
                                        .frame(height: 38)
                                        .background(DayTheme.blue, in: RoundedRectangle(cornerRadius: 9))
                                }
                                .buttonStyle(.plain)
                            }
                            if let err = errorText {
                                Text(err)
                                    .font(.system(size: 12))
                                    .foregroundColor(DayTheme.red)
                            }
                            Text("可输入 50–1000 之间的数字；修改后手写内容会按新画布等比适配。")
                                .font(.system(size: 11.5))
                                .foregroundColor(DayTheme.text3)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
                .frame(maxWidth: 620)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background(DayTheme.background.ignoresSafeArea())
        .preferredColorScheme(.light)
        .onAppear {
            customW = PaperSizePreset.mmText(currentWidth)
            customH = PaperSizePreset.mmText(currentHeight)
        }
    }

    private func presetRow(_ preset: PaperSizePreset) -> some View {
        let selected = abs(preset.width - currentWidth) < 0.6 && abs(preset.height - currentHeight) < 0.6
        return Button {
            onApply(preset.width, preset.height)
            dismiss()
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(preset.name)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DayTheme.text)
                    Text(preset.detail)
                        .font(.system(size: 12))
                        .foregroundColor(DayTheme.text3)
                }
                Spacer(minLength: 8)
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundColor(DayTheme.blue)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func applyCustom() {
        let wStr = customW.trimmingCharacters(in: .whitespacesAndNewlines)
        let hStr = customH.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let w = Double(wStr), let h = Double(hStr) else {
            errorText = "请输入有效的宽度和高度（毫米）"
            return
        }
        guard w >= 50, w <= 1000, h >= 50, h <= 1000 else {
            errorText = "宽度和高度需在 50–1000 毫米之间"
            return
        }
        errorText = nil
        onApply(CGFloat(w), CGFloat(h))
        dismiss()
    }
}
