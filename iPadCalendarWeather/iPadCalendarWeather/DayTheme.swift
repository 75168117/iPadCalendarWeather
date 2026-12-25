import SwiftUI

// MARK: - 当天内容弹窗（深色主题）

enum DayTheme {
    static let bg      = Color(red: 0.078, green: 0.106, blue: 0.165)   // #141b2a
    static let bgTop   = Color(red: 0.110, green: 0.149, blue: 0.224)   // #1c2639
    static let card    = Color.white.opacity(0.055)
    static let cardBorder = Color.white.opacity(0.08)
    static let line    = Color.white.opacity(0.07)
    static let text    = Color(red: 0.949, green: 0.961, blue: 0.984)
    static let text2   = Color(red: 0.886, green: 0.910, blue: 0.965).opacity(0.68)
    static let text3   = Color(red: 0.886, green: 0.910, blue: 0.965).opacity(0.44)
    static let blue    = Color(red: 0.231, green: 0.510, blue: 0.965)   // #3b82f6
    static let blueSoft = Color(red: 0.478, green: 0.722, blue: 1.0)
    static let amber   = Color(red: 1.0, green: 0.624, blue: 0.039)     // #ff9f0a
    static let green   = Color(red: 0.204, green: 0.780, blue: 0.349)   // #34c759
    static let greenSoft = Color(red: 0.545, green: 0.910, blue: 0.678)
    static let cyan    = Color(red: 0.392, green: 0.824, blue: 1.0)     // #64d2ff
    static let purple  = Color(red: 0.812, green: 0.557, blue: 0.961)   // #cf8ef5
    static let purpleSoft = Color(red: 0.847, green: 0.714, blue: 0.984)
    static let red     = Color(red: 1.0, green: 0.271, blue: 0.227)     // #ff453a
    static let paper   = Color(red: 0.973, green: 0.965, blue: 0.941)   // #f8f6f0

    static var background: some View {
        LinearGradient(colors: [bgTop, bg], startPoint: .top, endPoint: .bottom)
            .ignoresSafeArea()
            .background(Color(red: 0.05, green: 0.07, blue: 0.11).ignoresSafeArea())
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
        .padding(.top, 18)
        .padding(.bottom, 9)
    }
}

struct DayAddButton: View {
    let title: String
    let hint: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(tint.opacity(0.16))
                        .frame(width: 26, height: 26)
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(tint)
                }
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                Spacer(minLength: 8)
                Text(hint)
                    .font(.system(size: 12))
                    .foregroundColor(DayTheme.text3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, 13)
            .frame(height: 46)
            .background(Color.white.opacity(0.03), in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.white.opacity(0.22), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
            )
            .contentShape(RoundedRectangle(cornerRadius: 14))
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
