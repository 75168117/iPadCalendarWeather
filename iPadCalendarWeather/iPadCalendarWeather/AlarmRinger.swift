import Foundation
import SwiftUI
import AVFoundation
import AudioToolbox
import UIKit
import UserNotifications

// MARK: - 闹钟提示音（运行时生成 WAV）

/// 生成两处共用的闹钟音：
/// 1. Library/Sounds/alarm.wav —— 本地通知的自定义铃声（App 在后台时系统会响 30 秒）
/// 2. 同一个文件交给 AVAudioPlayer 在前台循环播放（.playback 分类，可绕过静音开关）
enum AlarmSoundFactory {
    static let fileName = "alarm.wav"
    private static let sampleRate: Double = 22050
    private static let period: Double = 0.75        // 一个「双哔」周期
    private static let totalSeconds: Double = 30    // 通知自定义铃声上限 30 秒

    static var soundsDirectory: URL {
        FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Sounds", isDirectory: true)
    }

    static var fileURL: URL {
        soundsDirectory.appendingPathComponent(fileName)
    }

    private static var expectedSize: Int {
        Int(totalSeconds * sampleRate) * MemoryLayout<Int16>.size + 44
    }

    /// 启动时调用：文件不存在或版本不对时重新生成
    static func prepare() {
        let fm = FileManager.default
        if let attrs = try? fm.attributesOfItem(atPath: fileURL.path),
           let size = attrs[.size] as? Int,
           size == expectedSize {
            return
        }
        do {
            try fm.createDirectory(at: soundsDirectory, withIntermediateDirectories: true)
            let data = makeWav()
            try data.write(to: fileURL, options: .atomic)
        } catch {
            // 生成失败：通知回退到默认声音，前台播放回退到系统警报音
        }
    }

    static func notificationSound() -> UNNotificationSound {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            return UNNotificationSound(named: UNNotificationSoundName(rawValue: fileName))
        }
        return .default
    }

    private static func makeWav() -> Data {
        let frames = Int(totalSeconds * sampleRate)
        var data = Data(capacity: frames * 2 + 44)

        func put32(_ v: UInt32) {
            var x = v.littleEndian
            withUnsafeBytes(of: &x) { data.append(contentsOf: $0) }
        }
        func put16(_ v: UInt16) {
            var x = v.littleEndian
            withUnsafeBytes(of: &x) { data.append(contentsOf: $0) }
        }

        data.append(contentsOf: Array("RIFF".utf8))
        put32(UInt32(frames * 2 + 36))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        put32(16)
        put16(1)                            // PCM
        put16(1)                            // 单声道
        put32(UInt32(sampleRate))
        put32(UInt32(sampleRate) * 2)       // byte rate
        put16(2)                            // block align
        put16(16)                           // bits per sample
        data.append(contentsOf: Array("data".utf8))
        put32(UInt32(frames * 2))

        // 每 0.75 秒：0.20s 响 + 0.08s 停 + 0.20s 响 + 0.27s 停
        let freq1 = 1046.5   // C6
        let freq2 = 1318.5   // E6
        var samples = [Int16](repeating: 0, count: frames)
        let twoPi = 2.0 * Double.pi
        for i in 0..<frames {
            let t = Double(i) / sampleRate
            let phase = t.truncatingRemainder(dividingBy: period)
            let inFirst = phase < 0.20
            let inSecond = phase >= 0.28 && phase < 0.48
            guard inFirst || inSecond else { continue }
            let local = inFirst ? phase : (phase - 0.28)
            // 淡入淡出，避免咔哒声
            let env = min(1.0, local / 0.012) * min(1.0, max(0.0, (0.20 - local) / 0.03))
            let freq = inFirst ? freq1 : freq2
            let s = sin(twoPi * freq * t) * 0.62 + sin(twoPi * freq * 2 * t) * 0.22
            let v = max(-1.0, min(1.0, s * env))
            samples[i] = Int16(v * 25000)
        }

        samples.withUnsafeBufferPointer { buf in
            guard let base = buf.baseAddress else { return }
            data.append(Data(bytes: base, count: frames * MemoryLayout<Int16>.size))
        }
        return data
    }
}

// MARK: - 响铃事件

struct RingingEvent: Identifiable, Equatable {
    var id = UUID()
    let alarm: DayAlarm
    let dateKey: String
}

// MARK: - 闹钟响铃引擎（App 在前台时由 App 自己播音 + 震动）

final class AlarmRinger: NSObject, ObservableObject {
    static let shared = AlarmRinger()
    static let maxRingSeconds: TimeInterval = 90

    @Published private(set) var ringing: RingingEvent?

    private var monitor: Timer?
    private var vibrationTimer: Timer?
    private var autoStopTimer: Timer?
    private var testTimer: Timer?
    private var player: AVAudioPlayer?
    private var testPlayer: AVAudioPlayer?
    private var lastTick = Date()
    private var firedKeys: Set<String> = []
    private var firedDayKey = ""
    private var isSetup = false

    private override init() {
        super.init()
    }

    /// 在 App 启动时调用一次（设置通知与生命周期监听）
    func setup() {
        guard !isSetup else { return }
        isSetup = true
        AlarmSoundFactory.prepare()
        let nc = NotificationCenter.default
        nc.addObserver(self,
                       selector: #selector(appDidBecomeActive),
                       name: UIApplication.didBecomeActiveNotification,
                       object: nil)
        nc.addObserver(self,
                       selector: #selector(appWillResignActive),
                       name: UIApplication.willResignActiveNotification,
                       object: nil)
    }

    // MARK: 生命周期

    @objc private func appDidBecomeActive() {
        lastTick = Date()
        firedKeys.removeAll()
        firedDayKey = ""
        startMonitor()
    }

    @objc private func appWillResignActive() {
        monitor?.invalidate()
        monitor = nil
    }

    func startMonitor() {
        guard monitor == nil else { return }
        lastTick = Date()
        let t = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        monitor = t
    }

    /// 每 0.5 秒检查一次：是否有闹钟的触发时刻落在「上次检查 ~ 现在」之间
    private func tick() {
        let now = Date()
        let from = lastTick
        lastTick = now
        guard ringing == nil else { return }

        let dayKey = DayFormat.dateKey(now)
        if dayKey != firedDayKey {
            firedDayKey = dayKey
            firedKeys.removeAll()
        }

        let cal = Calendar.current
        let wd = cal.component(.weekday, from: now)
        for alarm in DayItemsStore.shared.alarms where alarm.enabled {
            var comps = cal.dateComponents([.year, .month, .day], from: now)
            comps.hour = alarm.hour
            comps.minute = alarm.minute
            comps.second = 0
            guard let fire = cal.date(from: comps) else { continue }
            guard fire > from && fire <= now else { continue }

            if alarm.isRepeating {
                guard dayKey >= alarm.dateKey, alarm.repeatWeekdays.contains(wd) else { continue }
            } else {
                guard alarm.dateKey == dayKey else { continue }
            }
            if alarm.skipHolidays && HolidayStore.shared.isHoliday(dayKey) { continue }

            let key = alarm.id.uuidString + "|" + dayKey + "|" + alarm.timeText
            if firedKeys.contains(key) { continue }
            firedKeys.insert(key)
            ring(alarm: alarm, dateKey: dayKey)
            break
        }
    }

    // MARK: 前台通知到达时直接触发（比轮询更准时）

    /// 判断通知标识符是否来自某个闹钟（格式 "<uuid>" 或 "<uuid>-<dateKey>"）
    func isAlarmIdentifier(_ identifier: String) -> Bool {
        guard identifier.count >= 36 else { return false }
        let uuidStr = String(identifier.prefix(36))
        guard let id = UUID(uuidString: uuidStr) else { return false }
        return DayItemsStore.shared.alarms.contains { $0.id == id }
    }

    func handleForegroundNotification(identifier: String) {
        guard ringing == nil else { return }
        guard identifier.count >= 36 else { return }
        let uuidStr = String(identifier.prefix(36))
        guard let id = UUID(uuidString: uuidStr),
              let alarm = DayItemsStore.shared.alarms.first(where: { $0.id == id }),
              alarm.enabled else { return }
        let now = Date()
        let dayKey = DayFormat.dateKey(now)
        if alarm.skipHolidays && HolidayStore.shared.isHoliday(dayKey) { return }
        let key = alarm.id.uuidString + "|" + dayKey + "|" + alarm.timeText
        if firedKeys.contains(key) { return }
        firedKeys.insert(key)
        ring(alarm: alarm, dateKey: dayKey)
    }

    // MARK: 响铃 / 停止

    private func ring(alarm: DayAlarm, dateKey: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.ringing == nil else { return }
            AlarmSoundFactory.prepare()
            self.ringing = RingingEvent(alarm: alarm, dateKey: dateKey)
            if alarm.soundOn {
                self.startSound()
            }
            if alarm.vibrateOn {
                self.startVibration()
            }
            self.autoStopTimer?.invalidate()
            let stopTimer = Timer(timeInterval: AlarmRinger.maxRingSeconds, repeats: false) { [weak self] _ in
                self?.stop()
            }
            RunLoop.main.add(stopTimer, forMode: .common)
            self.autoStopTimer = stopTimer
        }
    }

    private func startSound() {
        let url = AlarmSoundFactory.fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            // 没有声音文件：退化为系统警报音
            AudioServicesPlayAlertSound(1005)
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            let p = try AVAudioPlayer(contentsOf: url)
            p.numberOfLoops = -1
            p.volume = 1.0
            p.prepareToPlay()
            p.play()
            player = p
        } catch {
            AudioServicesPlayAlertSound(1005)
        }
    }

    private func startVibration() {
        // 说明：iPad 没有振动马达，此调用在 iPad 上无实体响应；iPhone 上可正常震动
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        let t = Timer(timeInterval: 0.9, repeats: true) { _ in
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        }
        RunLoop.main.add(t, forMode: .common)
        vibrationTimer = t
    }

    /// 设置闹钟里的「试响」：用与真实响铃相同的 WAV + .playback 分类直接播放几秒，
    /// 绕过静音开关，不依赖系统通知音量，也不弹全屏响铃界面
    func playTestSound(seconds: TimeInterval = 4) {
        stopTestSound()
        AlarmSoundFactory.prepare()
        guard ringing == nil else { return }
        let url = AlarmSoundFactory.fileURL
        guard FileManager.default.fileExists(atPath: url.path) else {
            AudioServicesPlayAlertSound(1005)
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.duckOthers])
            try session.setActive(true)
            let p = try AVAudioPlayer(contentsOf: url)
            p.numberOfLoops = -1
            p.volume = 1.0
            p.prepareToPlay()
            p.play()
            testPlayer = p
            let t = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
                self?.stopTestSound()
            }
            RunLoop.main.add(t, forMode: .common)
            testTimer = t
        } catch {
            AudioServicesPlayAlertSound(1005)
        }
    }

    func stopTestSound() {
        testTimer?.invalidate()
        testTimer = nil
        testPlayer?.stop()
        testPlayer = nil
        if ringing == nil {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func stop() {
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.player?.stop()
            self.player = nil
            self.vibrationTimer?.invalidate()
            self.vibrationTimer = nil
            self.autoStopTimer?.invalidate()
            self.autoStopTimer = nil
            if self.ringing != nil {
                try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
            self.ringing = nil
        }
    }
}

// MARK: - 全屏响铃界面

struct AlarmRingingView: View {
    let event: RingingEvent
    @ObservedObject private var ringer = AlarmRinger.shared
    @State private var pulse = false

    var body: some View {
        ZStack {
            DayTheme.background
            VStack(spacing: 0) {
                Spacer(minLength: 24)

                Text("闹钟")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(DayTheme.text3)
                    .tracking(2)

                ZStack {
                    Circle()
                        .fill(DayTheme.red.opacity(pulse ? 0.08 : 0.16))
                        .frame(width: 168, height: 168)
                        .scaleEffect(pulse ? 1.22 : 0.88)
                    Circle()
                        .fill(DayTheme.red.opacity(0.16))
                        .frame(width: 108, height: 108)
                    Image(systemName: "bell.fill")
                        .font(.system(size: 44, weight: .semibold))
                        .foregroundColor(DayTheme.red)
                        .rotationEffect(.degrees(pulse ? 9 : -9))
                }
                .padding(.top, 26)
                .onAppear {
                    withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }

                Text(event.alarm.displayName)
                    .font(.system(size: 27, weight: .semibold))
                    .foregroundColor(DayTheme.text)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .padding(.top, 28)
                    .padding(.horizontal, 32)

                Text(event.alarm.timeText)
                    .font(.system(size: 76, weight: .thin))
                    .monospacedDigit()
                    .foregroundColor(DayTheme.text)
                    .padding(.top, 2)

                Text(subline)
                    .font(.system(size: 14))
                    .foregroundColor(DayTheme.text2)
                    .padding(.top, 4)

                if !event.alarm.soundOn && !event.alarm.vibrateOn {
                    Text("声音和震动都已关闭")
                        .font(.system(size: 12))
                        .foregroundColor(DayTheme.red)
                        .padding(.top, 8)
                }

                Spacer(minLength: 24)

                Button {
                    ringer.stop()
                } label: {
                    Text("停止")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 58)
                        .background(DayTheme.red, in: RoundedRectangle(cornerRadius: 18))
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 52)

                Text("响铃 \(Int(AlarmRinger.maxRingSeconds)) 秒后自动停止")
                    .font(.system(size: 12))
                    .foregroundColor(DayTheme.text3)
                    .padding(.top, 14)
                    .padding(.bottom, 26)
            }
        }
        .ignoresSafeArea()
    }

    private var subline: String {
        var parts: [String] = []
        if let d = DayFormat.date(fromKey: event.dateKey) {
            parts.append("\(DayFormat.monthDayText(d)) \(DayFormat.weekdayText(d))")
        }
        if event.alarm.isRepeating {
            parts.append(event.alarm.repeatShortText)
        }
        return parts.joined(separator: " · ")
    }
}
