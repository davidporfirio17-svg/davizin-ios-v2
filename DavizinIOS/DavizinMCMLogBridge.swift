import Foundation

// Puente para que los logs internos de DavizinMCM (blobswap, bad_query,
// worse_query, MCM leases, grants) salgan en el Log del app, no sólo en NSLog.
@_cdecl("DavizinMCMLogToSwiftStore")
func DavizinMCMLogToSwiftStore(_ msg: NSString) {
    NyxelLogStore.shared.append(.info, "MCM · " + (msg as String))
}
