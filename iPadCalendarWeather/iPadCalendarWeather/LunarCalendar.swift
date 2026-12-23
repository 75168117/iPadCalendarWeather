import Foundation

/// 日历单元格显示的农历/节气/节日信息
struct LunarInfo {
    let lunarYear: Int
    let gzYear: String       // 干支年，如 "丙午年"
    let monthName: String    // 如 "十一月" / "闰二月"
    let monthNumber: Int     // 1...12
    let isLeapMonth: Bool
    let day: Int             // 1...30
    let dayName: String      // 如 "十五"
    let solarTerm: String?   // 二十四节气
    let festival: String?    // 公历/农历节日或除夕
    let label: String        // 格子下方显示文本
    let isFestive: Bool      // 是否红色高亮
    let weekdayCN: String    // 一...日
    let weekdayEN: String    // MON...SUN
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

    private static let termNames  = ["小寒","大寒","立春","雨水","惊蛰","春分","清明","谷雨","立夏","小满","芒种","夏至",
                                     "小暑","大暑","立秋","处暑","白露","秋分","寒露","霜降","立冬","小雪","大雪","冬至"]
    private static let sTermInfo  = [0,21208,42467,63836,85337,107014,128867,150921,173149,195551,218072,240693,
                                     263343,285989,308563,331033,353350,375494,397447,419210,440795,462224,483532,504758]

    private static let gregorianFestivals: [String: String] = [
        "1-1":"元旦", "2-14":"情人节", "3-8":"妇女节", "3-12":"植树节", "4-1":"愚人节",
        "5-1":"劳动节", "5-4":"青年节", "6-1":"儿童节", "7-1":"建党节", "8-1":"建军节",
        "9-10":"教师节", "10-1":"国庆节", "11-11":"光棍节", "12-24":"平安夜", "12-25":"圣诞节"
    ]

    private static let lunarFestivals: [String: String] = [
        "正月-1":"春节", "正月-15":"元宵节", "二月-2":"龙抬头", "五月-5":"端午节", "七月-7":"七夕",
        "七月-15":"中元节", "八月-15":"中秋节", "九月-9":"重阳节", "腊月-8":"腊八节",
        "腊月-23":"小年", "腊月-24":"小年"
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

    private static func ganZhiYear(_ lunarYear: Int) -> String {
        let idx = ((lunarYear - 4) % 60 + 60) % 60
        return stems[idx % 10] + branches[idx % 12] + "年"
    }

    /// 公历日期 -> 农历信息（数据覆盖 1900-2100 年）
    static func info(for date: Date) -> LunarInfo? {
        let cal = gregorianCalendar
        let y = cal.component(.year, from: date)
        let m = cal.component(.month, from: date)
        let d = cal.component(.day, from: date)
        let weekday = cal.component(.weekday, from: date) // 1=周日

        // 以当天本地 00:00 距锚点的天数查找农历
        let startOfDay = cal.startOfDay(for: date)
        guard var remaining = cal.dateComponents([.day], from: anchorDate, to: startOfDay).day,
              remaining >= 0 else { return nil }

        var foundYear = 1900
        var foundMonthIndex = 0
        var foundDay = 1
        var matched = false

        for i in 0..<lunarYearTable.count {
            let yearData = lunarYearTable[i]
            let total = yearData.monthDays.reduce(0, +)
            if remaining < total {
                foundYear = 1900 + i
                for mi in 0..<yearData.monthDays.count {
                    if remaining < yearData.monthDays[mi] {
                        foundMonthIndex = mi
                        foundDay = remaining + 1
                        break
                    }
                    remaining -= yearData.monthDays[mi]
                }
                matched = true
                break
            }
            remaining -= total
        }
        guard matched else { return nil }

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
        let lFest = lunarFestivals["\(monthName)-\(foundDay)"]

        // 除夕：次日为农历正月初一
        var isEve = false
        if let tomorrow = cal.date(byAdding: .day, value: 1, to: date),
           let tInfo = lunarInfoBasic(tomorrow),
           tInfo.monthName == "正月" && tInfo.day == 1 {
            isEve = true
        }

        let gFest = gregorianFestivals["\(m)-\(d)"]
        let festival = isEve ? "除夕" : (lFest ?? gFest)
        let label = term ?? festival ?? dayName
        let isFestive = (term != nil || festival != nil)

        return LunarInfo(
            lunarYear: foundYear,
            gzYear: ganZhiYear(foundYear),
            monthName: monthName,
            monthNumber: monthNumber,
            isLeapMonth: isLeap,
            day: foundDay,
            dayName: dayName,
            solarTerm: term,
            festival: festival,
            label: label,
            isFestive: isFestive,
            weekdayCN: weekdayCN[weekday - 1],
            weekdayEN: weekdayEN[weekday - 1]
        )
    }

    /// 仅供除夕判断使用的轻量查询（避免递归）
    private static func lunarInfoBasic(_ date: Date) -> (monthName: String, day: Int)? {
        let cal = gregorianCalendar
        let startOfDay = cal.startOfDay(for: date)
        guard var remaining = cal.dateComponents([.day], from: anchorDate, to: startOfDay).day,
              remaining >= 0 else { return nil }
        for i in 0..<lunarYearTable.count {
            let yearData = lunarYearTable[i]
            let total = yearData.monthDays.reduce(0, +)
            if remaining < total {
                var mi = 0
                while mi < yearData.monthDays.count && remaining >= yearData.monthDays[mi] {
                    remaining -= yearData.monthDays[mi]
                    mi += 1
                }
                let leapMonth = yearData.leapMonth
                var monthNumber = 1
                var isLeap = false
                if leapMonth == 0 { monthNumber = mi + 1 }
                else if mi == leapMonth { monthNumber = leapMonth; isLeap = true }
                else if mi < leapMonth { monthNumber = mi + 1 }
                else { monthNumber = mi }
                return ((isLeap ? "闰" : "") + monthNames[monthNumber - 1], remaining + 1)
            }
            remaining -= total
        }
        return nil
    }
}
