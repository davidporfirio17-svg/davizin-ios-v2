import SwiftUI

/// Partículas que flotan hacia arriba (atmósfera estilo Jarvis).
/// En Jarvis son fuego/ember, aquí las adaptamos a azul eléctrico.
struct EmberParticlesOverlay: View {
    var count: Int = 24
    var color: Color = NyxelPalette.accent

    @State private var particles: [Particle] = []

    struct Particle: Identifiable {
        let id = UUID()
        var x: CGFloat
        var y: CGFloat
        var size: CGFloat
        var opacity: Double
        var speed: Double
        var drift: CGFloat
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                ForEach(particles) { p in
                    Circle()
                        .fill(color)
                        .frame(width: p.size, height: p.size)
                        .position(x: p.x, y: p.y)
                        .opacity(p.opacity)
                        .blur(radius: p.size * 0.3)
                        .shadow(color: color.opacity(0.8), radius: p.size * 0.6)
                }
            }
            .onAppear { spawn(in: geo.size) }
        }
        .allowsHitTesting(false)
    }

    private func spawn(in size: CGSize) {
        particles = (0..<count).map { i in
            let s = CGFloat.random(in: 2...5)
            return Particle(
                x: CGFloat.random(in: 0...size.width),
                y: size.height + CGFloat.random(in: 0...200),
                size: s,
                opacity: Double.random(in: 0.3...0.75),
                speed: Double.random(in: 8...18),
                drift: CGFloat.random(in: -20...20)
            )
        }
        for i in particles.indices {
            animate(index: i, canvasSize: size)
        }
    }

    private func animate(index: Int, canvasSize: CGSize) {
        let p = particles[index]
        withAnimation(.linear(duration: p.speed)) {
            particles[index].y = -20
            particles[index].x += p.drift
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + p.speed) {
            guard particles.indices.contains(index) else { return }
            particles[index].x = CGFloat.random(in: 0...canvasSize.width)
            particles[index].y = canvasSize.height + 20
            animate(index: index, canvasSize: canvasSize)
        }
    }
}

/// Grid de líneas sutil estilo "blueprint" de fondo (lo tiene Jarvis en sus pantallas).
struct BlueprintGrid: View {
    var step: CGFloat = 32
    var color: Color = NyxelPalette.accent.opacity(0.05)

    var body: some View {
        Canvas { ctx, size in
            var x: CGFloat = 0
            while x < size.width {
                var path = Path()
                path.move(to: CGPoint(x: x, y: 0))
                path.addLine(to: CGPoint(x: x, y: size.height))
                ctx.stroke(path, with: .color(color), lineWidth: 0.5)
                x += step
            }
            var y: CGFloat = 0
            while y < size.height {
                var path = Path()
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: size.width, y: y))
                ctx.stroke(path, with: .color(color), lineWidth: 0.5)
                y += step
            }
        }
        .allowsHitTesting(false)
    }
}
