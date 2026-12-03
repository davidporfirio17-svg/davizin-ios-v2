import SwiftUI

/// Pantalla de arranque estilo JarvisBootView. Un HUD técnico que escribe
/// líneas de "boot" rápidas antes de abrir la app. Sensación "sistema vivo",
/// no una splash genérica.
struct BootView: View {
    let onFinished: () -> Void

    @State private var lines: [String] = []
    @State private var currentLine: String = ""
    @State private var ringProgress: Double = 0
    @State private var logoVisible: Bool = false

    private let bootSequence: [String] = [
        "[NX] kernel v2.0.0 — ARMv8-A",
        "[NX] mapeando Mach-O... OK",
        "[NX] abriendo IPC bridge... OK",
        "[NX] Secure Enclave — handshake... OK",
        "[NX] shield XOR descompuesto",
        "[NX] runtime guard arrancado",
        "[NX] MCM — container_query listo",
        "[NX] bad_query probe... ✓",
        "[NX] shaders delta cargado",
        "[NX] interfaz montada",
        "[NX] SISTEMA LISTO",
    ]

    var body: some View {
        ZStack {
            NyxelPalette.deep.ignoresSafeArea()
            BlueprintGrid().ignoresSafeArea()

            // Glow radial en el centro
            RadialGradient(
                colors: [NyxelPalette.accent.opacity(0.3), .clear],
                center: .center, startRadius: 0, endRadius: 280
            )
            .ignoresSafeArea()
            .opacity(logoVisible ? 1 : 0)

            VStack(spacing: 32) {
                Spacer()

                // Ring que carga
                ZStack {
                    Circle()
                        .stroke(NyxelPalette.accent.opacity(0.15), lineWidth: 2)
                        .frame(width: 170, height: 170)
                    Circle()
                        .trim(from: 0, to: ringProgress)
                        .stroke(
                            AngularGradient(
                                colors: [NyxelPalette.accent, NyxelPalette.accentHi, NyxelPalette.accent],
                                center: .center
                            ),
                            style: StrokeStyle(lineWidth: 2, lineCap: .round)
                        )
                        .frame(width: 170, height: 170)
                        .rotationEffect(.degrees(-90))
                        .shadow(color: NyxelPalette.accent, radius: 12)

                    // Hexágono central con bolt
                    ZStack {
                        hexagon
                            .fill(NyxelPalette.surface)
                        hexagon
                            .stroke(NyxelPalette.accent, lineWidth: 1.5)
                        Image(systemName: "bolt.horizontal.fill")
                            .font(.system(size: 36, weight: .black))
                            .foregroundStyle(
                                LinearGradient(colors: [NyxelPalette.accentHi, NyxelPalette.accent],
                                               startPoint: .top, endPoint: .bottom)
                            )
                            .shadow(color: NyxelPalette.accent, radius: 10)
                    }
                    .frame(width: 100, height: 100)
                    .scaleEffect(logoVisible ? 1 : 0.5)
                    .opacity(logoVisible ? 1 : 0)
                }

                VStack(spacing: 6) {
                    Text("NYXEL")
                        .font(.system(size: 44, weight: .black, design: .rounded))
                        .tracking(14)
                        .foregroundStyle(NyxelPalette.textPrimary)
                        .shadow(color: NyxelPalette.accent, radius: 20)
                    Text("EXTERNAL  ·  v2.0")
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .tracking(6)
                        .foregroundStyle(NyxelPalette.accent)
                }
                .opacity(logoVisible ? 1 : 0)

                Spacer()

                // Terminal de boot
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(lines.indices, id: \.self) { i in
                        Text(lines[i])
                            .font(.system(size: 10, weight: .regular, design: .monospaced))
                            .foregroundStyle(
                                i == lines.count - 1 ? NyxelPalette.accent : NyxelPalette.textMuted
                            )
                    }
                    HStack(spacing: 0) {
                        Text(currentLine)
                            .font(.system(size: 10, weight: .regular, design: .monospaced))
                            .foregroundStyle(NyxelPalette.accent)
                        Rectangle()
                            .fill(NyxelPalette.accent)
                            .frame(width: 6, height: 11)
                            .opacity(0.8)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(NyxelPalette.surface.opacity(0.8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(NyxelPalette.border, lineWidth: 1)
                        )
                )
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .onAppear(perform: runBootSequence)
    }

    private var hexagon: some Shape {
        HexagonShape()
    }

    private func runBootSequence() {
        withAnimation(.easeInOut(duration: 0.6)) { logoVisible = true }
        withAnimation(.easeInOut(duration: 3.0)) { ringProgress = 1.0 }

        for (i, line) in bootSequence.enumerated() {
            let base = Double(i) * 0.28 + 0.3
            typeLine(line, at: base)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.3) {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            onFinished()
        }
    }

    private func typeLine(_ line: String, at startTime: Double) {
        for (i, char) in line.enumerated() {
            let delay = startTime + Double(i) * 0.008
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                currentLine += String(char)
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + startTime + Double(line.count) * 0.008 + 0.05) {
            lines.append(currentLine)
            currentLine = ""
        }
    }
}

struct HexagonShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let cx = rect.midX, cy = rect.midY
        let r = min(rect.width, rect.height) / 2
        for i in 0..<6 {
            let angle = Double(i) * .pi / 3 - .pi / 2
            let x = cx + r * CGFloat(cos(angle))
            let y = cy + r * CGFloat(sin(angle))
            if i == 0 { path.move(to: CGPoint(x: x, y: y)) }
            else { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        path.closeSubpath()
        return path
    }
}
