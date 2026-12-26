import SwiftUI
import UIKit

struct RootView: View {
    @State private var showGreeting = true

    var body: some View {
        ZStack {
            ContentView()
            if showGreeting {
                GreetingOverlay {
                    withAnimation(.easeInOut(duration: 0.55)) {
                        showGreeting = false
                    }
                }
                .transition(.opacity.combined(with: .scale(scale: 1.06)))
                .zIndex(10)
            }
        }
        .preferredColorScheme(.dark)
    }
}

// MARK: - Greeting

struct GreetingOverlay: View {
    private enum Copy {
        static let hello = "Привет,"
        static let who = "папа!"
        static let name = "(Вячеслав)"
    }

    var onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var showHalo = false
    @State private var showIcon = false
    @State private var showGreeting = false
    @State private var showName = false
    @State private var spin = false
    @State private var pulse = false
    @State private var iconRotation: Double = -28

    var body: some View {
        ZStack {
            PlayerTheme.bg
            backgroundGlow
            halo
            GreetingSparkles()
                .opacity(showHalo ? 1 : 0)
            VStack(spacing: 0) {
                cloverBadge
                Text(Copy.hello)
                    .font(.system(size: 46, weight: .heavy, design: .rounded))
                    .foregroundColor(PlayerTheme.text)
                    .opacity(showGreeting ? 1 : 0)
                    .offset(y: showGreeting ? 0 : 26)
                ShimmerText(
                    text: Copy.who,
                    font: .system(size: 76, weight: .heavy, design: .rounded),
                    colors: [Color(hex: 0x3CE39A), Color(hex: 0x7C5CFF)]
                )
                .opacity(showGreeting ? 1 : 0)
                .scaleEffect(showGreeting ? 1 : 0.45)
                nameLine
            }
            .padding(.horizontal, 24)
            .shadow(color: PlayerTheme.accent.opacity(0.35), radius: 22, x: 0, y: 8)
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Привет, папа! Вячеслав")
        .task { await play() }
    }

    // MARK: Layers

    private var backgroundGlow: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                Circle()
                    .fill(PlayerTheme.accent.opacity(0.32))
                    .frame(width: w * 0.95, height: w * 0.95)
                    .blur(radius: 90)
                    .offset(x: -w * 0.22, y: -h * 0.2)
                Circle()
                    .fill(PlayerTheme.accent2.opacity(0.36))
                    .frame(width: w * 1.0, height: w * 1.0)
                    .blur(radius: 100)
                    .offset(x: w * 0.22, y: h * 0.22)
            }
            .frame(width: w, height: h)
        }
        .opacity(showHalo ? 1 : 0)
    }

    private var halo: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            PlayerTheme.accent.opacity(0.34),
                            PlayerTheme.accent2.opacity(0.18),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 8,
                        endRadius: 190
                    )
                )
                .frame(width: 380, height: 380)
                .blur(radius: 16)
                .scaleEffect(showHalo ? 1 : 0.35)
                .opacity(showHalo ? 1 : 0)
            Circle()
                .strokeBorder(
                    AngularGradient(
                        gradient: Gradient(colors: [
                            PlayerTheme.accent.opacity(0.0),
                            PlayerTheme.accent.opacity(0.9),
                            PlayerTheme.accent2.opacity(0.9),
                            PlayerTheme.accent.opacity(0.0)
                        ]),
                        center: .center
                    ),
                    lineWidth: 2.5
                )
                .frame(width: 274, height: 274)
                .rotationEffect(.degrees(spin ? 360 : 0))
                .opacity(showHalo ? 1 : 0)
            Circle()
                .stroke(PlayerTheme.accent.opacity(0.22), style: StrokeStyle(lineWidth: 1.2, dash: [3, 11]))
                .frame(width: 330, height: 330)
                .rotationEffect(.degrees(spin ? -180 : 0))
                .opacity(showHalo ? 1 : 0)
        }
    }

    private var cloverBadge: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [Color(hex: 0x3CE39A), Color(hex: 0x17C98A)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 76, height: 76)
                .shadow(color: PlayerTheme.accent.opacity(0.55), radius: 22, x: 0, y: 10)
            Text("🍀")
                .font(.system(size: 38))
        }
        .scaleEffect(showIcon ? (pulse ? 1.07 : 1.0) : 0.2)
        .rotationEffect(.degrees(iconRotation))
        .opacity(showIcon ? 1 : 0)
        .padding(.bottom, 16)
    }

    private var nameLine: some View {
        HStack(spacing: 10) {
            Capsule()
                .fill(PlayerTheme.accent.opacity(0.55))
                .frame(width: 28, height: 2)
            Text(Copy.name)
                .font(.system(size: 21, weight: .semibold, design: .rounded))
                .foregroundColor(PlayerTheme.dim)
            Capsule()
                .fill(PlayerTheme.accent2.opacity(0.65))
                .frame(width: 28, height: 2)
        }
        .opacity(showName ? 1 : 0)
        .offset(y: showName ? 0 : 16)
        .padding(.top, 12)
    }

    // MARK: Timing

    @MainActor
    private func play() async {
        if reduceMotion {
            showHalo = true
            showIcon = true
            showGreeting = true
            showName = true
            iconRotation = 0
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            if !Task.isCancelled {
                onFinish()
            }
            return
        }

        UIImpactFeedbackGenerator(style: .medium).impactOccurred()

        withAnimation(.spring(response: 0.55, dampingFraction: 0.68, blendDuration: 0.2)) {
            showIcon = true
            iconRotation = 0
        }
        withAnimation(.spring(response: 0.6, dampingFraction: 0.62, blendDuration: 0.2).delay(0.08)) {
            showGreeting = true
        }
        withAnimation(.easeOut(duration: 0.7).delay(0.05)) {
            showHalo = true
        }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7, blendDuration: 0.2).delay(0.5)) {
            showName = true
        }
        withAnimation(.easeInOut(duration: 1.15).repeatForever(autoreverses: true)) {
            pulse = true
        }
        withAnimation(.linear(duration: 12).repeatForever(autoreverses: false)) {
            spin = true
        }

        try? await Task.sleep(nanoseconds: 2_800_000_000)
        guard !Task.isCancelled else { return }
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        onFinish()
    }
}

// MARK: - Shimmer text

private struct ShimmerText: View {
    let text: String
    let font: Font
    let colors: [Color]

    @State private var phase: CGFloat = -1.2

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(
                LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing)
            )
            .overlay(
                GeometryReader { geo in
                    LinearGradient(
                        colors: [.clear, .white.opacity(0.85), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: geo.size.width * 0.5, height: geo.size.height * 1.4)
                    .rotationEffect(.degrees(18))
                    .offset(x: phase * geo.size.width)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .mask(Text(text).font(font))
                .allowsHitTesting(false)
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 1.25).delay(0.55)) {
                    phase = 1.4
                }
            }
    }
}

// MARK: - Sparkles

private struct GreetingSparkles: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                for i in 0..<18 {
                    let seed = Double(i) * 12.9898
                    let angle = t * (0.25 + Double(i % 5) * 0.05) + seed
                    let radius = min(size.width, size.height) * (0.22 + 0.06 * CGFloat((i * 7) % 5))
                    let x = center.x + CGFloat(cos(angle)) * radius
                    let y = center.y + CGFloat(sin(angle)) * radius * 0.85 + CGFloat(sin(t * 1.4 + seed)) * 8
                    let twinkle = 0.35 + 0.65 * abs(sin(t * 1.8 + seed))
                    let dotRadius = CGFloat(1.4 + Double(i % 3) * 0.8)
                    let rect = CGRect(
                        x: x - dotRadius,
                        y: y - dotRadius,
                        width: dotRadius * 2,
                        height: dotRadius * 2
                    )
                    let color = i % 2 == 0 ? PlayerTheme.accent : PlayerTheme.accent2
                    context.opacity = twinkle
                    context.fill(Path(ellipseIn: rect), with: .color(color))
                }
            }
            .blur(radius: 0.3)
        }
        .allowsHitTesting(false)
    }
}
