import SwiftUI
import UIKit
import CoreLocation

// MARK: - 配色

extension Color {
    static let appBg       = Color(red: 0.965, green: 0.965, blue: 0.957)
    static let appCard     = Color(red: 0.965, green: 0.965, blue: 0.957)
    static let appCardSoft = Color(red: 0.941, green: 0.941, blue: 0.929)
    static let appLine     = Color(red: 0.851, green: 0.851, blue: 0.835)
    static let appGrid     = Color(red: 0.890, green: 0.890, blue: 0.878)
    static let appInk      = Color(red: 0.114, green: 0.114, blue: 0.114)
    static let appMuted    = Color(red: 0.722, green: 0.722, blue: 0.722)
    static let appMuted2   = Color(red: 0.608, green: 0.608, blue: 0.608)
    static let appRed      = Color(red: 0.875, green: 0.290, blue: 0.290)
    static let appRedSoft  = Color(red: 0.875, green: 0.290, blue: 0.290).opacity(0.10)
    static let appGreen    = Color(red: 0.220, green: 0.600, blue: 0.300) // 二十四节气
    static let appBlue     = Color(red: 0.160, green: 0.420, blue: 0.760) // 公历节日
    static let appDarkPill = Color(red: 0.200, green: 0.200, blue: 0.200)
}

private enum CalendarCell {
    case empty
    case day(Date, LunarInfo?)
}

private struct VisibleMonthKey: PreferenceKey {
    static var defaultValue: [Int: CGFloat] { [:] }
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue()) { a, _ in a }
    }
}

private struct ClockView: View {
    let u: CGFloat
    @State private var now = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .center, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(timeHM)
                    .font(.system(size: u * 0.066, weight: .ultraLight))
                    .monospacedDigit()
                    .tracking(-u * 0.0025)
                    .foregroundColor(.appInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                Text(timeSec)
                    .font(.system(size: u * 0.066, weight: .ultraLight))
                    .monospacedDigit()
                    .foregroundColor(.appRed)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            // 日期抬成加粗主视觉，日期与星期水平居中，深灰而非纯黑
            HStack(alignment: .firstTextBaseline, spacing: u * 0.007) {
                dateMD
                Text("星期\(weekdayCN)")
                    .font(.system(size: u * 0.0165, weight: .medium))
                    .foregroundColor(Color(red: 0.40, green: 0.40, blue: 0.40))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, u * 0.007)
            Text(clockLunar)
                .font(.system(size: u * 0.014, weight: .medium))
                .foregroundColor(.appMuted2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.top, u * 0.003)
                .frame(maxWidth: .infinity, alignment: .center)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, u * 0.026)
        .padding(.top, u * 0.020)
        .padding(.bottom, u * 0.012)
        .frame(height: u * 0.185)
        .onReceive(timer) { now = $0 }
    }

    private var timeHM: String { Self.hmFormatter.string(from: now) }

    private var timeSec: String {
        let s = Calendar.current.component(.second, from: now)
        return String(format: ":%02d", s)
    }

    /// 「12月28日」：深灰而非纯黑
    private var dateMD: some View {
        let c = Calendar.current
        let month = c.component(.month, from: now)
        let day = c.component(.day, from: now)
        let dateColor = Color(red: 0.34, green: 0.34, blue: 0.34)
        return HStack(spacing: 0) {
            Text(verbatim: "\(month)月")
                .font(.system(size: u * 0.032, weight: .bold))
                .foregroundColor(dateColor)
            Text(verbatim: "\(day)")
                .font(.system(size: u * 0.032, weight: .bold))
                .foregroundColor(dateColor)
            Text(verbatim: "日")
                .font(.system(size: u * 0.032, weight: .bold))
                .foregroundColor(dateColor)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var weekdayCN: String {
        LunarCalendar.info(for: now)?.weekdayCN ?? ""
    }

    private var clockLunar: String {
        let info = LunarCalendar.info(for: now)
        let c = Calendar.current
        let gz = info.map { "\($0.gzYear)【\($0.zodiac)年】 · \($0.gzMonth) \($0.gzDay)" } ?? ""
        return String(format: "%d年 · %@", c.component(.year, from: now), gz)
    }

    private static let hmFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()
}

struct ContentView: View {
    @StateObject private var store = WeatherStore()
    @ObservedObject private var dayItems = DayItemsStore.shared
    @ObservedObject private var holidays = HolidayStore.shared
    @ObservedObject private var ringer = AlarmRinger.shared
    @ObservedObject private var marks = DayMarksStore.shared
    @State private var displayedMonth = ContentView.monthStart(of: Date())
    @State private var visibleMonthID = ContentView.monthID(for: ContentView.monthStart(of: Date()))
    /// 用户正在停留的月份（用于从后台返回前台后把日历重新锚定回来）
    @State private var anchorMonthID: Int?
    @State private var today = Calendar.current.startOfDay(for: Date())
    @State private var alarmNow = Date()
    @State private var selectedDate = Calendar.current.startOfDay(for: Date())
    @State private var scrollProxy: ScrollViewProxy?
    @State private var programmaticScroll = false
    @State private var didInitialScroll = false
    @State private var showCitySheet = false
    @State private var showTools = false
    @State private var dayDetail: DayDetailTarget?
    /// 多日期标记：多选模式、已选日期 key、描述编辑弹窗
    @State private var multiSelectMode = false
    @State private var multiSelectedKeys: Set<String> = []
    /// 多选这组的颜色（默认蓝，对应 DayMarkPalette 下标 3）和别名（实时显示在日历格子里）
    @State private var multiColorIndex = 3
    @State private var multiAlias = ""
    /// 别名输入弹窗（避免点日期/组条时自动弹出占满下半屏的系统全键盘）
    @State private var showAliasPrompt = false
    @State private var aliasDraft = ""
    /// 正在多选模式里编辑的已有标记（nil 表示新建）
    @State private var multiEditingMark: DayMark?
    /// 滚动定位的令牌：后发起的滚动会作废旧的重试/收尾定时器
    @State private var scrollToken = 0
    @State private var markEditorContext: MarkEditorContext?
    @State private var showMarkList = false
    @State private var citySearch = ""
    @State private var batteryLevel: Float = -1
    @State private var midnightTimer: Timer?
    @State private var locManager = CLLocationManager()
    @State private var locDelegate = LocationDelegate()
    @State private var showSplash = true
    @State private var calendarReady = false
    @State private var weatherSettled = false
    @Environment(\.scenePhase) private var scenePhase

    private let refreshTimer = Timer.publish(every: 300, on: .main, in: .common).autoconnect()
    private let alarmTickTimer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    // MARK: - 主布局（全屏铺满，无外边距）

    var body: some View {
        ZStack {
            GeometryReader { geo in
            let u = min(geo.size.width, geo.size.height)
            let landscape = geo.size.width >= geo.size.height
            Group {
                if landscape {
                    HStack(spacing: 0) {
                        leftPane(u: u)
                            .frame(width: geo.size.width * 0.30)
                        Rectangle().fill(Color.appLine).frame(width: 1)
                        rightPane(u: u)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    VStack(spacing: 0) {
                        leftPane(u: u)
                            .frame(height: geo.size.height * 0.52)
                        Rectangle().fill(Color.appLine).frame(height: 1)
                        rightPane(u: u)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background(Color.appCard)
            }
            if showSplash {
                splashView
                    .transition(.opacity)
                    .zIndex(1)
            }
            if let event = ringer.ringing {
                AlarmRingingView(event: event)
                    .transition(.opacity)
                    .zIndex(2)
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            batteryLevel = UIDevice.current.batteryLevel
            scheduleMidnightRefresh()
            HolidayStore.shared.autoCheckIfNeeded()
            DayItemsStore.shared.refreshSchedulesOnForeground()
            AlarmRinger.shared.startMonitor()
            alarmNow = Date()
            Task {
                await store.load()
                weatherSettled = true
                tryDismissSplash()
            }
            // 兜底：即使天气接口很慢或离线，也保证闪屏在 2 秒内消失
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                dismissSplash()
            }
        }
        .onReceive(refreshTimer) { _ in
            Task { await store.load() }
        }
        .onReceive(alarmTickTimer) { _ in
            alarmNow = Date()
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                // 后台期间跨过零点或改了时区：回到前台先补一次日期切换检查
                scheduleMidnightRefresh()
                HolidayStore.shared.autoCheckIfNeeded()
                DayItemsStore.shared.refreshSchedulesOnForeground()
                AlarmRinger.shared.startMonitor()
                alarmNow = Date()
                // 回到前台时重新定位到离开前停留的月份，避免日历被滚回 1950 年 1 月
                restoreMonthAnchor()
                if Calendar.current.startOfDay(for: Date()) != today {
                    handleDayChange()
                } else if let t = store.lastUpdated, Date().timeIntervalSince(t) > 120 {
                    Task { await store.load() }
                }
                // 跨天回到前台时，若没打开某天内容页，外部导入目标日期同步到新的一天
                if dayDetail == nil {
                    DayItemsStore.shared.resetActiveDayToToday()
                }
            }
        }
        .onDisappear {
            midnightTimer?.invalidate()
            midnightTimer = nil
        }
        .sheet(isPresented: $showCitySheet) { citySheet }
        .fullScreenCover(isPresented: $showTools) { ToolsView() }
        .sheet(item: $markEditorContext) { ctx in
            MarkEditorSheet(dateKeys: ctx.dateKeys,
                            existing: ctx.existing,
                            onSave: { title, keys, colorIdx in
                                if let existing = ctx.existing {
                                    marks.updateMark(existing, title: title, dateKeys: keys, colorIndex: colorIdx)
                                } else {
                                    marks.addMark(title: title, dateKeys: keys, colorIndex: colorIdx)
                                }
                                if ctx.fromMultiSelect { exitMultiSelect() }
                            },
                            onDelete: nil)
        }
        .sheet(isPresented: $showMarkList) {
            MarkListSheet(store: marks,
                          onCreateNew: {
                              showMarkList = false
                              DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                  enterMultiSelect()
                              }
                          },
                          onEdit: { mark in
                              showMarkList = false
                              DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                                  enterMultiSelect(editing: mark)
                              }
                          })
        }
        .alert("标记别名", isPresented: $showAliasPrompt) {
            TextField("如：出差北京、项目截止…", text: $aliasDraft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button("取消", role: .cancel) { }
            Button("确定") { multiAlias = aliasDraft }
        } message: {
            Text("给这组日期起个名字，会直接显示在日历格子的横条上；留空则显示「未命名」。")
        }
        .fullScreenCover(item: $dayDetail) { target in
            DayDetailView(date: target.date, focusSection: target.focusSection)
        }
        // 从微信「用其他应用打开」/ 分享到日历助手时，系统把文件 URL 传进来，直接保存到当天
        .onOpenURL { url in
            // 没打开某天内容页时，按当前真实今天保存，避免跨天后仍存到昨天
            if dayDetail == nil {
                DayItemsStore.shared.resetActiveDayToToday()
            }
            DayItemsStore.shared.handleIncomingFile(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: .dayFileImported)) { note in
            guard let f = note.object as? DayFile else { return }
            // 当天内容页没打开时，直接为文件所属日期打开它，方便立刻看到刚保存的文件
            if dayDetail == nil {
                showCitySheet = false
                let date = DayFormat.date(fromKey: f.dateKey) ?? Date()
                dayDetail = DayDetailTarget(date: date)
            }
        }
        .onChange(of: ringer.ringing?.id) { newValue in
            // 闹钟响铃时关掉正在展示的弹窗/全屏页，保证响铃界面在最上层
            if newValue != nil {
                dayDetail = nil
                showCitySheet = false
            }
        }
        .onChange(of: calendarReady) { _ in tryDismissSplash() }
        .onChange(of: weatherSettled) { _ in tryDismissSplash() }
        .onChange(of: dayDetail?.id) { newValue in
            // 从全屏「当天内容」页返回时（尤其是隔天返回），底层日历可能被系统重排或滚回顶部（1950 年 1 月），
            // 等 cover 收起动画结束后重新锚定到离开前停留的月份
            if newValue == nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    restoreMonthAnchor()
                }
            }
        }
    }

    // MARK: - 启动闪屏（背后完成日历定位与天气加载，就绪后淡出，避免看到日期跳动）

    private func tryDismissSplash() {
        guard showSplash, calendarReady, weatherSettled else { return }
        dismissSplash()
    }

    private func dismissSplash() {
        guard showSplash else { return }
        withAnimation(.easeOut(duration: 0.35)) {
            showSplash = false
        }
    }

    private var splashView: some View {
        GeometryReader { geo in
            let u = min(geo.size.width, geo.size.height)
            let info = LunarCalendar.info(for: today)
            ZStack {
                Color.appCard
                VStack(spacing: u * 0.018) {
                    Text("日历助手")
                        .font(.system(size: u * 0.052, weight: .light))
                        .foregroundColor(.appInk)
                    Rectangle()
                        .fill(Color.appRed)
                        .frame(width: u * 0.05, height: 2)
                    Text(splashDateText)
                        .font(.system(size: u * 0.020))
                        .foregroundColor(.appMuted2)
                    if let i = info {
                        Text("\(i.gzYear)【\(i.zodiac)年】 \(i.monthName)\(i.dayName) · 星期\(i.weekdayCN)")
                            .font(.system(size: u * 0.016))
                            .foregroundColor(.appMuted)
                    }
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .appRed))
                        .scaleEffect(1.2)
                        .padding(.top, u * 0.03)
                }
            }
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
    }

    private var splashDateText: String {
        let c = Calendar.current
        return String(format: "%d年%02d月%02d日",
                      c.component(.year, from: today),
                      c.component(.month, from: today),
                      c.component(.day, from: today))
    }

    // MARK: - 左栏：时钟 + 天气

    private func leftPane(u: CGFloat) -> some View {
        GeometryReader { geo in
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 0) {
                    ClockView(u: u)
                    Rectangle().fill(Color.appLine).frame(height: 1)
                    weatherArea(u: u)
                    Spacer(minLength: 0)
                    toolsButton(u: u)
                    leftHintCard(u: u)
                }
                .frame(minHeight: geo.size.height)
            }
        }
    }

    /// 顶部工具行左侧的「年 / 月」下拉选择（与右侧「今」按钮同一高度）
    private func yearMonthDropdowns(u: CGFloat) -> some View {
        let curYear = visibleMonthID / 12
        let curMonth = visibleMonthID % 12 + 1
        return HStack(spacing: u * 0.006) {
            Menu {
                ForEach(1950...2050, id: \.self) { y in
                    Button {
                        jumpToYearMonth(y, curMonth)
                    } label: {
                        if y == curYear {
                            Label { Text(verbatim: "\(y)年") } icon: { Image(systemName: "checkmark") }
                        } else {
                            Text(verbatim: "\(y)年")
                        }
                    }
                }
            } label: {
                dropdownLabel("\(curYear)年", u: u)
            }
            Menu {
                ForEach(1...12, id: \.self) { m in
                    Button {
                        jumpToYearMonth(curYear, m)
                    } label: {
                        if m == curMonth {
                            Label { Text(verbatim: "\(m)月") } icon: { Image(systemName: "checkmark") }
                        } else {
                            Text(verbatim: "\(m)月")
                        }
                    }
                }
            } label: {
                dropdownLabel("\(curMonth)月", u: u)
            }
        }
    }

    private func dropdownLabel(_ text: String, u: CGFloat) -> some View {
        HStack(spacing: u * 0.004) {
            Text(text)
                .font(.system(size: u * 0.017, weight: .bold))
                .foregroundColor(.appInk)
            Image(systemName: "chevron.down")
                .font(.system(size: u * 0.010, weight: .bold))
                .foregroundColor(.appMuted)
        }
        .padding(.horizontal, u * 0.009)
        .frame(height: u * 0.052)
        .background(Color.white, in: RoundedRectangle(cornerRadius: u * 0.010))
        .overlay(RoundedRectangle(cornerRadius: u * 0.010).stroke(Color.appLine, lineWidth: 1))
        .contentShape(Rectangle())
    }

    private func jumpToYearMonth(_ year: Int, _ month: Int) {
        let mid = min(max(year * 12 + (month - 1), Self.minMonthID), Self.maxMonthID)
        selectedDate = Self.date(fromMonthID: mid)
        scrollToMonth(mid)
    }

    /// 左下角「工具」入口按钮（位于「打开当天内容」上方，进入工具页面）
    private func toolsButton(u: CGFloat) -> some View {
        Button {
            showTools = true
        } label: {
            HStack(spacing: u * 0.008) {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.system(size: u * 0.016, weight: .semibold))
                Text("工具")
                    .font(.system(size: u * 0.016, weight: .bold))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: u * 0.013, weight: .bold))
            }
            .foregroundColor(.appBlue)
            .padding(.horizontal, u * 0.014)
            .frame(maxWidth: .infinity)
            .frame(height: u * 0.052)
            .background(Color.white, in: RoundedRectangle(cornerRadius: u * 0.012))
            .overlay(RoundedRectangle(cornerRadius: u * 0.012).stroke(Color.appBlue.opacity(0.45), lineWidth: 1))
            .shadow(color: Color.appBlue.opacity(0.06), radius: 4, y: 2)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, u * 0.026)
        .padding(.bottom, u * 0.008)
    }

    /// 左下角快捷入口：只保留一个「打开当天内容」按钮
    private func leftHintCard(u: CGFloat) -> some View {
        Button {
            openDayDetail(section: nil)
        } label: {
            HStack(spacing: u * 0.008) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: u * 0.016, weight: .semibold))
                Text("打开当天内容")
                    .font(.system(size: u * 0.016, weight: .bold))
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: u * 0.013, weight: .bold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, u * 0.014)
            .frame(maxWidth: .infinity)
            .frame(height: u * 0.056)
            .background(Color.appBlue, in: RoundedRectangle(cornerRadius: u * 0.012))
            .shadow(color: Color.appBlue.opacity(0.18), radius: 5, y: 2)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, u * 0.026)
        .padding(.bottom, u * 0.014)
    }

    private func openDayDetail(section: String?) {
        dayDetail = DayDetailTarget(date: selectedDate, focusSection: section)
    }

    private func weatherArea(u: CGFloat) -> some View {
        VStack(spacing: 0) {
            // 城市 + PM2.5
            HStack {
                Button { showCitySheet = true } label: {
                    HStack(spacing: u * 0.005) {
                        Image(systemName: "scope")
                            .font(.system(size: u * 0.013))
                            .foregroundColor(.appRed)
                        Text(store.city.name)
                            .foregroundColor(.appMuted2)
                        Image(systemName: "chevron.down")
                            .font(.system(size: u * 0.010))
                            .foregroundColor(.appMuted)
                    }
                }
                .buttonStyle(.plain)
                Spacer(minLength: 0)
                if let pm = store.weather.pm25 {
                    HStack(spacing: u * 0.004) {
                        Image(systemName: "dot.circle")
                            .font(.system(size: u * 0.012))
                            .foregroundColor(.appRed)
                        Text("PM2.5 \(pm)")
                            .foregroundColor(.appMuted)
                    }
                    .font(.system(size: u * 0.012))
                    .lineLimit(1)
                }
            }
            .font(.system(size: u * 0.014))
            .padding(.top, u * 0.010)
            .padding(.bottom, u * 0.004)

            // 当前天气
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: u * 0.004) {
                    HStack(alignment: .top, spacing: 0) {
                        Text("\(store.weather.temp)")
                            .font(.system(size: u * 0.076, weight: .light))
                            .foregroundColor(.appInk)
                        Text("°")
                            .font(.system(size: u * 0.038, weight: .light))
                            .foregroundColor(.appInk)
                            .padding(.top, u * 0.004)
                    }
                    Text("\(store.weather.condition) · \(store.weather.wind)\n实时天气 · 体感 \(store.weather.feel)°")
                        .font(.system(size: u * 0.0125))
                        .foregroundColor(.appMuted)
                        .lineSpacing(u * 0.003)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                VStack(spacing: u * 0.003) {
                    WeatherGlyph(kind: store.weather.icon)
                        .frame(width: u * 0.066, height: u * 0.066)
                    Text(store.weather.condition)
                        .font(.system(size: u * 0.014))
                        .foregroundColor(.appMuted2)
                }
            }
            .padding(.bottom, u * 0.006)

            // 今天 / 明天 / 后天：左「星期 + 日期」、中「图标 + 天气」、右「高/低°C」，行高加大
            VStack(spacing: 0) {
                ForEach(store.weather.days.indices, id: \.self) { idx in
                    let day = store.weather.days[idx]
                    let cal = Calendar.current
                    let fDate = cal.date(byAdding: .day, value: idx, to: Date()) ?? Date()
                    let month = cal.component(.month, from: fDate)
                    let dayOfMonth = cal.component(.day, from: fDate)
                    let wd = cal.component(.weekday, from: fDate)
                    let weekName = ["日", "一", "二", "三", "四", "五", "六"][wd - 1]
                    let dayTitle = idx == 0 ? "今天" : "周\(weekName)"
                    HStack(alignment: .center, spacing: u * 0.008) {
                        VStack(alignment: .leading, spacing: u * 0.002) {
                            Text(dayTitle)
                                .font(.system(size: u * 0.020, weight: .semibold))
                                .foregroundColor(.appInk)
                                .lineLimit(1)
                            Text(verbatim: "\(month)/\(dayOfMonth)")
                                .font(.system(size: u * 0.0125))
                                .foregroundColor(.appMuted)
                                .lineLimit(1)
                        }
                        .frame(width: u * 0.075, alignment: .leading)
                        Spacer(minLength: 0)
                        VStack(spacing: u * 0.017) {
                            WeatherGlyph(kind: day.icon)
                                .frame(width: u * 0.036, height: u * 0.036)
                            Text(day.text)
                                .font(.system(size: u * 0.0125))
                                .foregroundColor(.appMuted2)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        .frame(width: u * 0.110, alignment: .center)
                        .offset(y: u * 0.006)
                        Spacer(minLength: 0)
                        Text(verbatim: "\(day.high)/\(day.low)°C")
                            .font(.system(size: u * 0.019, weight: .medium))
                            .foregroundColor(.appInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(width: u * 0.095, alignment: .trailing)
                    }
                    .frame(height: u * 0.090)
                    if idx < store.weather.days.count - 1 {
                        Rectangle().fill(Color.appLine).frame(height: 1)
                    }
                }
            }
            .overlay(
                VStack(spacing: 0) {
                    Rectangle().fill(Color.appLine).frame(height: 1)
                    Spacer()
                    Rectangle().fill(Color.appLine).frame(height: 1)
                }
            )
        }
        .padding(.horizontal, u * 0.026)
        .padding(.bottom, u * 0.006)
    }

    // MARK: - 右栏：万年历

    private func rightPane(u: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center, spacing: u * 0.008) {
                if multiSelectMode {
                    Text(multiHeaderText)
                        .font(.system(size: u * 0.019, weight: .bold))
                        .foregroundColor(multiGroupColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(multiSelectionSummary)
                        .font(.system(size: u * 0.0155))
                        .foregroundColor(.appMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                } else {
                    yearMonthDropdowns(u: u)
                }
                Spacer(minLength: u * 0.008)
                HStack(spacing: u * 0.008) {
                    todayButton(u: u, action: jumpToday)
                    monthNavButton("‹ 上一月", u: u, action: { goMonth(-1) })
                    monthNavButton("下一月 ›", u: u, action: { goMonth(1) })
                    if !multiSelectMode {
                        pillButton("多选", u: u, highlighted: false) { enterMultiSelect() }
                        pillButton("标记", u: u, highlighted: false) { showMarkList = true }
                    }
                    HStack(spacing: u * 0.005) {
                        if batteryLevel >= 0 {
                            Text("\(Int(batteryLevel * 100))%")
                                .font(.system(size: u * 0.015))
                                .foregroundColor(.appMuted)
                        }
                        batteryView(u: u)
                    }
                }
            }
            .padding(.bottom, u * 0.012)

            weekBar(u: u)
            if multiSelectMode {
                multiSelectBar(u: u)
            }
            monthScroller(u: u)
        }
        .padding(.horizontal, u * 0.028)
        .padding(.top, u * 0.018)
        .padding(.bottom, u * 0.012)
    }

    /// 「今」按钮：红底白字突出显示，方便一眼找到回到今天
    private func todayButton(u: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("今")
                .font(.system(size: u * 0.022, weight: .bold))
                .foregroundColor(.white)
                .frame(width: u * 0.052, height: u * 0.052)
                .background(Color.appRed, in: RoundedRectangle(cornerRadius: u * 0.012))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 上一月 / 下一月按钮（文字更直观）
    private func monthNavButton(_ title: String, u: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: u * 0.0155, weight: .medium))
                .foregroundColor(.appMuted2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, u * 0.009)
                .frame(height: u * 0.052)
                .contentShape(Rectangle())
                .overlay(RoundedRectangle(cornerRadius: u * 0.012).stroke(Color.appLine, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func pillButton(_ title: String, u: CGFloat, highlighted: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: u * 0.0165, weight: .semibold))
                .foregroundColor(highlighted ? .white : .appInk)
                .padding(.horizontal, u * 0.011)
                .frame(height: u * 0.052)
                .background(highlighted ? Color.appBlue : Color.clear,
                            in: RoundedRectangle(cornerRadius: u * 0.010))
                .overlay(
                    RoundedRectangle(cornerRadius: u * 0.010)
                        .stroke(highlighted ? Color.appBlue : Color.appLine, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    /// 当前多选这组的颜色
    private var multiGroupColor: Color { DayMarkPalette.color(multiColorIndex) }

    private var multiHeaderText: String {
        if multiEditingMark != nil {
            return "编辑标记 · \(multiSelectedKeys.count) 天"
        }
        return multiSelectedKeys.isEmpty ? "选择多个日期" : "已选 \(multiSelectedKeys.count) 天"
    }

    private var sortedMultiKeys: [String] { multiSelectedKeys.sorted() }

    /// 多选模式下的组条：颜色圆点 · 别名输入框 · 清空/取消/保存标记；第二行是已选日期 chips（点 × 移除）
    private func multiSelectBar(u: CGFloat) -> some View {
        let gc = multiGroupColor
        return VStack(spacing: u * 0.007) {
            HStack(spacing: u * 0.006) {
                ForEach(Array(DayMarkPalette.colors.enumerated()), id: \.offset) { idx, c in
                    Button {
                        multiColorIndex = idx
                    } label: {
                        ZStack {
                            Circle().fill(c).frame(width: u * 0.018, height: u * 0.018)
                            if idx == multiColorIndex {
                                Circle().stroke(c.opacity(0.55), lineWidth: 1.6)
                                    .frame(width: u * 0.027, height: u * 0.027)
                            }
                        }
                        .frame(width: u * 0.029, height: u * 0.029)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    aliasDraft = multiAlias
                    showAliasPrompt = true
                } label: {
                    HStack(spacing: u * 0.005) {
                        Image(systemName: "pencil")
                            .font(.system(size: u * 0.013, weight: .semibold))
                            .foregroundColor(gc.opacity(0.8))
                        Text(multiAlias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                             ? "输入别名（如：出差北京）"
                             : multiAlias)
                            .font(.system(size: u * 0.0155, weight: .semibold))
                            .foregroundColor(gc)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, u * 0.008)
                    .frame(height: u * 0.034)
                    .background(gc.opacity(0.10), in: RoundedRectangle(cornerRadius: u * 0.008))
                    .overlay(RoundedRectangle(cornerRadius: u * 0.008).stroke(gc.opacity(0.55), lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    multiSelectedKeys.removeAll()
                } label: {
                    Text("清空")
                        .font(.system(size: u * 0.0145, weight: .semibold))
                        .foregroundColor(multiSelectedKeys.isEmpty ? .appMuted : .appMuted2)
                        .padding(.horizontal, u * 0.005)
                        .frame(height: u * 0.034)
                }
                .buttonStyle(.plain)
                .disabled(multiSelectedKeys.isEmpty)

                Button {
                    exitMultiSelect()
                } label: {
                    Text("取消")
                        .font(.system(size: u * 0.0145, weight: .semibold))
                        .foregroundColor(.appMuted2)
                        .padding(.horizontal, u * 0.005)
                        .frame(height: u * 0.034)
                }
                .buttonStyle(.plain)

                Button {
                    saveMultiMark()
                } label: {
                    Text(multiEditingMark == nil ? "保存标记" : "保存修改")
                        .font(.system(size: u * 0.0145, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, u * 0.012)
                        .frame(height: u * 0.034)
                        .background(multiSelectedKeys.isEmpty ? Color.appMuted.opacity(0.45) : gc,
                                    in: RoundedRectangle(cornerRadius: u * 0.008))
                }
                .buttonStyle(.plain)
                .disabled(multiSelectedKeys.isEmpty)
            }

            // 第二行固定高度（空提示 / 日期 chips 高度一致），避免选中第一天的瞬间组条变高、日历重排
            if sortedMultiKeys.isEmpty {
                Text("点日历里的日期开始选择，可翻月选择多天")
                    .font(.system(size: u * 0.0125))
                    .foregroundColor(.appMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, u * 0.002)
                    .frame(height: u * 0.027)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: u * 0.005) {
                        ForEach(sortedMultiKeys, id: \.self) { key in
                            multiChip(key, color: gc, u: u)
                        }
                    }
                }
                .frame(height: u * 0.027)
            }
        }
        .padding(.horizontal, u * 0.010)
        .padding(.vertical, u * 0.008)
        .background(Color.white, in: RoundedRectangle(cornerRadius: u * 0.012))
        .overlay(RoundedRectangle(cornerRadius: u * 0.012).stroke(gc.opacity(0.55), lineWidth: 1))
        .shadow(color: gc.opacity(0.08), radius: 5, y: 2)
        .padding(.bottom, u * 0.008)
    }

    /// 组条第二行的已选日期 chip，点右侧 × 移除这一天
    private func multiChip(_ key: String, color: Color, u: CGFloat) -> some View {
        HStack(spacing: u * 0.004) {
            Text(MarkDateText.chipText(key, referenceKey: sortedMultiKeys.first))
                .font(.system(size: u * 0.012, weight: .semibold))
                .foregroundColor(color)
                .lineLimit(1)
            Button {
                multiSelectedKeys.remove(key)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: u * 0.008, weight: .bold))
                    .foregroundColor(color)
                    .frame(width: u * 0.016, height: u * 0.016)
                    .background(Color.white, in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.leading, u * 0.008)
        .padding(.trailing, u * 0.003)
        .frame(height: u * 0.025)
        .background(color.opacity(0.13), in: Capsule())
        .overlay(Capsule().stroke(color.opacity(0.55), lineWidth: 1))
    }

    private func batteryView(u: CGFloat) -> some View {
        let level = max(0, min(1, batteryLevel < 0 ? 0.7 : CGFloat(batteryLevel)))
        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: u * 0.004)
                .stroke(Color.appMuted2, lineWidth: 1)
                .frame(width: u * 0.032, height: u * 0.015)
            RoundedRectangle(cornerRadius: u * 0.002)
                .fill(Color.appDarkPill)
                .frame(width: u * 0.027 * level, height: u * 0.009)
                .padding(.leading, u * 0.002)
            Rectangle()
                .fill(Color.appMuted2)
                .frame(width: u * 0.002, height: u * 0.007)
                .offset(x: u * 0.033)
        }
    }

    private func weekBar(u: CGFloat) -> some View {
        HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { idx in
                Text(["一", "二", "三", "四", "五", "六", "日"][idx])
                    .font(.system(size: u * 0.016))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: u * 0.040)
                    .background(idx >= 5 ? Color.appRed : Color.appDarkPill)
            }
        }
        .clipShape(Capsule())
        .padding(.bottom, u * 0.008)
    }

    private func monthScroller(u: CGFloat) -> some View {
        GeometryReader { geo in
            let titleH = u * 0.028
            let rowH = max((geo.size.height - titleH) / 6, u * 0.060)
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 0) {
                        ForEach(Self.allMonthIDs, id: \.self) { mid in
                            monthPage(id: mid, u: u, rowH: rowH, titleH: titleH)
                                .id(mid)
                        }
                    }
                }
                .coordinateSpace(name: "calScroll")
                // 容器尺寸变化（横竖屏旋转、分屏、闪屏收起、多选条出现/消失）都会改变每月行高，
                // LazyVStack 重排后滚动偏移会漂移甚至滚回顶部（1950 年 1 月），
                // 因此每次尺寸变化都把用户当前停留的月份重新贴回顶部
                .onChange(of: geo.size) { _ in
                    if calendarReady {
                        let target = anchorMonthID ?? visibleMonthID
                        reanchorMonth(target)
                    } else {
                        let target = Self.monthID(for: Date())
                        proxy.scrollTo(target, anchor: .top)
                    }
                }
                .onPreferenceChange(VisibleMonthKey.self) { dict in
                    // 退到后台/返回前台、或全屏「当天内容」页遮挡期间，系统会重排底层布局并上报无效坐标，
                    // 此时忽略，避免显示的月份被改成 1950 年 1 月
                    guard scenePhase == .active, !programmaticScroll, dayDetail == nil else { return }
                    guard let id = Self.topVisibleMonth(dict) else { return }
                    // 单次偏好更新若跨越多月（旋转/重排异常），视为无效坐标丢弃
                    guard abs(id - visibleMonthID) <= 2 else { return }
                    anchorMonthID = id
                    guard id != visibleMonthID else { return }
                    visibleMonthID = id
                    displayedMonth = Self.date(fromMonthID: id)
                }
                .onAppear {
                    scrollProxy = proxy
                    guard !didInitialScroll else { return }
                    didInitialScroll = true
                    let target = Self.monthID(for: Date())
                    anchorMonthID = target
                    visibleMonthID = target
                    displayedMonth = Self.date(fromMonthID: target)
                    programmaticScroll = true
                    // 等 ScrollView 完成首次布局后再定位到当前月，多次重试避免 LazyVStack 估算偏差
                    for delay in [0.05, 0.25, 0.55] {
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            proxy.scrollTo(target, anchor: .top)
                        }
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
                        programmaticScroll = false
                        if visibleMonthID != target {
                            visibleMonthID = target
                            displayedMonth = Self.date(fromMonthID: target)
                        }
                        calendarReady = true
                        tryDismissSplash()
                    }
                }
            }
        }
    }

    private func monthPage(id: Int, u: CGFloat, rowH: CGFloat, titleH: CGFloat) -> some View {
        let year = id / 12
        let month = id % 12 + 1
        let cs = Self.cachedCells(id)
        // 按当月实际占用的行数渲染（4～6 行）：最后一行整行空白时不再保留，避免出现空行
        let rows = max(1, cs.count / 7)
        return VStack(spacing: 0) {
            Text(verbatim: "\(year)年\(month)月")
                .font(.system(size: u * 0.0145, weight: .medium))
                .foregroundColor(.appMuted2)
                .frame(maxWidth: .infinity)
                .frame(height: titleH)
            gridView(cells: cs, rows: rows, rowH: rowH, u: u)
                .frame(height: rowH * CGFloat(rows))
        }
        .background(
            GeometryReader { gp in
                Color.clear.preference(key: VisibleMonthKey.self,
                                       value: [id: gp.frame(in: .named("calScroll")).minY])
            }
        )
    }

    private func gridView(cells cs: [CalendarCell], rows: Int, rowH: CGFloat, u: CGFloat) -> some View {
        GeometryReader { geo in
            let colW = geo.size.width / 7
            ZStack {
                Path { p in
                    if rows > 1 {
                        for i in 1..<rows {
                            let y = rowH * CGFloat(i)
                            p.move(to: CGPoint(x: 0, y: y))
                            p.addLine(to: CGPoint(x: geo.size.width, y: y))
                        }
                    }
                    for j in 1..<7 {
                        let x = colW * CGFloat(j)
                        p.move(to: CGPoint(x: x, y: 0))
                        p.addLine(to: CGPoint(x: x, y: geo.size.height))
                    }
                }
                .stroke(Color.appGrid, lineWidth: 1)

                VStack(spacing: 0) {
                    ForEach(0..<rows, id: \.self) { r in
                        HStack(spacing: 0) {
                            ForEach(0..<7, id: \.self) { c in
                                cellView(index: r * 7 + c, cells: cs, u: u)
                                    .frame(width: colW, height: rowH)
                            }
                        }
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .overlay(Rectangle().stroke(Color.appGrid, lineWidth: 1))
        }
    }

    private func cellView(index: Int, cells cs: [CalendarCell], u: CGFloat) -> some View {
        Group {
            if index < cs.count {
                switch cs[index] {
                case .day(let date, let info):
                    let cal = Calendar.current
                    let dayNum = cal.component(.day, from: date)
                    let weekday = cal.component(.weekday, from: date)
                    let isWeekend = (weekday == 1 || weekday == 7)
                    let isToday = isSameDay(date, today)
                    let isSelected = isSameDay(date, selectedDate)
                    let dateKey = DayFormat.dateKey(date)
                    let isMultiOn = multiSelectMode && multiSelectedKeys.contains(dateKey)
                    let cellMarks = marks.marks(on: dateKey)
                    let numberRed = isWeekend || (info?.isFestive ?? false)
                    let daysInMonth = cal.range(of: .day, in: .month, for: date)?.count ?? 31
                    // 同一组里相邻的日期（同一行、同一月内）连成一条色带：只在整段首尾做圆角
                    let isRowStart = (weekday == 2) || (dayNum == 1)
                    let isRowEnd = (weekday == 1) || (dayNum == daysInMonth)
                    let prevKey = cal.date(byAdding: .day, value: -1, to: date).map { DayFormat.dateKey($0) } ?? ""
                    let nextKey = cal.date(byAdding: .day, value: 1, to: date).map { DayFormat.dateKey($0) } ?? ""
                    let multiRunStart = isRowStart || !multiSelectedKeys.contains(prevKey)
                    let multiRunEnd = isRowEnd || !multiSelectedKeys.contains(nextKey)
                    let tone = info?.labelTone ?? .normal
                    let labelColor: Color = {
                        switch tone {
                        case .festival:  return .appRed
                        case .solarTerm: return .appGreen
                        case .lunarMonth: return Color(red: 0.46, green: 0.46, blue: 0.46)
                        case .normal:    return Color(red: 0.46, green: 0.46, blue: 0.46)
                        }
                    }()
                    let hasAlarm = dayItems.hasUpcomingAlarm(on: date, now: alarmNow)
                    let hasContent = dayItems.hasAnyContent(dateKey)
                    // 选中日期铺满整格的浅色背景；今天保留红色描边
                    let cellFill: Color = {
                        if isSelected && !multiSelectMode { return Color.appBlue.opacity(0.13) }
                        return Color.clear
                    }()
                    let cellStroke: Color = {
                        if isSelected && !multiSelectMode { return Color.appBlue.opacity(0.75) }
                        if isToday { return Color.appRed }
                        return Color.clear
                    }()
                    let aliasText = multiAlias.trimmingCharacters(in: .whitespacesAndNewlines)
                    ZStack(alignment: .topLeading) {
                        // 选中日期的浅色背景（铺满整格，位于标记横条之下）
                        if isSelected && !multiSelectMode || isToday {
                            RoundedRectangle(cornerRadius: u * 0.008)
                                .fill(cellFill)
                                .overlay(
                                    RoundedRectangle(cornerRadius: u * 0.008)
                                        .stroke(cellStroke,
                                                lineWidth: (isToday && isSelected && !multiSelectMode) ? 1.5 : 1)
                                )
                                .padding(.horizontal, u * 0.002)
                                .padding(.vertical, u * 0.002)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .allowsHitTesting(false)
                        }

                        // 小高度横条标识（连续日期无缝相连，横条内直接显示标识名）
                        // 同一天有多个标记时各自用不同颜色、自下而上堆叠显示
                        if isMultiOn {
                            markBar(aliasText.isEmpty ? "未命名" : aliasText,
                                    color: multiGroupColor, editing: true,
                                    runStart: multiRunStart, runEnd: multiRunEnd, u: u)
                        } else if !cellMarks.isEmpty {
                            stackedMarkBars(cellMarks,
                                            isRowStart: isRowStart, isRowEnd: isRowEnd,
                                            prevKey: prevKey, nextKey: nextKey, u: u)
                        }

                        VStack(spacing: u * 0.005) {
                            Text("\(dayNum)")
                                .font(.system(size: u * 0.038, weight: isMultiOn ? .bold : .semibold))
                                .monospacedDigit()
                                .foregroundColor(isMultiOn ? multiGroupColor : (numberRed ? .appRed : .appInk))
                            if !isMultiOn {
                                Text(info?.label ?? "")
                                    .font(.system(size: u * 0.0165,
                                                  weight: tone == .normal ? .medium : .semibold))
                                    .foregroundColor(labelColor)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                        }
                        .padding(.horizontal, u * 0.008)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)

                        if hasAlarm {
                            // 负内边距：让角标紧贴格子左上角并轻微压住网格线
                            alarmBadge(u: u)
                                .padding(.top, -u * 0.0025)
                                .padding(.leading, -u * 0.0025)
                        }

                        if hasContent && !isMultiOn {
                            // 右上角蓝点：该日期有闹钟 / 录音 / 手写 / 文件
                            Circle()
                                .fill(Color.appBlue)
                                .frame(width: u * 0.0115, height: u * 0.0115)
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                                .padding(.top, u * 0.006)
                                .padding(.trailing, u * 0.006)
                                .allowsHitTesting(false)
                        }

                        if isMultiOn {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: u * 0.020))
                                .foregroundColor(.appBlue)
                                .background(Circle().fill(Color.white).frame(width: u * 0.014, height: u * 0.014))
                                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                                .padding(.top, u * 0.004)
                                .padding(.trailing, u * 0.004)
                                .allowsHitTesting(false)
                        }
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        if multiSelectMode {
                            selectedDate = date
                            toggleMultiSelection(date)
                        } else {
                            selectedDate = date
                        }
                    }
                    .onLongPressGesture(minimumDuration: 0.45, maximumDistance: 30) {
                        guard !multiSelectMode else { return }
                        selectedDate = date
                        dayDetail = DayDetailTarget(date: date)
                    }
                case .empty:
                    Color.clear
                }
            } else {
                Color.clear
            }
        }
    }

    /// 小高度横条本体（供单条或堆叠复用）
    private func markBarContent(_ label: String, color: Color, editing: Bool,
                                runStart: Bool, runEnd: Bool, u: CGFloat, height: CGFloat) -> some View {
        let radius = height * 0.42
        let sideInset = u * 0.005
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: runStart ? radius : 0,
            bottomLeadingRadius: runStart ? radius : 0,
            bottomTrailingRadius: runEnd ? radius : 0,
            topTrailingRadius: runEnd ? radius : 0,
            style: .continuous
        )
        return ZStack {
            shape.fill(color.opacity(editing ? 0.92 : 0.95))
            Text(label)
                .font(.system(size: height * 0.52, weight: .bold))
                .foregroundColor(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .truncationMode(.tail)
                .padding(.horizontal, u * 0.006)
        }
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height)
        .padding(.leading, runStart ? sideInset : 0)
        .padding(.trailing, runEnd ? sideInset : 0)
    }

    /// 单条横条（贴底）
    private func markBar(_ label: String, color: Color, editing: Bool,
                         runStart: Bool, runEnd: Bool, u: CGFloat) -> some View {
        markBarContent(label, color: color, editing: editing,
                       runStart: runStart, runEnd: runEnd, u: u, height: u * 0.021)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .padding(.bottom, u * 0.006)
            .allowsHitTesting(false)
    }

    /// 同一天多个标记：按全局固定 slot 绝对定位、自下而上堆叠。
    /// 同一标识在所有日期 slot 相同 → 落在同一水平线、连成一条直线；颜色也全局固定。
    private func stackedMarkBars(_ marksOnDay: [DayMark],
                                 isRowStart: Bool, isRowEnd: Bool,
                                 prevKey: String, nextKey: String, u: CGFloat) -> some View {
        let barH = u * 0.018
        let gap = u * 0.002
        let bottomPad = u * 0.005
        let maxSlot = 3
        let hiddenCount = marksOnDay.filter { (marks.layouts[$0.id]?.slot ?? 0) >= maxSlot }.count
        let topVisibleSlot = marksOnDay.compactMap({ marks.layouts[$0.id]?.slot })
            .filter { $0 < maxSlot }.max() ?? 0
        return ZStack(alignment: .bottom) {
            ForEach(marksOnDay, id: \.id) { mark in
                let layout = marks.layouts[mark.id] ?? DayMarkLayout(slot: 0, colorIndex: mark.colorIndex)
                if layout.slot < maxSlot {
                    let color = DayMarkPalette.color(layout.colorIndex)
                    let rStart = isRowStart || !mark.dateKeys.contains(prevKey)
                    let rEnd = isRowEnd || !mark.dateKeys.contains(nextKey)
                    let extra = (layout.slot == topVisibleSlot) ? hiddenCount : 0
                    let label = extra > 0 ? "\(mark.title) +\(extra)" : mark.title
                    markBarContent(label, color: color, editing: false,
                                   runStart: rStart, runEnd: rEnd, u: u, height: barH)
                        .padding(.bottom, bottomPad + CGFloat(layout.slot) * (barH + gap))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .allowsHitTesting(false)
    }

    /// 日期格子左上角的小方框「闹」角标
    private func alarmBadge(u: CGFloat) -> some View {
        Text("闹")
            .font(.system(size: u * 0.0145, weight: .bold))
            .foregroundColor(.appRed)
            .frame(width: u * 0.030, height: u * 0.030)
            .background(Color.appRedSoft, in: RoundedRectangle(cornerRadius: u * 0.005))
            .overlay(
                RoundedRectangle(cornerRadius: u * 0.005)
                    .stroke(Color.appRed.opacity(0.8), lineWidth: 1)
            )
    }

    // MARK: - 城市选择（全国城市 + 搜索 + 定位反查城市名）

    private var filteredGroups: [CityGroup] {
        let kw = citySearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty else { return cityGroups }
        return cityGroups.compactMap { group in
            if group.province.contains(kw) { return group }
            let matched = group.cities.filter { $0.name.contains(kw) }
            return matched.isEmpty ? nil : CityGroup(province: group.province, cities: matched)
        }
    }

    private var citySheet: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        locateMe()
                    } label: {
                        Label("定位当前位置", systemImage: "location.fill")
                            .foregroundColor(.appRed)
                    }
                }
                ForEach(filteredGroups) { group in
                    Section(group.province) {
                        ForEach(group.cities) { city in
                            Button {
                                store.selectCity(city)
                                showCitySheet = false
                            } label: {
                                HStack {
                                    Text(city.name).foregroundColor(.appInk)
                                    Spacer()
                                    if city.name == store.city.name {
                                        Image(systemName: "checkmark").foregroundColor(.appRed)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $citySearch,
                        placement: .navigationBarDrawer(displayMode: .always),
                        prompt: "搜索城市或省份")
            .navigationTitle("选择城市")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { showCitySheet = false }
                }
            }
        }
        .presentationDetents([.large])
    }

    private func locateMe() {
        locDelegate.onLocation = { loc in
            let name = CityLocator.nearest(lat: loc.coordinate.latitude,
                                           lon: loc.coordinate.longitude)?.name ?? "未知位置"
            let city = City(name: name,
                            lat: loc.coordinate.latitude,
                            lon: loc.coordinate.longitude)
            store.selectCity(city)
            showCitySheet = false
        }
        locManager.delegate = locDelegate
        locManager.requestWhenInUseAuthorization()
        locManager.requestLocation()
    }

    // MARK: - 数据与工具

    private static var cellCache: [Int: [CalendarCell]] = [:]

    private static func cachedCells(_ id: Int) -> [CalendarCell] {
        if let cached = cellCache[id] { return cached }
        let cal = Calendar.current
        let year = id / 12
        let monthVal = id % 12 + 1
        guard let first = cal.date(from: DateComponents(year: year, month: monthVal, day: 1)),
              let range = cal.range(of: .day, in: .month, for: first) else { return [] }
        let lead = (cal.component(.weekday, from: first) + 5) % 7 // 周一为第一列
        var result = [CalendarCell](repeating: .empty, count: lead)
        for d in range {
            if let date = cal.date(from: DateComponents(year: year, month: monthVal, day: d)) {
                result.append(.day(date, LunarCalendar.info(for: date)))
            }
        }
        while result.count % 7 != 0 { result.append(.empty) }
        cellCache[id] = result
        return result
    }

    private var selectedInfo: LunarInfo? { LunarCalendar.info(for: selectedDate) }

    // MARK: - 多日期标记操作

    private var multiSelectionSummary: String {
        guard !multiSelectedKeys.isEmpty else { return "点日期选择，可翻月多选" }
        return MarkDateText.summary(Array(multiSelectedKeys), includeCount: false)
    }

    private func enterMultiSelect() {
        let keep = anchorMonthID ?? visibleMonthID
        multiEditingMark = nil
        multiSelectedKeys.removeAll()
        multiAlias = ""
        multiColorIndex = 3
        multiSelectMode = true
        reanchorMonth(keep)
    }

    /// 从「标记」列表点「编辑」进入多选编辑状态：带入该标记的日期、别名和颜色，直接在主界面上改
    private func enterMultiSelect(editing mark: DayMark) {
        multiEditingMark = mark
        multiSelectedKeys = Set(mark.dateKeys)
        multiColorIndex = max(0, min(DayMarkPalette.colors.count - 1, mark.colorIndex))
        multiAlias = mark.title
        multiSelectMode = true
        // 定位到这个标记里第一个日期所在的月份，方便直接看到被选中的日期
        var target = anchorMonthID ?? visibleMonthID
        if let firstKey = mark.dateKeys.sorted().first,
           let d = DayFormat.date(fromKey: firstKey) {
            target = Self.monthID(for: d)
        }
        reanchorMonth(target)
    }

    private func exitMultiSelect(jumpToMonth: Int? = nil) {
        let keep = jumpToMonth ?? (anchorMonthID ?? visibleMonthID)
        multiSelectMode = false
        multiEditingMark = nil
        multiSelectedKeys.removeAll()
        multiAlias = ""
        reanchorMonth(keep)
    }

    /// 保存当前多选：新建一个标记，或更新正在编辑的标记（别名留空时用「未命名标记」）
    /// 保存后把日历定位到这个标记第一个日期所在的月份，方便立刻看到刚设好的标识
    private func saveMultiMark() {
        let keys = multiSelectedKeys.sorted()
        guard !keys.isEmpty else { return }
        let clean = multiAlias.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = clean.isEmpty ? "未命名标记" : clean
        if let editing = multiEditingMark {
            marks.updateMark(editing, title: title, dateKeys: keys, colorIndex: multiColorIndex)
        } else {
            marks.addMark(title: title, dateKeys: keys, colorIndex: multiColorIndex)
        }
        let targetMonth = keys.first.flatMap { DayFormat.date(fromKey: $0) }.map { Self.monthID(for: $0) }
        exitMultiSelect(jumpToMonth: targetMonth)
    }

    /// 进入/退出多选时操作条出现或消失，日历区域高度会变化，LazyVStack 里的月份高度跟着变，
    /// 滚动偏移会漂移。这里把进入前停留的月份重新贴回顶部，保证点「多选」不会跳回本月。
    private func reanchorMonth(_ target: Int) {
        let id = min(max(target, Self.minMonthID), Self.maxMonthID)
        scrollToken += 1
        let token = scrollToken
        programmaticScroll = true
        anchorMonthID = id
        visibleMonthID = id
        displayedMonth = Self.date(fromMonthID: id)
        let proxy = scrollProxy
        // 高度变化后的布局可能分多个 runloop 才稳定（旋转时更慢），多点重试（高度再变化时 onChange 里还会补一次）
        for delay in [0.02, 0.08, 0.18, 0.34, 0.55, 0.85] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard scrollToken == token else { return }
                withTransaction(Transaction(animation: nil)) {
                    proxy?.scrollTo(id, anchor: .top)
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            guard scrollToken == token else { return }
            programmaticScroll = false
            if visibleMonthID != id {
                visibleMonthID = id
                displayedMonth = Self.date(fromMonthID: id)
            }
        }
    }

    /// 当前停在哪个「月」：取顶部附近离滚动顶部最近的月份（各月页面高度不同，不能用「minY ≤ 1 里最大者」，
    /// 否则 scrollTo 后目标月偏移比 0 大 1~2pt 时会被误判成上一个月，多选重定位时就会跳到上个月）
    private static func topVisibleMonth(_ dict: [Int: CGFloat]) -> Int? {
        let valid = dict.filter { $0.key >= minMonthID && $0.key <= maxMonthID }
        return valid.min(by: { abs($0.value) < abs($1.value) })?.key
    }

    private func toggleMultiSelection(_ date: Date) {
        let key = DayFormat.dateKey(date)
        if multiSelectedKeys.contains(key) {
            multiSelectedKeys.remove(key)
        } else {
            multiSelectedKeys.insert(key)
        }
    }

    private func openMarkEditorForSelection() {
        let keys = multiSelectedKeys.sorted()
        guard !keys.isEmpty else { return }
        markEditorContext = MarkEditorContext(dateKeys: keys, existing: nil, fromMultiSelect: true)
    }

    private static func monthStart(of date: Date) -> Date {
        let c = Calendar.current
        let comps = c.dateComponents([.year, .month], from: date)
        return c.date(from: comps) ?? date
    }

    private static func monthID(for date: Date) -> Int {
        let c = Calendar.current
        return c.component(.year, from: date) * 12 + c.component(.month, from: date) - 1
    }

    private static func date(fromMonthID id: Int) -> Date {
        let c = Calendar.current
        let year = id / 12
        let month = id % 12 + 1
        return c.date(from: DateComponents(year: year, month: month, day: 1)) ?? Date()
    }

    private static let minMonthID = 1950 * 12
    private static let maxMonthID = 2050 * 12 + 11
    private static let allMonthIDs: [Int] = Array(minMonthID...maxMonthID)

    private func isSameDay(_ a: Date, _ b: Date) -> Bool {
        Calendar.current.isDate(a, inSameDayAs: b)
    }

    // MARK: - 跨零点自动刷新

    /// 在下一个本地零点后 0.5 秒触发一次；每次触发后重新排下一次，兼容改时区/系统时间调整。
    private func scheduleMidnightRefresh() {
        midnightTimer?.invalidate()
        let cal = Calendar.current
        let now = Date()
        guard let nextDay = cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now)) else { return }
        let delay = max(1.0, nextDay.timeIntervalSince(now) + 0.5)
        midnightTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { _ in
            DispatchQueue.main.async {
                handleDayChange()
            }
        }
    }

    private func handleDayChange() {
        let newToday = Calendar.current.startOfDay(for: Date())
        let oldToday = today
        guard newToday != oldToday else {
            scheduleMidnightRefresh()
            return
        }
        let wasFollowingToday = (selectedDate == oldToday)
        today = newToday
        alarmNow = Date()
        // 跨零点后，没在看某天内容时，微信等外部导入的目标日期也切到新的一天
        if dayDetail == nil {
            DayItemsStore.shared.resetActiveDayToToday()
        }
        // 用户没手动选过别的日期时，底部/标题的选中日期跟着进入新的一天
        if wasFollowingToday {
            selectedDate = newToday
        }
        // 若日历正停在原来的本月且已跨月，自动翻到新的当前月
        let oldMonthID = Self.monthID(for: oldToday)
        let newMonthID = Self.monthID(for: newToday)
        if newMonthID != oldMonthID && visibleMonthID == oldMonthID {
            scrollToMonth(newMonthID)
        }
        // 立刻拉一次天气，让「今天/明天/后天」的预报数据与新的日期一致
        Task { await store.load() }
        scheduleMidnightRefresh()
    }

    private func goMonth(_ delta: Int) {
        let cur = Self.monthID(for: displayedMonth)
        let target = min(max(cur + delta, Self.minMonthID), Self.maxMonthID)
        scrollToMonth(target)
    }

    private func scrollToMonth(_ target: Int) {
        let id = min(max(target, Self.minMonthID), Self.maxMonthID)
        scrollToken += 1
        let token = scrollToken
        programmaticScroll = true
        anchorMonthID = id
        visibleMonthID = id
        displayedMonth = Self.date(fromMonthID: id)
        withAnimation(.easeOut(duration: 0.16)) {
            scrollProxy?.scrollTo(id, anchor: .top)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
            guard scrollToken == token else { return }
            programmaticScroll = false
        }
    }

    /// 回到前台时把日历重新锚定到离开前停留的月份。
    /// 后台期间 SwiftUI 的惰性月份列表可能被系统滚回顶部（1950 年 1 月），多次重试确保贴回原位。
    private func restoreMonthAnchor() {
        guard didInitialScroll, calendarReady else { return }
        var target = anchorMonthID ?? visibleMonthID
        if target < Self.minMonthID || target > Self.maxMonthID {
            target = Self.monthID(for: Date())
        }
        anchorMonthID = target
        scrollToken += 1
        let token = scrollToken
        programmaticScroll = true
        visibleMonthID = target
        displayedMonth = Self.date(fromMonthID: target)
        let proxy = scrollProxy
        for delay in [0.05, 0.25, 0.55, 0.9] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                guard scrollToken == token else { return }
                withTransaction(Transaction(animation: nil)) {
                    proxy?.scrollTo(target, anchor: .top)
                }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) {
            guard scrollToken == token else { return }
            programmaticScroll = false
            if visibleMonthID != target {
                visibleMonthID = target
                displayedMonth = Self.date(fromMonthID: target)
            }
        }
    }

    private func jumpToday() {
        selectedDate = Calendar.current.startOfDay(for: Date())
        scrollToMonth(Self.monthID(for: Date()))
    }
}

// MARK: - 多日期标记：配色 / 日期文字 / 编辑与列表弹窗

enum DayMarkPalette {
    static let colors: [Color] = [
        Color(red: 0.84, green: 0.24, blue: 0.24),   // 红
        Color(red: 0.90, green: 0.48, blue: 0.10),   // 橙
        Color(red: 0.16, green: 0.60, blue: 0.32),   // 绿
        Color(red: 0.14, green: 0.42, blue: 0.85),   // 蓝
        Color(red: 0.52, green: 0.28, blue: 0.88),   // 紫
        Color(red: 0.05, green: 0.55, blue: 0.58)    // 青
    ]

    static func color(_ index: Int) -> Color {
        colors[max(0, min(colors.count - 1, index))]
    }
}

enum MarkDateText {
    private static func parts(_ key: String) -> (y: Int, m: Int, d: Int)? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return (p[0], p[1], p[2])
    }

    static func fullDate(_ key: String) -> String {
        guard let c = parts(key) else { return key }
        return "\(c.y)年\(c.m)月\(c.d)日"
    }

    static func chipLabel(_ key: String, referenceYear: Int?) -> String {
        guard let c = parts(key) else { return key }
        if let ry = referenceYear, ry != c.y {
            return "\(c.y)年\(c.m)月\(c.d)日"
        }
        return "\(c.m)月\(c.d)日"
    }

    static func chipText(_ key: String, referenceKey: String?) -> String {
        let refYear = referenceKey.flatMap { parts($0)?.y }
        var text = chipLabel(key, referenceYear: refYear)
        if let d = DayFormat.date(fromKey: key) {
            text += " " + DayFormat.weekdayText(d)
        }
        return text
    }

    private static func daysBetween(_ a: String, _ b: String) -> Int? {
        guard let da = DayFormat.date(fromKey: a), let db = DayFormat.date(fromKey: b) else { return nil }
        let cal = Calendar.current
        return cal.dateComponents([.day], from: cal.startOfDay(for: da), to: cal.startOfDay(for: db)).day
    }

    /// 列表、预览里用的日期摘要
    static func summary(_ keys: [String], includeCount: Bool = true) -> String {
        let sorted = Array(Set(keys)).sorted()
        guard let first = sorted.first, let last = sorted.last else { return "" }
        if sorted.count == 1 { return fullDate(first) }
        let firstText = fullDate(first)
        if let span = daysBetween(first, last), span + 1 == sorted.count {
            let f = parts(first), l = parts(last)
            let endText: String
            if let f = f, let l = l, f.y == l.y {
                endText = "\(l.m)月\(l.d)日"
            } else {
                endText = fullDate(last)
            }
            return "\(firstText) – \(endText)" + (includeCount ? " · 共\(sorted.count)天" : "")
        }
        let head = sorted.prefix(2).map { chipLabel($0, referenceYear: parts(first)?.y) }.joined(separator: "、")
        return "\(head) 等 \(sorted.count) 天"
    }

    /// 多选操作条上的简短摘要
    static func compactSummary(_ keys: [String]) -> String {
        let sorted = Array(Set(keys)).sorted()
        guard let first = sorted.first, let last = sorted.last else { return "" }
        let refYear = parts(first)?.y
        if sorted.count == 1 { return fullDate(first) }
        if let span = daysBetween(first, last), span + 1 == sorted.count {
            return "\(chipLabel(first, referenceYear: refYear)) – \(chipLabel(last, referenceYear: refYear))"
        }
        return "\(chipLabel(first, referenceYear: refYear)) 起 · 不连续"
    }
}

private struct MarkEditorContext: Identifiable {
    let id = UUID()
    let dateKeys: [String]
    let existing: DayMark?
    var fromMultiSelect: Bool = false
}

struct MarkEditorSheet: View {
    let dateKeys: [String]
    let existing: DayMark?
    let onSave: (String, [String], Int) -> Void
    let onDelete: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var colorIndex = 0
    @State private var showDeleteAlert = false
    @FocusState private var titleFocused: Bool

    private var keys: [String] { Array(Set(dateKeys)).sorted() }
    private var canSave: Bool {
        !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !keys.isEmpty
    }
    private var previewColor: Color { DayMarkPalette.color(colorIndex) }
    private var previewText: String {
        let t = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "描述预览（例如：出差北京）" : t
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    dismiss()
                } label: {
                    Text("取消")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.appMuted2)
                }
                .buttonStyle(.plain)
                Spacer(minLength: 8)
                Text(existing == nil ? "添加描述" : "编辑标记")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundColor(.appInk)
                Spacer(minLength: 8)
                Button {
                    onSave(title, keys, colorIndex)
                    dismiss()
                } label: {
                    Text("保存")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(canSave ? .appBlue : .appMuted)
                }
                .buttonStyle(.plain)
                .disabled(!canSave)
            }
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(Color.appCard)
            Rectangle().fill(Color.appLine).frame(height: 1)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    sectionTitle("描述")
                    TextField("例如：出差北京、项目截止、家人生日…", text: $title, axis: .vertical)
                        .lineLimit(1...3)
                        .font(.system(size: 16))
                        .foregroundColor(.appInk)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.appLine, lineWidth: 1))
                        .focused($titleFocused)

                    sectionTitle("颜色")
                    HStack(spacing: 14) {
                        ForEach(Array(DayMarkPalette.colors.enumerated()), id: \.offset) { idx, c in
                            Button {
                                colorIndex = idx
                            } label: {
                                ZStack {
                                    Circle()
                                        .fill(c)
                                        .frame(width: 32, height: 32)
                                    if colorIndex == idx {
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundColor(.white)
                                    }
                                }
                                .frame(width: 40, height: 40)
                                .overlay(
                                    Circle()
                                        .stroke(c, lineWidth: 2)
                                        .padding(1)
                                        .opacity(colorIndex == idx ? 1 : 0)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    sectionTitle("日历上显示效果")
                    HStack {
                        Text(previewText)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(previewColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(previewColor.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6)
                                    .stroke(previewColor.opacity(0.38), lineWidth: 0.8)
                            )
                        Spacer(minLength: 0)
                    }
                    .padding(12)
                    .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.appLine, lineWidth: 1))

                    sectionTitle("选中的日期（\(keys.count) 天）")
                    if keys.isEmpty {
                        Text("没有选中日期")
                            .font(.system(size: 14))
                            .foregroundColor(.appMuted2)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 124), spacing: 8, alignment: .leading)],
                                  alignment: .leading,
                                  spacing: 8) {
                            ForEach(keys, id: \.self) { key in
                                Text(MarkDateText.chipText(key, referenceKey: keys.first))
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.appInk)
                                    .padding(.horizontal, 10)
                                    .frame(height: 30)
                                    .frame(maxWidth: .infinity)
                                    .background(Color.white, in: RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.appLine, lineWidth: 1))
                            }
                        }
                    }

                    if existing != nil, onDelete != nil {
                        Button {
                            showDeleteAlert = true
                        } label: {
                            Text("删除这个标记")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.appRed)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .background(Color.appRedSoft, in: RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 18)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .background(Color.appCard.ignoresSafeArea())
        .preferredColorScheme(.light)
        .onAppear {
            if let e = existing {
                title = e.title
                colorIndex = max(0, min(DayMarkPalette.colors.count - 1, e.colorIndex))
            }
        }
        .alert("删除这个标记？", isPresented: $showDeleteAlert) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                onDelete?()
                dismiss()
            }
        } message: {
            Text("删除后这些日期的彩色标签会一起消失，手写、文件等其他内容不受影响。")
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .bold))
            .kerning(0.4)
            .foregroundColor(.appMuted2)
    }
}

struct MarkListSheet: View {
    @ObservedObject var store: DayMarksStore
    let onCreateNew: () -> Void
    /// 点「编辑」：关闭列表后回到主界面多选编辑状态（带入该标记的日期/别名/颜色）
    var onEdit: (DayMark) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @State private var pendingDelete: DayMark?

    private var sortedMarks: [DayMark] {
        store.marks.sorted {
            ($0.dateKeys.first ?? "", $0.createdAt) < ($1.dateKeys.first ?? "", $1.createdAt)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("日期标记")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.appInk)
                Spacer(minLength: 8)
                Button {
                    dismiss()
                } label: {
                    Text("完成")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.appBlue)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(Color.appCard)
            Rectangle().fill(Color.appLine).frame(height: 1)

            if store.marks.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: "tag")
                        .font(.system(size: 38, weight: .light))
                        .foregroundColor(.appMuted)
                    Text("还没有日期标记")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.appInk)
                    Text("可以一次选择多个日期（支持跨月、不连续），\n给它们写一段描述，日历格子里会用彩色标签显示。")
                        .font(.system(size: 13.5))
                        .foregroundColor(.appMuted2)
                        .multilineTextAlignment(.center)
                        .lineSpacing(3)
                }
                .padding(.horizontal, 28)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(sortedMarks) { mark in
                            markRow(mark)
                        }
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 16)
                    .frame(maxWidth: 620)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }

            Button {
                dismiss()
                onCreateNew()
            } label: {
                Text("新建标记 · 选择多个日期")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(Color.appBlue, in: RoundedRectangle(cornerRadius: 12))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 22)
            .padding(.top, 10)
            .padding(.bottom, 16)
            .frame(maxWidth: 620)
        }
        .background(Color.appCard.ignoresSafeArea())
        .preferredColorScheme(.light)
        .alert("删除这个标记？",
               isPresented: Binding(get: { pendingDelete != nil },
                                    set: { if !$0 { pendingDelete = nil } })) {
            Button("取消", role: .cancel) { pendingDelete = nil }
            Button("删除", role: .destructive) {
                if let m = pendingDelete { store.deleteMark(m) }
                pendingDelete = nil
            }
        } message: {
            Text("删除后这些日期的彩色标签会消失，其他内容不受影响。")
        }
    }

    private func markRow(_ mark: DayMark) -> some View {
        let color = DayMarkPalette.color(mark.colorIndex)
        return HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 3)
                .fill(color)
                .frame(width: 5, height: 36)
            VStack(alignment: .leading, spacing: 3) {
                Text(mark.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.appInk)
                    .lineLimit(1)
                Text(MarkDateText.summary(mark.dateKeys))
                    .font(.system(size: 12.5))
                    .foregroundColor(.appMuted2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Spacer(minLength: 8)
            Button {
                dismiss()
                onEdit(mark)
            } label: {
                Text("编辑")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.appBlue)
                    .padding(.horizontal, 10)
                    .frame(height: 32)
                    .background(Color.appBlue.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            Button {
                pendingDelete = mark
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 14))
                    .foregroundColor(.appRed)
                    .frame(width: 34, height: 32)
                    .background(Color.appRedSoft, in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.appLine, lineWidth: 1))
    }
}


// MARK: - 工具页面（集中收纳各类实用工具）

struct ToolsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var showCalculator = false
    @State private var showPhasor = false

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: "工具", backTitle: "返回", onBack: { dismiss() })
            Rectangle().fill(DayTheme.line).frame(height: 1)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("实用工具")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(DayTheme.text2)
                        .padding(.horizontal, 4)
                    toolCard(
                        icon: "function",
                        tint: DayTheme.blue,
                        title: "三相不平衡计算器",
                        subtitle: "对称分量法计算正序 / 负序 / 零序电压、电流及不平衡度"
                    ) {
                        showCalculator = true
                    }
                    toolCard(
                        icon: "hexagon",
                        tint: DayTheme.amber,
                        title: "三相相量 / 六角图",
                        subtitle: "输入电压电流幅值与角度绘制矢量图，辅助判断相序、极性及接线是否正确"
                    ) {
                        showPhasor = true
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
        }
        .background(DayTheme.background)
        .preferredColorScheme(.light)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .fullScreenCover(isPresented: $showCalculator) {
            UnbalanceCalculatorSheet()
        }
        .fullScreenCover(isPresented: $showPhasor) {
            PhasorDiagramSheet()
        }
    }

    private func toolCard(icon: String, tint: Color, title: String, subtitle: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(tint.opacity(0.12))
                        .frame(width: 46, height: 46)
                    Image(systemName: icon)
                        .font(.system(size: 22, weight: .semibold))
                        .foregroundColor(tint)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(DayTheme.text)
                    Text(subtitle)
                        .font(.system(size: 12.5))
                        .foregroundColor(DayTheme.text2)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(DayTheme.text3)
            }
            .padding(16)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(DayTheme.cardBorder, lineWidth: 1))
            .shadow(color: Color.black.opacity(0.04), radius: 6, y: 2)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 三相不平衡计算器（参照 Windows 版 UnbalenceCalcurator，对称分量法）

private struct UnbalanceResult {
    let pos: Double
    let posAng: Double
    let neg: Double
    let negAng: Double
    let zero: Double
    let zeroAng: Double
    let unbalNeg: Double
    let unbalZero: Double
}

struct UnbalanceCalculatorSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var ua = "220"
    @State private var ub = "220"
    @State private var uc = "220"
    @State private var uaAng = "0"
    @State private var ubAng = "120"
    @State private var ucAng = "240"
    @State private var ia = "1"
    @State private var ib = "1"
    @State private var ic = "1"
    @State private var iaAng = "0"
    @State private var ibAng = "120"
    @State private var icAng = "240"

    var body: some View {
        ZStack {
            // 半透明遮罩，点空白处关闭
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }
            VStack(spacing: 0) {
                headerBar
                Rectangle().fill(DayTheme.line).frame(height: 1)
                ScrollView {
                    VStack(alignment: .center, spacing: 18) {
                        inputSection
                        HStack(alignment: .top, spacing: 24) {
                            voltagePanel
                            currentPanel
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                }
            }
            .frame(width: 800, height: 700)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.22), radius: 24, y: 10)
        }
        .preferredColorScheme(.light)
    }

    private var headerBar: some View {
        HStack {
            Text("不平衡计算器")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(DayTheme.text)
            Spacer()
            Button("完成") { dismiss() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DayTheme.blue)
        }
        .padding(.horizontal, 24)
        .frame(height: 56)
        .background(DayTheme.bg)
    }

    private var inputSection: some View {
        VStack(alignment: .center, spacing: 14) {
            Text("输入（以逆时针方向为正）")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(DayTheme.text2)
            HStack(alignment: .top, spacing: 56) {
                voltageInputs
                currentInputs
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(DayTheme.line, lineWidth: 1))
    }

    private var voltageInputs: some View {
        VStack(alignment: .leading, spacing: 8) {
            inputHeader(mag: "电压幅值（V）", ang: "电压角度（°）")
            inputRow(name: "Ua", mag: $ua, ang: $uaAng)
            inputRow(name: "Ub", mag: $ub, ang: $ubAng)
            inputRow(name: "Uc", mag: $uc, ang: $ucAng)
        }
    }

    private var currentInputs: some View {
        VStack(alignment: .leading, spacing: 8) {
            inputHeader(mag: "电流幅值（A）", ang: "电流角度（°）")
            inputRow(name: "Ia", mag: $ia, ang: $iaAng)
            inputRow(name: "Ib", mag: $ib, ang: $ibAng)
            inputRow(name: "Ic", mag: $ic, ang: $icAng)
        }
    }

    private func inputHeader(mag: String, ang: String) -> some View {
        HStack(spacing: 14) {
            Text("").frame(width: 28)
            Text(mag).font(.system(size: 13, weight: .semibold)).foregroundColor(DayTheme.text2)
                .frame(width: 130, alignment: .center)
            Text(ang).font(.system(size: 13, weight: .semibold)).foregroundColor(DayTheme.text2)
                .frame(width: 130, alignment: .center)
        }
    }

    private func inputRow(name: String, mag: Binding<String>, ang: Binding<String>) -> some View {
        HStack(spacing: 14) {
            Text(name).font(.system(size: 13)).foregroundColor(DayTheme.text2)
                .frame(width: 28, alignment: .leading)
            numField(mag).frame(width: 130)
            numField(ang).frame(width: 130)
        }
    }

    private func numField(_ text: Binding<String>) -> some View {
        TextField("", text: text)
            .font(.system(size: 13))
            .foregroundColor(DayTheme.text)
            .keyboardType(.numbersAndPunctuation)
            .textFieldStyle(.plain)
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(DayTheme.line, lineWidth: 1))
    }

    private var voltagePanel: some View {
        resultPanel(title: "电压", rows: ["正序电压", "负序电压", "零序电压", "负序不平衡度（%）", "零序不平衡度（%）", "正序电压角度", "负序电压角度", "零序电压角度"],
                    values: formatted(voltageResult))
    }

    private var currentPanel: some View {
        resultPanel(title: "电流", rows: ["正序电流", "负序电流", "零序电流", "负序不平衡度（%）", "零序不平衡度（%）", "正序电流角度", "负序电流角度", "零序电流角度"],
                    values: formatted(currentResult))
    }

    private func resultPanel(title: String, rows: [String], values: [String]) -> some View {
        VStack(alignment: .center, spacing: 0) {
            Text(title).font(.system(size: 14, weight: .semibold)).foregroundColor(DayTheme.text2)
                .padding(.bottom, 8)
            ForEach(0..<rows.count, id: \.self) { i in
                HStack(spacing: 10) {
                    Text(rows[i]).font(.system(size: 13)).foregroundColor(DayTheme.text2)
                        .lineLimit(1)
                        .frame(width: 118, alignment: .trailing)
                    Text(values[i]).font(.system(size: 13, weight: .medium)).foregroundColor(DayTheme.text)
                        .frame(width: 100, alignment: .trailing)
                        .padding(.horizontal, 10)
                        .frame(width: 120, height: 30)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).stroke(DayTheme.line, lineWidth: 1))
                }
                .padding(.vertical, 3)
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 18)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(DayTheme.line, lineWidth: 1))
        .frame(maxWidth: 360)
    }

    // MARK: 对称分量法计算（与 C# Calc 完全一致）
    private func calc(_ A: Double, _ B: Double, _ C: Double,
                      _ A_ang: Double, _ B_ang: Double, _ C_ang: Double) -> UnbalanceResult {
        let deg = Double.pi / 180.0
        let num = A * cos(A_ang * deg)
        let num2 = A * sin(A_ang * deg)
        let num3 = B * cos((B_ang - 120.0) * deg)
        let num4 = B * sin((B_ang - 120.0) * deg)
        let num5 = C * cos((C_ang + 120.0) * deg)
        let num6 = C * sin((C_ang + 120.0) * deg)
        let num7 = num + num3 + num5
        let num8 = num2 + num4 + num6
        let num9 = A * cos(A_ang * deg)
        let num10 = A * sin(A_ang * deg)
        let num11 = B * cos((B_ang + 120.0) * deg)
        let num12 = B * sin((B_ang + 120.0) * deg)
        let num13 = C * cos((C_ang - 120.0) * deg)
        let num14 = C * sin((C_ang - 120.0) * deg)
        let num15 = num9 + num11 + num13
        let num16 = num10 + num12 + num14
        let num17 = A * cos(A_ang * deg)
        let num18 = A * sin(A_ang * deg)
        let num19 = B * cos(B_ang * deg)
        let num20 = B * sin(B_ang * deg)
        let num21 = C * cos(C_ang * deg)
        let num22 = C * sin(C_ang * deg)
        let num23 = num17 + num19 + num21
        let num24 = num18 + num20 + num22
        let num25 = sqrt(num7 * num7 + num8 * num8) / 3.0
        let posAng = atan2(num8, num7) * 180.0 / Double.pi
        let num26 = sqrt(num15 * num15 + num16 * num16) / 3.0
        let negAng = atan2(num16, num15) * 180.0 / Double.pi
        let num27 = sqrt(num23 * num23 + num24 * num24) / 3.0
        let zeroAng = atan2(num24, num23) * 180.0 / Double.pi
        let unbalNeg = num25 != 0 ? num26 / num25 * 100.0 : 0.0
        let unbalZero = num25 != 0 ? num27 / num25 * 100.0 : 0.0
        return UnbalanceResult(pos: num25, posAng: posAng, neg: num26, negAng: negAng,
                               zero: num27, zeroAng: zeroAng, unbalNeg: unbalNeg, unbalZero: unbalZero)
    }

    private func compute(_ mags: [String], _ angles: [String]) -> UnbalanceResult? {
        guard mags.count == 3, angles.count == 3,
              let a = Double(mags[0]), let b = Double(mags[1]), let c = Double(mags[2]),
              let aa = Double(angles[0]), let ba = Double(angles[1]), let ca = Double(angles[2])
        else { return nil }
        return calc(a, b, c, aa, ba, ca)
    }

    private var voltageResult: UnbalanceResult? { compute([ua, ub, uc], [uaAng, ubAng, ucAng]) }
    private var currentResult: UnbalanceResult? { compute([ia, ib, ic], [iaAng, ibAng, icAng]) }

    private func fmt(_ v: Double, _ digits: Int) -> String {
        String(format: "%.\(digits)f", v)
    }

    private func formatted(_ r: UnbalanceResult?) -> [String] {
        guard let r = r else { return Array(repeating: "", count: 8) }
        return [fmt(r.pos, 2), fmt(r.neg, 2), fmt(r.zero, 2),
                fmt(r.unbalNeg, 4), fmt(r.unbalZero, 4),
                fmt(r.posAng, 2), fmt(r.negAng, 2), fmt(r.zeroAng, 2)]
    }
}

// MARK: - 三相相量 / 六角图

private enum PhasorPalette {
    static let ua = Color(red: 0.16, green: 0.42, blue: 0.76)
    static let ub = Color(red: 0.10, green: 0.56, blue: 0.66)
    static let uc = Color(red: 0.50, green: 0.33, blue: 0.78)
    static let ia = Color(red: 0.87, green: 0.52, blue: 0.06)
    static let ib = Color(red: 0.85, green: 0.33, blue: 0.24)
    static let ic = Color(red: 0.17, green: 0.56, blue: 0.32)
}

private struct PhasorItem {
    let name: String
    let mag: Double
    let ang: Double
    let color: Color
}

private struct PhasorDiag {
    let level: Int   // 0 正常 / 1 注意 / 2 异常
    let text: String
}

struct PhasorDiagramSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var ua = "220"
    @State private var ub = "220"
    @State private var uc = "220"
    @State private var uaAng = "0"
    @State private var ubAng = "120"
    @State private var ucAng = "240"
    @State private var ia = "5"
    @State private var ib = "5"
    @State private var ic = "5"
    @State private var iaAng = "0"
    @State private var ibAng = "120"
    @State private var icAng = "240"

    var body: some View {
        ZStack {
            Color.black.opacity(0.28)
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }
            VStack(spacing: 0) {
                headerBar
                Rectangle().fill(DayTheme.line).frame(height: 1)
                ScrollView {
                    VStack(alignment: .center, spacing: 16) {
                        inputSection
                        HStack(alignment: .top, spacing: 20) {
                            diagramCard
                            analysisCard
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 18)
                }
            }
            .frame(width: 900, height: 720)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: Color.black.opacity(0.22), radius: 24, y: 10)
        }
        .preferredColorScheme(.light)
    }

    private var headerBar: some View {
        HStack {
            Text("三相相量 / 六角图")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(DayTheme.text)
            Spacer()
            Button("完成") { dismiss() }
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DayTheme.blue)
        }
        .padding(.horizontal, 24)
        .frame(height: 56)
        .background(DayTheme.bg)
    }

    // MARK: 输入区

    private var inputSection: some View {
        VStack(alignment: .center, spacing: 12) {
            Text("输入（角度以顺时针为正、0° 指向右侧，与不平衡计算器一致；正序为 0° / 120° / 240°）")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(DayTheme.text2)
            HStack(alignment: .top, spacing: 56) {
                voltageInputs
                currentInputs
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(DayTheme.line, lineWidth: 1))
    }

    private var voltageInputs: some View {
        VStack(alignment: .leading, spacing: 8) {
            inputHeader(mag: "电压幅值（V）", ang: "电压角度（°）")
            inputRow(name: "Ua", mag: $ua, ang: $uaAng)
            inputRow(name: "Ub", mag: $ub, ang: $ubAng)
            inputRow(name: "Uc", mag: $uc, ang: $ucAng)
        }
    }

    private var currentInputs: some View {
        VStack(alignment: .leading, spacing: 8) {
            inputHeader(mag: "电流幅值（A）", ang: "电流角度（°）")
            inputRow(name: "Ia", mag: $ia, ang: $iaAng)
            inputRow(name: "Ib", mag: $ib, ang: $ibAng)
            inputRow(name: "Ic", mag: $ic, ang: $icAng)
        }
    }

    private func inputHeader(mag: String, ang: String) -> some View {
        HStack(spacing: 14) {
            Text("").frame(width: 28)
            Text(mag).font(.system(size: 13, weight: .semibold)).foregroundColor(DayTheme.text2)
                .frame(width: 112, alignment: .center)
            Text(ang).font(.system(size: 13, weight: .semibold)).foregroundColor(DayTheme.text2)
                .frame(width: 112, alignment: .center)
        }
    }

    private func inputRow(name: String, mag: Binding<String>, ang: Binding<String>) -> some View {
        HStack(spacing: 14) {
            Text(name).font(.system(size: 13)).foregroundColor(DayTheme.text2)
                .frame(width: 28, alignment: .leading)
            numField(mag).frame(width: 112)
            numField(ang).frame(width: 112)
        }
    }

    private func numField(_ text: Binding<String>) -> some View {
        TextField("", text: text)
            .font(.system(size: 13))
            .foregroundColor(DayTheme.text)
            .keyboardType(.numbersAndPunctuation)
            .textFieldStyle(.plain)
            .padding(.horizontal, 8)
            .frame(height: 30)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(DayTheme.line, lineWidth: 1))
    }

    // MARK: 矢量图

    private var voltagePhasors: [PhasorItem]? {
        guard let a = Double(ua), let b = Double(ub), let c = Double(uc),
              let aa = Double(uaAng), let ba = Double(ubAng), let ca = Double(ucAng),
              a > 0, b > 0, c > 0 else { return nil }
        return [PhasorItem(name: "Ua", mag: a, ang: aa, color: PhasorPalette.ua),
                PhasorItem(name: "Ub", mag: b, ang: ba, color: PhasorPalette.ub),
                PhasorItem(name: "Uc", mag: c, ang: ca, color: PhasorPalette.uc)]
    }

    private var currentPhasors: [PhasorItem]? {
        guard let a = Double(ia), let b = Double(ib), let c = Double(ic),
              let aa = Double(iaAng), let ba = Double(ibAng), let ca = Double(icAng),
              a > 0, b > 0, c > 0 else { return nil }
        return [PhasorItem(name: "Ia", mag: a, ang: aa, color: PhasorPalette.ia),
                PhasorItem(name: "Ib", mag: b, ang: ba, color: PhasorPalette.ib),
                PhasorItem(name: "Ic", mag: c, ang: ca, color: PhasorPalette.ic)]
    }

    private var diagramCard: some View {
        VStack(spacing: 6) {
            HStack(spacing: 18) {
                legendItem(color: PhasorPalette.ua, text: "电压相量")
                legendItem(color: PhasorPalette.ia, text: "电流相量")
            }
            Canvas { ctx, size in
                drawDiagram(ctx: &ctx, size: size)
            }
            .frame(width: 392, height: 392)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(DayTheme.line, lineWidth: 1))
    }

    private func legendItem(color: Color, text: String) -> some View {
        HStack(spacing: 6) {
            Capsule().fill(color).frame(width: 16, height: 4)
            Text(text).font(.system(size: 12)).foregroundColor(DayTheme.text2)
        }
    }

    private func drawDiagram(ctx: inout GraphicsContext, size: CGSize) {
        let c = CGPoint(x: size.width / 2, y: size.height / 2)
        let r = min(size.width, size.height) * 0.40

        // 同心圆
        var rings = Path()
        rings.addEllipse(in: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
        rings.addEllipse(in: CGRect(x: c.x - r * 0.5, y: c.y - r * 0.5, width: r, height: r))
        ctx.stroke(rings, with: .color(Color.black.opacity(0.10)), lineWidth: 1)

        // 十字主轴
        var axes = Path()
        axes.move(to: CGPoint(x: c.x - r, y: c.y))
        axes.addLine(to: CGPoint(x: c.x + r, y: c.y))
        axes.move(to: CGPoint(x: c.x, y: c.y - r))
        axes.addLine(to: CGPoint(x: c.x, y: c.y + r))
        ctx.stroke(axes, with: .color(Color.black.opacity(0.08)), lineWidth: 1)

        // 每 30° 辐条
        // 角度以顺时针为正（0° 指向右侧）：屏幕坐标 y 向下，故直接用 +sin
        var spokes = Path()
        for i in 1..<12 where i % 3 != 0 {
            let a = Double(i) * 30.0 * Double.pi / 180.0
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * r, y: c.y + CGFloat(sin(a)) * r)
            spokes.move(to: c)
            spokes.addLine(to: p)
        }
        ctx.stroke(spokes, with: .color(Color.black.opacity(0.05)), lineWidth: 1)

        // 角度刻度标注（顺时针：90° 在下、270° 在上）
        let marks: [(String, Double)] = [("0°", 0), ("90°", 90), ("180°", 180), ("270°", 270)]
        for (t, deg) in marks {
            let a = deg * Double.pi / 180.0
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * (r + 15), y: c.y + CGFloat(sin(a)) * (r + 15))
            ctx.draw(Text(t).font(.system(size: 10)).foregroundColor(DayTheme.text3), at: p, anchor: .center)
        }

        // 电压矢量（长）、电流矢量（短，独立缩放）
        if let vs = voltagePhasors {
            let maxV = max(vs.map { $0.mag }.max() ?? 1.0, 1.0)
            drawVectors(&ctx, items: vs, center: c, maxLen: r * 0.92, maxMag: maxV, lineWidth: 2.6, labelSize: 12)
        }
        if let cs = currentPhasors {
            let maxI = max(cs.map { $0.mag }.max() ?? 1.0, 1.0)
            drawVectors(&ctx, items: cs, center: c, maxLen: r * 0.60, maxMag: maxI, lineWidth: 2.0, labelSize: 11)
        }

        // 原点
        var dot = Path()
        dot.addEllipse(in: CGRect(x: c.x - 2.5, y: c.y - 2.5, width: 5, height: 5))
        ctx.fill(dot, with: .color(DayTheme.text))
    }

    private func drawVectors(_ ctx: inout GraphicsContext,
                             items: [PhasorItem],
                             center: CGPoint,
                             maxLen: CGFloat,
                             maxMag: Double,
                             lineWidth: CGFloat,
                             labelSize: CGFloat) {
        for item in items {
            let len = maxLen * CGFloat(min(item.mag / maxMag, 1.0))
            guard len > 4 else { continue }
            let rad = item.ang * Double.pi / 180.0
            // 顺时针为正：屏幕 y 向下，+sin 即顺时针方向
            let end = CGPoint(x: center.x + CGFloat(cos(rad)) * len,
                              y: center.y + CGFloat(sin(rad)) * len)
            var shaft = Path()
            shaft.move(to: center)
            shaft.addLine(to: end)
            ctx.stroke(shaft, with: .color(item.color),
                       style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))

            let dir = atan2(end.y - center.y, end.x - center.x)
            let head: CGFloat = lineWidth * 3.0 + 2
            var arrow = Path()
            arrow.move(to: end)
            arrow.addLine(to: CGPoint(x: end.x - cos(dir - 0.42) * head, y: end.y - sin(dir - 0.42) * head))
            arrow.move(to: end)
            arrow.addLine(to: CGPoint(x: end.x - cos(dir + 0.42) * head, y: end.y - sin(dir + 0.42) * head))
            ctx.stroke(arrow, with: .color(item.color),
                       style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))

            let lp = CGPoint(x: end.x + cos(dir) * 14, y: end.y + sin(dir) * 14)
            ctx.draw(Text(item.name)
                        .font(.system(size: labelSize, weight: .semibold))
                        .foregroundColor(item.color),
                     at: lp, anchor: .center)
        }
    }

    // MARK: 接线辅助判断

    private func norm180(_ x: Double) -> Double {
        var v = x.truncatingRemainder(dividingBy: 360.0)
        if v > 180 { v -= 360 }
        if v <= -180 { v += 360 }
        return v
    }

    private var diagnostics: [PhasorDiag] {
        guard let vs = voltagePhasors, let cs = currentPhasors else {
            return [PhasorDiag(level: 1, text: "请先输入完整的电压、电流幅值与角度（幅值需大于 0）。")]
        }
        var out: [PhasorDiag] = []
        let phases = ["A", "B", "C"]

        // 1. 电压相序
        let duB = norm180(vs[1].ang - vs[0].ang)
        let duC = norm180(vs[2].ang - vs[0].ang)
        // 顺时针为正：正序为 Ub = Ua+120°（滞后），Uc = Ua+240°（即 -120°，超前）
        let isPos = abs(duB - 120) <= 6 && abs(duC + 120) <= 6
        let isNeg = abs(duB + 120) <= 6 && abs(duC - 120) <= 6
        if isPos {
            out.append(PhasorDiag(level: 0, text: "电压相序：正序（Ub 滞后 Ua 120°，Uc 超前 Ua 120°）"))
        } else if isNeg {
            out.append(PhasorDiag(level: 2, text: "电压相序：逆序（Ub 超前 Ua 120°），请检查电压相序接线"))
        } else {
            out.append(PhasorDiag(level: 1, text: String(format: "电压相序异常：Ub 与 Ua 夹角 %.1f°、Uc 与 Ua 夹角 %.1f°（正序应为 +120°、-120°）", duB, duC)))
        }

        // 2. 电压幅值平衡
        let vmax = vs.map { $0.mag }.max() ?? 0
        let vmin = vs.map { $0.mag }.min() ?? 0
        let vavg = vs.map { $0.mag }.reduce(0, +) / 3.0
        let vdev = vavg > 0 ? (vmax - vmin) / vavg * 100.0 : 0
        if vdev <= 5 {
            out.append(PhasorDiag(level: 0, text: String(format: "电压幅值基本平衡（最大偏差 %.1f%%）", vdev)))
        } else {
            out.append(PhasorDiag(level: 1, text: String(format: "电压幅值不平衡（最大偏差 %.1f%%），请核查电压回路", vdev)))
        }

        // 3. 电流相序与电压是否一致
        let diB = norm180(cs[1].ang - cs[0].ang)
        if abs(norm180(diB - duB)) <= 10 {
            out.append(PhasorDiag(level: 0, text: "电流相序与电压一致"))
        } else {
            out.append(PhasorDiag(level: 2, text: String(format: "电流相序与电压不一致（Ib 与 Ia 夹角 %.1f°，电压为 %.1f°），疑似相序或相别接错", diB, duB)))
        }

        // 4. 各相 φ 与 cosφ
        var pis: [Double] = []
        for i in 0..<3 {
            let phi = norm180(cs[i].ang - vs[i].ang)
            pis.append(phi)
            let cf = cos(phi * Double.pi / 180.0)
            // 顺时针为正：I 的角度比 U 大即滞后
            var rel = "同相"
            if phi > 0.5 { rel = String(format: "滞后 %.1f°", phi) }
            else if phi < -0.5 { rel = String(format: "超前 %.1f°", -phi) }
            out.append(PhasorDiag(level: abs(phi) > 90.0 ? 2 : 0,
                                  text: String(format: "%@ 相：I %@，cosφ = %.3f", phases[i], rel, cf)))
        }

        // 5. 极性反接提示
        var hasNeg = false
        for i in 0..<3 where abs(pis[i]) > 90.0 { hasNeg = true }
        if hasNeg {
            out.append(PhasorDiag(level: 2, text: "存在 cosφ 为负的相：电流与电压夹角超过 90°，疑似电流互感器极性反接"))
        }

        // 6. 相别错位提示（某相电流与另一相电压接近同相）
        var mismatch = 0
        for i in 0..<3 where abs(pis[i]) > 45.0 {
            for j in 0..<3 where j != i {
                let d = abs(norm180(cs[i].ang - vs[j].ang))
                if d <= 20.0 && d < abs(pis[i]) - 20.0 && mismatch < 2 {
                    out.append(PhasorDiag(level: 2, text: "I\(phases[i].lowercased()) 与 U\(phases[j].lowercased()) 接近同相，疑似 \(phases[i])、\(phases[j]) 相别接错"))
                    mismatch += 1
                }
            }
        }
        return out
    }

    private var analysisCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("接线辅助判断")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(DayTheme.text2)
            ForEach(0..<diagnostics.count, id: \.self) { i in
                diagRow(diagnostics[i])
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: 380, alignment: .topLeading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(DayTheme.line, lineWidth: 1))
    }

    private func diagRow(_ d: PhasorDiag) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(diagColor(d.level))
                .frame(width: 7, height: 7)
                .padding(.top, 5)
            Text(d.text)
                .font(.system(size: 12.5))
                .foregroundColor(DayTheme.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func diagColor(_ level: Int) -> Color {
        if level == 0 { return DayTheme.green }
        if level == 1 { return DayTheme.amber }
        return DayTheme.red
    }
}
