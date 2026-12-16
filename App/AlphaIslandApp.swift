import ActivityKit
import SwiftUI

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
final class IslandController: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var message = "اضغط ابدأ وارجع للشاشة الرئيسية"

    private var activity: Activity<AlphaAttributes>?
    private var ticker: Task<Void, Never>?
    private var angle: Double = 0

    private let stepSeconds: TimeInterval = 2

    func start() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            message = "الأنشطة المباشرة مقفلة. فعّلها من الإعدادات ← ألفا"
            return
        }
        stopNow()
        angle = 0
        do {
            activity = try Activity.request(
                attributes: AlphaAttributes(name: "ألفا"),
                content: .init(state: nextState(), staleDate: nil)
            )
            isRunning = true
            message = "الجزيرة تعمل الآن"
            startTicker()
        } catch {
            message = "تعذّر التشغيل: \(error.localizedDescription)"
        }
    }

    func stop() {
        stopNow()
        message = "توقّفت"
    }

    private func stopNow() {
        ticker?.cancel()
        ticker = nil
        isRunning = false
        let running = Activity<AlphaAttributes>.activities
        activity = nil
        Task {
            for item in running {
                await item.end(nil, dismissalPolicy: .immediate)
            }
        }
    }

    private func startTicker() {
        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(2))
                guard let self, let activity = self.activity else { return }
                self.angle += 90
                await activity.update(.init(state: self.nextState(), staleDate: nil))
            }
        }
    }

    private func nextState() -> AlphaAttributes.ContentState {
        let now = Date()
        return .init(angle: angle, status: "يعمل…", ringStart: now, ringEnd: now.addingTimeInterval(stepSeconds))
    }
}

struct ContentView: View {
    @StateObject private var island = IslandController()

    var body: some View {
        ZStack {
            AlphaColors.royal.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()
                AlphaMark(size: 120, angle: 0, ring: Date()...Date().addingTimeInterval(1))
                Text("ألفا")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(AlphaColors.gold)
                Text(island.message)
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.75))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                Spacer()
                Button {
                    island.isRunning ? island.stop() : island.start()
                } label: {
                    Text(island.isRunning ? "إيقاف" : "ابدأ")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .foregroundStyle(island.isRunning ? AlphaColors.gold : AlphaColors.royal)
                        .background(island.isRunning ? Color.clear : AlphaColors.gold, in: .rect(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(AlphaColors.gold, lineWidth: 1.5))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 24)
            }
        }
    }
}
