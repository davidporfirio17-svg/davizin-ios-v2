import SwiftUI

/// AppBackground — fondo global vivo, inspirado en el `AppBackground`
/// + `LoopingVideoBackground` que Jarvis monta detrás de TODA su UI.
/// Compone: negro profundísimo + gradiente angular lento + mesh pulsante +
/// starfield + blueprint grid + scanline horizontal + ember + viñeta oscura.
///
/// Es 100% procedural (Canvas + TimelineView) para no depender de assets.
struct AppBackground: View {
    var tint: Color = NyxelPalette.accent
    var intensity: Double = 1.0

    var body: some View {
        ZStack {
            // 1) negro profundo absoluto
            Color.black.ignoresSafeArea()
            // 2) gradiente angular MUY lento (da sensación de rotor de luz)
            AngularSweep(tint: tint, intensity: intensity)
                .blur(radius: 50)
                .opacity(0.55)
                .ignoresSafeArea()
            // 3) mesh de dos radiales que respiran
            BreathingMesh(tint: tint, intensity: intensity)
                .ignoresSafeArea()
            // 4) blueprint grid sutil con parallax
            BlueprintGrid(step: 32, color: tint.opacity(0.06))
                .ignoresSafeArea()
            // 5) starfield
            StarField(tint: tint, density: 60)
                .opacity(0.6)
                .ignoresSafeArea()
            // 6) ember particles ya existente
            EmberParticlesOverlay()
                .opacity(0.35)
                .ignoresSafeArea()
            // 7) scanline suave que recorre toda la pantalla
            GlobalScanline(tint: tint)
                .ignoresSafeArea()
            // 8) viñeta — oscurece esquinas para dar foco
            RadialGradient(
                colors: [.clear, .black.opacity(0.8)],
                center: .center,
                startRadius: 200,
                endRadius: 800
            )
            .ignoresSafeArea()
            .blendMode(.multiply)
        }
        .drawingGroup()
    }
}

// MARK: — sweep angular lento

private struct AngularSweep: View {
    let tint: Color
    let intensity: Double
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let angle = (t / 24).truncatingRemainder(dividingBy: 1) * 360
            Circle()
                .fill(
                    AngularGradient(
                        colors: [
                            tint.opacity(0.0),
                            tint.opacity(0.18 * intensity),
                            tint.opacity(0.0),
                            tint.opacity(0.08 * intensity),
                            tint.opacity(0.0)
                        ],
                        center: .center
                    )
                )
                .rotationEffect(.degrees(angle))
                .frame(width: 900, height: 900)
        }
    }
}

// MARK: — mesh respirando (dos radiales desplazados)

private struct BreathingMesh: View {
    let tint: Color
    let intensity: Double
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let a = sin(t * 0.4) * 0.5 + 0.5    // 0..1
            let b = cos(t * 0.3) * 0.5 + 0.5
            ZStack {
                RadialGradient(
                    colors: [tint.opacity(0.25 * intensity), .clear],
                    center: UnitPoint(x: 0.2 + a * 0.2, y: 0.15 + b * 0.1),
                    startRadius: 20,
                    endRadius: 400
                )
                RadialGradient(
                    colors: [tint.opacity(0.18 * intensity), .clear],
                    center: UnitPoint(x: 0.8 - a * 0.2, y: 0.85 - b * 0.1),
                    startRadius: 20,
                    endRadius: 500
                )
            }
            .blendMode(.screen)
        }
    }
}

// MARK: — starfield (partículas puntuales sin movimiento, con parpadeo)

struct StarField: View {
    let tint: Color
    let density: Int

    @State private var seed: UInt64 = 42

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/8.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                var rng = SplitMix64(seed: seed)
                for i in 0..<density {
                    let x = rng.nextUnit() * size.width
                    let y = rng.nextUnit() * size.height
                    let r = 0.6 + rng.nextUnit() * 1.6
                    let phase = rng.nextUnit() * .pi * 2
                    let twinkle = 0.3 + 0.7 * (sin(t * 1.2 + phase) * 0.5 + 0.5)
                    // mezcla entre blanco y tint
                    let useTint = Int(i) % 3 == 0
                    let base: Color = useTint ? tint : .white
                    let rect = CGRect(x: x - r, y: y - r, width: r*2, height: r*2)
                    ctx.fill(Path(ellipseIn: rect), with: .color(base.opacity(twinkle * 0.9)))
                    // halo
                    let halo = rect.insetBy(dx: -r*2, dy: -r*2)
                    ctx.fill(Path(ellipseIn: halo), with: .color(base.opacity(twinkle * 0.08)))
                }
            }
        }
    }
}

// MARK: — Scanline global

private struct GlobalScanline: View {
    let tint: Color
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            GeometryReader { geo in
                let h = geo.size.height
                let y = (t * 60).truncatingRemainder(dividingBy: h + 200) - 100
                LinearGradient(
                    colors: [.clear, tint.opacity(0.18), .clear],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 120)
                .offset(y: y)
                .blendMode(.screen)
            }
        }
    }
}

// MARK: — RNG determinístico para starfield

struct SplitMix64 {
    var state: UInt64
    init(seed: UInt64) { state = seed &* 0x9E3779B97F4A7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
    mutating func nextUnit() -> Double {
        Double(next() >> 11) / Double(1 << 53)
    }
}
