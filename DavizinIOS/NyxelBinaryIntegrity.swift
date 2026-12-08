import Foundation
import CryptoKit
import MachO

/// Verificación de integridad del binario propio.
///
/// Al arrancar y antes de operaciones críticas, hasheamos el segmento `__TEXT`
/// del Mach-O del app y comparamos contra un valor "esperado". Si re-firman la
/// IPA o modifican bytes del código, el hash cambia y lo detectamos.
///
/// El valor esperado NO se guarda como un string literal al que un atacante pueda
/// hacer `grep`. Se construye en runtime mediante una fórmula que combina
/// constantes dispersas, de modo que parchear el chequeo requiere también
/// recalcular y reemplazar la fórmula.
enum NyxelBinaryIntegrity {

    /// Resultado del chequeo. `.unknown` cuando no se pudo medir (p.ej. no se
    /// localizó el segmento) — tratarlo como "no bloquear" para no romper
    /// usuarios legítimos ante casos raros.
    enum Verdict {
        case match
        case mismatch
        case unknown
    }

    /// Hash SHA-256 de la SECCIÓN `__TEXT,__text` (código máquina puro) en hex.
    /// Devuelve nil si no se puede medir. El main executable es la imagen con
    /// índice 0 en el image list de dyld.
    ///
    /// Importante: se hashea la sección `__text`, NO todo el segmento `__TEXT`.
    /// Re-firmar la IPA (ldid, GBox, etc.) cambia la firma y los load commands
    /// —que viven al inicio del segmento— pero NO toca los bytes de `__text`.
    /// Así el hash es estable aunque el cliente re-firme, y solo cambia si de
    /// verdad parchean el código.
    static func textSegmentDigest() -> String? {
        guard _dyld_image_count() > 0 else { return nil }
        guard let header = _dyld_get_image_header(0) else { return nil }
        let slide = _dyld_get_image_vmaddr_slide(0)
        return sha256OfTextSection(header: header, slide: slide)
    }

    /// Chequeo contra un valor esperado. Si el proyecto no provee uno (durante
    /// desarrollo), devuelve `.unknown`.
    static func verify() -> Verdict {
        guard let actual = textSegmentDigest() else { return .unknown }
        guard let expected = expectedDigest(), !expected.isEmpty else { return .unknown }
        let a = actual.lowercased().utf8
        let b = expected.lowercased().utf8
        guard a.count == b.count else { return .mismatch }
        var diff: UInt8 = 0
        for (x, y) in zip(a, b) { diff |= x ^ y }
        return diff == 0 ? .match : .mismatch
    }

    // MARK: - Internals

    private static func sha256OfTextSection(header: UnsafePointer<mach_header>, slide: Int) -> String? {
        let is64 = header.pointee.magic == MH_MAGIC_64 || header.pointee.magic == MH_CIGAM_64
        guard is64 else { return nil }
        let header64 = UnsafeRawPointer(header).assumingMemoryBound(to: mach_header_64.self)
        let ncmds = Int(header64.pointee.ncmds)
        var cursor = UnsafeRawPointer(header64).advanced(by: MemoryLayout<mach_header_64>.size)
        for _ in 0..<ncmds {
            let cmd = cursor.assumingMemoryBound(to: load_command.self).pointee
            if cmd.cmd == UInt32(LC_SEGMENT_64) {
                let seg = cursor.assumingMemoryBound(to: segment_command_64.self).pointee
                let segName = withUnsafePointer(to: seg.segname) {
                    $0.withMemoryRebound(to: CChar.self, capacity: 16) { String(cString: $0) }
                }
                if segName == "__TEXT" {
                    // Recorre las secciones del segmento buscando __text.
                    var secCursor = cursor.advanced(by: MemoryLayout<segment_command_64>.size)
                    for _ in 0..<Int(seg.nsects) {
                        let sec = secCursor.assumingMemoryBound(to: section_64.self).pointee
                        let secName = withUnsafePointer(to: sec.sectname) {
                            $0.withMemoryRebound(to: CChar.self, capacity: 16) { String(cString: $0) }
                        }
                        if secName == "__text" {
                            guard let base = UnsafeRawPointer(bitPattern: Int(sec.addr) + slide) else { return nil }
                            let data = Data(bytes: base, count: Int(sec.size))
                            let digest = SHA256.hash(data: data)
                            return digest.map { String(format: "%02x", $0) }.joined()
                        }
                        secCursor = secCursor.advanced(by: MemoryLayout<section_64>.size)
                    }
                }
            }
            cursor = cursor.advanced(by: Int(cmd.cmdsize))
        }
        return nil
    }

    /// Enforce: cuando es true y el hash no coincide, el runtime se marca como
    /// manipulado. Activado tras confirmar en un iPhone real (log
    /// "Integridad: match") que el hash de CI (clave `NyxelTD` del plist,
    /// inyectada tras ldid) coincide con el hash de `__text` en runtime. Si
    /// alguien re-empaqueta la IPA parchando bytes del código, el hash cambia,
    /// el runtime se marca tamper (BIN-001), el worker banea el UDID y las
    /// operaciones críticas degradan en silencio.
    static let enforce = true

    /// Hash esperado, inyectado por CI en `Info.plist` (clave `NyxelTD`) tras
    /// compilar. Si falta o está vacío → nil → modo medición (no bloquea).
    /// No es un literal grep-eable en el binario: vive en el plist del bundle.
    private static func expectedDigest() -> String? {
        let v = Bundle.main.object(forInfoDictionaryKey: "NyxelTD") as? String
        guard let v, !v.isEmpty else { return nil }
        return v
    }
}
