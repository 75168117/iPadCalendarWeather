import SwiftUI
import UIKit
import CoreLocation

// MARK: - 配色

extension Color {
    static let appBg       = Color(red: 0.965, green: 0.965, blue: 0.957)
    static let appCard     = Color(red: 0.965, green: 0.965, blue: 0.957)
    static let appCardSoft = Color(red: 0.941, green: 0.941, blue: 0.929)
    static let appLine     = Color(red: 0.851, green: 0.851, blue: 0.835)
    static let appInk      = Color(red: 0.114, green: 0.114, blue: 0.114)
    static let appMuted    = Color(red: 0.722, green: 0.722, blue: 0.722)
    static let appMuted2   = Color(red: 0.608, green: 0.608, blue: 0.608)
    static let appRed      = Color(red: 0.875, green: 0.290, blue: 0.290)
    static let appRedSoft  = Color(red: 0.875, green: 0.290, blue: 0.290).opacity(0.10)
    static let appDarkPill = Color(red: 0.200, green: 0.200, blue: 0.200)
}

private enum CalendarCell {
    case empty
    case day(Date, LunarInfo?)
}

struct ContentView: View {
    @StateObject private var store = WeatherStore()
    @State private var now = Date()
    @State private var viewDate = ContentView.monthStart(of: Date())
    @State private var selectedDate = Calendar.current.startOfDay(for: Date())
    @State private var showCitySheet = false
    @State private var citySearch = ""
    @State private var batteryLevel: Float = -1
    @State private var locManager = CLLocationManager()
    @State private var locDelegate = LocationDelegate()
    @Environment(\.scenePhase) private var scenePhase

    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    private let refreshTimer = Timer.publish(every: 300, on: .main, in: .common).autoconnect()

    // MARK: - 主布局（全屏铺满，无外边距）

    var body: some View {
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
        .ignoresSafeArea()
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            UIDevice.current.isBatteryMonitoringEnabled = true
            batteryLevel = UIDevice.current.batteryLevel
            Task { await store.load() }
        }
        .onReceive(timer) { now = $0 }
        .onReceive(refreshTimer) { _ in
            Task { await store.load() }
        }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                if let t = store.lastUpdated, Date().timeIntervalSince(t) > 120 {
                    Task { await store.load() }
                }
            }
        }
        .sheet(isPresented: $showCitySheet) { citySheet }
    }

    // MARK: - 左栏：时钟 + 天气

    private func leftPane(u: CGFloat) -> some View {
        VStack(spacing: 0) {
            clockArea(u: u)
            Rectangle().fill(Color.appLine).frame(height: 1)
            weatherArea(u: u)
            tickerBar(u: u)
        }
    }

    private func clockArea(u: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(timeHM)
                    .font(.system(size: u * 0.110, weight: .ultraLight))
                    .monospacedDigit()
                    .tracking(-u * 0.004)
                    .foregroundColor(.appInk)
                    .lineLimit(1)
                Text(timeSec)
                    .font(.system(size: u * 0.038, weight: .light))
                    .monospacedDigit()
                    .foregroundColor(.appRed)
                    .padding(.leading, u * 0.006)
                    .lineLimit(1)
            }
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Text(clockSub)
                .font(.system(size: u * 0.014))
                .foregroundColor(.appMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, u * 0.026)
        .padding(.top, u * 0.020)
        .padding(.bottom, u * 0.012)
        .frame(height: u * 0.185)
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

            // 今天 / 明天 / 后天
            HStack(spacing: 0) {
                ForEach(store.weather.days, id: \.name) { day in
                    VStack(spacing: u * 0.004) {
                        Text(day.name)
                            .font(.system(size: u * 0.014))
                            .foregroundColor(.appMuted)
                        WeatherGlyph(kind: day.icon)
                            .frame(width: u * 0.056, height: u * 0.056)
                        Text("\(day.low)°/\(day.high)°")
                            .font(.system(size: u * 0.0125))
                            .foregroundColor(.appMuted2)
                        Text(day.text)
                            .font(.system(size: u * 0.012))
                            .foregroundColor(.appMuted)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(minHeight: 0, maxHeight: .infinity)
            .overlay(
                VStack(spacing: 0) {
                    Rectangle().fill(Color.appLine).frame(height: 1)
                    Spacer()
                    Rectangle().fill(Color.appLine).frame(height: 1)
                }
            )

            // 实况：体感温度 + 湿度 + 更新时间
            HStack(spacing: u * 0.015) {
                Text("实况")
                    .font(.system(size: u * 0.0115, weight: .medium))
                    .foregroundColor(.white)
                    .rotationEffect(.degrees(90))
                    .frame(width: u * 0.020, height: u * 0.046)
                    .background(Color.appRed, in: RoundedRectangle(cornerRadius: 4))
                HStack(spacing: u * 0.003) {
                    Image(systemName: "thermometer")
                        .font(.system(size: u * 0.019))
                        .foregroundColor(.appRed)
                    Text("\(store.weather.feel)°")
                        .font(.system(size: u * 0.025))
                        .foregroundColor(.appInk)
                }
                .fixedSize()
                HStack(spacing: u * 0.003) {
                    Image(systemName: "drop.fill")
                        .font(.system(size: u * 0.017))
                        .foregroundColor(.appRed)
                    Text("\(store.weather.humidity)%")
                        .font(.system(size: u * 0.025))
                        .foregroundColor(.appInk)
                }
                .fixedSize()
                Spacer(minLength: 0)
                Text(updateText)
                    .font(.system(size: u * 0.011))
                    .foregroundColor(.appMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.top, u * 0.006)
            .frame(height: u * 0.060)
        }
        .padding(.horizontal, u * 0.026)
    }

    private func tickerBar(u: CGFloat) -> some View {
        HStack(spacing: u * 0.008) {
            Text("历")
                .font(.system(size: u * 0.012))
                .foregroundColor(.white)
                .padding(.horizontal, u * 0.006)
                .padding(.vertical, u * 0.002)
                .background(Color.appRed, in: RoundedRectangle(cornerRadius: 3))
            Text(tickerString)
                .font(.system(size: u * 0.0125))
                .foregroundColor(.appMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
            Text(selectedInfo?.weekdayEN ?? "")
                .font(.system(size: u * 0.0115))
                .foregroundColor(.appMuted2)
        }
        .padding(.horizontal, u * 0.026)
        .frame(height: u * 0.046)
        .background(Color.appCardSoft)
        .overlay(Rectangle().fill(Color.appLine).frame(height: 1), alignment: .top)
    }

    // MARK: - 右栏：万年历

    private func rightPane(u: CGFloat) -> some View {
        VStack(spacing: 0) {
            HStack(alignment: .center) {
                HStack(spacing: u * 0.008) {
                    Text(headerDate)
                        .font(.system(size: u * 0.019, weight: .medium))
                        .foregroundColor(.appRed)
                    Text(headerMeta)
                        .font(.system(size: u * 0.0155))
                        .foregroundColor(.appMuted)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                Spacer(minLength: u * 0.008)
                HStack(spacing: u * 0.008) {
                    navButton("今", u: u, action: jumpToday)
                    navButton("‹", u: u, action: { shiftMonth(-1) })
                    navButton("›", u: u, action: { shiftMonth(1) })
                    HStack(spacing: u * 0.004) {
                        if batteryLevel >= 0 {
                            Text("\(Int(batteryLevel * 100))%")
                                .font(.system(size: u * 0.015))
                                .foregroundColor(.appMuted)
                        }
                        batteryView(u: u)
                    }
                }
            }
            .padding(.bottom, u * 0.014)

            weekBar(u: u)
            calendarGrid(u: u)
        }
        .padding(.horizontal, u * 0.028)
        .padding(.top, u * 0.018)
        .padding(.bottom, u * 0.012)
    }

    private func navButton(_ title: String, u: CGFloat, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: u * 0.016))
                .foregroundColor(.appMuted)
                .frame(width: u * 0.032, height: u * 0.032)
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color.appLine, lineWidth: 1))
        }
        .buttonStyle(.plain)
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

    private func calendarGrid(u: CGFloat) -> some View {
        let rowCount = Int(ceil(Double(cells.count) / 7.0))
        return VStack(spacing: 0) {
            ForEach(0..<rowCount, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { c in
                        cellView(index: r * 7 + c, u: u)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .gesture(
            DragGesture(minimumDistance: 50)
                .onEnded { value in
                    if abs(value.translation.width) > 50 {
                        shiftMonth(value.translation.width < 0 ? 1 : -1)
                    }
                }
        )
    }

    private func cellView(index: Int, u: CGFloat) -> some View {
        Group {
            if index < cells.count {
                switch cells[index] {
                case .day(let date, let info):
                    let cal = Calendar.current
                    let dayNum = cal.component(.day, from: date)
                    let weekday = cal.component(.weekday, from: date)
                    let isWeekend = (weekday == 1 || weekday == 7)
                    let isToday = isSameDay(date, now)
                    let isSelected = isSameDay(date, selectedDate)
                    let numberRed = isWeekend || (info?.isFestive ?? false)
                    VStack(spacing: u * 0.004) {
                        Text("\(dayNum)")
                            .font(.system(size: u * 0.031, weight: .medium))
                            .monospacedDigit()
                            .foregroundColor(numberRed ? .appRed : .appInk)
                        Text(info?.label ?? "")
                            .font(.system(size: u * 0.0135))
                            .foregroundColor((info?.isFestive ?? false) ? .appRed : .appMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .padding(.vertical, u * 0.006)
                    .padding(.horizontal, u * 0.008)
                    .background(
                        RoundedRectangle(cornerRadius: u * 0.010)
                            .fill(isSelected ? Color.appRedSoft : Color.clear)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: u * 0.010)
                            .stroke((isToday || isSelected) ? Color.appRed : Color.clear,
                                    lineWidth: (isToday && isSelected) ? 1.5 : 1)
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { selectedDate = date }
                case .empty:
                    Color.clear
                }
            } else {
                Color.clear
            }
        }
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

    private var cells: [CalendarCell] {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month], from: viewDate)
        guard let year = comps.year, let month = comps.month,
              let first = cal.date(from: DateComponents(year: year, month: month, day: 1)),
              let range = cal.range(of: .day, in: .month, for: first) else { return [] }
        let lead = (cal.component(.weekday, from: first) + 5) % 7 // 周一为第一列
        var result = [CalendarCell](repeating: .empty, count: lead)
        for d in range {
            if let date = cal.date(from: DateComponents(year: year, month: month, day: d)) {
                result.append(.day(date, LunarCalendar.info(for: date)))
            }
        }
        return result
    }

    private var selectedInfo: LunarInfo? { LunarCalendar.info(for: selectedDate) }

    private var timeHM: String {
        Self.hmFormatter.string(from: now)
    }

    private var timeSec: String {
        Self.secFormatter.string(from: now)
    }

    private static let hmFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let secFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "ss"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private static let updateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        f.locale = Locale(identifier: "en_US_POSIX")
        return f
    }()

    private var updateText: String {
        guard let t = store.lastUpdated else { return "示例数据" }
        return "更新 \(Self.updateFormatter.string(from: t))"
    }

    private var clockSub: String {
        let c = Calendar.current
        return String(format: "%d年%d月%d日 · %@",
                      c.component(.year, from: now),
                      c.component(.month, from: now),
                      c.component(.day, from: now),
                      LunarCalendar.info(for: now)?.gzYear ?? "")
    }

    private var headerDate: String {
        let c = Calendar.current
        return String(format: "%d年%02d月%02d日",
                      c.component(.year, from: selectedDate),
                      c.component(.month, from: selectedDate),
                      c.component(.day, from: selectedDate))
    }

    private var headerMeta: String {
        guard let i = selectedInfo else { return "" }
        return "星期\(i.weekdayCN)  \(i.gzYear)  \(i.monthName)\(i.dayName)"
    }

    private var tickerString: String {
        guard let i = selectedInfo else { return "" }
        var s = "\(headerDate) 星期\(i.weekdayCN) · \(i.gzYear)\(i.monthName)\(i.dayName)"
        if let tag = i.solarTerm ?? i.festival { s += " · \(tag)" }
        return s
    }

    private static func monthStart(of date: Date) -> Date {
        let c = Calendar.current
        let comps = c.dateComponents([.year, .month], from: date)
        return c.date(from: comps) ?? date
    }

    private func isSameDay(_ a: Date, _ b: Date) -> Bool {
        Calendar.current.isDate(a, inSameDayAs: b)
    }

    private func shiftMonth(_ delta: Int) {
        if let next = Calendar.current.date(byAdding: .month, value: delta, to: viewDate) {
            viewDate = next
        }
    }

    private func jumpToday() {
        viewDate = Self.monthStart(of: Date())
        selectedDate = Calendar.current.startOfDay(for: Date())
    }
}
