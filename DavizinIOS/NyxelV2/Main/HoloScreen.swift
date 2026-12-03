import SwiftUI
import SceneKit

struct HoloScreen: View {
    @State private var selected: Int = 0
    private var holos: [MockData.Mode] { MockData.modes.filter { $0.category == .hologram } }

    var body: some View {
        VStack(spacing: 14) {
            headerRow

            // Preview 3D central estilo Jarvis — rotación continua + tarjeta flotante
            HoloPreview3D(hologram: holos[selected])
                .frame(height: 280)

            thumbRow

            PreparationKnob(label: "HOLO")

            Spacer().frame(height: 0)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
    }

    private var headerRow: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Rectangle().fill(NyxelPalette.accent).frame(width: 3, height: 14)
                    Text("HOLOGRAMA")
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .tracking(3)
                        .foregroundStyle(NyxelPalette.textPrimary)
                }
                Text(holos[selected].name)
                    .font(.system(size: 24, weight: .heavy, design: .rounded))
                    .foregroundStyle(NyxelPalette.textPrimary)
                    .padding(.leading, 11)
            }
            Spacer()
            NyxelPill(text: holos[selected].tier.displayName.uppercased(), icon: "star.fill", color: holos[selected].tier.color)
        }
    }

    private var thumbRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(Array(holos.enumerated()), id: \.offset) { (i, h) in
                    Button {
                        UIImpactFeedbackGenerator(style: .light).impactOccurred()
                        withAnimation(.spring(response: 0.35)) { selected = i }
                    } label: {
                        thumbCard(h, selected: i == selected)
                    }
                }
            }
            .padding(.horizontal, 2)
        }
    }

    private func thumbCard(_ h: MockData.Mode, selected: Bool) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: colorsFor(h), startPoint: .topLeading, endPoint: .bottomTrailing))
            RoundedRectangle(cornerRadius: 12)
                .fill(.black.opacity(0.25))
            VStack {
                Spacer()
                Text(h.name.uppercased())
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .tracking(1.5)
                    .foregroundStyle(.white)
                    .shadow(radius: 2)
                    .padding(.bottom, 6)
            }
        }
        .frame(width: 72, height: 54)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(selected ? NyxelPalette.accent : .white.opacity(0.3), lineWidth: selected ? 2 : 1)
        )
        .shadow(color: selected ? colorsFor(h).first!.opacity(0.6) : .clear, radius: 10)
        .scaleEffect(selected ? 1.05 : 1.0)
    }

    private func colorsFor(_ h: MockData.Mode) -> [Color] {
        switch h.id {
        case "holo-rgb": return [Color(hex: 0xFF0088), Color(hex: 0x8800FF), Color(hex: 0x00D4FF)]
        case "holo-wz":  return [Color(hex: 0xFFB800), Color(hex: 0xFF5500), Color(hex: 0x880033)]
        case "holo-jay": return [Color(hex: 0x00FF88), Color(hex: 0x00D4FF), Color(hex: 0x0088CC)]
        default: return [NyxelPalette.accent, NyxelPalette.accentDeep]
        }
    }
}

/// Preview "3D" simulado con SceneKit — un cubo que rota mostrando los colores
/// del holograma. Cuando tengamos el modelo real de la IPA, cambiamos a .obj/.glb.
struct HoloPreview3D: View {
    let hologram: MockData.Mode

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 24)
                .fill(NyxelPalette.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .stroke(NyxelPalette.border, lineWidth: 1)
                )

            // Grid de blueprint dentro del card
            BlueprintGrid(step: 20, color: NyxelPalette.accent.opacity(0.08))
                .mask(RoundedRectangle(cornerRadius: 24))

            // El SceneKit view
            SceneKitHoloView(colors: colorsFor(hologram))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(20)

            // Esquinas HUD estilo mira
            VStack {
                HStack {
                    hudCorner(rotation: 0); Spacer(); hudCorner(rotation: 90)
                }
                Spacer()
                HStack {
                    hudCorner(rotation: 270); Spacer(); hudCorner(rotation: 180)
                }
            }
            .padding(12)

            // Overlay info en la esquina
            VStack {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("SHADER ·  RGB PIPELINE")
                            .font(.system(size: 9, weight: .heavy, design: .monospaced))
                            .tracking(2)
                            .foregroundStyle(NyxelPalette.accent)
                        Text(hologram.description)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(NyxelPalette.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer()
                }
                Spacer()
                HStack(spacing: 6) {
                    Circle().fill(NyxelPalette.success).frame(width: 6, height: 6).shadow(color: NyxelPalette.success, radius: 4)
                    Text("PREVIEW LIVE")
                        .font(.system(size: 8, weight: .heavy, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(NyxelPalette.success)
                    Spacer()
                    Text("1486848 bytes").font(.system(size: 8, design: .monospaced)).foregroundStyle(NyxelPalette.textMuted)
                }
            }
            .padding(16)
        }
        .shadow(color: colorsFor(hologram).first!.opacity(0.4), radius: 24)
    }

    private func hudCorner(rotation: Double) -> some View {
        Path { p in
            p.move(to: CGPoint(x: 0, y: 14))
            p.addLine(to: CGPoint(x: 0, y: 0))
            p.addLine(to: CGPoint(x: 14, y: 0))
        }
        .stroke(NyxelPalette.accent, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
        .frame(width: 14, height: 14)
        .rotationEffect(.degrees(rotation))
        .shadow(color: NyxelPalette.accent, radius: 4)
    }

    private func colorsFor(_ h: MockData.Mode) -> [Color] {
        switch h.id {
        case "holo-rgb": return [Color(hex: 0xFF0088), Color(hex: 0x8800FF), Color(hex: 0x00D4FF)]
        case "holo-wz":  return [Color(hex: 0xFFB800), Color(hex: 0xFF5500), Color(hex: 0x880033)]
        case "holo-jay": return [Color(hex: 0x00FF88), Color(hex: 0x00D4FF), Color(hex: 0x0088CC)]
        default: return [NyxelPalette.accent, NyxelPalette.accentDeep]
        }
    }
}

/// SceneKit view con un objeto que rota mostrando los colores del holograma.
struct SceneKitHoloView: UIViewRepresentable {
    let colors: [Color]

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.allowsCameraControl = false
        view.autoenablesDefaultLighting = true
        view.antialiasingMode = .multisampling2X
        view.scene = buildScene()
        return view
    }

    func updateUIView(_ uiView: SCNView, context: Context) {
        uiView.scene = buildScene()
    }

    private func buildScene() -> SCNScene {
        let scene = SCNScene()

        // Figura: un octaedro (8 caras) que simula un holograma cristal
        let geom = SCNGeometry.octahedron(radius: 1.0)

        // Material glossy con color del holo
        let mat = SCNMaterial()
        mat.diffuse.contents = UIColor(colors.first ?? .white)
        mat.specular.contents = UIColor.white
        mat.metalness.contents = 0.9
        mat.roughness.contents = 0.1
        mat.lightingModel = .physicallyBased
        mat.emission.contents = UIColor(colors.first ?? .white).withAlphaComponent(0.4)
        geom.materials = [mat]

        let node = SCNNode(geometry: geom)
        scene.rootNode.addChildNode(node)

        // Rotación infinita
        let rotate = CABasicAnimation(keyPath: "rotation")
        rotate.fromValue = NSValue(scnVector4: SCNVector4(0, 1, 0.3, 0))
        rotate.toValue = NSValue(scnVector4: SCNVector4(0, 1, 0.3, Float.pi * 2))
        rotate.duration = 6
        rotate.repeatCount = .infinity
        node.addAnimation(rotate, forKey: "rotate")

        // Cámara
        let camera = SCNCamera()
        camera.fieldOfView = 40
        let camNode = SCNNode()
        camNode.camera = camera
        camNode.position = SCNVector3(0, 0, 4)
        scene.rootNode.addChildNode(camNode)

        // Luz tenue (ya hay autoLighting pero reforzamos con la del color)
        let light = SCNLight()
        light.type = .omni
        light.color = UIColor(colors[1 % colors.count])
        light.intensity = 1200
        let lightNode = SCNNode()
        lightNode.light = light
        lightNode.position = SCNVector3(-2, 2, 2)
        scene.rootNode.addChildNode(lightNode)

        return scene
    }
}

extension SCNGeometry {
    static func octahedron(radius: Float) -> SCNGeometry {
        let r = radius
        let verts: [SCNVector3] = [
            SCNVector3(0,  r, 0), SCNVector3(0, -r, 0),
            SCNVector3( r, 0, 0), SCNVector3(-r, 0, 0),
            SCNVector3(0, 0,  r), SCNVector3(0, 0, -r),
        ]
        let src = SCNGeometrySource(vertices: verts)
        let idx: [UInt16] = [
            0,2,4,  0,4,3,  0,3,5,  0,5,2,
            1,4,2,  1,3,4,  1,5,3,  1,2,5,
        ]
        let data = Data(bytes: idx, count: idx.count * MemoryLayout<UInt16>.size)
        let elem = SCNGeometryElement(data: data, primitiveType: .triangles,
                                      primitiveCount: 8, bytesPerIndex: 2)
        return SCNGeometry(sources: [src], elements: [elem])
    }
}
