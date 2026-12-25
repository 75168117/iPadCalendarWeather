import Foundation

/// 日历单元格显示的农历/节气/节日信息
struct LunarInfo {
    let lunarYear: Int
    let gzYear: String       // 干支年，如 "丙午年"
    let gzMonth: String      // 干支月柱，如 "戊寅月"
    let gzDay: String        // 干支日柱，如 "甲子日"
    let zodiac: String       // 生肖，如 "马"
    let monthName: String    // 如 "十一月" / "闰二月"
    let monthNumber: Int     // 1...12
    let isLeapMonth: Bool
    let monthLength: Int     // 当月天数 29 / 30（小月 / 大月）
    let day: Int             // 1...30
    let dayName: String      // 如 "十五"
    let solarTerm: String?   // 二十四节气
    let festival: String?    // 公历/农历节日或除夕
    let label: String        // 格子下方显示文本
    let labelTone: LabelTone // 显示颜色分类
    let isFestive: Bool      // 是否节日/节气高亮
    let weekdayCN: String    // 一...日
    let weekdayEN: String    // MON...SUN

    enum LabelTone {
        case normal         // 普通农历日
        case lunarMonth     // 农历初一（显示"X月"）
        case festival       // 农历/公历节日（红）
        case solarTerm      // 二十四节气（绿）
    }
}

enum LunarCalendar {

    static let weekdayCN = ["日", "一", "二", "三", "四", "五", "六"]
    static let weekdayEN = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]

    private static let monthNames = ["正月","二月","三月","四月","五月","六月","七月","八月","九月","十月","十一月","腊月"]
    private static let dayNames   = ["初一","初二","初三","初四","初五","初六","初七","初八","初九","初十",
                                     "十一","十二","十三","十四","十五","十六","十七","十八","十九","二十",
                                     "廿一","廿二","廿三","廿四","廿五","廿六","廿七","廿八","廿九","三十"]
    private static let stems      = ["甲","乙","丙","丁","戊","己","庚","辛","壬","癸"]
    private static let branches   = ["子","丑","寅","卯","辰","巳","午","未","申","酉","戌","亥"]
    private static let animals    = ["鼠","牛","虎","兔","龙","蛇","马","羊","猴","鸡","狗","猪"]

    private static let termNames  = ["小寒","大寒","立春","雨水","惊蛰","春分","清明","谷雨","立夏","小满","芒种","夏至",
                                     "小暑","大暑","立秋","处暑","白露","秋分","寒露","霜降","立冬","小雪","大雪","冬至"]
    private static let sTermInfo  = [0,21208,42467,63836,85337,107014,128867,150921,173149,195551,218072,240693,
                                     263343,285989,308563,331033,353350,375494,397447,419210,440795,462224,483532,504758]

    // 公历节日（含国际日与纪念日，参考经典万年历 sFtv 表）
    private static let gregorianFestivals: [String: String] = [
        "1-1":"元旦", "1-26":"国际海关日", "2-2":"世界湿地日", "2-10":"国际气象节", "2-14":"情人节",
        "3-3":"全国爱耳日", "3-5":"学雷锋日", "3-8":"妇女节", "3-12":"植树节", "3-15":"消费者权益日",
        "3-21":"世界森林日", "3-22":"世界水日", "3-23":"世界气象日", "3-24":"防治结核病日",
        "4-1":"愚人节", "4-7":"世界卫生日", "4-22":"世界地球日", "4-23":"世界读书日",
        "5-1":"劳动节", "5-4":"青年节", "5-8":"世界红十字日", "5-12":"国际护士节", "5-15":"国际家庭日",
        "5-17":"世界电信日", "5-18":"国际博物馆日", "5-31":"世界无烟日",
        "6-1":"儿童节", "6-5":"世界环境日", "6-6":"全国爱眼日", "6-23":"国际奥林匹克日", "6-26":"国际禁毒日",
        "7-1":"建党节", "7-7":"抗战纪念日", "7-11":"世界人口日",
        "8-1":"建军节", "8-8":"全民健身日", "8-15":"抗战胜利纪念",
        "9-3":"抗战胜利纪念日", "9-10":"教师节", "9-18":"九一八纪念日", "9-20":"全国爱牙日", "9-27":"世界旅游日",
        "10-1":"国庆节", "10-4":"世界动物日", "10-10":"辛亥革命纪念日", "10-16":"世界粮食日", "10-24":"联合国日",
        "11-8":"中国记者日", "11-9":"全国消防日", "11-11":"光棍节", "11-14":"世界糖尿病日",
        "12-1":"世界艾滋病日", "12-3":"世界残疾人日", "12-9":"世界足球日", "12-12":"西安事变纪念日",
        "12-13":"南京大屠杀死难者日", "12-20":"澳门回归纪念", "12-24":"平安夜", "12-25":"圣诞节", "12-26":"毛泽东诞辰"
    ]

    // 农历节日（含除夕、火把节等，参考经典万年历 lFtv 表）
    private static let lunarFestivals: [String: String] = [
        "正月-1":"春节", "正月-2":"春节", "正月-3":"春节", "正月-15":"元宵节",
        "二月-2":"龙抬头", "五月-5":"端午节", "六月-24":"火把节", "六月-25":"火把节", "六月-26":"火把节",
        "七月-7":"七夕", "七月-15":"中元节", "八月-15":"中秋节", "九月-9":"重阳节",
        "腊月-8":"腊八节", "腊月-23":"小年", "腊月-24":"小年"
    ]

    // 月周节日：格式为 "月-第几周-星期几"（星期 1=周日 ... 7=周六；5=当月最后一个）
    private static let weeklyFestivals: [String: String] = [
        "1-5-1":"世界麻风日",   // 1月最后一个周日
        "5-2-1":"母亲节",       // 5月第2个周日
        "5-3-1":"全国助残日",   // 5月第3个周日
        "6-3-1":"父亲节",       // 6月第3个周日
        "9-3-2":"国际和平日",   // 9月第3个周二
        "11-4-4":"感恩节"       // 11月第4个周四
    ]

    private static let utcCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(secondsFromGMT: 0)!
        return c
    }()

    private static let gregorianCalendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone.current
        return c
    }()

    /// 农历 1900 年正月初一（公历 1900-01-31）作为起算锚点，使用本地日历保证按"天"精确相减
    private static let anchorDate: Date = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone.current
        return c.date(from: DateComponents(year: 1900, month: 1, day: 31))!
    }()

    /// 计算某年某个节气的公历日（1900-2100）
    private static func solarTermDay(year: Int, index n: Int) -> Int {
        let base = utcCalendar.date(from: DateComponents(year: 1900, month: 1, day: 6, hour: 2, minute: 5))!
        let t = base.timeIntervalSince1970
              + 31556925974.7 / 1000.0 * Double(year - 1900)
              + Double(sTermInfo[n]) * 60.0
        return utcCalendar.component(.day, from: Date(timeIntervalSince1970: t))
    }

    private static func solarTerm(for date: Date) -> String? {
        let y = gregorianCalendar.component(.year, from: date)
        let m = gregorianCalendar.component(.month, from: date)
        let d = gregorianCalendar.component(.day, from: date)
        guard y >= 1900 && y <= 2100 else { return nil }
        for n in ((m - 1) * 2)...((m - 1) * 2 + 1) {
            if solarTermDay(year: y, index: n) == d { return termNames[n] }
        }
        return nil
    }

    private static func ganZhi(_ index: Int) -> String {
        let i = ((index % 60) + 60) % 60
        return stems[i % 10] + branches[i % 12]
    }

    private static func ganZhiYear(_ lunarYear: Int) -> String {
        ganZhi(lunarYear - 4) + "年"
    }

    /// 八字年柱（以立春为界）、月柱（以"节"为界）、日柱
    private static func ganZhiPillars(year y: Int, month m: Int, day d: Int) -> (year: String, month: String, day: String) {
        let m0 = m - 1 // 0...11
        let lichun = solarTermDay(year: y, index: 2)
        let yearIdx = (m0 < 1) ? (y - 1900 + 35) : (m0 > 1 ? (y - 1900 + 36) : (d >= lichun ? (y - 1900 + 36) : (y - 1900 + 35)))
        let firstNode = solarTermDay(year: y, index: m0 * 2)
        let monthIdx = (y - 1900) * 12 + m0 + (d >= firstNode ? 13 : 12)
        let utcFirst = utcCalendar.date(from: DateComponents(year: y, month: m, day: 1))!
        let dayBase = Int(utcFirst.timeIntervalSince1970 / 86400.0) + 25567 + 10
        return (ganZhi(yearIdx) + "年", ganZhi(monthIdx) + "月", ganZhi(dayBase + d - 1) + "日")
    }

    /// 复活节（格里高利 Computus 算法，春分后第一次满月后的第一个主日），只出现在 3、4 月
    private static func easterDate(year y: Int) -> (month: Int, day: Int) {
        let a = y % 19
        let b = y / 100
        let c = y % 100
        let d = b / 4
        let e = b % 4
        let f = (b + 8) / 25
        let g = (b - f + 1) / 3
        let h = (19 * a + b - d - g + 15) % 30
        let i = c / 4
        let k = c % 4
        let l = (32 + 2 * e + 2 * i - h - k) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let month = (h + l - 7 * m + 114) / 31
        let day = ((h + l - 7 * m + 114) % 31) + 1
        return (month, day)
    }

    /// 月周节日（如母亲节、父亲节、感恩节）
    private static func weeklyFestival(year y: Int, month m: Int, day d: Int) -> String? {
        guard let first = gregorianCalendar.date(from: DateComponents(year: y, month: m, day: 1)),
              let date = gregorianCalendar.date(from: DateComponents(year: y, month: m, day: d)) else { return nil }
        let wd = gregorianCalendar.component(.weekday, from: date)
        let lastDay = gregorianCalendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let nth = (d + 6) / 7
        if let f = weeklyFestivals["\(m)-\(nth)-\(wd)"] { return f }
        if lastDay - d < 7, let f = weeklyFestivals["\(m)-5-\(wd)"] { return f }
        return nil
    }

    /// 返回给定公历日期的农历年/月/日与当月天数（轻量查询，避免复杂对象构造）
    private static func lunarMonthDay(for date: Date) -> (year: Int, monthIndex: Int, day: Int, monthDays: Int)? {
        let startOfDay = gregorianCalendar.startOfDay(for: date)
        guard var remaining = gregorianCalendar.dateComponents([.day], from: anchorDate, to: startOfDay).day,
              remaining >= 0 else { return nil }
        for i in 0..<lunarYearTable.count {
            let yearData = lunarYearTable[i]
            let total = yearData.monthDays.reduce(0, +)
            if remaining < total {
                for mi in 0..<yearData.monthDays.count {
                    if remaining < yearData.monthDays[mi] {
                        return (1900 + i, mi, remaining + 1, yearData.monthDays[mi])
                    }
                    remaining -= yearData.monthDays[mi]
                }
            }
            remaining -= total
        }
        return nil
    }

    /// 公历日期 -> 农历信息（数据覆盖 1900-2100 年）
    static func info(for date: Date) -> LunarInfo? {
        let cal = gregorianCalendar
        let y = cal.component(.year, from: date)
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        let weekday = cal.component(.weekday, from: date) // 1=周日

        guard let ld = lunarMonthDay(for: date) else { return nil }
        let foundYear = ld.year
        let foundMonthIndex = ld.monthIndex
        let foundDay = ld.day
        let monthLength = ld.monthDays

        let leapMonth = lunarYearTable[foundYear - 1900].leapMonth
        var monthNumber = 1
        var isLeap = false
        if leapMonth == 0 {
            monthNumber = foundMonthIndex + 1
        } else if foundMonthIndex == leapMonth {
            monthNumber = leapMonth
            isLeap = true
        } else if foundMonthIndex < leapMonth {
            monthNumber = foundMonthIndex + 1
        } else {
            monthNumber = foundMonthIndex
        }

        let monthName = (isLeap ? "闰" : "") + monthNames[monthNumber - 1]
        let dayName = dayNames[foundDay - 1]
        let term = solarTerm(for: date)
        let pillars = ganZhiPillars(year: y, month: m, day: d)

        // 节日优先级：农历节日 > 公历节日 > 月周节日 > 复活节
        let lFest = lunarFestivals["\(monthName)-\(foundDay)"]
        let gFest = gregorianFestivals["\(m)-\(d)"]
        let wFest = weeklyFestival(year: y, month: m, day: d)
        let easter = easterDate(year: y)
        let easterFest: String? = (easter.month == m && easter.day == d) ? "复活节" : nil

        // 除夕：次日为农历正月初一
        var isEve = false
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: date),
           let tInfo = lunarInfoBasic(tomorrow),
           tInfo.monthName == "正月" && tInfo.day == 1 {
            isEve = true
        }

        let festival = isEve ? "除夕" : (lFest ?? gFest ?? wFest ?? easterFest)
        let label: String
        let tone: LabelTone
        if let f = festival {
            label = f
            tone = .festival
        } else if let t = term {
            label = t
            tone = .solarTerm
        } else if foundDay == 1 {
            label = monthName + (monthLength == 29 ? "小" : "大")
            tone = .lunarMonth
        } else {
            label = dayName
            tone = .normal
        }

        return LunarInfo(
            lunarYear: foundYear,
            gzYear: pillars.year,
            gzMonth: pillars.month,
            gzDay: pillars.day,
            zodiac: animals[((foundYear - 4) % 12 + 12) % 12],
            monthName: monthName,
            monthNumber: monthNumber,
            isLeapMonth: isLeap,
            monthLength: monthLength,
            day: foundDay,
            dayName: dayName,
            solarTerm: term,
            festival: festival,
            label: label,
            labelTone: tone,
            isFestive: (tone == .festival || tone == .solarTerm),
            weekdayCN: weekdayCN[weekday - 1],
            weekdayEN: weekdayEN[weekday - 1]
        )
    }

    /// 仅供除夕判断使用的轻量查询（避免递归）
    private static func lunarInfoBasic(_ date: Date) -> (monthName: String, day: Int)? {
        guard let ld = lunarMonthDay(for: date) else { return nil }
        let leapMonth = lunarYearTable[ld.year - 1900].leapMonth
        var monthNumber = 1
        var isLeap = false
        if leapMonth == 0 { monthNumber = ld.monthIndex + 1 }
        else if ld.monthIndex == leapMonth { monthNumber = leapMonth; isLeap = true }
        else if ld.monthIndex < leapMonth { monthNumber = ld.monthIndex + 1 }
        else { monthNumber = ld.monthIndex }
        return ((isLeap ? "闰" : "") + monthNames[monthNumber - 1], ld.day)
    }
}
