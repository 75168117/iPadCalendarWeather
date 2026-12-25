import SwiftUI

// MARK: - 设置闹钟界面

struct AlarmEditView: View {
    let date: Date
    let existing: DayAlarm?
    let onBack: () -> Void
    let onSaved: (DayAlarm) -> Void

    @ObservedObject private var holidays = HolidayStore.shared

    @State private var hour: Int
    @State private var minute: Int
    @State private var name: String
    @State private var soundOn: Bool
    @State private var vibrateOn: Bool
    @State private var skipHolidays: Bool
    @State private var showHolidaySettings = false
    @State private var showDeleteAlert = false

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
        } else {
            _hour = State(initialValue: 9)
            _minute = State(initialValue: 0)
            _name = State(initialValue: "")
            _soundOn = State(initialValue: true)
            _vibrateOn = State(initialValue: true)
            _skipHolidays = State(initialValue: true)
        }
    }

    private var dateKey: String { DayFormat.dateKey(date) }

    var body: some View {
        ZStack {
            if showHolidaySettings {
                HolidaySettingsView(onBack: { showHolidaySettings = false })
            } else {
                formPage
            }
        }
        .animation(.easeInOut(duration: 0.16), value: showHolidaySettings)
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
                    timePicker
                    nameCard
                    optionsCard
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

    // MARK: 节假日数据状态卡

    private var holidayCard: some View {
        let isHoliday = holidays.isHoliday(dateKey)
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
                .overlay(Rectangle().fill(Color.white.opacity(0.1)).frame(height: 1), alignment: .top)
        }
        .padding(14)
        .background(
            LinearGradient(colors: [DayTheme.green.opacity(0.12), Color.white.opacity(0.04)],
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
        var alarm: DayAlarm
        if let ex = existing {
            alarm = ex
            alarm.hour = hour
            alarm.minute = minute
            alarm.name = trimmed
            alarm.soundOn = soundOn
            alarm.vibrateOn = vibrateOn
            alarm.skipHolidays = skipHolidays
        } else {
            alarm = DayAlarm(dateKey: dateKey,
                             hour: hour,
                             minute: minute,
                             name: trimmed,
                             soundOn: soundOn,
                             vibrateOn: vibrateOn,
                             skipHolidays: skipHolidays,
                             enabled: true)
        }
        onSaved(alarm)
    }
}
