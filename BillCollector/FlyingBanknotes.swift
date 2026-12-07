import SwiftUI

struct FlyingBanknotes: View {
    let dashboardIsUncovered: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var isVisible = false
    @State private var start = Date.now

    var body: some View {
        GeometryReader { geometry in
            if geometry.size.width >= 64 {
                if reduceMotion {
                    banknotes(phase: 0.46)
                } else if isVisible && dashboardIsUncovered && scenePhase == .active {
                    TimelineView(.animation(minimumInterval: 1.0 / 24)) { frame in
                        // Start mid-flight, then let a little silence separate each group.
                        let cycles = frame.date.timeIntervalSince(start) / 12 + 0.46
                        banknotes(phase: Float(cycles - floor(cycles)))
                    }
                }
            }
        }
        .onScrollVisibilityChange(threshold: 0.1) { isVisible = $0 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func banknotes(phase: Float) -> some View {
        Rectangle().fill(ShaderLibrary.flyingBanknotes(.boundingRect, .float(phase)))
    }
}
