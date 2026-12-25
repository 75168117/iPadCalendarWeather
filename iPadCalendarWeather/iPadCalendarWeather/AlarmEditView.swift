import SwiftUI
import UIKit
import Foundation

// MARK: - 设置闹钟界面

struct AlarmEditView: View {
    let date: Date
    let existing: DayAlarm?
    let onBack: () -> Void
    let onSaved: (DayAlarm) -> Void

    @ObservedObject private var holidays = HolidayStore.shared
    @ObservedObject private var items = DayItemsStore.shared
    @Environment(\.scenePhase) private var scenePhase

    @State private var hour: Int
    @State private var minute: Int
    @State private var name: String
    @State private var soundOn: Bool
    @State private var vibrateOn: Bool
    @State private var skipHolidays: Bool
    @State private var repeatDays: [Int]
    @State private var showHolidaySettings = false
    @State private var showDeleteAlert = false
    @State private var testStatus: String?
    @State private var testOK = false

    init(date: Date,
         existing: DayAlarm?,
         onBack: @escaping () -> Void,
         onSaved: @escaping (DayAlarm) -> Void) {
        self.date = date
        self.existing = existing
        self.onBack = onBack
        self.onSaved = onSaved
        if let a = existing {
            _hour = State(initialValue: a.hour)
            _minute = State(initialValue: a.minute)
            _name = State(initialValue: a.name)
            _soundOn = State(initialValue: a.soundOn)
            _vibrateOn = State(initialValue: a.vibrateOn)
            _skipHolidays = State(initialValue: a.skipHolidays)
            _repeatDays = State(initialValue: a.repeatWeekdays)
        } else {
            _hour = State(initialValue: 9)
            _minute = State(initialValue: 0)
            _name = State(initialValue: "")
            _soundOn = State(initialValue: true)
            _vibrateOn = State(initialValue: true)
            _skipHolidays = State(initialValue: true)
            _repeatDays = State(initialValue: [])
        }
    }

    private var dateKey: String { DayFormat.dateKey(date) }

    /// 重复闹钟从首次设置的日期开始生效；编辑已有闹钟时沿用它的起始日期
    private var startDate: Date {
        existing.flatMap { DayFormat.date(fromKey: $0.dateKey) } ?? date
    }
    private var effectiveDateKey: String { DayFormat.dateKey(startDate) }

    var body: some View {
        ZStack {
            if showHolidaySettings {
                HolidaySettingsView(onBack: { showHolidaySettings = false })
            } else {
                formPage
            }
        }
        .animation(.easeInOut(duration: 0.16), value: showHolidaySettings)
        .onAppear {
            items.refreshNotificationStatus()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                items.refreshNotificationStatus()
            }
        }
    }

    // MARK: - 主表单

    private var formPage: some View {
        VStack(spacing: 0) {
            DayNavBar(title: "设置闹钟", backTitle: "返回", onBack: onBack) {
                Button {
                    save()
                } label: {
                    Text("保存")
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
                        permissionBanner
                    }
                    timePicker
                    if nonRepeatAlreadyPassed {
                        pastTimeWarning
                    }
                    weekdayCard
                    nameCard
                    optionsCard
                    testCard
                    if skipHolidays {
                        holidayCard
                    }
                    if existing != nil {
                        deleteButton
                    }
                    Color.clear.frame(height: 14)
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
            saveFooter
        }
        .alert("删除这个闹钟？", isPresented: $showDeleteAlert) {
            Button("删除", role: .destructive) {
                if let a = existing {
                    DayItemsStore.shared.deleteAlarm(a)
                }
                onBack()
            }
            Button("取消", role: .cancel) { }
        }
    }

    // MARK: 通知权限提示

    private var permissionBanner: some View {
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

    // MARK: 时间已过警告

    private var nonRepeatAlreadyPassed: Bool {
        guard repeatDays.isEmpty else { return false }
        let cal = Calendar.current
        var c = cal.dateComponents([.year, .month, .day], from: date)
        c.hour = hour
        c.minute = minute
        c.second = 0
        guard let fire = cal.date(from: c) else { return false }
        return fire <= Date()
    }

    private var pastTimeWarning: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundColor(DayTheme.amber)
                .padding(.top, 1)
            Text("所选时间已经过去，这个闹钟保存后不会响铃。请把时间改晚一点，或点亮下面的星期设为每周重复。")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(DayTheme.text)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 10)
        .background(DayTheme.amber.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(DayTheme.amber.opacity(0.32), lineWidth: 1))
        .padding(.top, 8)
    }

    // MARK: 星期重复

    private var weekdayCard: some View {
        DayCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("重复")
                        .font(.system(size: 16))
                        .foregroundColor(DayTheme.text)
                    Spacer()
                    Text(repeatSummary)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(repeatDays.isEmpty ? DayTheme.text3 : DayTheme.amber)
                }
                HStack(spacing: 4) {
                    ForEach(DayAlarm.weekdayOptions) { item in
                        let on = repeatDays.contains(item.value)
                        Button {
                            toggleWeekday(item.value)
                        } label: {
                            Text(item.label)
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(on ? Color(red: 0.11, green: 0.075, blue: 0.02) : DayTheme.text2)
                                .frame(width: 34, height: 34)
                                .background(on ? DayTheme.amber : Color.black.opacity(0.05), in: Circle())
                                .overlay(Circle().stroke(on ? Color.clear : Color.black.opacity(0.12), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity)
                    }
                }
                Text(repeatHint)
                    .font(.system(size: 12))
                    .foregroundColor(DayTheme.text3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .padding(.top, 10)
    }

    private var repeatSummary: String {
        if repeatDays.isEmpty { return "仅当天" }
        if repeatDays.count >= 7 { return "每天" }
        let names = DayAlarm.weekdayOptions.filter { repeatDays.contains($0.value) }.map { $0.label }
        return "每周" + names.joined(separator: "、")
    }

    private var repeatHint: String {
        let d = DayFormat.monthDayText(startDate)
        let t = String(format: "%02d:%02d", hour, minute)
        if repeatDays.isEmpty {
            return "不选星期：只在 \(d) \(t) 响铃一次。需要每周固定提醒就点亮上面的星期。"
        }
        let names = DayAlarm.weekdayOptions.filter { repeatDays.contains($0.value) }.map { $0.label }.joined()
        let skip = skipHolidays ? "，遇法定节假日自动跳过" : ""
        return "从 \(d) 起，每周\(names) \(t) 响铃\(skip)。"
    }

    private func toggleWeekday(_ value: Int) {
        if let idx = repeatDays.firstIndex(of: value) {
            repeatDays.remove(at: idx)
        } else {
            repeatDays.append(value)
        }
    }

    // MARK: 时间滚轮

    private var timeBinding: Binding<Date> {
        Binding<Date>(
            get: {
                Calendar.current.date(from: DateComponents(year: 2000, month: 6, day: 15, hour: hour, minute: minute)) ?? Date()
            },
            set: { newValue in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newValue)
                hour = comps.hour ?? hour
                minute = comps.minute ?? minute
            }
        )
    }

    private var timePicker: some View {
        VStack(spacing: 0) {
            DatePicker("", selection: timeBinding, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)
                .labelsHidden()
                .environment(\.locale, Locale(identifier: "zh_CN"))
                .frame(width: 230, height: 132)
                .clipped()
            Text("上下滑动可调整时间")
                .font(.system(size: 12))
                .foregroundColor(DayTheme.text3)
                .padding(.bottom, 6)
        }
        .padding(.top, 4)
    }

    // MARK: 名称

    private var nameCard: some View {
        DayCard {
            HStack(spacing: 12) {
                Text("名称")
                    .font(.system(size: 16))
                    .foregroundColor(DayTheme.text)
                TextField("添加名称，如：吃降压药", text: $name)
                    .font(.system(size: 16))
                    .foregroundColor(DayTheme.text)
                    .multilineTextAlignment(.trailing)
                    .submitLabel(.done)
                    .autocorrectionDisabled()
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
        }
        .padding(.top, 10)
    }

    // MARK: 提醒方式（声音 / 震动 / 智能跳过节假日，默认全部开启）

    private var optionsCard: some View {
        DayCard {
            optionRow(icon: "bell", tint: DayTheme.amber, title: "声音", value: "默认铃声", isOn: $soundOn)
            DayDivider()
            optionRow(icon: "iphone.radiowaves.left.and.right", tint: DayTheme.cyan, title: "震动", value: "提醒时震动", isOn: $vibrateOn)
            DayDivider()
            optionRow(icon: "calendar.badge.checkmark", tint: DayTheme.purple, title: "智能跳过节假日", value: "", isOn: $skipHolidays)
            DayDivider()
            Text("遇到法定节假日自动不响铃，调休补班照常提醒")
                .font(.system(size: 12.5))
                .foregroundColor(DayTheme.text3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.top, 2)
                .padding(.bottom, 11)
        }
        .padding(.top, 10)
    }

    private func optionRow(icon: String, tint: Color, title: String, value: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundColor(tint)
                .frame(width: 22)
            Text(title)
                .font(.system(size: 16))
                .foregroundColor(DayTheme.text)
            Spacer(minLength: 6)
            if !value.isEmpty {
                Text(value)
                    .font(.system(size: 13))
                    .foregroundColor(DayTheme.text3)
            }
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(SwitchToggleStyle(tint: DayTheme.green))
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 48)
    }

    // MARK: 测试提醒（验证通知权限与声音）

    private var testCard: some View {
        DayCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Image(systemName: "bell.badge")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(DayTheme.amber)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("测试提醒")
                            .font(.system(size: 16))
                            .foregroundColor(DayTheme.text)
                        Text("5 秒后按当前「声音」开关发一条测试提醒")
                            .font(.system(size: 12))
                            .foregroundColor(DayTheme.text3)
                    }
                    Spacer(minLength: 6)
                    Button {
                        runTest()
                    } label: {
                        Text("试响")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(DayTheme.amber)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .background(DayTheme.amber.opacity(0.14), in: Capsule())
                            .overlay(Capsule().stroke(DayTheme.amber.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                if let s = testStatus {
                    Text(s)
                        .font(.system(size: 12))
                        .foregroundColor(testOK ? DayTheme.greenSoft : DayTheme.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
        }
        .padding(.top, 10)
    }

    private func runTest() {
        testStatus = "正在安排…"
        testOK = false
        DayItemsStore.shared.sendTestNotification(after: 5, soundOn: soundOn) { ok in
            testOK = ok
            if ok {
                testStatus = "已安排：5 秒后会弹出一条测试提醒（请确认音量已打开，App 在前台或后台都能收到）。"
            } else {
                testStatus = "没有排上：通知权限未开启，请点上方红色提示去系统设置开启通知。"
            }
        }
    }

    // MARK: 节假日数据状态卡

    private var holidayCard: some View {
        let isHoliday = holidays.isHoliday(effectiveDateKey)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Text(holidays.coverageText.isEmpty ? "未更新" : holidays.coverageText)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(DayTheme.greenSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(DayTheme.green.opacity(0.2), in: RoundedRectangle(cornerRadius: 8))
                VStack(alignment: .leading, spacing: 2) {
                    Text(holidays.statusTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DayTheme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    Text("每天自动检测 · \(holidays.lastCheckedShortText)")
                        .font(.system(size: 12.5))
                        .foregroundColor(DayTheme.text3)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                Button {
                    showHolidaySettings = true
                } label: {
                    Text("配置")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(DayTheme.blueSoft)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(DayTheme.blue.opacity(0.14), in: Capsule())
                        .overlay(Capsule().stroke(DayTheme.blue.opacity(0.3), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Text(isHoliday
                 ? "当前日期是法定节假日，保存后这一天不会响铃"
                 : "更新源：\(holidays.sourceShortName) · 有新一年数据时自动更新到本地")
                .font(.system(size: 12))
                .foregroundColor(DayTheme.text3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
                .overlay(Rectangle().fill(Color.black.opacity(0.08)).frame(height: 1), alignment: .top)
        }
        .padding(14)
        .background(
            LinearGradient(colors: [DayTheme.green.opacity(0.12), Color.white.opacity(0.65)],
                           startPoint: .top, endPoint: .bottom),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(DayTheme.green.opacity(0.24), lineWidth: 1))
        .padding(.top, 10)
    }

    // MARK: 删除

    private var deleteButton: some View {
        Button {
            showDeleteAlert = true
        } label: {
            Text("删除闹钟")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(DayTheme.red)
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(DayTheme.red.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .padding(.top, 14)
    }

    // MARK: 底部保存按钮

    private var saveFooter: some View {
        Button {
            save()
        } label: {
            Text("保存闹钟")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Color(red: 0.11, green: 0.075, blue: 0.02))
                .frame(maxWidth: .infinity)
                .frame(height: 50)
                .background(
                    LinearGradient(colors: [Color(red: 1.0, green: 0.722, blue: 0.302),
                                            Color(red: 0.961, green: 0.620, blue: 0.043)],
                                   startPoint: .top, endPoint: .bottom),
                    in: RoundedRectangle(cornerRadius: 14)
                )
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 18)
        .background(
            LinearGradient(colors: [DayTheme.bg.opacity(0), DayTheme.bg.opacity(0.94)],
                           startPoint: .top, endPoint: .bottom)
        )
    }

    // MARK: - 保存

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let repeatValue: [Int]? = repeatDays.isEmpty ? nil : repeatDays.sorted()
        var alarm: DayAlarm
        if let ex = existing {
            alarm = ex
            alarm.hour = hour
            alarm.minute = minute
            alarm.name = trimmed
            alarm.soundOn = soundOn
            alarm.vibrateOn = vibrateOn
            alarm.skipHolidays = skipHolidays
            alarm.repeatDays = repeatValue
        } else {
            alarm = DayAlarm(dateKey: dateKey,
                             hour: hour,
                             minute: minute,
                             name: trimmed,
                             soundOn: soundOn,
                             vibrateOn: vibrateOn,
                             skipHolidays: skipHolidays,
                             enabled: true,
                             repeatDays: repeatValue)
        }
        onSaved(alarm)
    }
}
