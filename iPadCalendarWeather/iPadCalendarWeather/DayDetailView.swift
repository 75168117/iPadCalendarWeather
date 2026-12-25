import SwiftUI
import UIKit

// MARK: - 长按日期后的容器（当天列表 → 设置闹钟 / 录音 / 手写）

enum DayPage: Equatable {
    case list
    case alarmEdit(DayAlarm?)
    case recording
    case handwriting(DayNote?)
}

struct DayDetailTarget: Identifiable {
    let id = UUID()
    let date: Date
}

struct DayDetailView: View {
    let date: Date
    @Environment(\.dismiss) private var dismiss
    @State private var page: DayPage = .list
    @State private var toastText: String?
    @State private var toastWork: DispatchWorkItem?
    @ObservedObject private var items = DayItemsStore.shared

    var body: some View {
        ZStack {
            DayTheme.background
            Group {
                switch page {
                case .list:
                    DayListView(date: date,
                                onOpen: { p in go(p) },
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
        .animation(.easeInOut(duration: 0.16), value: page)
        .onAppear {
            items.refreshNotificationStatus()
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

// MARK: - 当天内容列表（闹钟 / 录音 / 手写文件）

struct DayListView: View {
    let date: Date
    let onOpen: (DayPage) -> Void
    let onDone: () -> Void

    @ObservedObject private var items = DayItemsStore.shared
    @ObservedObject private var holidays = HolidayStore.shared
    @ObservedObject private var player = RecordingPlayer.shared

    private var dateKey: String { DayFormat.dateKey(date) }

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: "当天内容") {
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
            ScrollView {
                VStack(spacing: 0) {
                    DayTargetHeader(date: date)
                    if items.notificationsDenied {
                        notifBanner
                    }
                    alarmSection
                    recordingSection
                    noteSection
                    Color.clear.frame(height: 18)
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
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
                     hint: "名称 · 声音 · 震动 · 跳过节假日",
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
                    .font(.system(size: 25, weight: .light))
                    .monospacedDigit()
                    .foregroundColor(alarm.enabled ? DayTheme.text : DayTheme.text3)
                Text(alarm.ampmText)
                    .font(.system(size: 11))
                    .foregroundColor(DayTheme.text3)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(alarm.displayName)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(alarm.enabled ? DayTheme.text : DayTheme.text3)
                    .lineLimit(1)
                HStack(spacing: 5) {
                    if alarm.isRepeating { tag(alarm.repeatShortText, DayTheme.amber) }
                    if alarm.soundOn { tag("声音", DayTheme.text3) }
                    if alarm.vibrateOn { tag("震动", DayTheme.text3) }
                    if alarm.skipHolidays {
                        tag(skipped ? "节假日 · 不响铃" : "跳过节假日",
                            skipped ? DayTheme.red.opacity(0.9) : DayTheme.text3)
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
        DaySectionHeader(title: "录音", count: "\(list.count) 条")
        DayAddButton(title: "录音",
                     hint: "录制后仅可回放 · 不可编辑",
                     tint: DayTheme.cyan) {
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
        if !list.isEmpty {
            Text("录音保存后只能回放，不支持裁剪或编辑；长按条目可删除。")
                .font(.system(size: 12))
                .foregroundColor(DayTheme.text3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.top, 8)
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
                        .fill(DayTheme.cyan.opacity(0.16))
                        .frame(width: 38, height: 38)
                    Image(systemName: isPlaying ? "stop.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(DayTheme.cyan)
                        .offset(x: isPlaying ? 0 : 1)
                }
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 2) {
                Text(rec.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Text("\(DayFormat.durationText(rec.duration)) · \(DayFormat.shortTimeText(rec.createdAt))")
                    .font(.system(size: 12))
                    .foregroundColor(DayTheme.text3)
            }
            Spacer(minLength: 8)
            MiniWave(seed: rec.id.hashValue)
                .frame(width: 72, height: 24)
            Text("仅回放")
                .font(.system(size: 11))
                .foregroundColor(DayTheme.text3)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .overlay(Capsule().stroke(Color.black.opacity(0.14), lineWidth: 1))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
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

    // MARK: 手写文件

    @ViewBuilder
    private var noteSection: some View {
        let list = items.notesFor(dateKey)
        DaySectionHeader(title: "手写文件", count: "\(list.count) 份")
        DayAddButton(title: "手写",
                     hint: "保存后可继续编辑",
                     tint: DayTheme.purple) {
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
            .frame(width: 78, height: 46)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.black.opacity(0.28), lineWidth: 1))

            VStack(alignment: .leading, spacing: 2) {
                Text(note.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Text("\(DayFormat.shortTimeText(note.updatedAt)) · 可编辑")
                    .font(.system(size: 12))
                    .foregroundColor(DayTheme.text3)
            }
            Spacer(minLength: 8)
            Button {
                onOpen(.handwriting(note))
            } label: {
                Text("编辑")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(DayTheme.purpleSoft)
                    .padding(.horizontal, 13)
                    .frame(height: 32)
                    .background(DayTheme.purple.opacity(0.16), in: Capsule())
                    .overlay(Capsule().stroke(DayTheme.purple.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onTapGesture { onOpen(.handwriting(note)) }
        .contextMenu {
            Button(role: .destructive) {
                items.deleteNote(note)
            } label: {
                Label("删除手写", systemImage: "trash")
            }
        }
    }

    // MARK: 小部件

    private func tag(_ text: String, _ color: Color) -> some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundColor(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Color.black.opacity(0.055), in: RoundedRectangle(cornerRadius: 6))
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
