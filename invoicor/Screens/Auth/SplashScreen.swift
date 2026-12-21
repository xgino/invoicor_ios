// Screens/Auth/SplashScreen.swift
// Animated splash with the Invoicor logo.
//
// It starts exactly where LaunchScreen.storyboard ends (logo 100×100, centered,
// plain background), so there is no jump or flash. Then:
//   1. a soft brand glow blooms behind the logo
//   2. the logo settles with a gentle spring, moves up and gets a light shine
//   3. the wordmark and tagline fade up below it
//   4. everything fades out and hands over to the app
// With Reduce Motion on, it only fades.
//
// Usage: SplashScreen(onFinished: { ... })
// Optional `isReady`: pass false while startup work runs; the splash leaves
// once it flips to true (after the intro), or at the safety cap.

import SwiftUI

struct SplashScreen: View {
    let onFinished: () -> Void

    /// Flip to true when startup work is done. Defaults to true (leave after the intro).
    var isReady: Bool = true

    // Timing: short on purpose. Intro ~1.3 s, hard cap 2.2 s.
    private let introDuration: Double = 1.3
    private let safetyCap: Double = 2.2

    /// Must match the logo size in LaunchScreen.storyboard.
    private let logoSize: CGFloat = 100

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var glow = false
    @State private var settled = false
    @State private var shine = false
    @State private var showWordmark = false
    @State private var showTagline = false
    @State private var leaving = false
    @State private var didFinish = false

    var body: some View {
        ZStack {
            Theme.Colors.background.ignoresSafeArea()

            // Soft brand glow behind the logo.
            Circle()
                .fill(RadialGradient(colors: [Theme.Colors.brand.opacity(0.22), .clear],
                                     center: .center, startRadius: 0, endRadius: 180))
                .frame(width: 360, height: 360)
                .scaleEffect(glow ? 1 : 0.6)
                .opacity(glow ? 1 : 0)
                .offset(y: settled ? -36 : 0)

            logo
                .scaleEffect(leaving ? 1.06 : (settled ? 1 : 0.94))
                .offset(y: settled ? -36 : 0)

            // Wordmark sits below the logo's final position.
            VStack(spacing: Theme.Spacing.xs) {
                Text("Invoicor")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .opacity(showWordmark ? 1 : 0)
                    .offset(y: showWordmark ? 0 : 10)

                Text("Professional invoicing made simple")
                    .appText(.subtitle)
                    .opacity(showTagline ? 1 : 0)
                    .offset(y: showTagline ? 0 : 8)
            }
            .offset(y: logoSize / 2 + 44)
        }
        // Center on the full screen, like LaunchScreen.storyboard (not the safe area),
        // so the logo doesn't shift at the hand-over.
        .ignoresSafeArea()
        .opacity(leaving ? 0 : 1)
        .task { await runIntro() }
        .onChange(of: isReady) { _, ready in
            if ready { Task { await finishAfterIntro() } }
        }
    }

    private var logo: some View {
        Image("AppLogo")
            .resizable()
            .scaledToFit()
            .frame(width: logoSize, height: logoSize)
            .overlay {
                // Light sweep across the logo, clipped to it.
                LinearGradient(colors: [.clear, .white.opacity(0.45), .clear],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: logoSize * 0.6)
                    .rotationEffect(.degrees(20))
                    .offset(x: shine ? logoSize * 1.2 : -logoSize * 1.2)
                    .blendMode(.plusLighter)
            }
            .clipShape(RoundedRectangle(cornerRadius: logoSize * 0.225, style: .continuous))
            .themeShadow(settled ? .raised : .none)
    }

    // MARK: - Sequencing

    private func runIntro() async {
        if reduceMotion {
            settled = true   // no movement: just fade the text in
            withAnimation(.easeOut(duration: 0.4)) {
                glow = true
                showWordmark = true
                showTagline = true
            }
        } else {
            withAnimation(.easeOut(duration: 0.9)) { glow = true }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.72).delay(0.1)) { settled = true }
            withAnimation(.easeInOut(duration: 0.75).delay(0.35)) { shine = true }
            withAnimation(.easeOut(duration: 0.45).delay(0.4)) { showWordmark = true }
            withAnimation(.easeOut(duration: 0.45).delay(0.55)) { showTagline = true }
        }

        try? await Task.sleep(for: .seconds(introDuration))
        if isReady { finish(); return }

        // Not ready yet: wait for isReady (onChange) or the safety cap.
        try? await Task.sleep(for: .seconds(safetyCap - introDuration))
        finish()
    }

    private func finishAfterIntro() async {
        try? await Task.sleep(for: .seconds(introDuration))
        finish()
    }

    private func finish() {
        guard !didFinish else { return }
        didFinish = true
        withAnimation(.easeIn(duration: 0.3)) { leaving = true }
        Task {
            try? await Task.sleep(for: .seconds(0.3))
            onFinished()
        }
    }
}

#Preview {
    SplashScreen(onFinished: {})
}
