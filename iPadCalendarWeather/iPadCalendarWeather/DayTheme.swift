import SwiftUI

// MARK: - 当天内容弹窗（深色主题）

enum DayTheme {
    // 与主界面（日期/万年历）一致的浅色纸质风格
    static let bg      = Color(red: 0.965, green: 0.965, blue: 0.957)   // 同 appBg / appCard
    static let bgTop   = Color(red: 0.976, green: 0.976, blue: 0.969)
    static let card    = Color.white.opacity(0.78)
    static let cardBorder = Color(red: 0.114, green: 0.114, blue: 0.114).opacity(0.08)
    static let line    = Color(red: 0.114, green: 0.114, blue: 0.114).opacity(0.07)
    static let text    = Color(red: 0.114, green: 0.114, blue: 0.114)   // 同 appInk
    static let text2   = Color(red: 0.38, green: 0.38, blue: 0.38)
    static let text3   = Color(red: 0.56, green: 0.56, blue: 0.56)
    static let blue    = Color(red: 0.160, green: 0.420, blue: 0.760)   // 同 appBlue
    static let blueSoft = Color(red: 0.145, green: 0.400, blue: 0.740)
    static let amber   = Color(red: 0.870, green: 0.520, blue: 0.060)
    static let green   = Color(red: 0.220, green: 0.600, blue: 0.300)   // 同 appGreen
    static let greenSoft = Color(red: 0.160, green: 0.480, blue: 0.240)
    static let cyan    = Color(red: 0.060, green: 0.470, blue: 0.600)
    static let purple  = Color(red: 0.520, green: 0.320, blue: 0.760)
    static let purpleSoft = Color(red: 0.440, green: 0.260, blue: 0.680)
    static let red     = Color(red: 0.875, green: 0.290, blue: 0.290)   // 同 appRed
    static let paper   = Color(red: 0.973, green: 0.965, blue: 0.941)

    static var background: some View {
        LinearGradient(colors: [bgTop, bg], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .background(Color(red: 0.965, green: 0.965, blue: 0.957).ignoresSafeArea())
    }
}

// MARK: - 顶部导航条（返回 / 标题 / 右侧按钮）

struct DayNavBar<Trailing: View>: View {
    let title: String
    let backTitle: String?
    let onBack: (() -> Void)?
    let trailing: Trailing

    init(title: String,
         backTitle: String? = nil,
         onBack: (() -> Void)? = nil,
         @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.backTitle = backTitle
        self.onBack = onBack
        self.trailing = trailing()
    }

    var body: some View {
        ZStack {
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(DayTheme.text)
            HStack {
                if let onBack = onBack {
                    Button(action: onBack) {
                        HStack(spacing: 2) {
                            Image(systemName: "chevron.left")
                                .font(.system(size: 15, weight: .semibold))
                            Text(backTitle ?? "返回")
                                .font(.system(size: 16))
                        }
                        .foregroundColor(DayTheme.blue)
                        .padding(.vertical, 6)
                        .padding(.trailing, 6)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                trailing
            }
        }
        .frame(height: 46)
        .padding(.horizontal, 16)
    }
}

extension DayNavBar where Trailing == EmptyView {
    init(title: String, backTitle: String? = nil, onBack: (() -> Void)? = nil) {
        self.init(title: title, backTitle: backTitle, onBack: onBack) { EmptyView() }
    }
}

// MARK: - 通用卡片 / 分隔线 / 分区标题 / 添加按钮

struct DayCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        VStack(spacing: 0) {
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(DayTheme.card, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(DayTheme.cardBorder, lineWidth: 1))
    }
}

struct DayDivider: View {
    var body: some View {
        Rectangle()
            .fill(DayTheme.line)
            .frame(height: 1)
    }
}

struct DaySectionHeader: View {
    let title: String
    let count: String

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(DayTheme.text2)
            Spacer()
            Text(count)
                .font(.system(size: 12))
                .foregroundColor(DayTheme.text3)
        }
        .padding(.horizontal, 4)
        .padding(.top, 14)
        .padding(.bottom, 7)
    }
}

struct DayAddButton: View {
    let title: String
    let hint: String
    let tint: Color
    var icon: String = "plus"
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7)
                        .fill(tint.opacity(0.16))
                        .frame(width: 24, height: 24)
                    Image(systemName: icon)
                        .font(.system(size: icon == "plus" ? 12 : 11, weight: .bold))
                        .foregroundColor(tint)
                }
                Text(title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Spacer(minLength: 8)
                Text(hint)
                    .font(.system(size: 11.5))
                    .foregroundColor(DayTheme.text3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.horizontal, 12)
            .frame(height: 42)
            .background(Color.black.opacity(0.02), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(Color.black.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 目标日期标题（12月25日 周五 / 农历冬月十七 · 圣诞节）

struct DayTargetHeader: View {
    let date: Date

    private var lunarLine: String {
        guard let info = LunarCalendar.info(for: date) else { return "" }
        var s = "农历\(info.monthName)\(info.dayName)"
        if let f = info.festival, !f.isEmpty { s += " · \(f)" }
        return s
    }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(DayFormat.monthDayText(date))
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Text(DayFormat.weekdayText(date))
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(DayTheme.text2)
            }
            if !lunarLine.isEmpty {
                Text(lunarLine)
                    .font(.system(size: 13))
                    .foregroundColor(DayTheme.text3)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 2)
    }
}

// MARK: - 底部轻提示

struct DayToast: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13.5))
            .foregroundColor(Color(red: 0.914, green: 0.933, blue: 0.984))
            .lineLimit(1)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Color(red: 0.071, green: 0.094, blue: 0.149).opacity(0.94), in: Capsule())
            .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
            .shadow(color: .black.opacity(0.5), radius: 14, y: 6)
            .padding(.horizontal, 24)
            .padding(.bottom, 28)
            .transition(.opacity)
    }
}

// MARK: - 音频波形（列表中的静态小波形）

struct MiniWave: View {
    let seed: Int
    var tint: Color = DayTheme.text.opacity(0.34)

    var body: some View {
        GeometryReader { geo in
            let n = 12
            let gap: CGFloat = 2.5
            let w = max(1.5, (geo.size.width - gap * CGFloat(n - 1)) / CGFloat(n))
            HStack(alignment: .center, spacing: gap) {
                ForEach(0..<n, id: \.self) { i in
                    let raw = sin(Double((seed &* 131) &+ i &* 37) * 0.7)
                    let v = 0.3 + 0.7 * abs(raw)
                    Capsule()
                        .fill(tint)
                        .frame(width: w, height: max(4, geo.size.height * CGFloat(v)))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
    }
}
