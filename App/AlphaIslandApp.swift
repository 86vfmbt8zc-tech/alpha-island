import ActivityKit
import SwiftUI
import UIKit

@main
struct AlphaIslandApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

@MainActor
final class ChargeMonitor: ObservableObject {
    @Published private(set) var state = AlphaAttributes.ContentState(angle: 0, level: 0)
    @Published private(set) var isCharging = false
    @Published private(set) var message = "صِل الشاحن واترك التطبيق مفتوحًا"

    private var activity: Activity<AlphaAttributes>?
    private var ticker: Task<Void, Never>?
    private var lastStep: (level: Int, time: Date)?
    private var stepsSeen = 0
    private var smoothed: Double?

    init() {
        UIDevice.current.isBatteryMonitoringEnabled = true
        let center = NotificationCenter.default
        center.addObserver(forName: UIDevice.batteryStateDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        center.addObserver(forName: UIDevice.batteryLevelDidChangeNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.levelChanged() }
        }
        refresh()
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                self?.tick()
            }
        }
    }

    private var currentLevel: Int {
        let raw = UIDevice.current.batteryLevel
        return raw < 0 ? 0 : Int((raw * 100).rounded())
    }

    private func refresh() {
        let batteryState = UIDevice.current.batteryState
        let plugged = batteryState == .charging || batteryState == .full
        state.level = currentLevel
        if plugged && !isCharging {
            isCharging = true
            resetMeasure()
            startActivity()
        } else if !plugged && isCharging {
            isCharging = false
            endActivity()
        }
        message = isCharging ? "يشحن… ارجع للشاشة الرئيسية وشاهد الجزيرة" : "صِل الشاحن واترك التطبيق مفتوحًا"
    }

    private func resetMeasure() {
        lastStep = nil
        stepsSeen = 0
        smoothed = nil
        state.secondsPerPercent = nil
        state.watts = nil
        state.minutesLeft = nil
        state.lastStepAt = .now
    }

    private func levelChanged() {
        let level = currentLevel
        let now = Date()
        defer {
            if level != state.level { state.lastStepAt = now }
            lastStep = (level, now)
            state.level = level
            push()
        }
        guard isCharging, let last = lastStep, level > last.level else { return }
        stepsSeen += 1
        // The first step after plugging in started mid-percent, so it is not a full step.
        guard stepsSeen >= 2 else { return }
        let perPercent = now.timeIntervalSince(last.time) / Double(level - last.level)
        let value = smoothed.map { $0 * 0.6 + perPercent * 0.4 } ?? perPercent
        smoothed = value
        state.secondsPerPercent = Int(value.rounded())
        state.watts = ChargeMath.watts(secondsPerPercent: value)
        state.minutesLeft = ChargeMath.minutesLeft(level: level, secondsPerPercent: value)
    }

    private func tick() {
        guard isCharging else { return }
        state.angle += 90
        push()
    }

    private func startActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "الأنشطة المباشرة مقفلة. فعّلها من الإعدادات ← ألفا"
            return
        }
        endActivity()
        activity = try? Activity.request(
            attributes: AlphaAttributes(name: "ألفا"),
            content: .init(state: state, staleDate: nil)
        )
    }

    private func push() {
        guard let activity else { return }
        let snapshot = state
        Task { await activity.update(.init(state: snapshot, staleDate: nil)) }
    }

    private func endActivity() {
        let running = Activity<AlphaAttributes>.activities
        activity = nil
        Task {
            for item in running { await item.end(nil, dismissalPolicy: .immediate) }
        }
    }
}

struct ContentView: View {
    @StateObject private var monitor = ChargeMonitor()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 14) {
                        Gauge(value: Double(monitor.state.level), in: 0...100) {
                            Image(systemName: monitor.isCharging ? "bolt.fill" : "battery.100percent")
                        } currentValueLabel: {
                            Text("\(monitor.state.level)%").monospacedDigit()
                        }
                        .gaugeStyle(.accessoryCircularCapacity)
                        .tint(.green)
                        .scaleEffect(2.2)
                        .frame(height: 140)
                        Text(monitor.isCharging ? "يشحن" : "غير موصول بالشاحن")
                            .font(.headline)
                            .foregroundStyle(monitor.isCharging ? .green : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                Section {
                    row("القدرة التقديرية", "bolt.fill", .orange, monitor.state.watts.map { "\($0) واط" } ?? "—")
                    row("سرعة الشحن", "speedometer", .blue, monitor.state.secondsPerPercent.map { "1% كل \($0) ث" } ?? "—")
                    row("حتى الامتلاء", "clock.fill", .purple, leftText(monitor.state).isEmpty ? "—" : leftText(monitor.state))
                    HStack {
                        icon("timer", .gray)
                        Text("منذ آخر تغيّر")
                        Spacer()
                        Text(monitor.state.lastStepAt, style: .timer)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    Text("آيفون يعطي التطبيقات نسبة البطارية بخطوات من 5%، لذلك يظهر أول رقم بعد خطوتين. اترك التطبيق مفتوحًا أثناء القياس.")
                }
            }
            .navigationTitle("ألفا")
        }
    }

    private func row(_ title: String, _ symbol: String, _ color: Color, _ value: String) -> some View {
        HStack {
            icon(symbol, color)
            Text(title)
            Spacer()
            Text(value)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private func icon(_ symbol: String, _ color: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 28, height: 28)
            .background(color, in: .rect(cornerRadius: 7))
    }
}
