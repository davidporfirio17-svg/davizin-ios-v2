import SwiftUI

/// NyxelMark — logo animado estilo `JarvisMark` (circle + trim + angular
/// gradient rotando + blur + shadow + 3 anillos + hexágono central).
/// Jarvis lo usa en todos lados — es su "Y-wing" visual.
struct NyxelMark: View {
    var size: CGFloat = 94
    var showSparks: Bool = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0/30.0)) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let outer = size
            let mid   = size * 0.72
            let inner = size * 0.46

            ZStack {
                // halo radial
                Circle()
                    .fill(RadialGradient(
                        colors: [NyxelPalette.accent.opacity(0.4), .clear],
                        center: .center, startRadius: 2, endRadius: size * 0.9))
                    .blur(radius: 14)
                    .frame(width: outer * 1.6, height: outer * 1.6)

                // anillo exterior con trim giratorio (trim 0.0..0.8)
                Circle()
                    .trim(from: 0.0, to: 0.82)
                    .stroke(
                        AngularGradient(
                            colors: [
                                NyxelPalette.accent.opacity(0.0),
                                NyxelPalette.accent,
                                NyxelPalette.accentHi,
                                NyxelPalette.accent.opacity(0.0)
                            ],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(t * 36))
                    .frame(width: outer, height: outer)

                // anillo medio
                Circle()
                    .trim(from: 0.08, to: 0.72)
                    .stroke(
                        AngularGradient(
                            colors: [NyxelPalette.accentDeep, NyxelPalette.accentHi, NyxelPalette.accent.opacity(0)],
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 3])
                    )
                    .rotationEffect(.degrees(-t * 54))
                    .frame(width: mid, height: mid)

                // tick marks tipo radar
                ForEach(0..<24, id: \.self) { i in
                    let a = Double(i) * (360.0 / 24.0)
                    Rectangle()
                        .fill(NyxelPalette.accent.opacity(i % 6 == 0 ? 0.9 : 0.35))
                        .frame(width: 1, height: i % 6 == 0 ? 8 : 4)
                        .offset(y: -mid/2 + 1)
                        .rotationEffect(.degrees(a + t * 18))
                }

                // hexágono central con fill de gradiente vertical + stroke
                HexagonShape()
                    .fill(
                        LinearGradient(
                            colors: [NyxelPalette.surfaceTop, NyxelPalette.surface],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: inner, height: inner)
                HexagonShape()
                    .stroke(NyxelPalette.accent, lineWidth: 1.5)
                    .frame(width: inner, height: inner)
                    .shadow(color: NyxelPalette.accent.opacity(0.8), radius: 10)

                // stack de 3 capas al centro (nuestra versión del logo Jarvis)
                VStack(spacing: -size * 0.03) {
                    RoundedRectangle(cornerRadius: size * 0.06).fill(NyxelPalette.accent.opacity(0.85))
                        .frame(width: inner * 0.45, height: size * 0.09)
                    RoundedRectangle(cornerRadius: size * 0.06).fill(NyxelPalette.accentHi.opacity(0.95))
                        .frame(width: inner * 0.55, height: size * 0.12)
                    RoundedRectangle(cornerRadius: size * 0.06).fill(NyxelPalette.accentDeep)
                        .frame(width: inner * 0.45, height: size * 0.09)
                }

                // chispas orbitando
                if showSparks {
                    ForEach(0..<6, id: \.self) { i in
                        let a = t * 60 + Double(i) * 60
                        Circle()
                            .fill(NyxelPalette.accentHi)
                            .frame(width: 3, height: 3)
                            .shadow(color: NyxelPalette.accentHi, radius: 4)
                            .offset(y: -outer/2)
                            .rotationEffect(.degrees(a))
                    }
                }
            }
            .frame(width: outer, height: outer)
        }
    }
}
