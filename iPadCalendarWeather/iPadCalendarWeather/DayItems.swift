import Foundation
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import UserNotifications

// MARK: - 模型

/// 某一天的闹钟（一次性：到目标日期的指定时间响铃；选了星期后按周重复）
struct DayAlarm: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var dateKey: String          // "2026-12-25" 起始日期
    var hour: Int
    var minute: Int
    var name: String = ""
    var soundOn: Bool = true     // 默认开启声音
    var vibrateOn: Bool = true   // 默认开启震动
    var skipHolidays: Bool = true
    var enabled: Bool = true
    /// 重复的星期（Calendar 的 weekday：1=周日…7=周六）。nil/空 = 仅当天一次；用可选类型兼容旧版本存档
    var repeatDays: [Int]? = nil

    var timeText: String { String(format: "%02d:%02d", hour, minute) }
    var ampmText: String { hour < 12 ? "上午" : "下午" }
    var displayName: String {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "闹钟" : t
    }

    var repeatWeekdays: [Int] { repeatDays ?? [] }
    var isRepeating: Bool { !repeatWeekdays.isEmpty }

    /// 周一在前的中文顺序（Calendar weekday：1=周日…7=周六）
    struct WeekdayOption: Identifiable {
        let value: Int
        let label: String
        var id: Int { value }
    }
    static let weekdayOptions: [WeekdayOption] = [
        WeekdayOption(value: 2, label: "一"),
        WeekdayOption(value: 3, label: "二"),
        WeekdayOption(value: 4, label: "三"),
        WeekdayOption(value: 5, label: "四"),
        WeekdayOption(value: 6, label: "五"),
        WeekdayOption(value: 7, label: "六"),
        WeekdayOption(value: 1, label: "日")
    ]

    /// 「仅当天」/「每天」/「每周一、三、五」
    var repeatText: String {
        let days = repeatWeekdays
        if days.isEmpty { return "仅当天" }
        if days.count >= 7 { return "每天" }
        let names = Self.weekdayOptions.filter { days.contains($0.value) }.map { $0.label }
        return "每周" + names.joined(separator: "、")
    }

    /// 紧凑写法：「每周一三五」
    var repeatShortText: String {
        let days = repeatWeekdays
        if days.isEmpty { return "" }
        if days.count >= 7 { return "每天" }
        let names = Self.weekdayOptions.filter { days.contains($0.value) }.map { $0.label }.joined()
        return "每周" + names
    }
}

/// 某一天的一条录音（只读回放，不可编辑）
struct DayRecording: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var dateKey: String
    var title: String
    var fileName: String         // Documents/Recordings/<fileName>
    var duration: Double
    var createdAt: Date
}

/// 某一天的一份手写文件（保存后可再次编辑）
struct DayNote: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var dateKey: String
    var title: String
    var fileName: String         // Documents/Notes/<fileName>  (.drawing)
    var thumbName: String        // Documents/Notes/<thumbName>  (.png)
    var updatedAt: Date
    // 画布实际尺寸（毫米），老记录没有这两个字段时按 A4 处理
    var canvasWidthMM: Double?
    var canvasHeightMM: Double?
    // 画布格式（plain / dots / ruled / essay / manuscript），老记录没有时按白纸处理
    var paperFormat: String?
}

/// 文件来源（用于列表里的来源徽标）
enum DayFileSource: String, Codable {
    case wechat      // 通过微信「用其他应用打开」/ 分享导入
    case files       // 通过系统「文件」App 选择
    case other       // 其他外部来源

    var badgeText: String {
        switch self {
        case .wechat: return "微信导入"
        case .files:  return "文件 App"
        case .other:  return "外部导入"
        }
    }
}

/// 某一天的一份文件（从微信群 / 文件传输助手 / 文件 App 保存进来，只读查看）
struct DayFile: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var dateKey: String
    var title: String            // 原始文件名（含扩展名）
    var fileName: String         // Documents/DayFiles/<fileName>
    var ext: String              // 小写扩展名，如 "pdf"
    var byteSize: Int64
    var source: DayFileSource
    var importedAt: Date

    var sizeText: String {
        let f = ByteCountFormatter()
        f.allowedUnits = [.useKB, .useMB, .useGB]
        f.countStyle = .file
        f.includesUnit = true
        f.isAdaptive = true
        return f.string(fromByteCount: byteSize)
    }
}

extension Notification.Name {
    /// 从微信 / 外部应用导入文件成功后发出，object 为 DayFile
    static let dayFileImported = Notification.Name("dayFileImported")
}

// MARK: - 日期 / 时间格式化

enum DayFormat {
    static func dateKey(_ date: Date) -> String {
        let c = Calendar.current
        return String(format: "%04d-%02d-%02d",
                      c.component(.year, from: date),
                      c.component(.month, from: date),
                      c.component(.day, from: date))
    }

    static func date(fromKey key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func monthDayText(_ date: Date) -> String {
        let c = Calendar.current
        return "\(c.component(.month, from: date))月\(c.component(.day, from: date))日"
    }

    static func weekdayText(_ date: Date) -> String {
        let idx = Calendar.current.component(.weekday, from: date) - 1
        let names = ["日", "一", "二", "三", "四", "五", "六"]
        let safe = max(0, min(6, idx))
        return "周" + names[safe]
    }

    static func shortTimeText(_ date: Date) -> String {
        let cal = Calendar.current
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        if cal.isDateInToday(date) {
            f.dateFormat = "'今天' HH:mm"
            return f.string(from: date)
        }
        if cal.isDateInYesterday(date) {
            f.dateFormat = "'昨天' HH:mm"
            return f.string(from: date)
        }
        f.dateFormat = "M月d日 HH:mm"
        return f.string(from: date)
    }

    static func durationText(_ seconds: Double) -> String {
        let total = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

// MARK: - 当天内容存储（闹钟 / 录音 / 手写），JSON 落盘 + 通知排程

final class DayItemsStore: ObservableObject {
    static let shared = DayItemsStore()

    @Published private(set) var alarms: [DayAlarm] = []
    @Published private(set) var recordings: [DayRecording] = []
    @Published private(set) var notes: [DayNote] = []
    @Published private(set) var files: [DayFile] = []
    /// 最近一次导入的文件 id（列表可用于高亮）
    @Published private(set) var lastImportedFileID: UUID?
    /// 外部导入文件时保存到的日期：默认今天，打开某天的「当天内容」时更新为那一天
    @Published var activeDateKey: String = DayFormat.dateKey(Date())
    /// 通知权限被拒绝时为 true（界面据此提示用户去系统设置开启）
    @Published private(set) var notificationsDenied = false

    private let fm = FileManager.default

    private struct Payload: Codable {
        var alarms: [DayAlarm] = []
        var recordings: [DayRecording] = []
        var notes: [DayNote] = []
        /// 可选：兼容旧版本存档（旧文件里没有 files 字段）
        var files: [DayFile]? = nil
    }

    var documentsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    var recordingsDir: URL { documentsDir.appendingPathComponent("Recordings", isDirectory: true) }
    var notesDir: URL { documentsDir.appendingPathComponent("Notes", isDirectory: true) }
    var filesDir: URL { documentsDir.appendingPathComponent("DayFiles", isDirectory: true) }
    var dataURL: URL { documentsDir.appendingPathComponent("dayitems.json") }

    private init() {
        ensureDirs()
        load()
    }

    private func ensureDirs() {
        try? fm.createDirectory(at: recordingsDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: notesDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: filesDir, withIntermediateDirectories: true)
    }

    private func load() {
        guard let data = try? Data(contentsOf: dataURL),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return }
        alarms = payload.alarms
        recordings = payload.recordings
        notes = payload.notes
        files = payload.files ?? []
        repairFilesMetadata()
    }

    private func save() {
        let payload = Payload(alarms: alarms, recordings: recordings, notes: notes, files: files)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: dataURL, options: .atomic)
        }
    }

    /// 打开某天的「当天内容」时调用，决定之后从微信等外部导入的文件存到哪一天
    func setActiveDay(_ dateKey: String) {
        activeDateKey = dateKey
    }

    /// 没有正在查看某天内容时，把外部导入的目标日期校正为「当前真实今天」。
    /// App 后台跨过零点时 activeDateKey 可能停在昨天，分享文件前应重新取当天日期。
    func resetActiveDayToToday() {
        activeDateKey = DayFormat.dateKey(Date())
    }

    // MARK: 查询

    func alarmsFor(_ dateKey: String) -> [DayAlarm] {
        let wd = DayFormat.date(fromKey: dateKey).map { Calendar.current.component(.weekday, from: $0) }
        return alarms
            .filter { a in
                if a.dateKey == dateKey { return true }
                guard a.isRepeating, let wd = wd else { return false }
                return dateKey >= a.dateKey && a.repeatWeekdays.contains(wd)
            }
            .sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
    }

    /// 该日期是否有「还没到时间」的已启用闹钟（用于日历格子的「闹」角标）
    func hasUpcomingAlarm(on date: Date, now: Date = Date()) -> Bool {
        let key = DayFormat.dateKey(date)
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: date)
        let base = cal.dateComponents([.year, .month, .day], from: date)
        for a in alarms where a.enabled {
            if a.isRepeating {
                guard key >= a.dateKey, a.repeatWeekdays.contains(wd) else { continue }
            } else {
                guard a.dateKey == key else { continue }
            }
            if a.skipHolidays && HolidayStore.shared.isHoliday(key) { continue }
            var c = base
            c.hour = a.hour
            c.minute = a.minute
            c.second = 0
            if let fire = cal.date(from: c), fire > now { return true }
        }
        return false
    }

    func recordingsFor(_ dateKey: String) -> [DayRecording] {
        recordings
            .filter { $0.dateKey == dateKey }
            .sorted { $0.createdAt < $1.createdAt }
    }

    func notesFor(_ dateKey: String) -> [DayNote] {
        notes
            .filter { $0.dateKey == dateKey }
            .sorted { $0.updatedAt < $1.updatedAt }
    }

    func filesFor(_ dateKey: String) -> [DayFile] {
        files
            .filter { $0.dateKey == dateKey }
            .sorted { $0.importedAt > $1.importedAt }
    }

    /// 该日期是否有任意当天内容（闹钟 / 录音 / 手写 / 文件），用于日历格子右上角的蓝点
    func hasAnyContent(_ dateKey: String) -> Bool {
        if !alarmsFor(dateKey).isEmpty { return true }
        if recordings.contains(where: { $0.dateKey == dateKey }) { return true }
        if notes.contains(where: { $0.dateKey == dateKey }) { return true }
        if files.contains(where: { $0.dateKey == dateKey }) { return true }
        return false
    }

    // MARK: 闹钟

    func saveAlarm(_ alarm: DayAlarm) {
        if let i = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[i] = alarm
        } else {
            alarms.append(alarm)
        }
        save()
        // 先确认通知权限，授权通过后再排程，避免「刚请求权限就 add」导致通知添加失败
        ensureNotificationAuth { [weak self] _ in
            self?.rescheduleAllAlarms()
        }
    }

    func setAlarmEnabled(_ alarm: DayAlarm, enabled: Bool) {
        guard let i = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        alarms[i].enabled = enabled
        save()
        ensureNotificationAuth { [weak self] _ in
            self?.rescheduleAllAlarms()
        }
    }

    func deleteAlarm(_ alarm: DayAlarm) {
        alarms.removeAll { $0.id == alarm.id }
        save()
        let base = alarm.id.uuidString
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { reqs in
            let ids = reqs.map { $0.identifier }.filter { $0 == base || $0.hasPrefix(base + "-") }
            if !ids.isEmpty {
                center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }
    }

    /// 节假日数据更新后、或从后台回到前台时，按最新数据重排所有闹钟通知
    func rescheduleAllAlarms() {
        for a in alarms {
            rescheduleNotification(for: a)
        }
    }

    /// 回到前台：通知已授权则重排（每周重复的闹钟顺势把后续日期补足）
    func refreshSchedulesOnForeground() {
        refreshNotificationStatus { status in
            switch status {
            case .authorized, .provisional, .ephemeral:
                self.rescheduleAllAlarms()
            default:
                break
            }
        }
    }

    /// 计算某条闹钟接下来要排的一次性通知（每周重复的闹钟展开为未来多次，节假日智能跳过）
    private func plannedRequests(for alarm: DayAlarm, now: Date = Date()) -> [UNNotificationRequest] {
        let cal = Calendar.current
        let base = alarm.id.uuidString
        var result: [UNNotificationRequest] = []

        func makeRequest(day: Date, key: String) -> UNNotificationRequest? {
            var comps = cal.dateComponents([.year, .month, .day], from: day)
            comps.hour = alarm.hour
            comps.minute = alarm.minute
            comps.second = 0
            guard let fire = cal.date(from: comps), fire > now else { return nil }
            // 智能跳过节假日：目标日期是法定节假日则不排（调休补班日照常提醒）
            if alarm.skipHolidays && HolidayStore.shared.isHoliday(key) { return nil }

            var triggerComps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            triggerComps.second = 0
            triggerComps.timeZone = TimeZone.current

            let content = UNMutableNotificationContent()
            content.title = alarm.displayName
            content.body = "\(DayFormat.monthDayText(fire)) \(alarm.timeText) 的闹钟"
            content.sound = alarm.soundOn ? AlarmSoundFactory.notificationSound() : nil
            content.userInfo = ["vibrate": alarm.vibrateOn, "soundOn": alarm.soundOn, "dateKey": key]
            let trigger = UNCalendarNotificationTrigger(dateMatching: triggerComps, repeats: false)
            return UNNotificationRequest(identifier: "\(base)-\(key)", content: content, trigger: trigger)
        }

        if !alarm.isRepeating {
            guard let day = DayFormat.date(fromKey: alarm.dateKey) else { return [] }
            if let req = makeRequest(day: day, key: alarm.dateKey) { result.append(req) }
            return result
        }

        guard let startDay = DayFormat.date(fromKey: alarm.dateKey) else { return [] }
        let today = cal.startOfDay(for: now)
        let start = cal.startOfDay(for: startDay)
        let cursor = start > today ? start : today
        let maxCount = 24   // iOS 待发本地通知上限 64 条，给其他闹钟留余量
        for offset in 0..<370 {
            if result.count >= maxCount { break }
            guard let day = cal.date(byAdding: .day, value: offset, to: cursor) else { break }
            guard alarm.repeatWeekdays.contains(cal.component(.weekday, from: day)) else { continue }
            let key = DayFormat.dateKey(day)
            if let req = makeRequest(day: day, key: key) { result.append(req) }
        }
        return result
    }

    private func rescheduleNotification(for alarm: DayAlarm) {
        let center = UNUserNotificationCenter.current()
        let base = alarm.id.uuidString
        center.getPendingNotificationRequests { reqs in
            let old = reqs.map { $0.identifier }.filter { $0 == base || $0.hasPrefix(base + "-") }
            DispatchQueue.main.async {
                if !old.isEmpty {
                    center.removePendingNotificationRequests(withIdentifiers: old)
                }
                guard alarm.enabled else { return }
                for req in self.plannedRequests(for: alarm) {
                    center.add(req, withCompletionHandler: nil)
                }
            }
        }
    }

    /// 查询通知授权状态并同步 notificationsDenied
    func refreshNotificationStatus(completion: ((UNAuthorizationStatus) -> Void)? = nil) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                self.notificationsDenied = (settings.authorizationStatus == .denied)
                completion?(settings.authorizationStatus)
            }
        }
    }

    /// 确保已获得通知权限（未决定时弹系统授权框，授权完成后再回调）
    func ensureNotificationAuth(completion: @escaping (Bool) -> Void) {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async {
                    self.notificationsDenied = false
                    completion(true)
                }
            case .notDetermined:
                center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
                    DispatchQueue.main.async {
                        self.notificationsDenied = !granted
                        completion(granted)
                    }
                }
            default:
                DispatchQueue.main.async {
                    self.notificationsDenied = true
                    completion(false)
                }
            }
        }
    }

    /// 立即安排一条 N 秒后的测试提醒，用来验证通知权限与声音
    func sendTestNotification(after seconds: TimeInterval = 5, soundOn: Bool = true, completion: @escaping (Bool) -> Void) {
        ensureNotificationAuth { granted in
            guard granted else {
                completion(false)
                return
            }
            let content = UNMutableNotificationContent()
            content.title = "闹钟测试"
            content.body = "这是一条 \(Int(seconds)) 秒后触发的测试提醒，听到声音并看到横幅说明闹钟可以正常响铃。"
            content.sound = soundOn ? AlarmSoundFactory.notificationSound() : nil
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: max(1, seconds), repeats: false)
            let id = "test-\(UUID().uuidString)"
            UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: id, content: content, trigger: trigger)) { error in
                DispatchQueue.main.async {
                    completion(error == nil)
                }
            }
        }
    }

    // MARK: 录音

    func newRecordingFile() -> (id: UUID, url: URL) {
        ensureDirs()
        let id = UUID()
        return (id, recordingsDir.appendingPathComponent(id.uuidString + ".m4a"))
    }

    func nextRecordingTitle(on dateKey: String) -> String {
        "录音 \(recordingsFor(dateKey).count + 1)"
    }

    func addRecording(_ rec: DayRecording) {
        recordings.append(rec)
        save()
    }

    func deleteRecording(_ rec: DayRecording) {
        try? fm.removeItem(at: recordingURL(rec))
        recordings.removeAll { $0.id == rec.id }
        save()
    }

    func recordingURL(_ rec: DayRecording) -> URL {
        recordingsDir.appendingPathComponent(rec.fileName)
    }

    // MARK: 手写

    func nextNoteTitle(on dateKey: String) -> String {
        "手写 \(notesFor(dateKey).count + 1)"
    }

    func noteDrawingURL(_ note: DayNote) -> URL {
        notesDir.appendingPathComponent(note.fileName)
    }

    func noteThumbURL(_ note: DayNote) -> URL {
        notesDir.appendingPathComponent(note.thumbName)
    }

    func noteThumbImage(_ note: DayNote) -> UIImage? {
        UIImage(contentsOfFile: noteThumbURL(note).path)
    }

    @discardableResult
    func saveNote(title: String,
                  drawingData: Data,
                  thumbData: Data?,
                  existing: DayNote?,
                  dateKey: String,
                  canvasWidthMM: Double = 210,
                  canvasHeightMM: Double = 297,
                  paperFormat: String = "plain") -> DayNote {
        ensureDirs()
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var note: DayNote
        if let existing = existing {
            note = existing
            if !clean.isEmpty { note.title = clean }
            note.updatedAt = Date()
        } else {
            let id = UUID()
            let fallback = nextNoteTitle(on: dateKey)
            note = DayNote(id: id,
                           dateKey: dateKey,
                           title: clean.isEmpty ? fallback : clean,
                           fileName: id.uuidString + ".drawing",
                           thumbName: id.uuidString + ".png",
                           updatedAt: Date(),
                           canvasWidthMM: canvasWidthMM,
                           canvasHeightMM: canvasHeightMM,
                           paperFormat: paperFormat)
        }
        note.canvasWidthMM = canvasWidthMM
        note.canvasHeightMM = canvasHeightMM
        note.paperFormat = paperFormat
        try? drawingData.write(to: noteDrawingURL(note), options: .atomic)
        if let thumbData = thumbData {
            try? thumbData.write(to: noteThumbURL(note), options: .atomic)
        }
        if let i = notes.firstIndex(where: { $0.id == note.id }) {
            notes[i] = note
        } else {
            notes.append(note)
        }
        save()
        return note
    }

    /// 只重命名手写文件显示名称，不改动画布/笔迹内容
    @discardableResult
    func renameNote(_ note: DayNote, to rawTitle: String) -> DayNote {
        let clean = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        var updated = note
        if !clean.isEmpty { updated.title = clean }
        if let i = notes.firstIndex(where: { $0.id == note.id }) {
            notes[i] = updated
            save()
        }
        return updated
    }

    func deleteNote(_ note: DayNote) {
        try? fm.removeItem(at: noteDrawingURL(note))
        try? fm.removeItem(at: noteThumbURL(note))
        notes.removeAll { $0.id == note.id }
        save()
    }

    // MARK: 文件（从微信 / 文件 App 导入，保存到某一天）

    func fileURL(_ file: DayFile) -> URL {
        filesDir.appendingPathComponent(file.fileName)
    }

    /// 给 QuickLook 预览用的临时副本：文件名用对用户友好的显示标题（「微信图片 1.jpg」），
    /// 这样预览界面标题栏不会露出内部存储用的 UUID 文件名
    func previewURL(for file: DayFile) -> URL {
        let src = fileURL(file)
        guard fm.fileExists(atPath: src.path) else { return src }
        let dir = fm.temporaryDirectory
            .appendingPathComponent("DayFilePreview", isDirectory: true)
            .appendingPathComponent(file.id.uuidString, isDirectory: true)
        // 重命名后旧名字的临时副本不再需要，每次重建目录避免残留
        try? fm.removeItem(at: dir)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        var name = Self.sanitizeFileName(file.title)
        if (name as NSString).pathExtension.isEmpty && !file.ext.isEmpty {
            name += "." + file.ext
        }
        if name.isEmpty { name = "文件" + (file.ext.isEmpty ? "" : "." + file.ext) }
        let dest = dir.appendingPathComponent(name)
        try? fm.removeItem(at: dest)
        do {
            try fm.copyItem(at: src, to: dest)
            return dest
        } catch {
            return src
        }
    }

    static func sanitizeFileName(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let bad = CharacterSet(charactersIn: "/\\:*?\"<>|\n\r\t")
        s = s.components(separatedBy: bad).joined(separator: "_")
        if s.count > 80 {
            let ext = (s as NSString).pathExtension
            let base = (s as NSString).deletingPathExtension
            let keep = max(8, 80 - ext.count - 1)
            s = String(base.prefix(keep)) + (ext.isEmpty ? "" : "." + ext)
        }
        return s
    }

    /// 复制外部文件到本机目录：走 NSFileCoordinator，兼容微信 / 文件 Provider 给出的协作式 URL
    private func copyExternalFile(from url: URL, to dest: URL) -> Bool {
        var copied = false
        NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: nil) { readURL in
            do {
                if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
                try fm.copyItem(at: readURL, to: dest)
                copied = true
            } catch {
                // 某些 Provider 只允许按字节读取，退回 Data 方式
                if let data = try? Data(contentsOf: readURL), !data.isEmpty {
                    do {
                        try data.write(to: dest, options: .atomic)
                        copied = true
                    } catch {
                        copied = false
                    }
                }
            }
        }
        if !copied {
            if let data = try? Data(contentsOf: url), !data.isEmpty {
                try? data.write(to: dest, options: .atomic)
                copied = fm.fileExists(atPath: dest.path)
            }
        }
        return copied
    }

    /// 把外部文件复制到 App 自己的 DayFiles 目录并登记到指定日期
    @discardableResult
    func importFile(from url: URL, dateKey: String? = nil, source: DayFileSource = .other) -> DayFile? {
        ensureDirs()
        let key = dateKey ?? activeDateKey
        let original = url.lastPathComponent
        guard !original.isEmpty else { return nil }
        // 微信等转发的图片/文件常常带着 .pic_hd / .pic / .dat 这类内部后缀，或名字都是同一串临时名：
        // 先按文件头判断真实格式（jpg/png/heic…）再补出正确后缀，最后生成不重名的友好标题
        let rawExt = url.pathExtension.lowercased()
        let sniffed = Self.sniffExtension(of: url)
        var ext = Self.resolveExtension(for: url)
        let weirdRawExt = rawExt.isEmpty || Self.wechatTempExtensions.contains(rawExt)
        // 文件头没认出来、原后缀又是微信临时后缀时，再试一次系统解码：能解码就统一转成标准 JPEG 保存
        var normalizedJPEG: Data? = nil
        if weirdRawExt,
           !(sniffed.map { Self.strongSniffExtensions.contains($0) } ?? false),
           let img = UIImage(contentsOfFile: url.path),
           let jpg = img.jpegData(compressionQuality: 0.92) {
            ext = "jpg"
            normalizedJPEG = jpg
        }
        let title = uniqueFileTitle(rawName: original, ext: ext, dateKey: key, source: source)
        let id = UUID()
        let storedName = id.uuidString + (ext.isEmpty ? "" : "." + ext)
        let dest = filesDir.appendingPathComponent(storedName)
        if let jpg = normalizedJPEG {
            try? fm.removeItem(at: dest)
            do { try jpg.write(to: dest, options: .atomic) } catch { return nil }
        } else if !copyExternalFile(from: url, to: dest) {
            return nil
        }
        let attrs = try? fm.attributesOfItem(atPath: dest.path)
        let size = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        let file = DayFile(id: id,
                           dateKey: key,
                           title: title,
                           fileName: storedName,
                           ext: ext,
                           byteSize: size,
                           source: source,
                           importedAt: Date())
        files.append(file)
        lastImportedFileID = id
        save()
        return file
    }

    /// 微信 / 其他应用转发文件时常见的临时后缀（文件内容其实是标准图片或文档）
    static let wechatTempExtensions: Set<String> = ["pic_hd", "pic", "dat", "wxgf", "tmp", "file", "jpg_hd", "jpeg_hd"]

    /// 文件头可以明确判定的「强类型」内容：识别到这些类型就以内容为准，忽略原后缀
    private static let strongSniffExtensions: Set<String> = ["jpg", "png", "gif", "webp", "heic", "avif", "bmp", "tif", "pdf", "mp4", "mov"]

    /// 推断文件后缀：内容特征码（强类型）优先 → 正常的原后缀 → 其他特征码 → 系统 UTType
    static func resolveExtension(for url: URL) -> String {
        let rawExt = url.pathExtension.lowercased()
        let sniffed = sniffExtension(of: url)
        // 1) 文件头能明确识别出图片 / PDF / 视频：以内容为准。
        //    微信「用其他应用打开」图片时经常给出 55.pic_hd / xxx.pic / 无后缀 的缓存文件，
        //    文件头却是标准 JPEG/PNG/HEIC，必须纠正后缀才能被 QuickLook 正常预览
        if let s = sniffed, strongSniffExtensions.contains(s) {
            return s
        }
        // 2) 原后缀不是微信临时后缀：保留（docx/xlsx 这类 zip 容器不能被误判成 zip）
        if !rawExt.isEmpty, !wechatTempExtensions.contains(rawExt) {
            return rawExt
        }
        // 3) 其余情况：用文件头推断
        if let s = sniffed { return s }
        if let values = try? url.resourceValues(forKeys: [.contentTypeKey]),
           let type = values.contentType,
           type != .item, type != .data,
           let ext = type.preferredFilenameExtension, !ext.isEmpty {
            return ext.lowercased()
        }
        // 老版本微信的 .pic_hd / .pic 实际就是 JPEG
        if rawExt == "pic_hd" || rawExt == "pic" { return "jpg" }
        return ""
    }

    /// 读取文件头几十个字节判断常见格式（主要解决微信传图没有扩展名 / 后缀不对的问题）
    static func sniffExtension(of url: URL) -> String? {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: 64), data.count >= 12 else { return nil }
        let b = [UInt8](data)
        if b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF { return "jpg" }
        if b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47 { return "png" }
        if b[0] == 0x47 && b[1] == 0x49 && b[2] == 0x46 { return "gif" }
        if b[0] == 0x25 && b[1] == 0x50 && b[2] == 0x44 && b[3] == 0x46 { return "pdf" }
        if b[0] == 0x42 && b[1] == 0x4D { return "bmp" }
        if (b[0] == 0x49 && b[1] == 0x49 && b[2] == 0x2A) || (b[0] == 0x4D && b[1] == 0x4D && b[2] == 0x2A) { return "tif" }
        if b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 && b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50 { return "webp" }
        if b[4] == 0x66 && b[5] == 0x74 && b[6] == 0x79 && b[7] == 0x70 {
            let brand = String(bytes: b[8..<12], encoding: .ascii) ?? ""
            if brand.hasPrefix("heic") || brand.hasPrefix("heix") || brand.hasPrefix("hevc") || brand.hasPrefix("hevx") || brand.hasPrefix("mif1") || brand.hasPrefix("msf1") { return "heic" }
            if brand == "avif" || brand == "avis" { return "avif" }
            if brand.hasPrefix("qt") { return "mov" }
            return "mp4"
        }
        if b[0] == 0x50 && b[1] == 0x4B { return "zip" }
        return nil
    }

    static func isImageExtension(_ ext: String) -> Bool {
        switch ext.lowercased() {
        case "jpg", "jpeg", "jfif", "png", "heic", "heif", "gif", "webp", "bmp", "tif", "tiff", "avif":
            return true
        default:
            return false
        }
    }

    /// 生成该日期下不重名的文件标题：微信转发的文件常常都叫同一串临时名（如 55.pic_hd），
    /// 这里改成「微信图片 1.jpg」「微信文件 1.pdf」这类可读名字
    private func uniqueFileTitle(rawName: String, ext: String, dateKey: String, source: DayFileSource, excluding id: UUID? = nil) -> String {
        let base = (rawName as NSString).deletingPathExtension.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = base.lowercased()
        let genericNames: Set<String> = ["", "file", "tmp", "temp", "image", "img", "photo", "pic", "picture",
                                         "wxfile", "wechat", "weixin", "unknown", "blob", "content",
                                         "download", "attachment", "data"]
        let asciiOnly = base.allSatisfy { ch in
            ch.unicodeScalars.allSatisfy { $0.isASCII } && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_")
        }
        let looksRandom = asciiOnly && base.count >= 16 && base.contains(where: { $0.isNumber })
        let looksTemp = lower.hasPrefix("tmp_") || lower.hasPrefix("tmp-") || lower.hasPrefix("wx_camera")
        // 微信缓存图片常常就是 55.pic_hd / 344.pic_hd 这种纯数字名
        let digitsOnly = !base.isEmpty && base.allSatisfy { $0.isNumber }
        let generic = genericNames.contains(lower) || looksRandom || looksTemp || digitsOnly
        let suffix = ext.isEmpty ? "" : "." + ext
        let existing = Set(files.filter { $0.dateKey == dateKey && $0.id != id }.map { $0.title })
        if generic {
            let prefix: String
            if Self.isImageExtension(ext) {
                prefix = source == .wechat ? "微信图片" : "图片"
            } else {
                prefix = source == .wechat ? "微信文件" : "文件"
            }
            var n = 1
            while existing.contains("\(prefix) \(n)\(suffix)") { n += 1 }
            return "\(prefix) \(n)\(suffix)"
        }
        if !existing.contains(base + suffix) { return base + suffix }
        var n = 2
        while existing.contains("\(base) (\(n))\(suffix)") { n += 1 }
        return "\(base) (\(n))\(suffix)"
    }

    /// 修正历史导入的文件记录：早期版本把微信的 55.pic_hd 当作真实后缀直接存下来，
    /// 读取时按文件头重新判定后缀并改成友好标题，旧数据也能自动恢复成可预览的图片
    private func repairFilesMetadata() {
        guard !files.isEmpty else { return }
        var changed = false
        for i in files.indices {
            let f = files[i]
            let stored = filesDir.appendingPathComponent(f.fileName)
            guard fm.fileExists(atPath: stored.path) else { continue }
            var newExt = f.ext.lowercased()
            if let s = Self.sniffExtension(of: stored), Self.strongSniffExtensions.contains(s) {
                newExt = s
            } else if Self.wechatTempExtensions.contains(newExt) {
                newExt = "jpg"
            }
            let titleExt = (f.title as NSString).pathExtension.lowercased()
            let titleBase = (f.title as NSString).deletingPathExtension
            let baseLower = titleBase.lowercased()
            let digitsOnly = !titleBase.isEmpty && titleBase.allSatisfy { $0.isNumber }
            let genericBases: Set<String> = ["", "file", "tmp", "temp", "image", "img", "photo", "pic", "picture", "wxfile"]
            let titleIsWeird = digitsOnly
                || genericBases.contains(baseLower)
                || titleExt.isEmpty
                || Self.wechatTempExtensions.contains(titleExt)
                || titleExt != newExt
            let newTitle = titleIsWeird
                ? uniqueFileTitle(rawName: f.title, ext: newExt, dateKey: f.dateKey, source: f.source, excluding: f.id)
                : f.title
            if newExt != f.ext || newTitle != f.title {
                files[i].ext = newExt
                files[i].title = newTitle
                changed = true
            }
        }
        if changed { save() }
    }

    /// 处理「用其他应用打开 / 分享到日历助手」传入的文件（或目录）URL
    func handleIncomingFile(_ url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        var isDir: ObjCBool = false
        if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
            // 少数分享方式会把文件放在一个目录里传进来：逐个导入目录里的普通文件
            let e = fm.enumerator(at: url, includingPropertiesForKeys: [.isRegularFileKey], options: [.skipsHiddenFiles])
            while let u = e?.nextObject() as? URL {
                let vals = try? u.resourceValues(forKeys: [.isRegularFileKey])
                guard vals?.isRegularFile == true else { continue }
                if let f = importFile(from: u, source: .wechat) {
                    NotificationCenter.default.post(name: .dayFileImported, object: f)
                }
            }
            return
        }
        if let f = importFile(from: url, source: .wechat) {
            NotificationCenter.default.post(name: .dayFileImported, object: f)
        }
    }

    /// 重命名文件显示名称：真实格式（扩展名）保持不变，输入里重复写的同名后缀自动去掉，
    /// 同一日期下重名时自动追加 (2)、(3)…
    @discardableResult
    func renameFile(_ file: DayFile, to rawTitle: String) -> DayFile {
        guard let idx = files.firstIndex(where: { $0.id == file.id }) else { return file }
        var base = rawTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let inputExt = (base as NSString).pathExtension
        if !inputExt.isEmpty, inputExt.lowercased() == file.ext.lowercased() {
            base = (base as NSString).deletingPathExtension
        }
        base = Self.sanitizeFileName(base)
        if base.isEmpty { base = (file.title as NSString).deletingPathExtension }
        let suffix = file.ext.isEmpty ? "" : "." + file.ext
        let existing = Set(files.filter { $0.dateKey == file.dateKey && $0.id != file.id }.map { $0.title })
        var candidate = base + suffix
        if existing.contains(candidate) {
            var n = 2
            while existing.contains("\(base) (\(n))\(suffix)") { n += 1 }
            candidate = "\(base) (\(n))\(suffix)"
        }
        files[idx].title = candidate
        save()
        return files[idx]
    }

    func deleteFile(_ file: DayFile) {
        try? fm.removeItem(at: fileURL(file))
        files.removeAll { $0.id == file.id }
        save()
    }
}

// MARK: - 前台展示通知（闹钟到点时 App 在前台也能弹横幅；声音与震动由 AlarmRinger 负责，可在静音开关打开时照常响铃）

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let identifier = notification.request.identifier
        DispatchQueue.main.async {
            if AlarmRinger.shared.isAlarmIdentifier(identifier) {
                // 闹钟通知：横幅照常展示，声音交给 AlarmRinger（避免系统声音受静音开关影响）
                AlarmRinger.shared.handleForegroundNotification(identifier: identifier)
                completionHandler([.banner, .list])
            } else {
                // 其他通知（例如测试提醒）：走系统默认声音
                completionHandler([.banner, .list, .sound])
            }
        }
    }
}

// MARK: - 多日期标记（一次选多个日期，添加一段描述，在日历格子里用彩色标签显示）

struct DayMark: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var title: String
    /// 选中的日期（yyyy-MM-dd），升序，可以不连续、跨月
    var dateKeys: [String]
    var colorIndex: Int = 0
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
}

/// 每个标识在日历格子里的固定堆叠层级与显示色（全局稳定，保证同一标识跨日期落在同一水平线）
struct DayMarkLayout {
    let slot: Int
    let colorIndex: Int
}

final class DayMarksStore: ObservableObject {
    static let shared = DayMarksStore()

    @Published private(set) var marks: [DayMark] = []
    @Published private(set) var layouts: [UUID: DayMarkLayout] = [:]
    private let fm = FileManager.default

    private var storeURL: URL {
        let dir = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("day_marks.json")
    }

    private init() {
        load()
    }

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let decoded = try? JSONDecoder().decode([DayMark].self, from: data) else { return }
        marks = decoded
        recomputeLayouts()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(marks) {
            try? data.write(to: storeURL, options: .atomic)
        }
        recomputeLayouts()
    }

    /// 按创建顺序为每个标识分配全局固定的层级 slot 和显示色：
    /// 同一标识在所有日期的 slot / 颜色相同 → 横条在同一水平线；
    /// 同一天不同标识的 slot / 颜色互不相同 → 堆叠且不撞色。
    private func recomputeLayouts() {
        let paletteCount = DayMarkPalette.colors.count
        var usedSlots: [String: Set<Int>] = [:]
        var usedColors: [String: Set<Int>] = [:]
        var result: [UUID: DayMarkLayout] = [:]
        for mark in marks.sorted(by: { $0.createdAt < $1.createdAt }) {
            var slot = 0
            while mark.dateKeys.contains(where: { usedSlots[$0]?.contains(slot) ?? false }) {
                slot += 1
            }
            var color = ((mark.colorIndex % paletteCount) + paletteCount) % paletteCount
            while mark.dateKeys.contains(where: { usedColors[$0]?.contains(color) ?? false }) {
                color = (color + 1) % paletteCount
            }
            result[mark.id] = DayMarkLayout(slot: slot, colorIndex: color)
            for key in mark.dateKeys {
                usedSlots[key, default: []].insert(slot)
                usedColors[key, default: []].insert(color)
            }
        }
        layouts = result
    }

    /// 某一天上的所有标记（按创建时间排序）
    func marks(on dateKey: String) -> [DayMark] {
        marks.filter { $0.dateKeys.contains(dateKey) }
            .sorted { $0.createdAt < $1.createdAt }
    }

    @discardableResult
    func addMark(title: String, dateKeys: [String], colorIndex: Int) -> DayMark? {
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let keys = Array(Set(dateKeys)).sorted()
        guard !clean.isEmpty, !keys.isEmpty else { return nil }
        let mark = DayMark(title: clean, dateKeys: keys, colorIndex: colorIndex)
        marks.append(mark)
        save()
        return mark
    }

    func updateMark(_ mark: DayMark, title: String, dateKeys: [String], colorIndex: Int) {
        guard let i = marks.firstIndex(where: { $0.id == mark.id }) else { return }
        let clean = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let keys = Array(Set(dateKeys)).sorted()
        guard !clean.isEmpty, !keys.isEmpty else { return }
        marks[i].title = clean
        marks[i].dateKeys = keys
        marks[i].colorIndex = colorIndex
        marks[i].updatedAt = Date()
        save()
    }

    func deleteMark(_ mark: DayMark) {
        marks.removeAll { $0.id == mark.id }
        save()
    }
}
