import SwiftUI
import PencilKit
import UIKit

// MARK: - 手写工具类型

enum CanvasTool: Equatable {
    case pen
    case eraser
    case pan          // 拖动画纸（此时不书写）
}

// MARK: - 手指拖拽纸张的识别器（只接收手指触摸，Apple Pencil 交给 PencilKit 书写/擦除）

final class FingerPanGestureRecognizer: UIPanGestureRecognizer {}

// MARK: - 手写笔活动观察器（只观察 Apple Pencil 是否接触屏幕，不拦截、不取消、不延迟任何触摸）

final class PencilActivityObserver: UIGestureRecognizer {
    var onActiveChanged: ((Bool) -> Void)?
    private var activePencils: [UITouch] = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        let pencils = touches.filter { $0.type == .pencil }
        guard !pencils.isEmpty else { return }
        let wasEmpty = activePencils.isEmpty
        for t in pencils where !activePencils.contains(where: { $0 === t }) {
            activePencils.append(t)
        }
        if wasEmpty && !activePencils.isEmpty { onActiveChanged?(true) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        removePencils(touches)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        removePencils(touches)
    }

    private func removePencils(_ touches: Set<UITouch>) {
        let pencils = touches.filter { $0.type == .pencil }
        guard !pencils.isEmpty else { return }
        activePencils.removeAll { t in pencils.contains(where: { $0 === t }) }
        if activePencils.isEmpty { onActiveChanged?(false) }
    }
}

// MARK: - 笔的类型（圆珠笔 / 钢笔 / 铅笔 / 毛笔），每种有默认粗细，可各自调节

enum PenType: String, CaseIterable, Identifiable {
    case ballpoint
    case fountain
    case pencil
    case brush

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ballpoint: return "圆珠笔"
        case .fountain:  return "钢笔"
        case .pencil:    return "铅笔"
        case .brush:     return "毛笔"
        }
    }

    /// 对应的 PencilKit 笔尖类型
    var inkType: PKInkingTool.InkType {
        switch self {
        case .ballpoint: return .pen
        case .fountain:
            if #available(iOS 17.0, *) { return .fountainPen }
            return .pen
        case .pencil: return .pencil
        case .brush:  return .marker
        }
    }

    /// 默认粗细（毫米）
    var defaultWidthMM: CGFloat {
        switch self {
        case .ballpoint: return 0.6
        case .fountain:  return 0.9
        case .pencil:    return 1.0
        case .brush:     return 3.2
        }
    }

    var minWidthMM: CGFloat {
        switch self {
        case .ballpoint: return 0.3
        case .fountain:  return 0.4
        case .pencil:    return 0.5
        case .brush:     return 1.5
        }
    }

    var maxWidthMM: CGFloat {
        switch self {
        case .ballpoint: return 1.6
        case .fountain:  return 2.6
        case .pencil:    return 2.6
        case .brush:     return 8.0
        }
    }

    static func widthKey(_ type: PenType) -> String { "hw.penWidth." + type.rawValue }

    static let penTypeKey = "hw.penType"

    /// 上次调节过的粗细（未调节过用默认值），限制在各自范围内
    static func storedWidthMM(_ type: PenType) -> CGFloat {
        let v = UserDefaults.standard.double(forKey: widthKey(type))
        guard v > 0 else { return type.defaultWidthMM }
        return min(max(CGFloat(v), type.minWidthMM), type.maxWidthMM)
    }
}

// MARK: - PencilKit 画布封装（逻辑坐标宽度固定 480，高度按纸张比例计算，保证再次打开时笔迹位置一致）

struct HandwritingCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    let tool: CanvasTool
    let inkType: PKInkingTool.InkType
    let color: UIColor
    let lineWidth: CGFloat
    let isDrawingEnabled: Bool
    let onReady: (PKCanvasView) -> Void
    /// 长按不动进入拖动状态
    let onHoldPanBegan: () -> Void
    let onHoldPanChanged: (CGSize) -> Void
    let onHoldPanEnded: () -> Void
    /// 手写笔正在书写（含短暂停顿缓冲）状态变化：用于屏蔽手/衣服等非手写笔接触引起的拖动、缩放
    let onPencilSuppressionChanged: (Bool) -> Void

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear

        let view = PKCanvasView()
        view.drawing = drawing
        // 仅接受 Apple Pencil 轨迹，手掌/手指接触屏幕不产生笔迹（系统级掌拒）
        view.drawingPolicy = .pencilOnly
        // 禁止 PKCanvasView 自身的滚动/缩放响应，避免手和衣服接触时画面被移动
        view.isScrollEnabled = false
        view.minimumZoomScale = 1
        view.maximumZoomScale = 1
        view.pinchGestureRecognizer?.isEnabled = false
        view.backgroundColor = .white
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

        // 手指拖拽手势挂在容器上：只识别手指（.finger），Apple Pencil 交给画布书写/擦除
        let fingerPan = FingerPanGestureRecognizer(target: context.coordinator,
                                                   action: #selector(Coordinator.handleFingerPan(_:)))
        fingerPan.minimumNumberOfTouches = 1
        fingerPan.maximumNumberOfTouches = 1
        fingerPan.cancelsTouchesInView = false
        fingerPan.delegate = context.coordinator
        fingerPan.isEnabled = (tool != .pan)
        container.addGestureRecognizer(fingerPan)
        context.coordinator.fingerPanRecognizer = fingerPan

        // 观察手写笔是否接触屏幕：书写期间及短暂缓冲期内屏蔽手指/手掌/衣服的拖动、缩放响应
        let pencilObserver = PencilActivityObserver(target: nil, action: nil)
        pencilObserver.cancelsTouchesInView = false
        pencilObserver.delaysTouchesBegan = false
        pencilObserver.delaysTouchesEnded = false
        pencilObserver.delegate = context.coordinator
        pencilObserver.onActiveChanged = { [weak coordinator = context.coordinator] active in
            coordinator?.setPencilActive(active)
        }
        container.addGestureRecognizer(pencilObserver)
        context.coordinator.pencilObserver = pencilObserver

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
        let shouldEnableFingerPan = (tool != .pan) && !context.coordinator.isPencilSuppressed
        if let fingerPan = context.coordinator.fingerPanRecognizer,
           fingerPan.isEnabled != shouldEnableFingerPan {
            fingerPan.isEnabled = shouldEnableFingerPan
        }
    }

    private var signature: String {
        switch tool {
        case .pen:    return "pen-\(String(describing: inkType))-\(color.hashValue)-\(lineWidth)"
        case .eraser: return "eraser"
        case .pan:    return "pan"
        }
    }

    private func makeTool() -> PKTool {
        switch tool {
        case .pen, .pan:
            return PKInkingTool(inkType, color: color, width: lineWidth)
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
        weak var fingerPanRecognizer: FingerPanGestureRecognizer?
        weak var pencilObserver: PencilActivityObserver?
        private var panStartWindowPoint: CGPoint = .zero
        /// 手写笔正在书写（或刚抬起处于缓冲期）：期间屏蔽手/衣服等非手写笔触摸响应
        private(set) var isPencilSuppressed = false
        private var pencilReleaseWork: DispatchWorkItem?
        /// 手写笔抬笔后的缓冲时间，避免连续书写间隙手掌轻微移动误触拖动/缩放
        private let pencilGracePeriod: TimeInterval = 0.8

        init(_ parent: HandwritingCanvas) {
            self.parent = parent
        }

        func setPencilActive(_ active: Bool) {
            pencilReleaseWork?.cancel()
            pencilReleaseWork = nil
            if active {
                setPencilSuppressed(true)
            } else {
                let work = DispatchWorkItem { [weak self] in
                    self?.setPencilSuppressed(false)
                }
                pencilReleaseWork = work
                DispatchQueue.main.asyncAfter(deadline: .now() + pencilGracePeriod, execute: work)
            }
        }

        private func setPencilSuppressed(_ value: Bool) {
            guard isPencilSuppressed != value else { return }
            isPencilSuppressed = value
            let shouldEnableFingerPan = (parent.tool != .pan) && !value
            if let fingerPan = fingerPanRecognizer {
                if value {
                    // 若手指正拖着纸张，立即中断，避免写字时纸张被手/衣服带走
                    let wasActive = fingerPan.state == .began || fingerPan.state == .changed
                    fingerPan.isEnabled = false
                    if wasActive { parent.onHoldPanEnded() }
                } else if fingerPan.isEnabled != shouldEnableFingerPan {
                    fingerPan.isEnabled = shouldEnableFingerPan
                }
            }
            let notify = parent.onPencilSuppressionChanged
            DispatchQueue.main.async {
                notify(value)
            }
        }

        /// 只让手指等非手写笔触摸拖动画纸；手写笔书写期间屏蔽手指/手掌/衣服
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldReceive touch: UITouch) -> Bool {
            if gestureRecognizer is FingerPanGestureRecognizer {
                guard touch.type != .pencil else { return false }
                return !isPencilSuppressed
            }
            return true
        }

        @objc func handleFingerPan(_ gr: FingerPanGestureRecognizer) {
            switch gr.state {
            case .began:
                panStartWindowPoint = gr.location(in: nil)
                parent.onHoldPanBegan()
            case .changed:
                // 用窗口坐标算位移（屏幕点），不受画布缩放影响
                let p = gr.location(in: nil)
                parent.onHoldPanChanged(CGSize(width: p.x - panStartWindowPoint.x,
                                               height: p.y - panStartWindowPoint.y))
            case .ended, .cancelled, .failed:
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

// MARK: - 画布格式（默认白纸；可选点阵 / 横线 / 作文格式 / 稿纸格式）
// 所有几何尺寸都以毫米为单位生成 CGPath，渲染时按「当前纸张宽度对应的屏幕逻辑宽度」统一缩放，
// 这样不同画布尺寸、不同格式下格子实际物理大小保持一致。

enum PaperFormat: String, CaseIterable, Identifiable, Codable {
    case plain
    case dots
    case ruled
    case essay
    case manuscript
    case ruledManuscript
    case englishFourLine
    case verticalRepublic
    case redCopybook
    case redDoubleRuled
    case travelReimbursement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .plain:               return "白纸"
        case .dots:                return "点阵"
        case .ruled:               return "横线"
        case .essay:               return "作文格式"
        case .manuscript:          return "稿纸格式"
        case .ruledManuscript:     return "横线稿纸"
        case .englishFourLine:     return "英文四线格"
        case .verticalRepublic:    return "民国竖笺"
        case .redCopybook:         return "红色练字本"
        case .redDoubleRuled:      return "红色双线稿"
        case .travelReimbursement: return "差旅报销单"
        }
    }

    var detail: String {
        switch self {
        case .plain:               return "纯白画布，默认格式"
        case .dots:                return "浅灰点阵，间距 8mm"
        case .ruled:               return "横线，行距 9mm"
        case .essay:               return "红色田字格，每格 10mm，适合写作文"
        case .manuscript:          return "绿色方格稿纸，每格 8.5mm"
        case .ruledManuscript:     return "绿色横线稿纸，只有横线，行距 8.5mm"
        case .englishFourLine:     return "英文四线三格，适合英文书写练习"
        case .verticalRepublic:    return "红色竖排信笺，竖线分栏，适合竖写"
        case .redCopybook:         return "红色方格 + 双线红框，练字本"
        case .redDoubleRuled:      return "红色双横线信稿，含年月日/页码"
        case .travelReimbursement: return "青绿色差旅费报销单空白表格"
        }
    }
}

struct PaperPatternShape {
    let path: CGPath
    let color: UIColor
    let lineWidth: CGFloat   // 毫米
    let dash: [CGFloat]      // 毫米
    let filled: Bool
}

/// 印刷文字（双线稿页脚、差旅报销单表头等），坐标单位毫米，y 为基线
struct PaperPatternText {
    let text: String
    let x: CGFloat
    let y: CGFloat
    let fontSize: CGFloat    // 毫米
    let color: UIColor
    let align: NSTextAlignment
    let bold: Bool
}

enum PaperPatternGeometry {
    static func shapes(format: PaperFormat, widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        guard widthMM > 1, heightMM > 1 else { return [] }
        switch format {
        case .plain:               return []
        case .dots:                return dotShapes(widthMM: widthMM, heightMM: heightMM)
        case .ruled:               return ruledShapes(widthMM: widthMM, heightMM: heightMM)
        case .essay:               return essayShapes(widthMM: widthMM, heightMM: heightMM)
        case .manuscript:          return manuscriptShapes(widthMM: widthMM, heightMM: heightMM)
        case .ruledManuscript:     return ruledManuscriptShapes(widthMM: widthMM, heightMM: heightMM)
        case .englishFourLine:     return englishFourLineShapes(widthMM: widthMM, heightMM: heightMM)
        case .verticalRepublic:    return verticalRepublicShapes(widthMM: widthMM, heightMM: heightMM)
        case .redCopybook:         return redCopybookShapes(widthMM: widthMM, heightMM: heightMM)
        case .redDoubleRuled:      return redDoubleRuledShapes(widthMM: widthMM, heightMM: heightMM)
        case .travelReimbursement: return travelReimbursementShapes(widthMM: widthMM, heightMM: heightMM)
        }
    }

    /// 印刷文字（不参与手写，只作底纹）
    static func texts(format: PaperFormat, widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternText] {
        guard widthMM > 1, heightMM > 1 else { return [] }
        switch format {
        case .redDoubleRuled:      return redDoubleRuledTexts(widthMM: widthMM, heightMM: heightMM)
        case .travelReimbursement: return travelReimbursementTexts(widthMM: widthMM, heightMM: heightMM)
        default:                   return []
        }
    }

    private static func dotShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let step: CGFloat = 8
        let radius: CGFloat = 0.28
        let path = CGMutablePath()
        var y = step / 2
        while y < heightMM {
            var x = step / 2
            while x < widthMM {
                path.addEllipse(in: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                x += step
            }
            y += step
        }
        return [PaperPatternShape(path: path,
                                  color: UIColor(white: 0.30, alpha: 0.35),
                                  lineWidth: 0, dash: [], filled: true)]
    }

    private static func ruledShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let step: CGFloat = 9
        let top: CGFloat = 9
        let bottom: CGFloat = 9
        let path = CGMutablePath()
        var y = top
        while y <= heightMM - bottom + 0.01 {
            path.move(to: CGPoint(x: 0, y: y))
            path.addLine(to: CGPoint(x: widthMM, y: y))
            y += step
        }
        return [PaperPatternShape(path: path,
                                  color: UIColor(red: 0.45, green: 0.56, blue: 0.72, alpha: 0.60),
                                  lineWidth: 0.25, dash: [], filled: false)]
    }

    /// 作文格式：红色田字格（方格 + 虚线十字），行与行之间留空隙
    private static func essayShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let cell: CGFloat = 10
        let gap: CGFloat = 3.5
        let side: CGFloat = 12
        let top: CGFloat = 14
        let bottom: CGFloat = 12
        let cols = max(1, Int((widthMM - side * 2) / cell))
        let gridW = CGFloat(cols) * cell
        let x0 = (widthMM - gridW) / 2
        let outer = CGMutablePath()
        let inner = CGMutablePath()
        var y = top
        while y + cell <= heightMM - bottom + 0.01 {
            for c in 0..<cols {
                let x = x0 + CGFloat(c) * cell
                outer.addRect(CGRect(x: x, y: y, width: cell, height: cell))
                inner.move(to: CGPoint(x: x + cell / 2, y: y))
                inner.addLine(to: CGPoint(x: x + cell / 2, y: y + cell))
                inner.move(to: CGPoint(x: x, y: y + cell / 2))
                inner.addLine(to: CGPoint(x: x + cell, y: y + cell / 2))
            }
            y += cell + gap
        }
        let red = UIColor(red: 0.80, green: 0.28, blue: 0.28, alpha: 0.62)
        return [
            PaperPatternShape(path: outer, color: red, lineWidth: 0.22, dash: [], filled: false),
            PaperPatternShape(path: inner, color: red.withAlphaComponent(0.36),
                              lineWidth: 0.16, dash: [1.1, 1.1], filled: false)
        ]
    }

    /// 稿纸格式：绿色连续方格，整张纸面铺满
    private static func manuscriptShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let cell: CGFloat = 8.5
        let side: CGFloat = 12
        let top: CGFloat = 12
        let bottom: CGFloat = 12
        let cols = max(1, Int((widthMM - side * 2) / cell))
        let rows = max(1, Int((heightMM - top - bottom) / cell))
        let gridW = CGFloat(cols) * cell
        let gridH = CGFloat(rows) * cell
        let x0 = (widthMM - gridW) / 2
        let y0 = (heightMM - gridH) / 2
        let grid = CGMutablePath()
        for c in 0...cols {
            let x = x0 + CGFloat(c) * cell
            grid.move(to: CGPoint(x: x, y: y0))
            grid.addLine(to: CGPoint(x: x, y: y0 + gridH))
        }
        for r in 0...rows {
            let y = y0 + CGFloat(r) * cell
            grid.move(to: CGPoint(x: x0, y: y))
            grid.addLine(to: CGPoint(x: x0 + gridW, y: y))
        }
        let border = CGMutablePath()
        border.addRect(CGRect(x: x0, y: y0, width: gridW, height: gridH))
        let green = UIColor(red: 0.10, green: 0.52, blue: 0.34, alpha: 0.62)
        return [
            PaperPatternShape(path: grid, color: green.withAlphaComponent(0.45),
                              lineWidth: 0.18, dash: [], filled: false),
            PaperPatternShape(path: border, color: green,
                              lineWidth: 0.38, dash: [], filled: false)
        ]
    }

    /// 横线稿纸：只有绿色横线，没有竖线，行距 8.5mm
    private static func ruledManuscriptShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let step: CGFloat = 8.5
        let side: CGFloat = 12
        let top: CGFloat = 12
        let bottom: CGFloat = 12
        let path = CGMutablePath()
        var y = top
        while y <= heightMM - bottom + 0.01 {
            path.move(to: CGPoint(x: side, y: y))
            path.addLine(to: CGPoint(x: widthMM - side, y: y))
            y += step
        }
        let green = UIColor(red: 0.10, green: 0.52, blue: 0.34, alpha: 0.62)
        return [PaperPatternShape(path: path, color: green, lineWidth: 0.25, dash: [], filled: false)]
    }

    /// 英文四线格：每组四条横线（上下实线、中间两条虚线），组内行距 4mm、组间间隔 4mm
    private static func englishFourLineShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let side: CGFloat = 14
        let top: CGFloat = 14
        let bottom: CGFloat = 14
        let gap: CGFloat = 4
        let groupGap: CGFloat = 4
        let solid = CGMutablePath()
        let dashed = CGMutablePath()
        var y = top
        while y + gap * 3 <= heightMM - bottom + 0.01 {
            for i in 0..<4 {
                let ly = y + CGFloat(i) * gap
                let p = (i == 0 || i == 3) ? solid : dashed
                p.move(to: CGPoint(x: side, y: ly))
                p.addLine(to: CGPoint(x: widthMM - side, y: ly))
            }
            y += gap * 3 + groupGap
        }
        let blue = UIColor(red: 0.36, green: 0.50, blue: 0.68, alpha: 0.65)
        return [
            PaperPatternShape(path: solid, color: blue, lineWidth: 0.24, dash: [], filled: false),
            PaperPatternShape(path: dashed, color: blue.withAlphaComponent(0.45),
                              lineWidth: 0.18, dash: [1.4, 1.2], filled: false)
        ]
    }

    /// 民国竖笺：红色双线边框 + 竖向分栏线，栏宽约 16mm，适合竖排书写
    private static func verticalRepublicShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let outerInset: CGFloat = 9
        let innerInset: CGFloat = 11.5
        let column: CGFloat = 16
        let lines = CGMutablePath()
        let top = innerInset
        let bottom = heightMM - innerInset
        let left = innerInset
        let right = widthMM - innerInset
        let usable = max(0, right - left)
        let cols = max(1, Int(usable / column))
        let colW = usable / CGFloat(cols)
        if cols > 1 {
            for i in 1..<cols {
                let x = left + CGFloat(i) * colW
                lines.move(to: CGPoint(x: x, y: top))
                lines.addLine(to: CGPoint(x: x, y: bottom))
            }
        }
        let border = CGMutablePath()
        border.addRect(CGRect(x: outerInset, y: outerInset,
                              width: widthMM - outerInset * 2, height: heightMM - outerInset * 2))
        border.addRect(CGRect(x: innerInset, y: innerInset,
                              width: widthMM - innerInset * 2, height: heightMM - innerInset * 2))
        let red = UIColor(red: 0.74, green: 0.24, blue: 0.20, alpha: 0.70)
        return [
            PaperPatternShape(path: lines, color: red.withAlphaComponent(0.55),
                              lineWidth: 0.24, dash: [], filled: false),
            PaperPatternShape(path: border, color: red, lineWidth: 0.30, dash: [], filled: false)
        ]
    }

    /// 红色练字本：红色方格 + 四周双线红框（参考图：方格练字纸）
    private static func redCopybookShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let cell: CGFloat = 12
        let outerInset: CGFloat = 7
        let innerInset: CGFloat = 9.5
        let red = UIColor(red: 0.90, green: 0.28, blue: 0.28, alpha: 0.62)
        let frameRed = UIColor(red: 0.92, green: 0.24, blue: 0.24, alpha: 0.85)

        // 方格：从内框开始铺满
        let grid = CGMutablePath()
        let left = innerInset
        let right = widthMM - innerInset
        let top = innerInset
        let bottom = heightMM - innerInset
        var x = left
        while x <= right + 0.01 {
            grid.move(to: CGPoint(x: x, y: top))
            grid.addLine(to: CGPoint(x: x, y: bottom))
            x += cell
        }
        var y = top
        while y <= bottom + 0.01 {
            grid.move(to: CGPoint(x: left, y: y))
            grid.addLine(to: CGPoint(x: right, y: y))
            y += cell
        }

        // 双线红框
        let frame = CGMutablePath()
        frame.addRect(CGRect(x: outerInset, y: outerInset,
                             width: widthMM - outerInset * 2, height: heightMM - outerInset * 2))
        frame.addRect(CGRect(x: innerInset, y: innerInset,
                             width: widthMM - innerInset * 2, height: heightMM - innerInset * 2))
        return [
            PaperPatternShape(path: grid, color: red, lineWidth: 0.22, dash: [], filled: false),
            PaperPatternShape(path: frame, color: frameRed, lineWidth: 0.38, dash: [], filled: false)
        ]
    }

    /// 红色双线稿：红色双横线（每两行一组：一条实线 + 一条浅线），底部留页脚区
    private static func redDoubleRuledShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let side: CGFloat = 12
        let top: CGFloat = 16
        let footerReserve: CGFloat = 18
        let groupStep: CGFloat = 12      // 每组两行之间的间距
        let pairGap: CGFloat = 3.5       // 组内两条线的距离
        let main = CGMutablePath()
        let soft = CGMutablePath()
        var y = top
        while y + pairGap <= heightMM - footerReserve + 0.01 {
            main.move(to: CGPoint(x: side, y: y))
            main.addLine(to: CGPoint(x: widthMM - side, y: y))
            soft.move(to: CGPoint(x: side, y: y + pairGap))
            soft.addLine(to: CGPoint(x: widthMM - side, y: y + pairGap))
            y += groupStep
        }
        let red = UIColor(red: 0.86, green: 0.30, blue: 0.34, alpha: 0.78)
        return [
            PaperPatternShape(path: main, color: red, lineWidth: 0.30, dash: [], filled: false),
            PaperPatternShape(path: soft, color: red.withAlphaComponent(0.45),
                              lineWidth: 0.18, dash: [], filled: false)
        ]
    }

    private static func redDoubleRuledTexts(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternText] {
        let side: CGFloat = 12
        let y = heightMM - 8
        let red = UIColor(red: 0.86, green: 0.30, blue: 0.34, alpha: 0.85)
        return [
            PaperPatternText(text: "年      月      日", x: side, y: y,
                             fontSize: 3.6, color: red, align: .left, bold: false),
            PaperPatternText(text: "第      页", x: widthMM - side, y: y,
                             fontSize: 3.6, color: red, align: .right, bold: false)
        ]
    }

    /// 差旅费报销单布局（框线与文字共用，保证完全对齐；按参考单据的比例适配任意纸张尺寸）
    private struct TravelFormLayout {
        let m: CGFloat
        let L: CGFloat
        let R: CGFloat
        let W: CGFloat
        let yTitle: CGFloat
        let yName: CGFloat
        let yTableTop: CGFloat
        let yH1: CGFloat
        let yH2: CGFloat
        let yH3: CGFloat
        let yTableBottom: CGFloat
        let yCapital: CGFloat
        let yBorrow: CGFloat
        let yReason: CGFloat
        let ySign: CGFloat
        let colX: [CGFloat]      // 24 个细列的 25 条边界
        let colRatios: [CGFloat]

        static let ratios: [CGFloat] = [
            1.0, 1.0, 0.85, 1.0, 1.0, 0.85,   // 0..5 起止日期：起(月日时) 止(月日时)
            1.0,                                // 6 共计天数
            1.7,                                // 7 起讫地点
            1.0,                                // 8 中途停车
            1.0, 1.0, 1.35,                     // 9..11 伙食补助：天数/标准/金额
            1.0, 1.0, 1.35,                     // 12..14 住宿补助：天数/标准/金额
            1.0, 1.0, 1.0, 1.0, 1.0, 1.1, 1.1, // 15..21 车船杂支费：火车费/汽车费/船费/飞机费/住宿费/市内交通费/杂支费
            1.4,                                // 22 合计金额
            0.95                                // 23 附件
        ]

        init(widthMM: CGFloat, heightMM: CGFloat) {
            let m = widthMM * 0.030
            self.m = m
            self.L = m
            self.R = widthMM - m
            self.W = R - L
            self.colRatios = Self.ratios
            let total = Self.ratios.reduce(0, +)
            var acc: CGFloat = 0
            var xs: [CGFloat] = [L]
            for r in Self.ratios {
                acc += r / total
                xs.append(L + W * acc)
            }
            self.colX = xs

            self.yTitle = heightMM * 0.075
            self.yName = heightMM * 0.140
            self.yTableTop = heightMM * 0.140
            let headerH = heightMM * 0.105
            self.yH1 = yTableTop + headerH * 0.34
            self.yH2 = yTableTop + headerH * 0.67
            self.yH3 = yTableTop + headerH
            self.yTableBottom = heightMM * 0.700
            self.yCapital = heightMM * 0.765
            self.yBorrow = heightMM * 0.825
            self.yReason = heightMM * 0.900
            self.ySign = heightMM * 0.965
        }

        func colMid(_ i: Int) -> CGFloat { (colX[i] + colX[i + 1]) / 2 }
        func spanMid(_ from: Int, _ to: Int) -> CGFloat { (colX[from] + colX[to + 1]) / 2 }
    }

    /// 差旅报销单：按参考单据还原的青绿色空白表格（去掉全部手写内容）
    private static func travelReimbursementShapes(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternShape] {
        let teal = UIColor(red: 0.03, green: 0.49, blue: 0.45, alpha: 0.85)
        let tealSoft = UIColor(red: 0.03, green: 0.49, blue: 0.45, alpha: 0.60)
        let ly = TravelFormLayout(widthMM: widthMM, heightMM: heightMM)
        let L = ly.L, R = ly.R, W = ly.W
        let border = CGMutablePath()
        let inner = CGMutablePath()

        // 主表格外框（从姓名行下沿到出差事由行下沿）
        border.addRect(CGRect(x: L, y: ly.yTableTop, width: W, height: ly.yReason - ly.yTableTop))
        // 标题下划线
        border.move(to: CGPoint(x: W * 0.35, y: ly.yTitle + heightMM * 0.012))
        border.addLine(to: CGPoint(x: W * 0.65, y: ly.yTitle + heightMM * 0.012))

        // 横行：三层表头 + 明细行 + 汇总行
        for y in [ly.yH1, ly.yH2, ly.yH3, ly.yCapital, ly.yBorrow, ly.yReason] {
            inner.move(to: CGPoint(x: L, y: y)); inner.addLine(to: CGPoint(x: R, y: y))
        }
        let dataRows = 6
        for r in 1...dataRows {
            let yy = ly.yH3 + (ly.yTableBottom - ly.yH3) * CGFloat(r) / CGFloat(dataRows)
            inner.move(to: CGPoint(x: L, y: yy)); inner.addLine(to: CGPoint(x: R, y: yy))
        }
        inner.move(to: CGPoint(x: L, y: ly.yTableBottom)); inner.addLine(to: CGPoint(x: R, y: ly.yTableBottom))

        // 竖列：所有细列从第二层表头下沿(yH2)贯通到底；第一层表头只画分组边界
        for i in 1..<ly.colX.count - 1 {
            let xx = ly.colX[i]
            inner.move(to: CGPoint(x: xx, y: ly.yH2))
            inner.addLine(to: CGPoint(x: xx, y: ly.yTableBottom))
        }
        // 第一层表头分组竖线（起止日期0..5 / 共计天数6 / 起讫地点7 / 中途停车8 / 补助费9..14 / 车船杂支费15..21 / 合计22 / 附件23）
        for idx in [0, 6, 7, 8, 9, 15, 22, 23, 24] {
            let xx = ly.colX[idx]
            inner.move(to: CGPoint(x: xx, y: ly.yTableTop))
            inner.addLine(to: CGPoint(x: xx, y: ly.yH2))
        }
        // 第一层补助费下再分伙食补助/住宿补助
        inner.move(to: CGPoint(x: ly.colX[12], y: ly.yH1))
        inner.addLine(to: CGPoint(x: ly.colX[12], y: ly.yH2))
        // 第二层「起 / 止」分组（0..2 / 3..5）
        inner.move(to: CGPoint(x: ly.colX[3], y: ly.yH1))
        inner.addLine(to: CGPoint(x: ly.colX[3], y: ly.yH2))

        // 填写下划线：姓名、职别、日期、原借旅费/报销/剩余交回、合计大写、签字
        let underline = CGMutablePath()
        func ul(_ x1: CGFloat, _ x2: CGFloat, _ y: CGFloat) {
            underline.move(to: CGPoint(x: x1, y: y)); underline.addLine(to: CGPoint(x: x2, y: y))
        }
        let nameY = ly.yName - heightMM * 0.008
        ul(L + widthMM * 0.07, L + W * 0.34, nameY)     // 姓名
        ul(L + W * 0.42, L + W * 0.62, nameY)           // 职别
        ul(L + W * 0.74, L + W * 0.80, nameY)           // 年
        ul(L + W * 0.84, L + W * 0.88, nameY)           // 月
        ul(L + W * 0.92, R, nameY)                      // 日
        ul(L + W * 0.26, R - widthMM * 0.02, ly.yCapital - heightMM * 0.010) // 大写金额填写线
        ul(L + widthMM * 0.13, L + W * 0.30, ly.yBorrow - heightMM * 0.008)  // 原借旅费
        ul(L + W * 0.46, L + W * 0.60, ly.yBorrow - heightMM * 0.008)        // 报销
        ul(L + W * 0.72, L + W * 0.90, ly.yBorrow - heightMM * 0.008)        // 剩余交回
        let signY = ly.ySign - heightMM * 0.010
        ul(L + widthMM * 0.09, L + W * 0.30, signY)     // 主管
        ul(L + W * 0.38, L + W * 0.60, signY)           // 会计
        ul(L + W * 0.74, R, signY)                      // 出差人签名盖章

        // 左上角条形码（装饰性竖条）
        let barcode = CGMutablePath()
        let bx = L + widthMM * 0.01
        let bw = widthMM * 0.095
        let bh = heightMM * 0.055
        let by = heightMM * 0.010
        var x = bx
        var i = 0
        while x < bx + bw - 0.4 {
            let w: CGFloat = (i % 3 == 0) ? 0.9 : 0.45
            barcode.addRect(CGRect(x: x, y: by, width: min(w, bx + bw - x), height: bh))
            x += w + ((i % 2 == 0) ? 0.55 : 0.85)
            i += 1
        }

        return [
            PaperPatternShape(path: border, color: teal, lineWidth: 0.42, dash: [], filled: false),
            PaperPatternShape(path: inner, color: tealSoft, lineWidth: 0.24, dash: [], filled: false),
            PaperPatternShape(path: underline, color: tealSoft, lineWidth: 0.22, dash: [], filled: false),
            PaperPatternShape(path: barcode, color: teal, lineWidth: 0, dash: [], filled: true)
        ]
    }

    private static func travelReimbursementTexts(widthMM: CGFloat, heightMM: CGFloat) -> [PaperPatternText] {
        let teal = UIColor(red: 0.02, green: 0.46, blue: 0.42, alpha: 0.95)
        let ly = TravelFormLayout(widthMM: widthMM, heightMM: heightMM)
        let L = ly.L, W = ly.W
        let fTitle = max(4.5, widthMM * 0.042)
        let fHead = max(2.4, widthMM * 0.0135)
        let fCell = max(2.0, widthMM * 0.0105)
        let fSmall = max(1.8, widthMM * 0.0095)

        func add(_ text: String, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat,
                 _ align: NSTextAlignment = .center, _ bold: Bool = false) -> PaperPatternText {
            PaperPatternText(text: text, x: x, y: y, fontSize: size, color: teal, align: align, bold: bold)
        }

        var t: [PaperPatternText] = []
        // 标题、编号、姓名行
        t.append(add("差 旅 费 报 销 单", W * 0.5, ly.yTitle, fTitle, .center, true))
        t.append(add("编号：0633", L + W * 0.115, ly.yTitle - heightMM * 0.018, fSmall, .center, false))
        let nameY = ly.yName - heightMM * 0.008 + fHead * 0.28
        t.append(add("姓名：", L + 1, nameY, fHead, .left))
        t.append(add("职别：", L + W * 0.36, nameY, fHead, .left))
        t.append(add("2026 年", L + W * 0.68, nameY, fHead, .left))
        t.append(add("月", L + W * 0.815, nameY, fHead, .left))
        t.append(add("日", L + W * 0.895, nameY, fHead, .left))

        // 第一层表头
        let h1: [(Int, Int, String)] = [
            (0, 5, "起 止 日 期"), (6, 6, "共计\n天数"), (7, 7, "起讫地点"),
            (8, 8, "中途\n停车"), (9, 14, "补 助 费"), (15, 21, "车 船 杂 支 费"),
            (22, 22, "合计"), (23, 23, "附件")
        ]
        let y1 = (ly.yTableTop + ly.yH1) / 2 + fCell * 0.30
        for (a, b, s) in h1 {
            for (k, line) in s.split(separator: "\n").enumerated() {
                let yy = y1 - CGFloat(k) * fCell * 1.05
                t.append(add(String(line), ly.spanMid(a, b), yy, fCell, .center, true))
            }
        }
        // 第二层表头：起/止、伙食补助/住宿补助
        let y2 = (ly.yH1 + ly.yH2) / 2 + fSmall * 0.30
        t.append(add("起", ly.spanMid(0, 2), y2, fSmall, .center, true))
        t.append(add("止", ly.spanMid(3, 5), y2, fSmall, .center, true))
        t.append(add("伙食补助", ly.spanMid(9, 11), y2, fSmall, .center, true))
        t.append(add("住宿补助", ly.spanMid(12, 14), y2, fSmall, .center, true))
        // 第三层表头：月日时 / 天数标准金额 / 各费用项
        let y3 = (ly.yH2 + ly.yH3) / 2 + fSmall * 0.30
        let sub: [(Int, String)] = [
            (0, "月"), (1, "日"), (2, "时"), (3, "月"), (4, "日"), (5, "时"),
            (6, "天数"), (7, "天数"), (8, "天数"),
            (9, "天数"), (10, "标准"), (11, "金额"),
            (12, "天数"), (13, "标准"), (14, "金额"),
            (15, "火车费"), (16, "汽车费"), (17, "船费"), (18, "飞机费"),
            (19, "住宿费"), (20, "市内交通费"), (21, "杂支费"),
            (22, "金额"), (23, "张")
        ]
        for (i, s) in sub {
            t.append(add(s, ly.colMid(i), y3, fSmall, .center, false))
        }

        // 汇总行文字
        let capY = ly.yCapital - heightMM * 0.010 + fHead * 0.28
        t.append(add("合计人民币（大写）：", L + 1, capY, fHead, .left))
        t.append(add("佰", L + W * 0.30, capY, fSmall))
        t.append(add("拾", L + W * 0.39, capY, fSmall))
        t.append(add("万", L + W * 0.48, capY, fSmall))
        t.append(add("仟", L + W * 0.57, capY, fSmall))
        t.append(add("佰", L + W * 0.66, capY, fSmall))
        t.append(add("拾", L + W * 0.75, capY, fSmall))
        t.append(add("元", L + W * 0.84, capY, fSmall))
        t.append(add("角", L + W * 0.90, capY, fSmall))
        t.append(add("分", L + W * 0.955, capY, fSmall))

        let borrowY = ly.yBorrow - heightMM * 0.008 + fHead * 0.28
        t.append(add("原借旅费", L + 1, borrowY, fHead, .left))
        t.append(add("元", L + W * 0.31, borrowY, fHead, .left))
        t.append(add("报销", L + W * 0.38, borrowY, fHead, .left))
        t.append(add("元", L + W * 0.61, borrowY, fHead, .left))
        t.append(add("剩余交回", L + W * 0.64, borrowY, fHead, .left))
        t.append(add("元", L + W * 0.91, borrowY, fHead, .left))

        let reasonY = (ly.yBorrow + ly.yReason) / 2 + fHead * 0.28
        t.append(add("出差事由：", L + 1, reasonY, fHead, .left))

        let signY = ly.ySign - heightMM * 0.010 + fHead * 0.28
        t.append(add("主管：", L + 1, signY, fHead, .left))
        t.append(add("会计：", L + W * 0.32, signY, fHead, .left))
        t.append(add("出差人员签名盖章：", L + W * 0.65, signY, fHead, .left))
        return t
    }
}

/// SwiftUI 画布格式底纹（铺在手写画布下面，不参与点击）
struct PaperPatternView: View {
    let format: PaperFormat
    let widthMM: CGFloat
    let heightMM: CGFloat

    var body: some View {
        Canvas { context, size in
            guard size.width > 1, widthMM > 1 else { return }
            let p = size.width / widthMM
            var transform = CGAffineTransform(scaleX: p, y: p)
            for shape in PaperPatternGeometry.shapes(format: format, widthMM: widthMM, heightMM: heightMM) {
                guard let scaled = shape.path.copy(using: &transform) else { continue }
                let path = Path(scaled)
                if shape.filled {
                    context.fill(path, with: .color(Color(uiColor: shape.color)))
                } else {
                    context.stroke(path,
                                   with: .color(Color(uiColor: shape.color)),
                                   style: StrokeStyle(lineWidth: max(0.35, shape.lineWidth * p),
                                                      lineCap: .butt,
                                                      lineJoin: .miter,
                                                      dash: shape.dash.map { $0 * p }))
                }
            }
            // 印刷文字（双线稿页脚、差旅报销单表头）
            for item in PaperPatternGeometry.texts(format: format, widthMM: widthMM, heightMM: heightMM) {
                let fs = max(3, item.fontSize * p)
                let anchor: UnitPoint
                switch item.align {
                case .center: anchor = .bottom
                case .right:  anchor = .bottomTrailing
                default:      anchor = .bottomLeading
                }
                context.draw(
                    Text(verbatim: item.text)
                        .font(.system(size: fs, weight: item.bold ? .bold : .regular))
                        .foregroundColor(Color(uiColor: item.color)),
                    at: CGPoint(x: item.x * p, y: item.y * p),
                    anchor: anchor
                )
            }
        }
    }
}

/// 缩略图生成时把同样的底纹画进 PNG
enum PaperPatternRenderer {
    static func draw(format: PaperFormat, widthMM: CGFloat, heightMM: CGFloat, in cg: CGContext, size: CGSize) {
        guard size.width > 1, widthMM > 1 else { return }
        let p = size.width / widthMM
        var transform = CGAffineTransform(scaleX: p, y: p)
        cg.saveGState()
        for shape in PaperPatternGeometry.shapes(format: format, widthMM: widthMM, heightMM: heightMM) {
            guard let scaled = shape.path.copy(using: &transform) else { continue }
            cg.addPath(scaled)
            if shape.filled {
                cg.setFillColor(shape.color.cgColor)
                cg.fillPath()
            } else {
                cg.setStrokeColor(shape.color.cgColor)
                cg.setLineWidth(max(0.35, shape.lineWidth * p))
                cg.setLineDash(phase: 0, lengths: shape.dash.map { $0 * p })
                cg.strokePath()
            }
        }
        // 印刷文字（与 PaperPatternView 保持一致）
        for item in PaperPatternGeometry.texts(format: format, widthMM: widthMM, heightMM: heightMM) {
            let fs = max(3, item.fontSize * p)
            let font = UIFont.systemFont(ofSize: fs, weight: item.bold ? .bold : .regular)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: item.color,
                .paragraphStyle: {
                    let ps = NSMutableParagraphStyle()
                    ps.alignment = item.align
                    return ps
                }()
            ]
            let attrStr = NSAttributedString(string: item.text, attributes: attrs)
            let lineH = font.lineHeight
            let drawW = min(widthMM * p, size.width)
            let rect = CGRect(x: item.x * p - (item.align == .center ? drawW / 2 : (item.align == .right ? drawW : 0)),
                              y: item.y * p - lineH,
                              width: drawW,
                              height: lineH * 1.4)
            attrStr.draw(in: rect)
        }
        cg.restoreGState()
    }
}

/// 格式选择列表里的迷你预览
struct PaperPatternPreview: View {
    let format: PaperFormat

    var body: some View {
        PaperPatternView(format: format, widthMM: 210, heightMM: 297)
            .background(Color.white)
            .frame(width: 38, height: 54)
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.black.opacity(0.18), lineWidth: 1))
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
    /// 当前笔的类型（圆珠笔 / 钢笔 / 铅笔 / 毛笔），记住上次选择
    @State private var penType: PenType = .ballpoint
    /// 每种笔各自调节后的粗细（毫米），未调节时用该笔的默认值
    @State private var penWidths: [String: CGFloat] = [:]
    @State private var canvasRef: PKCanvasView?
    @State private var showNamePrompt = false
    @State private var draftName = ""
    @State private var showSizeSheet = false
    /// 纸张尺寸（毫米），默认 A4，可修改；修改后保存到该手写记录里
    @State private var paperWidthMM: CGFloat = PaperSizes.defaultWidth
    @State private var paperHeightMM: CGFloat = PaperSizes.defaultHeight
    /// 画布格式，默认白纸，可改成点阵 / 横线 / 作文格式 / 稿纸格式，同样保存到该手写记录里
    @State private var paperFormat: PaperFormat = .plain
    /// 纸张相对视口中心的位移（进入时居中为 .zero，可上下左右拖动查看整张纸）
    @State private var panOffset: CGSize = .zero
    @State private var dragStartOffset: CGSize = .zero
    /// 书写过程中长按不动进入拖动状态
    @State private var isHoldDragging = false
    /// 手指捏合缩放倍数（1 = 默认按纸张真实尺寸/适配尺寸）
    @State private var zoomScale: CGFloat = 1
    @State private var zoomStart: CGFloat = 1
    /// 手写笔正在书写（含短暂抬笔缓冲）：期间屏蔽手/衣服等非手写笔接触引起的缩放和拖动
    @State private var isPencilSuppressed = false

    /// 逻辑画布宽度固定 480，高度按纸张实际宽高比换算；所有手写文件共用这套坐标
    private let logicalWidth: CGFloat = 480
    private var canvasSize: CGSize {
        CGSize(width: logicalWidth, height: logicalWidth * paperHeightMM / paperWidthMM)
    }
    /// 当前笔型调节后的粗细（毫米）
    private var currentPenWidthMM: CGFloat {
        penWidths[penType.rawValue] ?? PenType.storedWidthMM(penType)
    }
    /// 笔迹粗细按纸张毫米换算成逻辑坐标（不同纸张宽度下实际物理粗细一致）
    private var penWidth: CGFloat {
        logicalWidth * (currentPenWidthMM / paperWidthMM)
    }
    private var penWidthBinding: Binding<CGFloat> {
        Binding(get: { currentPenWidthMM },
                set: { newValue in
                    let clamped = min(max(newValue, penType.minWidthMM), penType.maxWidthMM)
                    penWidths[penType.rawValue] = clamped
                    UserDefaults.standard.set(Double(clamped), forKey: PenType.widthKey(penType))
                })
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
            return "手写笔书写 · 手指拖动纸张 · 双指缩放"
        }
        return "手写笔书写/擦除 · 手指拖动纸张 · 双指缩放"
    }
    /// 纸面宽度铺满工具栏之外的全部可用宽度，高度按纸张比例自动伸缩（横竖屏切换时宽高随之变化），
    /// 再叠加手指捏合的缩放倍数
    private func displayScale(viewport: CGSize) -> CGFloat {
        let pad = min(viewport.width, viewport.height) * 0.01
        let fitWidth = max(80, viewport.width - pad) / paperOuterSize.width
        return fitWidth * zoomScale
    }

    private var magnifyGesture: some Gesture {
        MagnificationGesture()
            .onChanged { value in
                guard !isPencilSuppressed else { return }
                zoomScale = min(max(zoomStart * value, 0.35), 4.0)
            }
            .onEnded { value in
                zoomStart = zoomScale
            }
    }

    var body: some View {
        GeometryReader { outer in
            let landscape = outer.size.width >= outer.size.height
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
                if landscape {
                    // 横屏：设置移到左侧竖排（紧凑窄栏），纸面占右侧全部空间
                    HStack(spacing: 0) {
                        toolbarVertical
                            .frame(width: min(172, max(132, outer.size.width * 0.13)))
                            .frame(maxHeight: .infinity)
                            .background(Color.appCardSoft.opacity(0.55))
                        Rectangle().fill(DayTheme.line).frame(width: 1)
                        paperStage
                    }
                } else {
                    // 竖屏：设置横排在最上边
                    toolbar
                        .padding(.horizontal, 20)
                        .padding(.top, 4)
                        .padding(.bottom, 8)
                    paperStage
                }
            }
            .frame(width: outer.size.width, height: outer.size.height)
        }
        .ignoresSafeArea(edges: .bottom)
        .onAppear {
            loadPenPrefs()
            loadIfNeeded()
        }
        .sheet(isPresented: $showSizeSheet) {
            CanvasSizeSheet(currentWidth: paperWidthMM,
                            currentHeight: paperHeightMM,
                            currentFormat: paperFormat,
                            onApply: { w, h in applyPaperSize(w, h) },
                            onSelectFormat: { fmt in paperFormat = fmt })
        }
        .alert("保存手写文件", isPresented: $showNamePrompt) {
            TextField("文件名", text: $draftName)
            Button("取消", role: .cancel) { }
            Button("保存") { performSave() }
        } message: {
            Text("给这份手写起个名字（默认：\(defaultName)），保存后可以在当天手写文件列表里继续编辑。")
        }
    }

    // MARK: 纸面区域（铺满剩余空间，纸张按真实物理尺寸显示，超出时自动适配缩放，默认居中可拖动）

    private var paperStage: some View {
        GeometryReader { geo in
            let vw = max(160, geo.size.width)
            let vh = max(120, geo.size.height)
            let scale = displayScale(viewport: CGSize(width: vw, height: vh))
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
                     including: (tool == .pan && !isPencilSuppressed) ? .all : .none)
            .simultaneousGesture(magnifyGesture, including: isPencilSuppressed ? .none : .all)
            .onAppear {
                // 打开手写文件时，无论横屏还是竖屏都从纸张最开始（左上角）显示
                resetToStart(viewport: CGSize(width: vw, height: vh))
            }
            .onChange(of: geo.size) { newSize in
                // 旋转 / 尺寸变化后回到纸张最开始（左上角）并恢复默认适配缩放
                resetToStart(viewport: CGSize(width: max(160, newSize.width), height: max(120, newSize.height)))
            }
            .onChange(of: paperOuterSize) { _ in
                // 切换纸张尺寸 / 加载已有手写文件后同样回到最开始
                resetToStart(viewport: CGSize(width: vw, height: vh))
            }
            .onChange(of: tool) { newValue in
                // 切换工具时若拖动中，结束时保持当前位置
                if newValue != .pan { dragStartOffset = panOffset }
            }
            .onChange(of: isPencilSuppressed) { suppressed in
                if !suppressed {
                    zoomStart = zoomScale
                    dragStartOffset = panOffset
                }
            }
        }
    }

    // MARK: 工具栏（横屏竖排左侧）

    private var toolbarVertical: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                verticalSection("笔 / 橡皮") {
                    HStack(spacing: 6) {
                        compactToolButton("笔", active: tool == .pen) { tool = (tool == .pen ? .pan : .pen) }
                        compactToolButton("橡皮", active: tool == .eraser) { tool = (tool == .eraser ? .pan : .eraser) }
                    }
                }
                verticalSection("笔型") {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(PenType.allCases) { type in
                            compactToolButton(type.title, active: tool == .pen && penType == type) {
                                selectPenType(type)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                verticalSection("粗细 \(String(format: "%.1fmm", currentPenWidthMM))") {
                    HStack(spacing: 5) {
                        Slider(value: penWidthBinding,
                               in: penType.minWidthMM...penType.maxWidthMM,
                               step: 0.1)
                            .tint(DayTheme.purple)
                        Text(String(format: "%.1f", currentPenWidthMM))
                            .font(.system(size: 11, weight: .semibold))
                            .monospacedDigit()
                            .foregroundColor(DayTheme.text2)
                            .frame(width: 30, alignment: .trailing)
                    }
                }
                verticalSection("颜色") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 26), spacing: 6)], spacing: 6) {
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
                    }
                }
                verticalSection("画布 / 格式") {
                    VStack(alignment: .leading, spacing: 5) {
                        compactToolButton("画布 \(PaperSizes.label(for: paperWidthMM, height: paperHeightMM))", active: false) {
                            showSizeSheet = true
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        compactToolButton("格式 \(paperFormat.title)", active: false) {
                            showSizeSheet = true
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                verticalSection("操作") {
                    HStack(spacing: 6) {
                        compactToolButton("撤销", active: false) { canvasRef?.undoManager?.undo() }
                        compactToolButton("清空", active: false) { clearCanvas() }
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 10)
        }
    }

    private func verticalSection<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(DayTheme.text3)
            content()
        }
    }

    /// 竖排窄栏用的紧凑按钮
    private func compactToolButton(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .foregroundColor(active ? DayTheme.purpleSoft : DayTheme.text2)
                .padding(.horizontal, 8)
                .frame(height: 29)
                .background(active ? DayTheme.purple.opacity(0.15) : Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(active ? DayTheme.purple.opacity(0.45) : Color.black.opacity(0.1), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: 工具栏（竖屏横排顶部）

    private var toolbar: some View {
        VStack(spacing: 8) {
            // 第一行：笔 / 橡皮 · 笔型（圆珠笔 / 钢笔 / 铅笔 / 毛笔）· 粗细调节 · 撤销 / 清空
            HStack(spacing: 8) {
                // 默认即为拖动模式；再点一次已选中的「笔」/「橡皮」回到拖动
                toolButton("笔", active: tool == .pen) { tool = (tool == .pen ? .pan : .pen) }
                toolButton("橡皮", active: tool == .eraser) { tool = (tool == .eraser ? .pan : .eraser) }
                toolbarDivider
                ForEach(PenType.allCases) { type in
                    toolButton(type.title, active: tool == .pen && penType == type) {
                        selectPenType(type)
                    }
                }
                toolbarDivider
                HStack(spacing: 6) {
                    Text("粗细")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(DayTheme.text2)
                    Slider(value: penWidthBinding,
                           in: penType.minWidthMM...penType.maxWidthMM,
                           step: 0.1)
                        .frame(width: 118)
                        .tint(DayTheme.purple)
                    Text(String(format: "%.1fmm", currentPenWidthMM))
                        .font(.system(size: 12, weight: .semibold))
                        .monospacedDigit()
                        .foregroundColor(DayTheme.text2)
                        .frame(width: 50, alignment: .leading)
                }
                Spacer(minLength: 0)
                toolButton("撤销", active: false) {
                    canvasRef?.undoManager?.undo()
                }
                toolButton("清空", active: false) {
                    clearCanvas()
                }
            }
            // 第二行：颜色 · 画布尺寸 / 画布格式
            HStack(spacing: 8) {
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
                toolButton("画布 \(PaperSizes.label(for: paperWidthMM, height: paperHeightMM))", active: false) {
                    showSizeSheet = true
                }
                toolButton("格式 \(paperFormat.title)", active: false) {
                    showSizeSheet = true
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func selectPenType(_ type: PenType) {
        penType = type
        tool = .pen
        UserDefaults.standard.set(type.rawValue, forKey: PenType.penTypeKey)
    }

    private func loadPenPrefs() {
        if let raw = UserDefaults.standard.string(forKey: PenType.penTypeKey),
           let saved = PenType(rawValue: raw) {
            penType = saved
        }
        for type in PenType.allCases {
            penWidths[type.rawValue] = PenType.storedWidthMM(type)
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
                              inkType: penType.inkType,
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
                              },
                              onPencilSuppressionChanged: { suppressed in
                                  if isPencilSuppressed != suppressed {
                                      isPencilSuppressed = suppressed
                                  }
                              })
                .frame(width: canvasSize.width, height: canvasSize.height)
            PaperPatternView(format: paperFormat,
                             widthMM: paperWidthMM,
                             heightMM: paperHeightMM)
                .frame(width: canvasSize.width, height: canvasSize.height)
                .allowsHitTesting(false)
        }
        .frame(width: canvasSize.width, height: canvasSize.height)
        // 手写区域四周加 10mm 空白，作为到边缘的提示
        .padding(marginLogical)
        .background(Color.white)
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

    /// 纸张最开始（左上角）对齐视口左上角所需的位移：
    /// ZStack 默认居中，纸比视口高/宽时需向正方向平移让顶部/左侧贴住视口；
    /// 纸比视口矮/窄时需向负方向平移让顶部/左侧贴住视口。
    private func startOffset(viewport: CGSize) -> CGSize {
        // 按默认适配缩放（zoom = 1）计算，不受当前捏合倍数影响
        let pad = min(viewport.width, viewport.height) * 0.01
        let scale = max(80, viewport.width - pad) / paperOuterSize.width
        let pw = paperOuterSize.width * scale
        let ph = paperOuterSize.height * scale
        return CGSize(width: (pw - viewport.width) / 2,
                      height: (ph - viewport.height) / 2)
    }

    private func resetToStart(viewport: CGSize) {
        dragStartOffset = .zero
        zoomScale = 1
        zoomStart = 1
        panOffset = startOffset(viewport: viewport)
        dragStartOffset = panOffset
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
                let scaled = drawing.transformed(using: transform)
                drawing = scaled
                canvasRef?.drawing = scaled
            }
        }
        paperWidthMM = w
        paperHeightMM = h
        // 位移与缩放由 paperStage 的 onChange(of: paperOuterSize) 复位到纸张最开始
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
        if let raw = note.paperFormat, let fmt = PaperFormat(rawValue: raw) {
            paperFormat = fmt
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
                                  canvasHeightMM: Double(paperHeightMM),
                                  paperFormat: paperFormat.rawValue)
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
            let cg = ctx.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            PaperPatternRenderer.draw(format: paperFormat,
                                      widthMM: paperWidthMM,
                                      heightMM: paperHeightMM,
                                      in: cg,
                                      size: size)
            scaled.draw(in: CGRect(origin: .zero, size: size))
        }
        return composed.pngData()
    }
}

// MARK: - 画布大小设置面板

struct CanvasSizeSheet: View {
    let currentWidth: CGFloat
    let currentHeight: CGFloat
    let currentFormat: PaperFormat
    let onApply: (CGFloat, CGFloat) -> Void
    let onSelectFormat: (PaperFormat) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var customW = ""
    @State private var customH = ""
    @State private var errorText: String?
    @State private var selectedFormat: PaperFormat?

    private var activeFormat: PaperFormat { selectedFormat ?? currentFormat }

    private var currentLabel: String {
        "\(PaperSizePreset.mmText(currentWidth)) × \(PaperSizePreset.mmText(currentHeight)) mm · \(currentFormat.title)"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("画布设置")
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

                    Text("画布格式")
                        .font(.system(size: 12, weight: .bold))
                        .kerning(0.4)
                        .foregroundColor(DayTheme.text2)

                    DayCard {
                        ForEach(Array(PaperFormat.allCases.enumerated()), id: \.element.id) { idx, fmt in
                            formatRow(fmt)
                            if idx < PaperFormat.allCases.count - 1 { DayDivider() }
                        }
                    }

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

    private func formatRow(_ format: PaperFormat) -> some View {
        let selected = format == activeFormat
        return Button {
            selectedFormat = format
            onSelectFormat(format)
        } label: {
            HStack(spacing: 12) {
                PaperPatternPreview(format: format)
                VStack(alignment: .leading, spacing: 2) {
                    Text(format.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DayTheme.text)
                    Text(format.detail)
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
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

// MARK: - 手写文件导出与分享（图片 PNG / 文档 PDF，可分享到微信）

enum NoteExporter {
    /// 安全的文件名：去掉路径分隔符等非法字符
    static func safeFileName(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")
        let cleaned = raw.components(separatedBy: invalid).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "手写" : String(cleaned.prefix(60))
    }

    private static func noteGeometry(_ note: DayNote) -> (widthMM: CGFloat, heightMM: CGFloat, logical: CGSize, format: PaperFormat) {
        let w = CGFloat((note.canvasWidthMM ?? 210) >= 50 ? (note.canvasWidthMM ?? 210) : 210)
        let h = CGFloat((note.canvasHeightMM ?? 297) >= 50 ? (note.canvasHeightMM ?? 297) : 297)
        let logical = CGSize(width: 480, height: 480 * h / w)
        let fmt = note.paperFormat.flatMap { PaperFormat(rawValue: $0) } ?? .plain
        return (w, h, logical, fmt)
    }

    /// 整页渲染成图片（白底 + 画布底纹 + 笔迹），宽度默认 1440 像素
    static func pageImage(note: DayNote, pixelWidth: CGFloat = 1440) -> UIImage? {
        guard let data = try? Data(contentsOf: DayItemsStore.shared.noteDrawingURL(note)),
              let drawing = try? PKDrawing(data: data) else { return nil }
        let g = noteGeometry(note)
        let scale = pixelWidth / g.logical.width
        let size = CGSize(width: pixelWidth, height: (g.logical.height * scale).rounded())
        let strokes = drawing.image(from: CGRect(origin: .zero, size: g.logical), scale: scale)
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        fmt.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: fmt)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            UIColor.white.setFill()
            cg.fill(CGRect(origin: .zero, size: size))
            PaperPatternRenderer.draw(format: g.format,
                                      widthMM: g.widthMM,
                                      heightMM: g.heightMM,
                                      in: cg,
                                      size: size)
            strokes.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private static func shareDir() -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("NoteShare", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// 导出 PNG 图片文件（文件名用笔记标题）
    static func writePNG(note: DayNote) -> URL? {
        guard let image = pageImage(note: note), let png = image.pngData() else { return nil }
        let url = shareDir().appendingPathComponent(safeFileName(note.title) + ".png")
        do {
            try? FileManager.default.removeItem(at: url)
            try png.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    /// 导出 PDF 文档（页面尺寸按纸张实际毫米换算，内容为整页图片）
    static func writePDF(note: DayNote) -> URL? {
        guard let image = pageImage(note: note) else { return nil }
        let g = noteGeometry(note)
        let pageSize = CGSize(width: g.widthMM * 72 / 25.4, height: g.heightMM * 72 / 25.4)
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [
            kCGPDFContextTitle as String: note.title,
            kCGPDFContextCreator as String: "日历助手"
        ]
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize), format: format)
        let data = renderer.pdfData { ctx in
            ctx.beginPage()
            image.draw(in: CGRect(origin: .zero, size: pageSize))
        }
        let url = shareDir().appendingPathComponent(safeFileName(note.title) + ".pdf")
        do {
            try? FileManager.default.removeItem(at: url)
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

/// 待分享内容（item 形式给 sheet(item:) 用）
struct ShareItems: Identifiable {
    let id = UUID()
    let items: [Any]
}

/// 系统分享面板（可发微信好友 / 文件传输助手 / 存到文件等）
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
