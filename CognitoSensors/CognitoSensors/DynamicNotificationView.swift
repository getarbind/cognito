import SwiftUI
import CoreMotion
import UserNotifications
internal import Combine

final class MotionMonitor: ObservableObject {
    private let motionManager = CMMotionManager()
    @Published var isActive: Bool = false
    @Published var acceleration: CMAcceleration = CMAcceleration(x: 0, y: 0, z: 0)

    // Simple activity heuristic: magnitude of acceleration exceeds a small threshold
    @Published var threshold: Double = 0.05

    // Low-pass filter smoothing factor (0..1). Smaller = smoother
    @Published var alpha: Double = 0.1
    private var filtered: CMAcceleration = CMAcceleration(x: 0, y: 0, z: 0)

    // Deadband to zero-out tiny jitter after filtering
    @Published var deadband: Double = 0.100

    // Track when we entered a below-threshold state
    @Published private(set) var isStill: Bool = false
    private var stillSince: Date? = nil
    // How long we must be under threshold to consider truly still
    @Published var stillnessDuration: TimeInterval = 10

    func start() {
        guard motionManager.isAccelerometerAvailable else { return }
        motionManager.accelerometerUpdateInterval = 0.2
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self, let data = data else { return }
            // Low-pass filter the raw signal
            let raw = data.acceleration
            self.filtered = CMAcceleration(
                x: self.alpha * raw.x + (1 - self.alpha) * self.filtered.x,
                y: self.alpha * raw.y + (1 - self.alpha) * self.filtered.y,
                z: self.alpha * raw.z + (1 - self.alpha) * self.filtered.z
            )

            // Apply deadband to remove tiny jitter
            let debounced = CMAcceleration(
                x: abs(self.filtered.x) < self.deadband ? 0 : self.filtered.x,
                y: abs(self.filtered.y) < self.deadband ? 0 : self.filtered.y,
                z: abs(self.filtered.z) < self.deadband ? 0 : self.filtered.z
            )

            // Magnitude heuristic on debounced signal
            let mag = abs(debounced.x) + abs(debounced.y) + abs(debounced.z)

            // Publish last raw value for UI/debug
            self.acceleration = raw
            print(String(format: "Accel x: %.4f y: %.4f z: %.4f | mag(filt): %.4f", raw.x, raw.y, raw.z, mag))

            // Determine stillness with a dwell time
            let now = Date()
            if mag <= self.threshold {
                if self.stillSince == nil { self.stillSince = now }
                let elapsed = now.timeIntervalSince(self.stillSince!)
                self.isStill = elapsed >= self.stillnessDuration
            } else {
                self.stillSince = nil
                self.isStill = false
            }

            // Expose an 'active' signal that flips only when movement is confidently detected
            self.isActive = !self.isStill
        }
    }

    func stop() {
        motionManager.stopAccelerometerUpdates()
    }
}

struct DynamicNotificationView: View {
    @StateObject private var monitor = MotionMonitor()

    var body: some View {
        VStack(spacing: 16) {
            Text("Dynamic Notification")
                .font(.title)
                .bold()
            Text(monitor.isStill ? "Phone is still" : "Movement detected")
                .foregroundColor(monitor.isStill ? .orange : .green)
            HStack(spacing: 12) {
                Text(String(format: "x: %.3f", monitor.acceleration.x))
                Text(String(format: "y: %.3f", monitor.acceleration.y))
                Text(String(format: "z: %.3f", monitor.acceleration.z))
            }
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            Text("We'll remind you to get some steps if no movement is detected.")
                .font(.footnote)
                .foregroundColor(.secondary)

            /*
            // GroupBox "Tuning" is commented out for now to fix tuning values:
            GroupBox("Tuning") {
                VStack(alignment: .leading, spacing: 12) {
                    // Alpha slider
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Low-pass alpha")
                            Spacer()
                            Text(String(format: "%.3f", monitor.alpha)).monospacedDigit()
                        }
                        Slider(value: $monitor.alpha, in: 0.01...0.5, step: 0.01)
                    }

                    // Deadband slider
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Deadband")
                            Spacer()
                            Text(String(format: "%.3f", monitor.deadband)).monospacedDigit()
                        }
                        Slider(value: $monitor.deadband, in: 0.0...0.2, step: 0.005)
                    }

                    // Threshold slider
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Threshold")
                            Spacer()
                            Text(String(format: "%.3f", monitor.threshold)).monospacedDigit()
                        }
                        Slider(value: $monitor.threshold, in: 0.0...0.3, step: 0.005)
                    }

                    // Stillness duration
                    VStack(alignment: .leading) {
                        HStack {
                            Text("Stillness (s)")
                            Spacer()
                            Text("\(Int(monitor.stillnessDuration))").monospacedDigit()
                        }
                        Slider(value: $monitor.stillnessDuration, in: 2...30, step: 1)
                    }

                    HStack {
                        Button("Reset Defaults") {
                            monitor.alpha = 0.1
                            monitor.deadband = 0.100
                            monitor.threshold = 0.05
                            monitor.stillnessDuration = 10
                        }
                        Spacer()
                        // Quick actions to pause/resume monitoring
                        Button(monitor.isActive ? "Pause" : "Resume") {
                            if monitor.isActive {
                                monitor.stop()
                            } else {
                                monitor.start()
                            }
                        }
                    }
                }
            }
            */
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemBackground))
        .task {
            // Set tuning values once on start
            monitor.alpha = 0.5 // very responsive
            monitor.deadband = 0.5 // allow more raw movement
            monitor.threshold = 1.1 // very sensitive to shaking
            monitor.stillnessDuration = 2 // short duration

            await requestNotificationPermission()
            monitor.start()

            while true {
                // Wait until isStill == true
                while !monitor.isStill {
                    try? await Task.sleep(nanoseconds: 200_000_000) // 0.2s polling
                }

                // While isStill == true, send notifications repeatedly with cooldown
                while monitor.isStill {
                    print(monitor.isStill)
                    print("notification sent!!!")
                    await scheduleNoActivityNotification()
                    try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds cooldown
                }
            }
        }
        .onDisappear {
            monitor.stop()
        }
    }

    // MARK: - Notifications

    private func requestNotificationPermission() async {
        let center = UNUserNotificationCenter.current()
        _ = try? await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    private func scheduleNoActivityNotification() async {
        let content = UNMutableNotificationContent()
        content.title = "No activity detected"
        content.body = "Time to get some steps!"
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            // Silently ignore errors in this sample
        }
    }
}

#Preview {
    DynamicNotificationView()
}
