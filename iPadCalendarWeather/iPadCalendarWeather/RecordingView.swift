import SwiftUI
import AVFoundation
import UIKit

// MARK: - 录音回放（列表里的播放/停止按钮）

final class RecordingPlayer: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = RecordingPlayer()

    @Published var playingID: UUID?
    private var player: AVAudioPlayer?

    func toggle(recording: DayRecording) {
        if playingID == recording.id {
            stop()
            return
        }
        stop()
        let url = DayItemsStore.shared.recordingURL(recording)
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
            let p = try AVAudioPlayer(contentsOf: url)
            p.delegate = self
            p.play()
            player = p
            playingID = recording.id
        } catch {
            playingID = nil
        }
    }

    func stop() {
        player?.stop()
        player = nil
        if playingID != nil { playingID = nil }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        DispatchQueue.main.async {
            self.player = nil
            self.playingID = nil
        }
    }
}

// MARK: - 录音控制器

final class NewRecordingController: NSObject, ObservableObject {
    @Published var isRecording = false
    @Published var elapsed: TimeInterval = 0
    @Published var levels: [CGFloat] = Array(repeating: 0.14, count: 26)
    @Published var permissionDenied = false
    @Published var failed = false

    private var recorder: AVAudioRecorder?
    private var timer: Timer?
    private var recordingID: UUID?
    private var fileURL: URL?

    func start() {
        guard !isRecording else { return }
        let session = AVAudioSession.sharedInstance()
        switch session.recordPermission {
        case .granted:
            run()
        case .denied:
            permissionDenied = true
        case .undetermined:
            session.requestRecordPermission { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.run()
                    } else {
                        self?.permissionDenied = true
                    }
                }
            }
        @unknown default:
            break
        }
    }

    private func run() {
        let created = DayItemsStore.shared.newRecordingFile()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker, .allowBluetooth])
            try session.setActive(true)
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100.0,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            let rec = try AVAudioRecorder(url: created.url, settings: settings)
            rec.isMeteringEnabled = true
            guard rec.prepareToRecord(), rec.record() else {
                failed = true
                return
            }
            recorder = rec
            recordingID = created.id
            fileURL = created.url
            elapsed = 0
            levels = Array(repeating: 0.14, count: 26)
            isRecording = true
            startTimer()
        } catch {
            failed = true
        }
    }

    private func startTimer() {
        timer?.invalidate()
        let t = Timer(timeInterval: 0.06, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func tick() {
        guard let rec = recorder else { return }
        elapsed = rec.currentTime
        rec.updateMeters()
        let db = Double(rec.averagePower(forChannel: 0))     // -160 ... 0
        let norm = max(0.1, min(1.0, pow(10.0, db / 35.0)))
        var lv = levels
        lv.removeFirst()
        lv.append(CGFloat(norm))
        levels = lv
    }

    /// 停止录制并返回录音条目（时长过短则丢弃并返回 nil）
    func finish(dateKey: String) -> DayRecording? {
        timer?.invalidate()
        timer = nil
        let duration = recorder?.currentTime ?? elapsed
        recorder?.stop()
        recorder = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)

        guard let id = recordingID, let url = fileURL, duration > 0.2 else {
            if let url = fileURL {
                try? FileManager.default.removeItem(at: url)
            }
            recordingID = nil
            fileURL = nil
            return nil
        }
        let title = DayItemsStore.shared.nextRecordingTitle(on: dateKey)
        recordingID = nil
        fileURL = nil
        return DayRecording(id: id,
                            dateKey: dateKey,
                            title: title,
                            fileName: url.lastPathComponent,
                            duration: duration,
                            createdAt: Date())
    }

    /// 放弃本次录音（返回/退出时调用），删除临时文件
    func cancel() {
        timer?.invalidate()
        timer = nil
        recorder?.stop()
        recorder = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        if let url = fileURL {
            try? FileManager.default.removeItem(at: url)
        }
        recordingID = nil
        fileURL = nil
    }
}

// MARK: - 正在录音界面

struct RecordingView: View {
    let date: Date
    let onBack: () -> Void
    let onSaved: (DayRecording) -> Void

    @StateObject private var controller = NewRecordingController()
    @State private var finished = false
    @State private var blink = false
    @State private var pendingRecording: DayRecording?
    @State private var pendingDefaultName = ""
    @State private var showNamePrompt = false
    @State private var draftName = ""

    private var dateKey: String { DayFormat.dateKey(date) }

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: "正在录音", backTitle: "返回", onBack: {
                controller.cancel()
                finished = true
                onBack()
            })
            Spacer(minLength: 0)
            if controller.permissionDenied {
                permissionView
            } else if controller.failed {
                failedView
            } else {
                liveView
            }
            Spacer(minLength: 0)
        }
        .onAppear {
            controller.start()
            blink = true
        }
        .onDisappear {
            if !finished {
                controller.cancel()
            }
        }
        .alert("保存录音", isPresented: $showNamePrompt) {
            TextField("文件名", text: $draftName)
            Button("取消", role: .cancel) { abandonPending() }
            Button("保存") { commitPending() }
        } message: {
            Text("给这段录音起个名字（默认：\(pendingDefaultName)），保存后可以在当天录音列表里回放，但不支持编辑。")
        }
    }

    private var timeText: String {
        let total = max(0, Int(controller.elapsed))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private var liveView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 4) {
                Circle()
                    .fill(DayTheme.red)
                    .frame(width: 9, height: 9)
                    .opacity(blink ? 0.25 : 1.0)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: blink)
                Text(timeText)
                    .font(.system(size: 56, weight: .light))
                    .monospacedDigit()
                    .foregroundColor(DayTheme.text)
            }

            RecordingWave(levels: controller.levels)
                .frame(height: 120)
                .padding(.horizontal, 16)
                .padding(.top, 22)
                .padding(.bottom, 10)

            Text(controller.isRecording
                 ? "正在录入 · 停止后可命名保存"
                 : (pendingRecording != nil ? "录音已结束，请为文件命名" : "正在准备麦克风…"))
                .font(.system(size: 13))
                .foregroundColor(DayTheme.text3)
                .padding(.bottom, 26)

            Button {
                stopAndSave()
            } label: {
                VStack(spacing: 2) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 15, weight: .bold))
                    Text("停止")
                        .font(.system(size: 14, weight: .bold))
                }
                .foregroundColor(.white)
                .frame(width: 84, height: 84)
                .background(DayTheme.red, in: Circle())
                .shadow(color: DayTheme.red.opacity(0.35), radius: 14, y: 8)
            }
            .buttonStyle(.plain)
            .disabled(!controller.isRecording)
            .opacity(controller.isRecording ? 1 : 0.4)
        }
    }

    private var permissionView: some View {
        VStack(spacing: 12) {
            Image(systemName: "mic.slash")
                .font(.system(size: 34))
                .foregroundColor(DayTheme.text3)
            Text("需要麦克风权限")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DayTheme.text)
            Text("请到 系统设置 › 隐私与安全性 › 麦克风 中允许「日历助手」使用麦克风")
                .font(.system(size: 13))
                .foregroundColor(DayTheme.text3)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 30)
            Button {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            } label: {
                Text("去设置")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.blue)
                    .padding(.top, 6)
            }
            .buttonStyle(.plain)
        }
    }

    private var failedView: some View {
        VStack(spacing: 12) {
            Image(systemName: "waveform.slash")
                .font(.system(size: 34))
                .foregroundColor(DayTheme.text3)
            Text("无法开始录音")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(DayTheme.text)
            Text("请检查麦克风是否被其他应用占用，或稍后重试")
                .font(.system(size: 13))
                .foregroundColor(DayTheme.text3)
        }
    }

    /// 停止录音 → 弹出文件名输入框（预填默认名字）
    private func stopAndSave() {
        let defaultTitle = DayItemsStore.shared.nextRecordingTitle(on: dateKey)
        if let rec = controller.finish(dateKey: dateKey) {
            pendingDefaultName = defaultTitle
            draftName = rec.title
            pendingRecording = rec
            showNamePrompt = true
        } else {
            // 时长太短已自动丢弃
            finished = true
            onBack()
        }
    }

    private func commitPending() {
        guard var rec = pendingRecording else { return }
        let trimmed = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { rec.title = trimmed }
        pendingRecording = nil
        finished = true
        onSaved(rec)
    }

    private func abandonPending() {
        if let rec = pendingRecording {
            try? FileManager.default.removeItem(at: DayItemsStore.shared.recordingURL(rec))
        }
        pendingRecording = nil
        finished = true
        onBack()
    }
}

// MARK: - 录音实时波形（26 根竖条）

struct RecordingWave: View {
    let levels: [CGFloat]

    var body: some View {
        GeometryReader { geo in
            HStack(alignment: .center, spacing: 5) {
                ForEach(Array(levels.enumerated()), id: \.offset) { _, level in
                    Capsule()
                        .fill(
                            LinearGradient(colors: [Color(red: 1.0, green: 0.541, blue: 0.478),
                                                    Color(red: 0.898, green: 0.224, blue: 0.169)],
                                           startPoint: .top, endPoint: .bottom)
                        )
                        .frame(width: 5, height: max(8, geo.size.height * level))
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
        }
    }
}
