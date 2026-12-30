import SwiftUI
import UIKit
import UniformTypeIdentifiers
import QuickLook

// MARK: - 文件类型徽标（PDF / DOC / XLS / PPT / IMG / ZIP / TXT…）

enum DayFileKind {
    static func badge(ext: String) -> String {
        switch ext.lowercased() {
        case "pdf": return "PDF"
        case "doc", "docx", "pages", "rtf": return "DOC"
        case "xls", "xlsx", "numbers", "csv": return "XLS"
        case "ppt", "pptx", "key": return "PPT"
        case "jpg", "jpeg", "png", "heic", "heif", "gif", "webp", "bmp", "tif", "tiff": return "IMG"
        case "zip", "rar", "7z", "tar", "gz": return "ZIP"
        case "txt", "md", "json", "xml", "log": return "TXT"
        default:
            let up = ext.uppercased()
            return up.isEmpty ? "FILE" : String(up.prefix(3))
        }
    }

    static func fg(ext: String) -> Color {
        switch ext.lowercased() {
        case "pdf": return Color(red: 0.79, green: 0.23, blue: 0.23)
        case "doc", "docx", "pages", "rtf": return Color(red: 0.16, green: 0.42, blue: 0.75)
        case "xls", "xlsx", "numbers", "csv": return Color(red: 0.18, green: 0.52, blue: 0.26)
        case "ppt", "pptx", "key": return Color(red: 0.84, green: 0.42, blue: 0.10)
        case "jpg", "jpeg", "png", "heic", "heif", "gif", "webp", "bmp", "tif", "tiff":
            return Color(red: 0.48, green: 0.27, blue: 0.72)
        case "zip", "rar", "7z", "tar", "gz": return Color(red: 0.71, green: 0.42, blue: 0.04)
        default: return Color(red: 0.37, green: 0.40, blue: 0.45)
        }
    }

    static func bg(ext: String) -> Color {
        switch ext.lowercased() {
        case "pdf": return Color(red: 0.99, green: 0.93, blue: 0.93)
        case "doc", "docx", "pages", "rtf": return Color(red: 0.92, green: 0.95, blue: 0.99)
        case "xls", "xlsx", "numbers", "csv": return Color(red: 0.92, green: 0.96, blue: 0.93)
        case "ppt", "pptx", "key": return Color(red: 0.99, green: 0.95, blue: 0.89)
        case "jpg", "jpeg", "png", "heic", "heif", "gif", "webp", "bmp", "tif", "tiff":
            return Color(red: 0.95, green: 0.92, blue: 0.98)
        case "zip", "rar", "7z", "tar", "gz": return Color(red: 0.99, green: 0.95, blue: 0.89)
        default: return Color(red: 0.93, green: 0.94, blue: 0.95)
        }
    }
}

struct DayFileBadge: View {
    let ext: String
    var size: CGFloat = 36

    var body: some View {
        Text(DayFileKind.badge(ext: ext))
            .font(.system(size: size * 0.27, weight: .heavy))
            .kerning(0.3)
            .foregroundColor(DayFileKind.fg(ext: ext))
            .frame(width: size, height: size)
            .background(DayFileKind.bg(ext: ext), in: RoundedRectangle(cornerRadius: size * 0.25))
    }
}

extension DayFileSource {
    var fg: Color {
        switch self {
        case .wechat: return Color(red: 0.03, green: 0.53, blue: 0.27)
        case .files:  return Color(red: 0.71, green: 0.42, blue: 0.04)
        case .other:  return DayTheme.blue
        }
    }

    var bg: Color {
        switch self {
        case .wechat: return Color(red: 0.91, green: 0.97, blue: 0.94)
        case .files:  return Color(red: 0.99, green: 0.95, blue: 0.89)
        case .other:  return Color(red: 0.92, green: 0.95, blue: 0.99)
        }
    }
}

// MARK: - 「从微信获取文件」页

private let wxGreen = Color(red: 0.027, green: 0.757, blue: 0.376)   // #07C160
private let wxSoft  = Color(red: 0.910, green: 0.973, blue: 0.937)   // #E8F8EF
private let wxInk   = Color(red: 0.024, green: 0.478, blue: 0.259)   // #067A42

struct WeChatImportView: View {
    let date: Date
    let onBack: () -> Void
    let onImported: ([DayFile]) -> Void

    @State private var showPicker = false
    @State private var pickFailed = false

    private var destLine: String {
        "\(DayFormat.monthDayText(date)) \(DayFormat.weekdayText(date))"
    }

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: "从微信获取文件", backTitle: "返回", onBack: onBack)
            ScrollView {
                VStack(spacing: 0) {
                    hero
                    destCard
                    stepPanel
                    pickerPanel
                    formats
                    Color.clear.frame(height: 16)
                }
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 24)
                .padding(.top, 4)
            }
            .scrollIndicators(.hidden)
        }
        .sheet(isPresented: $showPicker) {
            DocumentPicker { urls in
                showPicker = false
                handlePick(urls)
            }
        }
    }

    // MARK: 顶部绿色说明卡

    private var hero: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(wxGreen)
                    .frame(width: 46, height: 46)
                    .shadow(color: wxGreen.opacity(0.25), radius: 7, y: 3)
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("把微信里的文件保存到这天")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Text("微信群、文件传输助手里的文件，都能收进 \(DayFormat.monthDayText(date)) 的「文件」列表")
                    .font(.system(size: 12.5))
                    .foregroundColor(DayTheme.text2)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(
            LinearGradient(colors: [Color(red: 0.945, green: 0.980, blue: 0.957), Color.white],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(wxGreen.opacity(0.22), lineWidth: 1))
        .padding(.top, 6)
    }

    // MARK: 保存到哪一天

    private var destCard: some View {
        HStack(spacing: 11) {
            ZStack {
                RoundedRectangle(cornerRadius: 9)
                    .fill(DayTheme.blue.opacity(0.10))
                    .frame(width: 32, height: 32)
                Image(systemName: "calendar")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.blue)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text("保存到")
                    .font(.system(size: 11))
                    .foregroundColor(DayTheme.text3)
                Text(destLine)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(DayTheme.text)
            }
            Spacer(minLength: 8)
            Text("当前打开的日期")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(DayTheme.blue)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(DayTheme.blue.opacity(0.10), in: Capsule())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DayTheme.cardBorder, lineWidth: 1))
        .padding(.top, 10)
    }

    // MARK: 方式一

    private var stepPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("方式一 · 在微信里直接分享")
                    .font(.system(size: 14.5, weight: .bold))
                    .foregroundColor(DayTheme.text)
                Text("推荐")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundColor(wxInk)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(wxSoft, in: RoundedRectangle(cornerRadius: 6))
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: 10) {
                stepRow(1, "在微信群或文件传输助手里长按文件", "图片、Word、Excel、PDF、压缩包都可以")
                stepRow(2, "点「用其他应用打开」→ 选择「日历助手」", "也可以点「分享」，在分享面板里找到日历助手")
                stepRow(3, "回到日历助手，文件自动保存", "出现在 \(DayFormat.monthDayText(date)) 的「文件」列表里，可随时查看")
            }
            .padding(.top, 11)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DayTheme.cardBorder, lineWidth: 1))
        .padding(.top, 10)
    }

    private func stepRow(_ idx: Int, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text("\(idx)")
                .font(.system(size: 11, weight: .bold))
                .foregroundColor(DayTheme.blue)
                .frame(width: 20, height: 20)
                .background(DayTheme.blue.opacity(0.10), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(.system(size: 11.5))
                    .foregroundColor(DayTheme.text3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
    }

    // MARK: 方式二

    private var pickerPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("方式二 · 从「文件」App 选择")
                .font(.system(size: 14.5, weight: .bold))
                .foregroundColor(DayTheme.text)
            Text("如果文件已经在微信里点过「保存到文件」，可以直接从系统文件里选。")
                .font(.system(size: 12.5))
                .foregroundColor(DayTheme.text2)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 7)
            Button {
                pickFailed = false
                showPicker = true
            } label: {
                HStack(spacing: 7) {
                    Image(systemName: "folder")
                        .font(.system(size: 14, weight: .semibold))
                    Text("选择文件")
                        .font(.system(size: 14.5, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(DayTheme.blue, in: RoundedRectangle(cornerRadius: 12))
                .shadow(color: DayTheme.blue.opacity(0.22), radius: 7, y: 3)
            }
            .buttonStyle(.plain)
            .padding(.top, 11)
            if pickFailed {
                Text("没有导入成功，请检查所选文件是否仍在本机。")
                    .font(.system(size: 12))
                    .foregroundColor(DayTheme.red)
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.85), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(DayTheme.cardBorder, lineWidth: 1))
        .padding(.top, 10)
    }

    // MARK: 支持格式说明

    private var formats: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Text("支持的文件：")
                    .font(.system(size: 11.5))
                    .foregroundColor(DayTheme.text3)
                ForEach(["Word", "Excel", "PPT", "PDF", "图片", "文本", "压缩包"], id: \.self) { tag in
                    Text(tag)
                        .font(.system(size: 10.5))
                        .foregroundColor(DayTheme.text2)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 5))
                }
            }
            Text("文件保存在本机「日历助手」里，删除前一直可用。")
                .font(.system(size: 11.5))
                .foregroundColor(DayTheme.text3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 2)
        .padding(.top, 12)
    }

    private func handlePick(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        var imported: [DayFile] = []
        for u in urls {
            let scoped = u.startAccessingSecurityScopedResource()
            defer { if scoped { u.stopAccessingSecurityScopedResource() } }
            if let f = DayItemsStore.shared.importFile(from: u, dateKey: DayFormat.dateKey(date), source: .files) {
                imported.append(f)
            }
        }
        if imported.isEmpty {
            pickFailed = true
        } else {
            onImported(imported)
        }
    }
}

// MARK: - 系统文件选择器（从「文件」App 选择，复制进 App）

struct DocumentPicker: UIViewControllerRepresentable {
    var onPick: ([URL]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let vc = UIDocumentPickerViewController(forOpeningContentTypes: [UTType.item], asCopy: true)
        vc.allowsMultipleSelection = true
        vc.delegate = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: ([URL]) -> Void
        init(onPick: @escaping ([URL]) -> Void) { self.onPick = onPick }

        func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            onPick(urls)
        }
    }
}

// MARK: - 文件查看（QuickLook）

struct FilePreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let vc = QLPreviewController()
        vc.dataSource = context.coordinator
        return vc
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}

/// 带标题栏的 QuickLook 弹窗（标题栏可直接重命名文件）
struct FilePreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var file: DayFile
    @State private var url: URL
    @State private var reloadToken = UUID()
    @State private var showRenamePrompt = false
    @State private var draftName = ""
    @FocusState private var nameFieldFocused: Bool

    init(file: DayFile, url: URL) {
        _file = State(initialValue: file)
        _url = State(initialValue: url)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .semibold))
                        Text("返回")
                            .font(.system(size: 15, weight: .medium))
                    }
                    .foregroundColor(DayTheme.blue)
                    .padding(.vertical, 6)
                    .padding(.trailing, 2)
                }
                .buttonStyle(.plain)
                DayFileBadge(ext: file.ext, size: 28)
                Text(file.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 8)
                Button {
                    draftName = file.title
                    showRenamePrompt = true
                    DispatchQueue.main.async { nameFieldFocused = true }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "pencil")
                            .font(.system(size: 12, weight: .semibold))
                        Text("重命名")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(DayTheme.blue)
                    .padding(.horizontal, 10)
                    .frame(height: 30)
                    .background(DayTheme.blue.opacity(0.10), in: Capsule())
                    .overlay(Capsule().stroke(DayTheme.blue.opacity(0.30), lineWidth: 1))
                }
                .buttonStyle(.plain)
                Button {
                    dismiss()
                } label: {
                    Text("完成")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(DayTheme.blue)
                        .padding(.vertical, 6)
                        .padding(.leading, 8)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 18)
            .frame(height: 50)
            .background(DayTheme.bg)
            Rectangle().fill(DayTheme.line).frame(height: 1)
            FilePreview(url: url)
                .id(reloadToken)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(edges: .bottom)
        }
        .background(DayTheme.bg.ignoresSafeArea())
        .preferredColorScheme(.light)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .overlay {
            if showRenamePrompt {
                renameOverlay
            }
        }
    }

    // MARK: 重命名弹窗（与手写保存命名弹窗一致：卡片固定在屏幕上方，全键盘在下方，互不遮挡）
    private var renameOverlay: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { closeRenamePrompt() }
            VStack(alignment: .leading, spacing: 14) {
                Text("重命名文件")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Text(file.ext.isEmpty ? "给文件起个新名字。" : "给文件起个新名字，格式保持为 .\(file.ext)。")
                    .font(.system(size: 13))
                    .foregroundColor(DayTheme.text2)
                    .fixedSize(horizontal: false, vertical: true)
                TextField("文件名", text: $draftName)
                    .focused($nameFieldFocused)
                    .keyboardType(.default)
                    .font(.system(size: 16))
                    .foregroundColor(DayTheme.text)
                    .padding(.horizontal, 12)
                    .frame(height: 44)
                    .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 9))
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(DayTheme.cardBorder, lineWidth: 1))
                HStack(spacing: 12) {
                    Spacer(minLength: 0)
                    Button("取消") { closeRenamePrompt() }
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(DayTheme.text2)
                        .padding(.horizontal, 18)
                        .frame(height: 40)
                        .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 9))
                    Button("保存") { performRename() }
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 22)
                        .frame(height: 40)
                        .background(DayTheme.blue, in: RoundedRectangle(cornerRadius: 9))
                }
            }
            .padding(22)
            .frame(width: 440)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.24), radius: 24, y: 10)
            .padding(.top, 60)
        }
        .ignoresSafeArea(.keyboard)
    }

    private func closeRenamePrompt() {
        nameFieldFocused = false
        showRenamePrompt = false
    }

    private func performRename() {
        let store = DayItemsStore.shared
        let updated = store.renameFile(file, to: draftName)
        file = updated
        url = store.previewURL(for: updated)
        reloadToken = UUID()
        closeRenamePrompt()
    }
}
