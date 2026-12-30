import SwiftUI
import UIKit

// MARK: - 长按日期后的容器（当天内容 → 设置闹钟 / 录音 / 手写 / 从微信获取文件）

enum DayPage: Equatable {
    case list
    case alarmEdit(DayAlarm?)
    case recording
    case handwriting(DayNote?)
    case wechatFiles
}

struct DayDetailTarget: Identifiable {
    let id = UUID()
    let date: Date
    /// 从主界面左下角提示卡打开「当天内容」后要定位到的分区（nil 表示顶部）
    var focusSection: String? = nil
}

struct DayDetailView: View {
    let date: Date
    var focusSection: String? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var page: DayPage = .list
    @State private var toastText: String?
    @State private var toastWork: DispatchWorkItem?
    @State private var previewFile: DayFile?
    @ObservedObject private var items = DayItemsStore.shared

    private var dateKey: String { DayFormat.dateKey(date) }

    var body: some View {
        ZStack {
            DayTheme.background
            Group {
                switch page {
                case .list:
                    DayListView(date: date,
                                focusSection: focusSection,
                                onOpen: { p in go(p) },
                                onPreview: { f in previewFile = f },
                                onDone: { dismiss() })
                case .alarmEdit(let alarm):
                    AlarmEditView(date: date,
                                  existing: alarm,
                                  onBack: { go(.list) },
                                  onSaved: { a in
                                      items.saveAlarm(a)
                                      go(.list)
                                      showToast("已保存闹钟 · \(a.timeText) \(a.displayName)\(a.isRepeating ? " · \(a.repeatText)" : "")")
                                  })
                case .recording:
                    RecordingView(date: date,
                                  onBack: { go(.list) },
                                  onSaved: { rec in
                                      items.addRecording(rec)
                                      go(.list)
                                      showToast("已保存录音 · \(rec.title)")
                                  })
                case .handwriting(let note):
                    HandwritingView(date: date,
                                    existing: note,
                                    onBack: { go(.list) },
                                    onSaved: { saved in
                                        go(.list)
                                        showToast("已保存手写 · \(saved.title)")
                                    })
                case .wechatFiles:
                    WeChatImportView(date: date,
                                     onBack: { go(.list) },
                                     onImported: { imported in
                                         go(.list)
                                         if imported.count == 1, let f = imported.first {
                                             showToast("已保存到 \(DayFormat.monthDayText(date)) · \(f.title)")
                                         } else {
                                             showToast("已保存 \(imported.count) 个文件到 \(DayFormat.monthDayText(date))")
                                         }
                                     })
                }
            }
        }
        .preferredColorScheme(.light)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .overlay(alignment: .bottom) {
            if let t = toastText {
                DayToast(text: t)
            }
        }
        .fullScreenCover(item: $previewFile) { file in
            FilePreviewSheet(file: file, url: items.previewURL(for: file))
        }
        .animation(.easeInOut(duration: 0.16), value: page)
        .onAppear {
            items.refreshNotificationStatus()
            // 打开某天的「当天内容」后，外部（微信）导入的文件就存到这一天
            items.setActiveDay(dateKey)
        }
        .onDisappear {
            items.setActiveDay(DayFormat.dateKey(Date()))
        }
        .onReceive(NotificationCenter.default.publisher(for: .dayFileImported)) { note in
            guard page != .wechatFiles,
                  let f = note.object as? DayFile,
                  f.dateKey == dateKey else { return }
            go(.list)
            showToast("已保存到 \(DayFormat.monthDayText(date)) · \(f.title)")
        }
    }

    private func go(_ p: DayPage) {
        withAnimation(.easeInOut(duration: 0.16)) { page = p }
    }

    private func showToast(_ text: String) {
        toastWork?.cancel()
        withAnimation { toastText = text }
        let work = DispatchWorkItem { withAnimation { toastText = nil } }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9, execute: work)
    }
}

// MARK: - 当天内容（左栏概览 + 右栏闹钟 / 录音 / 手写 / 文件）

struct DayListView: View {
    let date: Date
    var focusSection: String? = nil
    let onOpen: (DayPage) -> Void
    let onPreview: (DayFile) -> Void
    let onDone: () -> Void

    @ObservedObject private var items = DayItemsStore.shared
    @ObservedObject private var holidays = HolidayStore.shared
    @ObservedObject private var player = RecordingPlayer.shared
    @State private var scrollProxy: ScrollViewProxy?
    @State private var renameTarget: DayFile?
    @State private var renameDraft = ""
    @FocusState private var renameFieldFocused: Bool
    /// 待分享的手写文件（弹出选择：图片 / 文档）以及已生成好的分享内容
    @State private var shareDialogNote: DayNote?
    @State private var shareItems: ShareItems?

    private let wechatGreen = Color(red: 0.027, green: 0.757, blue: 0.376)
    private let wechatInk = Color(red: 0.024, green: 0.478, blue: 0.259)

    private var dateKey: String { DayFormat.dateKey(date) }

    /// 「周五 · 农历冬月十七 · 圣诞节」
    private var subLine: String {
        var parts: [String] = [DayFormat.weekdayText(date)]
        if let info = LunarCalendar.info(for: date) {
            parts.append("农历\(info.monthName)\(info.dayName)")
            if let f = info.festival, !f.isEmpty { parts.append(f) }
        }
        return parts.joined(separator: " · ")
    }

    // MARK: 文件重命名弹窗（与手写保存命名弹窗一致：卡片固定在屏幕上方，全键盘在下方，互不遮挡）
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
                if let ext = renameTarget?.ext, !ext.isEmpty {
                    Text("给文件起个新名字，格式保持为 .\(ext)。")
                        .font(.system(size: 13))
                        .foregroundColor(DayTheme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("给文件起个新名字。")
                        .font(.system(size: 13))
                        .foregroundColor(DayTheme.text2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                TextField("文件名", text: $renameDraft)
                    .focused($renameFieldFocused)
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
                    Button("保存") {
                        if let target = renameTarget {
                            items.renameFile(target, to: renameDraft)
                        }
                        closeRenamePrompt()
                    }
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
        renameFieldFocused = false
        renameTarget = nil
    }

    var body: some View {
        GeometryReader { geo in
            let landscape = geo.size.width >= geo.size.height
            VStack(spacing: 0) {
                navBar
                if landscape {
                    HStack(spacing: 0) {
                        sideColumn
                            .frame(width: min(316, max(270, geo.size.width * 0.29)))
                        Rectangle().fill(DayTheme.line).frame(width: 1)
                        mainColumn
                    }
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing: 0) {
                                compactHeader
                                alarmSection.id("sec-alarm")
                                recordingSection.id("sec-rec")
                                noteSection.id("sec-note")
                                fileSection.id("sec-files")
                                Color.clear.frame(height: 16)
                            }
                            .padding(.horizontal, 20)
                        }
                        .scrollIndicators(.hidden)
                        .onAppear { scrollProxy = proxy }
                    }
                }
            }
        }
        .onAppear {
            if let focusSection {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                    scrollTo(focusSection)
                }
            }
        }
        .overlay {
            if renameTarget != nil {
                renameOverlay
            }
        }
        .confirmationDialog("分享手写文件",
                            isPresented: Binding(get: { shareDialogNote != nil },
                                                 set: { if !$0 { shareDialogNote = nil } }),
                            titleVisibility: .visible) {
            if let note = shareDialogNote {
                Button("以图片分享（PNG）") {
                    shareDialogNote = nil
                    if let url = NoteExporter.writePNG(note: note) {
                        shareItems = ShareItems(items: [url])
                    }
                }
                Button("以文档分享（PDF）") {
                    shareDialogNote = nil
                    if let url = NoteExporter.writePDF(note: note) {
                        shareItems = ShareItems(items: [url])
                    }
                }
            }
            Button("取消", role: .cancel) { shareDialogNote = nil }
        } message: {
            if let note = shareDialogNote {
                Text("「\(note.title)」导出后在系统分享面板里选择微信，即可发送给朋友或文件传输助手。")
            }
        }
        .sheet(item: $shareItems) { payload in
            ShareSheet(items: payload.items)
        }
    }

    private var navBar: some View {
        DayNavBar(title: "当天内容", backTitle: "返回", onBack: onDone) {
            Button {
                onDone()
            } label: {
                Text("完成")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(DayTheme.blue)
                    .padding(.vertical, 6)
                    .padding(.leading, 6)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: 左栏：日期 + 内容概览 + 微信文件提示

    private var sideColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(DayFormat.monthDayText(date))
                .font(.system(size: 30, weight: .semibold))
                .foregroundColor(DayTheme.text)
                .padding(.top, 2)
            Text(subLine)
                .font(.system(size: 13))
                .foregroundColor(DayTheme.text2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 5)

            Text("当天内容")
                .font(.system(size: 12, weight: .bold))
                .kerning(0.5)
                .foregroundColor(DayTheme.text2)
                .padding(.top, 18)
                .padding(.bottom, 9)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                statCard(title: "闹钟", count: items.alarmsFor(dateKey).count,
                         icon: "bell.fill", tint: DayTheme.amber, target: "sec-alarm")
                statCard(title: "录音", count: items.recordingsFor(dateKey).count,
                         icon: "mic.fill", tint: DayTheme.red, target: "sec-rec")
                statCard(title: "手写", count: items.notesFor(dateKey).count,
                         icon: "pencil", tint: DayTheme.blue, target: "sec-note")
                statCard(title: "文件", count: items.filesFor(dateKey).count,
                         icon: "doc.text.fill", tint: DayTheme.green, target: "sec-files")
            }

            Rectangle().fill(DayTheme.line).frame(height: 1).padding(.top, 16)

            Spacer(minLength: 14)

            wechatTipCard
        }
        .padding(.leading, 26)
        .padding(.trailing, 22)
        .padding(.top, 4)
        .padding(.bottom, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func statCard(title: String, count: Int, icon: String, tint: Color, target: String) -> some View {
        Button {
            scrollTo(target)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tint.opacity(0.14))
                        .frame(width: 26, height: 26)
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(tint)
                }
                .padding(.bottom, 3)
                Text("\(count)")
                    .font(.system(size: 21, weight: .bold))
                    .monospacedDigit()
                    .foregroundColor(DayTheme.text)
                Text(title)
                    .font(.system(size: 11.5))
                    .foregroundColor(DayTheme.text2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.78), in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(DayTheme.cardBorder, lineWidth: 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private var wechatTipCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(wechatInk)
                Text("微信文件")
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundColor(wechatInk)
            }
            Text("在微信里长按文件 → 用其他应用打开 → 选择「日历助手」，文件会直接出现在当天的「文件」里。")
                .font(.system(size: 12))
                .foregroundColor(DayTheme.text2)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button {
                onOpen(.wechatFiles)
            } label: {
                Text("查看获取方式 ›")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(DayTheme.blue)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [Color(red: 0.941, green: 0.980, blue: 0.953), Color.white],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 14)
        )
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(wechatGreen.opacity(0.22), lineWidth: 1))
    }

    // MARK: 竖屏时的紧凑头部

    private var compactHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(DayFormat.monthDayText(date))
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Text(DayFormat.weekdayText(date))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(DayTheme.text2)
            }
            Text(subLine)
                .font(.system(size: 12.5))
                .foregroundColor(DayTheme.text3)
                .padding(.top, 3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 4)
        .padding(.bottom, 2)
    }

    // MARK: 右栏内容流

    private var mainColumn: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    if items.notificationsDenied {
                        notifBanner
                    }
                    alarmSection.id("sec-alarm")
                    recordingSection.id("sec-rec")
                    noteSection.id("sec-note")
                    fileSection.id("sec-files")
                    Color.clear.frame(height: 14)
                }
                .padding(.leading, 24)
                .padding(.trailing, 26)
                .padding(.top, 2)
            }
            .scrollIndicators(.hidden)
            .onAppear { scrollProxy = proxy }
        }
    }

    private func scrollTo(_ id: String) {
        withAnimation(.easeInOut(duration: 0.28)) {
            scrollProxy?.scrollTo(id, anchor: .top)
        }
    }

    // 通知权限被拒绝时提示（否则闹钟到点不会响）
    private var notifBanner: some View {
        Button {
            if let url = URL(string: UIApplication.openSettingsURLString) {
                UIApplication.shared.open(url)
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "bell.slash.fill")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DayTheme.red)
                Text("通知权限未开启，闹钟到点不会响铃。点这里去系统设置开启。")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(DayTheme.text)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(DayTheme.text3)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(DayTheme.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(DayTheme.red.opacity(0.3), lineWidth: 1))
            .padding(.top, 8)
        }
        .buttonStyle(.plain)
    }

    // MARK: 闹钟

    @ViewBuilder
    private var alarmSection: some View {
        let list = items.alarmsFor(dateKey)
        DaySectionHeader(title: "闹钟", count: "\(list.count) 个")
        DayAddButton(title: "设置闹钟",
                     hint: "名称 · 星期 · 声音 · 跳过节假日",
                     tint: DayTheme.amber) {
            onOpen(.alarmEdit(nil))
        }
        .padding(.bottom, 8)
        DayCard {
            if list.isEmpty {
                emptyRow("暂无闹钟，点上方按钮添加")
            } else {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, alarm in
                    alarmRow(alarm)
                    if idx < list.count - 1 { DayDivider() }
                }
            }
        }
    }

    private func alarmRow(_ alarm: DayAlarm) -> some View {
        let skipped = alarm.skipHolidays && holidays.isHoliday(dateKey)
        return HStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(alarm.timeText)
                    .font(.system(size: 24, weight: .light))
                    .monospacedDigit()
                    .foregroundColor(alarm.enabled ? DayTheme.text : DayTheme.text3)
                Text(alarm.ampmText)
                    .font(.system(size: 11))
                    .foregroundColor(DayTheme.text3)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(alarm.displayName)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(alarm.enabled ? DayTheme.text : DayTheme.text3)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    if alarm.isRepeating { tag(alarm.repeatShortText, DayTheme.blue) }
                    if alarm.soundOn { tag("声音", DayTheme.text2) }
                    if alarm.vibrateOn { tag("震动", DayTheme.text2) }
                    if alarm.skipHolidays {
                        tag(skipped ? "节假日 · 不响铃" : "跳过节假日",
                            skipped ? DayTheme.red : DayTheme.text2)
                    }
                }
            }
            Spacer(minLength: 6)
            Toggle("", isOn: Binding(
                get: { alarm.enabled },
                set: { newValue in items.setAlarmEnabled(alarm, enabled: newValue) }
            ))
            .labelsHidden()
            .toggleStyle(SwitchToggleStyle(tint: DayTheme.green))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(.alarmEdit(alarm)) }
        .contextMenu {
            Button(role: .destructive) {
                items.deleteAlarm(alarm)
            } label: {
                Label("删除闹钟", systemImage: "trash")
            }
        }
    }

    // MARK: 录音

    @ViewBuilder
    private var recordingSection: some View {
        let list = items.recordingsFor(dateKey)
        DaySectionHeader(title: "录音", count: "\(list.count) 个")
        DayAddButton(title: "开始录音",
                     hint: "录制后仅可回放 · 不可编辑",
                     tint: DayTheme.red) {
            onOpen(.recording)
        }
        .padding(.bottom, 8)
        DayCard {
            if list.isEmpty {
                emptyRow("暂无录音，点上方按钮开始录制")
            } else {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, rec in
                    recordingRow(rec)
                    if idx < list.count - 1 { DayDivider() }
                }
            }
        }
    }

    private func recordingRow(_ rec: DayRecording) -> some View {
        let isPlaying = player.playingID == rec.id
        return HStack(spacing: 12) {
            Button {
                player.toggle(recording: rec)
            } label: {
                ZStack {
                    Circle()
                        .fill(DayTheme.red.opacity(0.10))
                        .frame(width: 34, height: 34)
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(DayTheme.red)
                        .offset(x: isPlaying ? 0 : 1)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(rec.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                    .lineLimit(1)
                Text("\(DayFormat.durationText(rec.duration)) · \(DayFormat.shortTimeText(rec.createdAt))")
                    .font(.system(size: 11.5))
                    .foregroundColor(DayTheme.text3)
            }
            Spacer(minLength: 8)
            MiniWave(seed: rec.id.hashValue)
                .frame(width: 64, height: 20)
            Text("仅回放")
                .font(.system(size: 10.5))
                .foregroundColor(DayTheme.text3)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .overlay(Capsule().stroke(Color.black.opacity(0.14), lineWidth: 1))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .contextMenu {
            Button(role: .destructive) {
                if player.playingID == rec.id { player.stop() }
                items.deleteRecording(rec)
            } label: {
                Label("删除录音", systemImage: "trash")
            }
        }
    }

    // MARK: 手写

    @ViewBuilder
    private var noteSection: some View {
        let list = items.notesFor(dateKey)
        DaySectionHeader(title: "手写", count: "\(list.count) 份")
        DayAddButton(title: "新建手写",
                     hint: "保存后可继续编辑",
                     tint: DayTheme.blue) {
            onOpen(.handwriting(nil))
        }
        .padding(.bottom, 8)
        DayCard {
            if list.isEmpty {
                emptyRow("暂无手写，点上方按钮开始手写")
            } else {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, note in
                    noteRow(note)
                    if idx < list.count - 1 { DayDivider() }
                }
            }
        }
    }

    private func noteRow(_ note: DayNote) -> some View {
        HStack(spacing: 12) {
            Group {
                if let img = items.noteThumbImage(note) {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFill()
                } else {
                    DayTheme.paper
                }
            }
            .frame(width: 36, height: 51)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(DayTheme.cardBorder, lineWidth: 1))

            VStack(alignment: .leading, spacing: 3) {
                Text(note.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                    .lineLimit(1)
                Text("\(DayFormat.shortTimeText(note.updatedAt)) · 可编辑")
                    .font(.system(size: 11.5))
                    .foregroundColor(DayTheme.text3)
            }
            Spacer(minLength: 8)
            Button {
                shareDialogNote = note
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DayTheme.blue)
                    .frame(width: 32, height: 30)
                    .background(DayTheme.blue.opacity(0.08), in: Capsule())
                    .overlay(Capsule().stroke(DayTheme.blue.opacity(0.28), lineWidth: 1))
            }
            .buttonStyle(.plain)
            Button {
                onOpen(.handwriting(note))
            } label: {
                Text("编辑")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(DayTheme.blue)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(DayTheme.blue.opacity(0.10), in: Capsule())
                    .overlay(Capsule().stroke(DayTheme.blue.opacity(0.32), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(.handwriting(note)) }
        .contextMenu {
            Button {
                if let url = NoteExporter.writePNG(note: note) {
                    shareItems = ShareItems(items: [url])
                }
            } label: {
                Label("分享为图片（PNG）", systemImage: "photo")
            }
            Button {
                if let url = NoteExporter.writePDF(note: note) {
                    shareItems = ShareItems(items: [url])
                }
            } label: {
                Label("分享为文档（PDF）", systemImage: "doc.richtext")
            }
            Button(role: .destructive) {
                items.deleteNote(note)
            } label: {
                Label("删除手写", systemImage: "trash")
            }
        }
    }

    // MARK: 文件（从微信 / 文件 App 导入）

    @ViewBuilder
    private var fileSection: some View {
        let list = items.filesFor(dateKey)
        DaySectionHeader(title: "文件", count: "\(list.count) 个")
        DayAddButton(title: "从微信获取文件",
                     hint: "微信群 · 文件传输助手 · 文件 App",
                     tint: wechatGreen,
                     icon: "bubble.left.and.bubble.right.fill") {
            onOpen(.wechatFiles)
        }
        .padding(.bottom, 8)
        DayCard {
            if list.isEmpty {
                emptyRow("暂无文件，点上方按钮从微信或「文件」App 导入")
            } else {
                ForEach(Array(list.enumerated()), id: \.element.id) { idx, file in
                    fileRow(file)
                    if idx < list.count - 1 { DayDivider() }
                }
            }
        }
    }

    private func fileRow(_ file: DayFile) -> some View {
        HStack(spacing: 12) {
            DayFileBadge(ext: file.ext, size: 36)
            VStack(alignment: .leading, spacing: 4) {
                Text(file.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                    .lineLimit(1)
                    .truncationMode(.middle)
                HStack(spacing: 5) {
                    Text(file.source.badgeText)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(file.source.fg)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(file.source.bg, in: RoundedRectangle(cornerRadius: 6))
                    Text(file.sizeText)
                        .font(.system(size: 11.5))
                        .foregroundColor(DayTheme.text3)
                    Text("·")
                        .font(.system(size: 11.5))
                        .foregroundColor(DayTheme.text3)
                    Text(DayFormat.shortTimeText(file.importedAt))
                        .font(.system(size: 11.5))
                        .foregroundColor(DayTheme.text3)
                }
                .lineLimit(1)
            }
            Spacer(minLength: 6)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(DayTheme.text3)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .onTapGesture { onPreview(file) }
        .contextMenu {
            Button {
                renameDraft = file.title
                renameTarget = file
                DispatchQueue.main.async { renameFieldFocused = true }
            } label: {
                Label("重命名文件", systemImage: "pencil")
            }
            Button(role: .destructive) {
                items.deleteFile(file)
            } label: {
                Label("删除文件", systemImage: "trash")
            }
        }
    }

    // MARK: 小部件

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 10.5))
            .foregroundColor(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.black.opacity(0.05), in: RoundedRectangle(cornerRadius: 6))
    }

    private func emptyRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(DayTheme.text3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
    }
}
