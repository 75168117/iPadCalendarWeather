import Foundation
import SwiftUI

// MARK: - 节假日更新源

enum HolidaySource: String, CaseIterable, Identifiable {
    case chineseDays = "chinese-days"
    case fastly = "fastly"
    case custom = "custom"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .chineseDays: return "chinese-days · CDN 静态数据"
        case .fastly:      return "Fastly 镜像（备用线路）"
        case .custom:      return "自定义 JSON 地址"
        }
    }

    var subtitle: String {
        switch self {
        case .chineseDays:
            return "历年中国法定节假日与调休，无需 Key，可离线缓存，访问稳定"
        case .fastly:
            return "与主源同一份数据，走 fastly.jsdelivr.net 线路，主源不通时使用"
        case .custom:
            return "适配自建服务或内网镜像，占位符 {year} 会自动替换为年份"
        }
    }
}

// MARK: - 远程数据解析

struct ParsedHolidays {
    var holidays: [String: String]
    var workdays: [String: String]
}

struct HolidayOutcome {
    var holidays: [String: String]
    var workdays: [String: String]
    var changed: Bool
    var success: Bool
}

enum HolidayFetcher {

    /// 拉取当年 + 次年的节假日数据（模板含 {year} 时按年份分别请求；不含则只请求一次全量）
    static func run(template: String,
                    years: [Int],
                    existingHolidays: [String: String],
                    existingWorkdays: [String: String],
                    completion: @escaping (HolidayOutcome) -> Void) {
        var targets: [(year: Int?, url: String)] = []
        if template.contains("{year}") {
            for y in years {
                targets.append((y, template.replacingOccurrences(of: "{year}", with: String(y))))
            }
        } else {
            targets.append((nil, template))
        }
        if targets.isEmpty {
            completion(HolidayOutcome(holidays: existingHolidays, workdays: existingWorkdays, changed: false, success: false))
            return
        }

        let lock = NSLock()
        var mergedH = existingHolidays
        var mergedW = existingWorkdays
        var anyOK = false
        var changed = false
        var pending = targets.count

        for target in targets {
            fetchOne(urlString: target.url, year: target.year) { parsed in
                lock.lock()
                if let parsed = parsed {
                    anyOK = true
                    if merge(parsed: parsed, year: target.year, into: &mergedH, workdays: &mergedW) {
                        changed = true
                    }
                }
                pending -= 1
                let done = pending == 0
                let outcome = HolidayOutcome(holidays: mergedH, workdays: mergedW, changed: changed, success: anyOK)
                lock.unlock()
                if done {
                    completion(outcome)
                }
            }
        }
    }

    /// 合并某一年的数据并返回内容是否有变化
    static func merge(parsed: ParsedHolidays,
                      year: Int?,
                      into holidays: inout [String: String],
                      workdays: inout [String: String]) -> Bool {
        var changed = false
        if let year = year {
            let prefix = "\(year)-"
            let oldH = holidays.filter { $0.key.hasPrefix(prefix) }
            let oldW = workdays.filter { $0.key.hasPrefix(prefix) }
            let newH = parsed.holidays.filter { $0.key.hasPrefix(prefix) }
            let newW = parsed.workdays.filter { $0.key.hasPrefix(prefix) }
            guard !newH.isEmpty || !newW.isEmpty else { return false }
            if newH != oldH || newW != oldW { changed = true }
            let oldHKeys = holidays.keys.filter { $0.hasPrefix(prefix) }
            for k in oldHKeys { holidays.removeValue(forKey: k) }
            let oldWKeys = workdays.keys.filter { $0.hasPrefix(prefix) }
            for k in oldWKeys { workdays.removeValue(forKey: k) }
            for (k, v) in newH { holidays[k] = v }
            for (k, v) in newW { workdays[k] = v }
        } else {
            for (k, v) in parsed.holidays where holidays[k] != v {
                holidays[k] = v
                changed = true
            }
            for (k, v) in parsed.workdays where workdays[k] != v {
                workdays[k] = v
                changed = true
            }
        }
        return changed
    }

    static func fetchOne(urlString: String, year: Int?, completion: @escaping (ParsedHolidays?) -> Void) {
        guard let url = URL(string: urlString) else {
            completion(nil)
            return
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("Mozilla/5.0 (iPad; CPU OS 16_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.0 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")
        URLSession.shared.dataTask(with: req) { data, response, _ in
            guard let data = data,
                  let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let parsed = parse(data: data, year: year) else {
                completion(nil)
                return
            }
            completion(parsed)
        }.resume()
    }

    /// 宽松解析多种格式：
    /// 1) chinese-days: {"holidays":{"2026-01-01":"New Year's Day,元旦,1"},"workdays":{...}}
    /// 2) timor.tech:   {"code":0,"holiday":{"01-01":{"holiday":true,"name":"元旦","date":"2026-01-01"}}}
    /// 3) 简单格式:      {"days":["2026-01-01",...]} / {"2026-01-01":"元旦"} / ["2026-01-01",...]
    static func parse(data: Data, year: Int?) -> ParsedHolidays? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var holidays: [String: String] = [:]
        var workdays: [String: String] = [:]

        if let arr = obj as? [Any] {
            for item in arr {
                if let s = item as? String, isDateKey(s) {
                    holidays[s] = ""
                } else if let d = item as? [String: Any], let s = d["date"] as? String, isDateKey(s) {
                    holidays[s] = (d["name"] as? String) ?? ""
                }
            }
            return holidays.isEmpty ? nil : ParsedHolidays(holidays: holidays, workdays: workdays)
        }

        guard let dict = obj as? [String: Any] else { return nil }

        if let h = dict["holidays"] as? [String: Any] {
            for (k, v) in h where isDateKey(k) {
                holidays[k] = nameFromChineseDays(v)
            }
        }
        if let w = dict["workdays"] as? [String: Any] {
            for (k, v) in w where isDateKey(k) {
                workdays[k] = nameFromChineseDays(v)
            }
        }

        if let h = dict["holiday"] as? [String: Any] {
            for (k, v) in h {
                guard let item = v as? [String: Any] else { continue }
                let name = (item["name"] as? String) ?? ""
                var key = ""
                if let dateStr = item["date"] as? String, isDateKey(dateStr) {
                    key = dateStr
                } else if let y = year, k.contains("-") {
                    key = "\(y)-\(k)"
                }
                guard isDateKey(key) else { continue }
                let isHoliday = (item["holiday"] as? Bool) ?? false
                if isHoliday {
                    holidays[key] = name
                } else {
                    workdays[key] = name
                }
            }
        }

        if let days = dict["days"] as? [String] {
            for s in days where isDateKey(s) {
                if holidays[s] == nil { holidays[s] = "" }
            }
        }

        for (k, v) in dict where isDateKey(k) {
            if holidays[k] == nil {
                if let s = v as? String { holidays[k] = s } else { holidays[k] = "" }
            }
        }

        if holidays.isEmpty && workdays.isEmpty { return nil }
        return ParsedHolidays(holidays: holidays, workdays: workdays)
    }

    private static func nameFromChineseDays(_ value: Any) -> String {
        if let s = value as? String {
            let parts = s.split(separator: ",").map { String($0).trimmingCharacters(in: .whitespaces) }
            if parts.count >= 2 { return parts[1] }
            return s
        }
        return ""
    }

    static func isDateKey(_ s: String) -> Bool {
        let chars = Array(s)
        guard chars.count == 10 else { return false }
        func digit(_ c: Character) -> Bool { c >= "0" && c <= "9" }
        return digit(chars[0]) && digit(chars[1]) && digit(chars[2]) && digit(chars[3])
            && chars[4] == "-"
            && digit(chars[5]) && digit(chars[6])
            && chars[7] == "-"
            && digit(chars[8]) && digit(chars[9])
    }
}

// MARK: - 节假日数据存储（本地缓存 + 每天自动检测 + 手动刷新）

final class HolidayStore: ObservableObject {
    static let shared = HolidayStore()

    @Published var autoCheck: Bool {
        didSet { UserDefaults.standard.set(autoCheck, forKey: Keys.autoCheck) }
    }
    @Published var source: HolidaySource {
        didSet { UserDefaults.standard.set(source.rawValue, forKey: Keys.source) }
    }
    @Published var customURL: String {
        didSet { UserDefaults.standard.set(customURL, forKey: Keys.customURL) }
    }
    @Published private(set) var holidays: [String: String] = [:]   // "2026-01-01" -> "元旦"
    @Published private(set) var workdays: [String: String] = [:]   // 调休补班日
    @Published private(set) var lastChecked: Date?
    @Published private(set) var isChecking = false

    private enum Keys {
        static let autoCheck = "holiday.autoCheck"
        static let source = "holiday.source"
        static let customURL = "holiday.customURL"
    }

    private struct Cache: Codable {
        var holidays: [String: String] = [:]
        var workdays: [String: String] = [:]
        var lastChecked: Date? = nil
    }

    private var cacheURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("holiday_cache.json")
    }

    private init() {
        let d = UserDefaults.standard
        if d.object(forKey: Keys.autoCheck) == nil {
            d.set(true, forKey: Keys.autoCheck)
        }
        autoCheck = d.bool(forKey: Keys.autoCheck)
        source = HolidaySource(rawValue: d.string(forKey: Keys.source) ?? "") ?? .chineseDays
        customURL = d.string(forKey: Keys.customURL) ?? ""
        if let data = try? Data(contentsOf: cacheURL),
           let cache = try? JSONDecoder().decode(Cache.self, from: data) {
            holidays = cache.holidays
            workdays = cache.workdays
            lastChecked = cache.lastChecked
        }
    }

    private func persistCache() {
        let cache = Cache(holidays: holidays, workdays: workdays, lastChecked: lastChecked)
        if let data = try? JSONEncoder().encode(cache) {
            try? data.write(to: cacheURL, options: .atomic)
        }
    }

    // MARK: 判断

    func isHoliday(_ dateKey: String) -> Bool {
        holidays[dateKey] != nil
    }

    // MARK: 文本

    var coverageText: String {
        let years = Set(holidays.keys.compactMap { Int($0.prefix(4)) }).sorted()
        let nowY = Calendar.current.component(.year, from: Date())
        guard let maxY = years.last else { return "" }
        let start = min(nowY, maxY)
        if maxY > start { return "\(start)–\(maxY)" }
        return "\(maxY)"
    }

    var statusTitle: String {
        holidays.isEmpty ? "尚未下载节假日数据" : "\(coverageText) 年数据已是最新"
    }

    var lastCheckedText: String {
        guard let d = lastChecked else { return "尚未检查" }
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        if cal.isDateInToday(d) {
            f.dateFormat = "HH:mm"
            return "今天 " + f.string(from: d)
        }
        if cal.isDateInYesterday(d) {
            f.dateFormat = "HH:mm"
            return "昨天 " + f.string(from: d)
        }
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: d)
    }

    var lastCheckedShortText: String {
        guard let d = lastChecked else { return "尚未检查" }
        if Calendar.current.isDateInToday(d) {
            let f = DateFormatter()
            f.locale = Locale(identifier: "zh_CN")
            f.dateFormat = "HH:mm"
            return "今日 \(f.string(from: d)) 已查"
        }
        return lastCheckedText
    }

    var sourceShortName: String {
        switch source {
        case .chineseDays: return "chinese-days"
        case .fastly:      return "Fastly 镜像"
        case .custom:      return "自定义地址"
        }
    }

    // MARK: 刷新

    func resolvedTemplate() -> String {
        switch source {
        case .chineseDays:
            return "https://cdn.jsdelivr.net/npm/chinese-days/dist/years/{year}.json"
        case .fastly:
            return "https://fastly.jsdelivr.net/npm/chinese-days/dist/years/{year}.json"
        case .custom:
            return customURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    /// 自动检测：开启「每天自动检测」且今天还没检查过时才请求
    func autoCheckIfNeeded() {
        guard autoCheck else { return }
        if let last = lastChecked, Calendar.current.isDateInToday(last) { return }
        refresh(manual: false) { _ in }
    }

    /// 手动刷新：忽略「今日已检查」，强制拉取
    func manualRefresh(completion: @escaping (String) -> Void) {
        refresh(manual: true, completion: completion)
    }

    private func refresh(manual: Bool, completion: @escaping (String) -> Void) {
        if isChecking {
            completion("正在刷新…")
            return
        }
        if !manual {
            guard autoCheck else {
                completion("")
                return
            }
            if let last = lastChecked, Calendar.current.isDateInToday(last) {
                completion("今日已检查")
                return
            }
        }
        let template = resolvedTemplate()
        guard !template.isEmpty else {
            completion("请先填写自定义 URL")
            return
        }
        isChecking = true
        let snapshotH = holidays
        let snapshotW = workdays
        let year = Calendar.current.component(.year, from: Date())
        HolidayFetcher.run(template: template,
                           years: [year, year + 1],
                           existingHolidays: snapshotH,
                           existingWorkdays: snapshotW) { [weak self] outcome in
            DispatchQueue.main.async {
                guard let self = self else {
                    completion("")
                    return
                }
                self.isChecking = false
                if outcome.success {
                    self.holidays = outcome.holidays
                    self.workdays = outcome.workdays
                    self.lastChecked = Date()
                    self.persistCache()
                    if outcome.changed {
                        // 节假日表有变化：按最新数据重排所有闹钟通知
                        DayItemsStore.shared.rescheduleAllAlarms()
                    }
                }
                if !outcome.success {
                    completion("刷新失败，请检查网络或更换更新源")
                } else if outcome.changed {
                    completion("已更新节假日数据（\(self.coverageText) 年）")
                } else {
                    completion("已是最新，没有新数据")
                }
            }
        }
    }
}
