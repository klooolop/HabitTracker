import SwiftUI

struct ProgressRing: View {
    let progress: Double
    var color: Color = .accentColor
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0, min(progress, 1)))
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.45, dampingFraction: 0.78), value: progress)
        }
    }
}

struct SymbolSquare: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 48
    var filled: Bool = false

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(
                filled
                    ? AnyShapeStyle(color.gradient)
                    : AnyShapeStyle(color.opacity(0.14))
            )
            .frame(width: size, height: size)
            .overlay {
                Image(systemName: symbol)
                    .font(.system(size: size * 0.43, weight: .semibold))
                    .foregroundStyle(filled ? .white : color)
            }
    }
}

struct FilterChip: View {
    let title: String
    var icon: String? = nil
    let isSelected: Bool
    var tint: Color = .accentColor
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.caption2.weight(.semibold))
                }
                Text(title)
                    .font(.system(.caption, design: .rounded, weight: .semibold))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(
                Capsule()
                    .fill(isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(.background))
            )
            .overlay(
                Capsule()
                    .strokeBorder(isSelected ? Color.clear : Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

struct CompactBadge: View {
    let text: String
    var icon: String? = nil
    var tint: Color = .secondary

    var body: some View {
        HStack(spacing: 3) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .bold))
            }
            Text(text)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .foregroundStyle(tint)
        .background(tint.opacity(0.13), in: Capsule())
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 56))
                .foregroundStyle(.tertiary)
                .padding(.bottom, 4)
            Text(title)
                .font(.title3.bold())
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 280)
        }
    }
}

struct MilestoneToastView: View {
    let title: String
    let subtitle: String
    let symbol: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.title3.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(color.gradient, in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded, weight: .bold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(color.opacity(0.35), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .padding(.horizontal)
    }
}

struct ConfettiView: View {
    var burstID: Int
    @State private var startTime = Date.now
    @State private var particles: [Particle] = ConfettiView.makeParticles()

    struct Particle: Identifiable {
        let id = UUID()
        let color: Color
        let x: CGFloat
        let vx: CGFloat
        let vy: CGFloat
        let size: CGFloat
        let spin: Double
        let delay: Double
    }

    static let colors: [Color] = [
        .red, .orange, .yellow, .green, .blue, .purple, .pink
    ]

    static func makeParticles() -> [Particle] {
        var generator = SeededGenerator(seed: 0x5EED)
        return (0..<48).map { _ in
            Particle(
                color: colors.randomElement(using: &generator) ?? .accentColor,
                x: CGFloat.random(in: 0.03...0.97, using: &generator),
                vx: CGFloat.random(in: -0.2...0.2, using: &generator),
                vy: CGFloat.random(in: 0.18...0.40, using: &generator),
                size: CGFloat.random(in: 4...9, using: &generator),
                spin: Double.random(in: -8...8, using: &generator),
                delay: Double.random(in: 0...0.25, using: &generator)
            )
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let elapsed = timeline.date.timeIntervalSince(startTime)
                guard elapsed <= 2.4 else { return }
                for particle in particles {
                    let t = max(0, elapsed - particle.delay) / 2.0
                    guard t > 0, t <= 1 else { continue }
                    let x = particle.x * size.width + particle.vx * size.width * t
                    let y = particle.vy * size.height * t + 0.45 * size.height * t * t
                    var particleContext = context
                    particleContext.translateBy(x: x, y: y)
                    particleContext.rotate(by: .degrees(particle.spin * t * 40))
                    particleContext.fill(
                        Path(CGRect(x: -particle.size / 2, y: -particle.size / 3, width: particle.size, height: particle.size * 0.66)),
                        with: .color(particle.color.opacity(max(0, 1 - t * 0.85)))
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            startTime = .now
        }
        .onChange(of: burstID) { _, _ in
            startTime = .now
        }
    }
}

struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}
