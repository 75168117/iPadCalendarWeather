import Foundation
import SwiftUI
import UIKit
import UserNotifications

// MARK: - 模型

/// 某一天的闹钟（一次性：到目标日期的指定时间响铃）
struct DayAlarm: Codable, Identifiable, Equatable, Hashable {
    var id = UUID()
    var dateKey: String          // "2026-12-25"
    var hour: Int
    var minute: Int
    var name: String = ""
    var soundOn: Bool = true     // 默认开启声音
    var vibrateOn: Bool = true   // 默认开启震动
    var skipHolidays: Bool = true
    var enabled: Bool = true

    var timeText: String { String(format: "%02d:%02d", hour, minute) }
    var ampmText: String { hour < 12 ? "上午" : "下午" }
    var displayName: String {
        let t = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? "闹钟" : t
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

    private let fm = FileManager.default

    private struct Payload: Codable {
        var alarms: [DayAlarm] = []
        var recordings: [DayRecording] = []
        var notes: [DayNote] = []
    }

    var documentsDir: URL {
        fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    var recordingsDir: URL { documentsDir.appendingPathComponent("Recordings", isDirectory: true) }
    var notesDir: URL { documentsDir.appendingPathComponent("Notes", isDirectory: true) }
    var dataURL: URL { documentsDir.appendingPathComponent("dayitems.json") }

    private init() {
        ensureDirs()
        load()
    }

    private func ensureDirs() {
        try? fm.createDirectory(at: recordingsDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: notesDir, withIntermediateDirectories: true)
    }

    private func load() {
        guard let data = try? Data(contentsOf: dataURL),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else { return }
        alarms = payload.alarms
        recordings = payload.recordings
        notes = payload.notes
    }

    private func save() {
        let payload = Payload(alarms: alarms, recordings: recordings, notes: notes)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: dataURL, options: .atomic)
        }
    }

    // MARK: 查询

    func alarmsFor(_ dateKey: String) -> [DayAlarm] {
        alarms
            .filter { $0.dateKey == dateKey }
            .sorted { ($0.hour, $0.minute) < ($1.hour, $1.minute) }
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

    // MARK: 闹钟

    func saveAlarm(_ alarm: DayAlarm) {
        requestNotificationPermissionIfNeeded()
        if let i = alarms.firstIndex(where: { $0.id == alarm.id }) {
            alarms[i] = alarm
        } else {
            alarms.append(alarm)
        }
        save()
        rescheduleNotification(for: alarm)
    }

    func setAlarmEnabled(_ alarm: DayAlarm, enabled: Bool) {
        guard let i = alarms.firstIndex(where: { $0.id == alarm.id }) else { return }
        alarms[i].enabled = enabled
        save()
        rescheduleNotification(for: alarms[i])
    }

    func deleteAlarm(_ alarm: DayAlarm) {
        alarms.removeAll { $0.id == alarm.id }
        save()
        UNUserNotificationCenter.current()
            .removePendingNotificationRequests(withIdentifiers: [alarm.id.uuidString])
    }

    /// 节假日数据更新后，按最新的节假日表重排所有闹钟通知
    func rescheduleAllAlarms() {
        for a in alarms {
            rescheduleNotification(for: a)
        }
    }

    private func rescheduleNotification(for alarm: DayAlarm) {
        let center = UNUserNotificationCenter.current()
        let id = alarm.id.uuidString
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard alarm.enabled else { return }
        // 智能跳过节假日：目标日期是法定节假日则不排通知（调休补班日照常）
        if alarm.skipHolidays && HolidayStore.shared.isHoliday(alarm.dateKey) { return }
        guard let day = DayFormat.date(fromKey: alarm.dateKey) else { return }
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: day)
        comps.hour = alarm.hour
        comps.minute = alarm.minute
        comps.second = 0
        guard let fire = cal.date(from: comps), fire > Date() else { return }

        let content = UNMutableNotificationContent()
        content.title = alarm.displayName
        content.body = "\(DayFormat.monthDayText(day)) \(alarm.timeText) 的闹钟"
        content.sound = alarm.soundOn ? .default : nil
        content.userInfo = ["vibrate": alarm.vibrateOn, "soundOn": alarm.soundOn]
        content.interruptionLevel = .timeSensitive

        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    func requestNotificationPermissionIfNeeded() {
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { settings in
            guard settings.authorizationStatus == .notDetermined else { return }
            center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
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
    func saveNote(drawingData: Data, thumbData: Data?, existing: DayNote?, dateKey: String) -> DayNote {
        ensureDirs()
        var note: DayNote
        if let existing = existing {
            note = existing
            note.updatedAt = Date()
        } else {
            let id = UUID()
            let title = nextNoteTitle(on: dateKey)
            note = DayNote(id: id,
                           dateKey: dateKey,
                           title: title,
                           fileName: id.uuidString + ".drawing",
                           thumbName: id.uuidString + ".png",
                           updatedAt: Date())
        }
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

    func deleteNote(_ note: DayNote) {
        try? fm.removeItem(at: noteDrawingURL(note))
        try? fm.removeItem(at: noteThumbURL(note))
        notes.removeAll { $0.id == note.id }
        save()
    }
}

// MARK: - 前台展示通知（闹钟到点时 App 在前台也能响铃 + 弹横幅）

final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationDelegate()

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }
}
