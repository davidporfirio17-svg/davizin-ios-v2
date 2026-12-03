import SwiftUI

/// ScanlineOverlay — Canvas + TimelineView que dibuja scanlines horizontales
/// recorriendo el card, igual que Jarvis hace en `HoloArmView.scanlineOverlay`.
/// Se pone encima de un card de preview con .mask.
struct ScanlineOverlay: View {
    var tint: Color = NyxelPalette.accent
    var density: Int = 60
    var speed: Double = 1.0

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/30.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate * speed
            Canvas { ctx, size in
                // scanlines estáticas muy sutiles (interlaced)
                for i in stride(from: 0, to: Int(size.height), by: 3) {
                    let y = CGFloat(i)
                    let rect = CGRect(x: 0, y: y, width: size.width, height: 1)
                    ctx.fill(Path(rect), with: .color(tint.opacity(0.04)))
                }
                // scan sweep ancho que baja
                let sweepY = (t * 110).truncatingRemainder(dividingBy: size.height + 120) - 60
                let sweepRect = CGRect(x: 0, y: sweepY, width: size.width, height: 80)
                ctx.fill(
                    Path(sweepRect),
                    with: .linearGradient(
                        Gradient(colors: [.clear, tint.opacity(0.22), .clear]),
                        startPoint: CGPoint(x: 0, y: sweepRect.minY),
                        endPoint:   CGPoint(x: 0, y: sweepRect.maxY)
                    )
                )
                // flicker noise en pocas líneas
                for _ in 0..<density/4 {
                    let y = CGFloat.random(in: 0..<size.height)
                    let alpha = Double.random(in: 0.02...0.12)
                    ctx.fill(
                        Path(CGRect(x: 0, y: y, width: size.width, height: 0.8)),
                        with: .color(tint.opacity(alpha))
                    )
                }
            }
            .blendMode(.screen)
            .allowsHitTesting(false)
        }
    }
}

/// HUDCorners — las L verdes/azules de las esquinas que Jarvis pone sobre
/// cada preview card. Ajustable por color y tamaño.
struct HUDCorners: View {
    var color: Color = NyxelPalette.accent
    var length: CGFloat = 16
    var inset: CGFloat = 8
    var lineWidth: CGFloat = 1.5

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                corner(0, 0, rotation: 0)
                corner(w - length - inset*0, 0, rotation: 90)
                corner(w - length - inset*0, h - length - inset*0, rotation: 180)
                corner(0, h - length - inset*0, rotation: 270)
            }
            .offset(x: inset, y: inset)
            .frame(width: w - inset*2, height: h - inset*2)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func corner(_ x: CGFloat, _ y: CGFloat, rotation: Double) -> some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: length))
            p.addLine(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: length, y: 0))
        }
        .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .square))
        .frame(width: length, height: length)
        .rotationEffect(.degrees(rotation), anchor: .topLeading)
        .position(x: x + (rotation == 90 || rotation == 180 ? length : 0),
                  y: y + (rotation == 180 || rotation == 270 ? length : 0))
        .shadow(color: color.opacity(0.7), radius: 3)
    }
}
