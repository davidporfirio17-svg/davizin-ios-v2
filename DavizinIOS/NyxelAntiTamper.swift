import Foundation
import Darwin
import MachO

/// Capa de defensa anti-tampering 100% local.
///
/// Objetivo: dificultar que alguien baje la IPA, le quite el check de Key y
/// la revenda. Se complementa con `NyxelBinaryIntegrity` y `NyxelKeyEntanglement`.
///
/// Importante: ninguna de estas defensas es infalible por sí sola. El valor viene
/// de **combinarlas** y de que varias degradan silenciosamente en lugar de
/// mostrar un error claro al atacante.
enum NyxelAntiTamper {

    /// Resultado de una verificación. `.pass` significa entorno confiable;
    /// `.suspect(reason)` significa que hay señales de debugger/hook/parcheo.
    enum Verdict {
        case pass
        case suspect(String)

        var isSuspect: Bool { if case .suspect = self { return true } else { return false } }
    }

    static func inspect() -> Verdict {
        if isBeingDebugged() { return .suspect("DBG-001") }
        if hasFridaSignature() { return .suspect("DBG-002") }
        if hasSuspiciousDyldImages() { return .suspect("DBG-003") }
        if hasDyldInsertLibraries() { return .suspect("DBG-004") }
        if hasFridaNamedPipe() { return .suspect("DBG-005") }
        if hasExceptionPortHijack() { return .suspect("DBG-006") }
        if hasSuspiciousFiles() { return .suspect("DBG-007") }
        if hasFridaThreads() { return .suspect("DBG-008") }
        return .pass
    }

    private static var monitorTimer: DispatchSourceTimer?

    /// Monitoreo continuo: re-inspecciona cada pocos segundos (no solo al
    /// arranque). Al primer indicio marca el runtime como manipulado y reporta
    /// el código al Worker para baneo remoto del UDID. Idempotente.
    static func startContinuousMonitoring(interval: TimeInterval = 7) {
        guard monitorTimer == nil else { return }
        let t = DispatchSource.makeTimerSource(queue: DispatchQueue.global(qos: .utility))
        t.schedule(deadline: .now() + interval, repeating: interval, leeway: .seconds(2))
        t.setEventHandler {
            if case .suspect(let code) = inspect() {
                NyxelRuntimeState.shared.markTampered(code: code)
                NyxelGuardNet.shared.reportTamper(code: code)
            }
        }
        monitorTimer = t
        t.resume()
    }

    /// Llama a `ptrace(PT_DENY_ATTACH)` para que iOS no permita engancharle un
    /// debugger. Debe llamarse LO ANTES POSIBLE en el ciclo de vida del app
    /// (dentro de `AppDelegate.application(_:didFinishLaunchingWithOptions:)`).
    static func denyPtraceAttach() {
        typealias PtraceFn = @convention(c) (Int32, pid_t, UnsafeMutableRawPointer?, Int32) -> Int32
        let PT_DENY_ATTACH: Int32 = 31
        let handle = dlopen(nil, RTLD_NOW)
        if let sym = dlsym(handle, "ptrace") {
            let ptraceFn = unsafeBitCast(sym, to: PtraceFn.self)
            _ = ptraceFn(PT_DENY_ATTACH, 0, nil, 0)
        }
    }

    // MARK: - Verificaciones individuales

    /// Detecta debugger vía `sysctl` (técnica estándar en iOS, documentada en
    /// Apple Technical Q&A 1361). `P_TRACED` = 0x00000800 (de `<sys/proc.h>`).
    private static func isBeingDebugged() -> Bool {
        var info = kinfo_proc()
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        var size = MemoryLayout<kinfo_proc>.size
        let junk = sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0)
        if junk != 0 { return false }
        let P_TRACED: Int32 = 0x00000800
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    /// Busca el puerto por defecto de Frida (27042) abierto en loopback.
    private static func hasFridaSignature() -> Bool {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = UInt16(27042).bigEndian
        addr.sin_addr.s_addr = UInt32(0x7F000001).bigEndian
        let r = withUnsafePointer(to: &addr) { ptr -> Int32 in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sap in
                connect(fd, sap, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return r == 0
    }

    private static func hasSuspiciousDyldImages() -> Bool {
        let needles = [
            "FridaGadget", "frida", "cynject", "libcycript",
            "SubstrateLoader", "MobileSubstrate", "SubstrateInserter",
            "SSLKillSwitch", "ssl-kill-switch", "flexdecrypt",
            "shadow.dylib", "Liberty", "A-Bypass", "FlyJB",
            "Choicy", "TweakInject", "ellekit", "substitute"
        ]
        let count = _dyld_image_count()
        for i in 0..<count {
            guard let raw = _dyld_get_image_name(i) else { continue }
            let name = String(cString: raw).lowercased()
            if needles.contains(where: { name.contains($0.lowercased()) }) {
                return true
            }
        }
        return false
    }

    private static func hasDyldInsertLibraries() -> Bool {
        getenv("DYLD_INSERT_LIBRARIES") != nil
    }

    private static func hasFridaNamedPipe() -> Bool {
        let pipes = ["/tmp/frida-", "/tmp/re.frida", "/tmp/frida.pipe"]
        for p in pipes {
            if access(p, F_OK) == 0 { return true }
            var buf = stat()
            if lstat(p, &buf) == 0 { return true }
        }
        return false
    }

    private static func hasExceptionPortHijack() -> Bool {
        var masks = exception_mask_t(0x3FFF)
        var ports = mach_port_t(MACH_PORT_NULL)
        var behaviors = exception_behavior_t(0)
        var flavors = thread_state_flavor_t(0)
        var count = mach_msg_type_number_t(1)
        let kr = withUnsafeMutablePointer(to: &masks) { mp in
            withUnsafeMutablePointer(to: &ports) { pp in
                withUnsafeMutablePointer(to: &behaviors) { bp in
                    withUnsafeMutablePointer(to: &flavors) { fp in
                        task_get_exception_ports(
                            mach_task_self_,
                            exception_mask_t(0x3FFF),
                            mp, &count, pp, bp, fp
                        )
                    }
                }
            }
        }
        if kr != KERN_SUCCESS { return false }
        return count > 0 && ports != mach_port_t(MACH_PORT_NULL)
    }

    /// Enumera los hilos del proceso y busca nombres típicos del runtime de
    /// Frida (`gum-js-loop`, `gmain`, `gdbus`, `pool-frida`). Es una señal fuerte:
    /// esos hilos solo existen si Frida está inyectado.
    private static func hasFridaThreads() -> Bool {
        var threads: thread_act_array_t?
        var count = mach_msg_type_number_t(0)
        guard task_threads(mach_task_self_, &threads, &count) == KERN_SUCCESS, let threads else { return false }
        defer {
            let raw = UnsafeRawPointer(threads)
            vm_deallocate(mach_task_self_, vm_address_t(UInt(bitPattern: raw)),
                          vm_size_t(Int(count) * MemoryLayout<thread_act_t>.stride))
        }
        let needles = ["gum-js-loop", "gmain", "gdbus", "pool-frida", "frida"]
        var buf = [CChar](repeating: 0, count: 256)
        for i in 0..<Int(count) {
            guard let pt = pthread_from_mach_thread_np(threads[i]) else { continue }
            if pthread_getname_np(pt, &buf, buf.count) == 0 {
                let name = String(cString: buf).lowercased()
                if !name.isEmpty, needles.contains(where: { name.contains($0) }) { return true }
            }
        }
        return false
    }

    private static func hasSuspiciousFiles() -> Bool {
        let paths = [
            "/Library/MobileSubstrate/MobileSubstrate.dylib",
            "/usr/lib/substrate",
            "/usr/lib/TweakInject",
            "/var/lib/dpkg/info",
            "/usr/sbin/frida-server",
            "/usr/bin/cycript"
        ]
        for p in paths {
            if FileManager.default.fileExists(atPath: p) { return true }
        }
        return false
    }
}
