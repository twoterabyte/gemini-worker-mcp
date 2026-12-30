import Foundation

@_silgen_name("GWFrpStart")
func gwFrpStart(_ configPath: UnsafePointer<CChar>) -> UnsafeMutablePointer<CChar>?

@_silgen_name("GWFrpStop")
func gwFrpStop()

@_silgen_name("GWFrpRunning")
func gwFrpRunning() -> Int32

@_silgen_name("GWFrpLastError")
func gwFrpLastError() -> UnsafeMutablePointer<CChar>?

@_silgen_name("GWFrpFree")
func gwFrpFree(_ ptr: UnsafeMutablePointer<CChar>?)

enum FRPEmbeddedClient {
  static func start(configPath: String) throws {
    let errPtr: UnsafeMutablePointer<CChar>? = configPath.withCString { gwFrpStart($0) }
    if let errPtr {
      let message = String(cString: errPtr)
      gwFrpFree(errPtr)
      throw Problem(message.isEmpty ? "Failed to start embedded FRP client." : message)
    }
  }

  static func stop() {
    gwFrpStop()
  }

  static var isRunning: Bool {
    gwFrpRunning() != 0
  }

  static var lastError: String {
    guard let errPtr = gwFrpLastError() else { return "" }
    let message = String(cString: errPtr)
    gwFrpFree(errPtr)
    return message
  }
}
