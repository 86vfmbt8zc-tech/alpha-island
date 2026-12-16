import ActivityKit
import SwiftUI
import UIKit

@main
struct AlphaIslandApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.layoutDirection, .rightToLeft)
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
    }

    private func levelChanged() {
        let level = currentLevel
        let now = Date()
        defer {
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
        ZStack {
            AlphaColors.royal.ignoresSafeArea()
            VStack(spacing: 22) {
                Spacer()
                AlphaMark(size: 150, angle: monitor.state.angle, level: monitor.state.level)
                    .animation(.spring(duration: 0.6), value: monitor.state.angle)
                Text("\(monitor.state.level)%")
                    .font(.system(size: 44, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AlphaColors.gold)
                if monitor.isCharging {
                    VStack(spacing: 6) {
                        Text(monitor.state.watts.map { "≈ \($0) واط" } ?? "يقيس سرعة الشحن…")
                            .font(.title3.monospacedDigit())
                        Text(stepText(monitor.state))
                        Text(leftText(monitor.state))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    .foregroundStyle(.white)
                }
                Text(monitor.message)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Spacer()
                Text("القيم تقديرية من سرعة ارتفاع النسبة")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.45))
                    .padding(.bottom, 16)
            }
        }
    }
}
