import SwiftUI

// MARK: - 节假日数据：更新源 + 手动刷新 + 每天自动检测

struct HolidaySettingsView: View {
    let onBack: () -> Void

    @ObservedObject private var holidays = HolidayStore.shared
    @State private var toastText: String?
    @State private var toastWork: DispatchWorkItem?

    var body: some View {
        VStack(spacing: 0) {
            DayNavBar(title: "节假日数据", backTitle: "返回", onBack: onBack)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Text("闹钟开启「智能跳过节假日」时使用。可随时手动刷新；也可开启每天自动检测 —— 每天只检测一次，发现新一年的数据变化时才下载更新到本地。")
                        .font(.system(size: 13))
                        .foregroundColor(DayTheme.text2)
                        .lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 4)
                        .padding(.top, 2)
                        .padding(.bottom, 14)

                    autoCheckCard
                    DaySectionHeader(title: "更新源", count: "")
                    sourceCard
                    urlField
                    statusCard
                    Color.clear.frame(height: 16)
                }
                .padding(.horizontal, 20)
            }
            .scrollIndicators(.hidden)
        }
        .overlay(alignment: .bottom) {
            if let t = toastText {
                DayToast(text: t)
            }
        }
    }

    // MARK: 每天自动检测

    private var autoCheckCard: some View {
        DayCard {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.2.circlepath")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(DayTheme.green)
                    .frame(width: 22)
                Text("每天自动检测")
                    .font(.system(size: 16))
                    .foregroundColor(DayTheme.text)
                Spacer()
                Text(holidays.autoCheck ? "每天一次" : "已关闭")
                    .font(.system(size: 13))
                    .foregroundColor(DayTheme.text3)
                Toggle("", isOn: $holidays.autoCheck)
                    .labelsHidden()
                    .toggleStyle(SwitchToggleStyle(tint: DayTheme.green))
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 48)
            DayDivider()
            Text("每天后台检测一次：有新一年的节假日数据变化才更新到本地，没变化不下载；同一天不会重复检测")
                .font(.system(size: 12.5))
                .foregroundColor(DayTheme.text3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.top, 2)
                .padding(.bottom, 11)
        }
    }

    // MARK: 更新源单选

    private var sourceCard: some View {
        DayCard {
            ForEach(Array(HolidaySource.allCases.enumerated()), id: \.element.id) { idx, src in
                sourceRow(src)
                if idx < HolidaySource.allCases.count - 1 {
                    DayDivider()
                }
            }
        }
    }

    private func sourceRow(_ src: HolidaySource) -> some View {
        let selected = holidays.source == src
        return Button {
            holidays.source = src
        } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(src.title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(DayTheme.text)
                        if src == .chineseDays {
                            Text("推荐")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(DayTheme.greenSoft)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(DayTheme.green.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                        }
                    }
                    Text(src.subtitle)
                        .font(.system(size: 12.5))
                        .foregroundColor(DayTheme.text3)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                ZStack {
                    Circle()
                        .stroke(selected ? DayTheme.blue : Color.white.opacity(0.32), lineWidth: 1.6)
                        .frame(width: 22, height: 22)
                    if selected {
                        Circle()
                            .fill(DayTheme.blue)
                            .frame(width: 22, height: 22)
                        Circle()
                            .fill(Color.white)
                            .frame(width: 8, height: 8)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 自定义地址

    private var urlField: some View {
        let disabled = holidays.source != .custom
        return DayCard {
            TextField("https://example.com/holidays/{year}.json", text: $holidays.customURL)
                .font(.system(size: 13.5))
                .foregroundColor(DayTheme.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .keyboardType(.URL)
                .disabled(disabled)
                .opacity(disabled ? 0.4 : 1)
                .padding(.horizontal, 14)
                .frame(height: 46)
        }
        .padding(.top, 10)
    }

    // MARK: 状态卡 + 手动刷新

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Circle()
                    .fill(DayTheme.green)
                    .frame(width: 8, height: 8)
                    .shadow(color: DayTheme.green.opacity(0.5), radius: 4)
                VStack(alignment: .leading, spacing: 3) {
                    Text(holidays.statusTitle)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(DayTheme.text)
                    Text("上次刷新：\(holidays.lastCheckedText) · 数据版本 \(holidays.coverageText.isEmpty ? "—" : holidays.coverageText)")
                        .font(.system(size: 12.5))
                        .foregroundColor(DayTheme.text3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 8) {
                statBox("数据版本", holidays.coverageText.isEmpty ? "—" : "\(holidays.coverageText) 年")
                statBox("手动刷新", "随时可用")
                statBox("自动检测", holidays.autoCheck ? "每天一次" : "已关闭")
            }
            .padding(.top, 13)

            Button {
                holidays.manualRefresh { msg in
                    showToast(msg)
                }
            } label: {
                HStack(spacing: 8) {
                    if holidays.isChecking {
                        ProgressView()
                            .scaleEffect(0.8)
                            .tint(DayTheme.blueSoft)
                    }
                    Text(holidays.isChecking ? "正在刷新…" : "立即手动刷新")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(holidays.isChecking ? DayTheme.text3 : DayTheme.blueSoft)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 44)
                .background(DayTheme.blue.opacity(holidays.isChecking ? 0.05 : 0.12), in: RoundedRectangle(cornerRadius: 12))
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(DayTheme.blue.opacity(holidays.isChecking ? 0.15 : 0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
            .disabled(holidays.isChecking)
            .padding(.top, 12)
        }
        .padding(14)
        .background(Color.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.08), lineWidth: 1))
        .padding(.top, 16)
    }

    private func statBox(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.system(size: 11))
                .foregroundColor(DayTheme.text3)
            Text(value)
                .font(.system(size: 12.5, weight: .semibold))
                .foregroundColor(DayTheme.text)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: Toast

    private func showToast(_ text: String) {
        guard !text.isEmpty else { return }
        toastWork?.cancel()
        withAnimation { toastText = text }
        let work = DispatchWorkItem { withAnimation { toastText = nil } }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0, execute: work)
    }
}
