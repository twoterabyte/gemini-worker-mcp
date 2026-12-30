import Darwin
import Foundation

// MARK: - Decoupled FRP tunnel (official frpc/frps protocol, no reimplementation)

enum FRPTunnelNotification {
  static let reload = Notification.Name("io.github.ginhoor.gemini-worker.frp.reload")
}

struct FRPTunnelConfig: Codable, Equatable {
  var enabled: Bool
  var serverAddr: String
  var serverPort: Int
  var authToken: String
  var localPort: Int
  var remotePort: Int
  var frpcPath: String
  var startMCPHTTP: Bool
  var proxyName: String
  var proxyEnabled: Bool
  var proxyType: String
  var proxyHost: String
  var proxyPort: Int
  var proxyUser: String
  var proxyPassword: String
  var tlsVerifyDomainCert: Bool
  var tlsCertFile: String
  var tlsKeyFile: String

  static let proxyTypes = ["http", "socks5"]

  static let `default` = FRPTunnelConfig(
    enabled: false,
    serverAddr: "",
    serverPort: 7000,
    authToken: "",
    localPort: 18488,
    remotePort: 18488,
    frpcPath: "",
    startMCPHTTP: true,
    proxyName: "gemini-worker-mcp",
    proxyEnabled: false,
    proxyType: "http",
    proxyHost: "127.0.0.1",
    proxyPort: 7890,
    proxyUser: "",
    proxyPassword: "",
    tlsVerifyDomainCert: false,
    tlsCertFile: "",
    tlsKeyFile: ""
  )

  enum CodingKeys: String, CodingKey {
    case enabled
    case serverAddr = "server_addr"
    case serverPort = "server_port"
    case authToken = "auth_token"
    case localPort = "local_port"
    case remotePort = "remote_port"
    case frpcPath = "frpc_path"
    case startMCPHTTP = "start_mcp_http"
    case proxyName = "proxy_name"
    case proxyEnabled = "proxy_enabled"
    case proxyType = "proxy_type"
    case proxyHost = "proxy_host"
    case proxyPort = "proxy_port"
    case proxyUser = "proxy_user"
    case proxyPassword = "proxy_password"
    case tlsVerifyDomainCert = "tls_verify_domain_cert"
    case tlsCertFile = "tls_cert_file"
    case tlsKeyFile = "tls_key_file"
  }

  init(
    enabled: Bool,
    serverAddr: String,
    serverPort: Int,
    authToken: String,
    localPort: Int,
    remotePort: Int,
    frpcPath: String,
    startMCPHTTP: Bool,
    proxyName: String,
    proxyEnabled: Bool = false,
    proxyType: String = "http",
    proxyHost: String = "127.0.0.1",
    proxyPort: Int = 7890,
    proxyUser: String = "",
    proxyPassword: String = "",
    tlsVerifyDomainCert: Bool = false,
    tlsCertFile: String = "",
    tlsKeyFile: String = ""
  ) {
    self.enabled = enabled
    self.serverAddr = serverAddr
    self.serverPort = serverPort
    self.authToken = authToken
    self.localPort = localPort
    self.remotePort = remotePort
    self.frpcPath = frpcPath
    self.startMCPHTTP = startMCPHTTP
    self.proxyName = proxyName
    self.proxyEnabled = proxyEnabled
    self.proxyType = proxyType
    self.proxyHost = proxyHost
    self.proxyPort = proxyPort
    self.proxyUser = proxyUser
    self.proxyPassword = proxyPassword
    self.tlsVerifyDomainCert = tlsVerifyDomainCert
    self.tlsCertFile = tlsCertFile
    self.tlsKeyFile = tlsKeyFile
  }

  init(from decoder: Decoder) throws {
    let c = try decoder.container(keyedBy: CodingKeys.self)
    enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? false
    serverAddr = try c.decodeIfPresent(String.self, forKey: .serverAddr) ?? ""
    serverPort = try c.decodeIfPresent(Int.self, forKey: .serverPort) ?? 7000
    authToken = try c.decodeIfPresent(String.self, forKey: .authToken) ?? ""
    localPort = try c.decodeIfPresent(Int.self, forKey: .localPort) ?? 18488
    remotePort = try c.decodeIfPresent(Int.self, forKey: .remotePort) ?? 18488
    frpcPath = try c.decodeIfPresent(String.self, forKey: .frpcPath) ?? ""
    startMCPHTTP = try c.decodeIfPresent(Bool.self, forKey: .startMCPHTTP) ?? true
    proxyName = try c.decodeIfPresent(String.self, forKey: .proxyName) ?? "gemini-worker-mcp"
    proxyEnabled = try c.decodeIfPresent(Bool.self, forKey: .proxyEnabled) ?? false
    proxyType = try c.decodeIfPresent(String.self, forKey: .proxyType) ?? "http"
    proxyHost = try c.decodeIfPresent(String.self, forKey: .proxyHost) ?? "127.0.0.1"
    proxyPort = try c.decodeIfPresent(Int.self, forKey: .proxyPort) ?? 7890
    proxyUser = try c.decodeIfPresent(String.self, forKey: .proxyUser) ?? ""
    proxyPassword = try c.decodeIfPresent(String.self, forKey: .proxyPassword) ?? ""
    tlsVerifyDomainCert = try c.decodeIfPresent(Bool.self, forKey: .tlsVerifyDomainCert) ?? false
    tlsCertFile = try c.decodeIfPresent(String.self, forKey: .tlsCertFile) ?? ""
    tlsKeyFile = try c.decodeIfPresent(String.self, forKey: .tlsKeyFile) ?? ""
  }

  func normalized() -> FRPTunnelConfig {
    var copy = self
    copy.serverAddr = serverAddr.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.authToken = authToken.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.frpcPath = frpcPath.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.proxyName = proxyName.trimmingCharacters(in: .whitespacesAndNewlines)
    if copy.proxyName.isEmpty { copy.proxyName = "gemini-worker-mcp" }
    copy.proxyType = proxyType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    copy.proxyHost = proxyHost.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.proxyUser = proxyUser.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.tlsCertFile = tlsCertFile.trimmingCharacters(in: .whitespacesAndNewlines)
    copy.tlsKeyFile = tlsKeyFile.trimmingCharacters(in: .whitespacesAndNewlines)
    return copy
  }

  static func defaultCertFile(for domain: String) -> String {
    "/etc/letsencrypt/live/\(domain)/fullchain.pem"
  }

  static func defaultKeyFile(for domain: String) -> String {
    "/etc/letsencrypt/live/\(domain)/privkey.pem"
  }

  func looksLikeDomain(_ value: String) -> Bool {
    let host = value.trimmingCharacters(in: .whitespacesAndNewlines)
    if host.isEmpty || host.contains(":") { return false }
    if host.range(of: #"^\d{1,3}(\.\d{1,3}){3}$"#, options: .regularExpression) != nil {
      return false
    }
    return host.contains(".")
  }

  func proxyURL() throws -> String? {
    let cfg = normalized()
    guard cfg.proxyEnabled else { return nil }
    guard Self.proxyTypes.contains(cfg.proxyType) else {
      throw Problem("Proxy type must be http or socks5.")
    }
    try Self.validatePort(cfg.proxyPort, name: "proxy_port")
    if cfg.proxyHost.isEmpty
      || cfg.proxyHost.range(of: #"^[A-Za-z0-9._:-]{1,253}$"#, options: .regularExpression) == nil
    {
      throw Problem("Invalid proxy host.")
    }
    if cfg.proxyUser.contains(where: { $0.isNewline || $0 == "\0" })
      || cfg.proxyPassword.contains(where: { $0.isNewline || $0 == "\0" })
    {
      throw Problem("Proxy username or password cannot contain newlines.")
    }
    var userinfo = ""
    if !cfg.proxyUser.isEmpty {
      let user = Self.encodeProxyUserinfo(cfg.proxyUser)
      if cfg.proxyPassword.isEmpty {
        userinfo = "\(user)@"
      } else {
        userinfo = "\(user):\(Self.encodeProxyUserinfo(cfg.proxyPassword))@"
      }
    } else if !cfg.proxyPassword.isEmpty {
      throw Problem("Proxy password requires a username.")
    }
    return "\(cfg.proxyType)://\(userinfo)\(cfg.proxyHost):\(cfg.proxyPort)"
  }

  private static func encodeProxyUserinfo(_ raw: String) -> String {
    var allowed = CharacterSet.urlUserAllowed
    allowed.remove(charactersIn: ":@/?#[]")
    return raw.addingPercentEncoding(withAllowedCharacters: allowed) ?? raw
  }

  func validate(requireReady: Bool) throws {
    let cfg = normalized()
    try Self.validatePort(cfg.serverPort, name: "server_port")
    try Self.validatePort(cfg.localPort, name: "local_port")
    try Self.validatePort(cfg.remotePort, name: "remote_port")
    if !cfg.proxyName.isEmpty,
      cfg.proxyName.range(of: #"^[A-Za-z0-9._-]{1,64}$"#, options: .regularExpression) == nil
    {
      throw Problem("Invalid proxy_name. Use letters, digits, '.', '_' or '-'.")
    }
    if !cfg.frpcPath.isEmpty, cfg.frpcPath.contains("\0") {
      throw Problem("Invalid frpc_path.")
    }
    guard requireReady || cfg.enabled else { return }
    if cfg.serverAddr.isEmpty {
      throw Problem("FRP server address is required.")
    }
    if cfg.serverAddr.range(of: #"^[A-Za-z0-9._:-]{1,253}$"#, options: .regularExpression) == nil {
      throw Problem("Invalid FRP server address.")
    }
    if cfg.authToken.count < 8 || cfg.authToken.count > 256 {
      throw Problem("FRP auth token must be 8 to 256 characters.")
    }
    if cfg.authToken.contains(where: { $0.isNewline || $0 == "\0" }) {
      throw Problem("FRP auth token cannot contain newlines.")
    }
    _ = try cfg.proxyURL()
    if cfg.tlsVerifyDomainCert {
      if !cfg.looksLikeDomain(cfg.serverAddr) {
        throw Problem("Domain certificate verification requires a domain name, not an IP.")
      }
      try Self.validateCertPath(cfg.tlsCertFile, name: "tls_cert_file")
      try Self.validateCertPath(cfg.tlsKeyFile, name: "tls_key_file")
    }
  }

  private static func validateCertPath(_ path: String, name: String) throws {
    if path.isEmpty || !path.hasPrefix("/") || path.contains("\0") || path.contains("\n") {
      throw Problem("Invalid \(name). Use an absolute path on the CVM.")
    }
  }

  private static func validatePort(_ port: Int, name: String) throws {
    guard (1...65535).contains(port) else {
      throw Problem("Invalid \(name): \(port)")
    }
  }
}

enum FRPTunnelStore {
  static func configURL(in dataDir: URL) -> URL {
    dataDir.appendingPathComponent("frp-tunnel.json")
  }

  static func clientTOMLURL(in dataDir: URL) -> URL {
    dataDir.appendingPathComponent("frpc.toml")
  }

  static func serverTOMLURL(in dataDir: URL) -> URL {
    dataDir.appendingPathComponent("frps.toml")
  }

  static func logURL(in dataDir: URL) -> URL {
    dataDir.appendingPathComponent("frp-tunnel.log")
  }

  static func statusURL(in dataDir: URL) -> URL {
    dataDir.appendingPathComponent("frp-tunnel-status.json")
  }

  static func load(in dataDir: URL) throws -> FRPTunnelConfig {
    let url = configURL(in: dataDir)
    guard FileManager.default.fileExists(atPath: url.path) else { return .default }
    let data = try Data(contentsOf: url)
    return try JSONDecoder().decode(FRPTunnelConfig.self, from: data).normalized()
  }

  static func save(_ config: FRPTunnelConfig, in dataDir: URL) throws {
    let cfg = config.normalized()
    try cfg.validate(requireReady: cfg.enabled)
    let fm = FileManager.default
    try fm.createDirectory(
      at: dataDir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    var data = try encoder.encode(cfg)
    data.append(0x0A)
    let url = configURL(in: dataDir)
    try data.write(to: url, options: .atomic)
    try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
  }

  static func writePrivateFile(_ text: String, to url: URL) throws {
    let fm = FileManager.default
    try fm.createDirectory(
      at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
      attributes: [.posixPermissions: 0o700])
    try text.write(to: url, atomically: true, encoding: .utf8)
    try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
  }
}

enum FRPConfigRenderer {
  static func tomlString(_ raw: String) -> String {
    var out = "\""
    for ch in raw {
      switch ch {
      case "\\": out += "\\\\"
      case "\"": out += "\\\""
      case "\n": out += "\\n"
      case "\r": out += "\\r"
      case "\t": out += "\\t"
      default: out.append(ch)
      }
    }
    out += "\""
    return out
  }

  static func clientTOML(_ config: FRPTunnelConfig, logPath: String) -> String {
    let cfg = config.normalized()
    var lines = [
      "# Generated by Gemini Worker. Official frpc TOML; do not edit by hand.",
      "serverAddr = \(tomlString(cfg.serverAddr))",
      "serverPort = \(cfg.serverPort)",
      "auth.method = \"token\"",
      "auth.token = \(tomlString(cfg.authToken))",
      "loginFailExit = false",
      "transport.protocol = \"tcp\"",
      "transport.tls.enable = true",
    ]
    if let url = try? cfg.proxyURL() {
      lines.append("transport.proxyURL = \(tomlString(url))")
    }
    if cfg.tlsVerifyDomainCert {
      lines.append("transport.tls.useSystemCa = true")
      lines.append("transport.tls.serverName = \(tomlString(cfg.serverAddr))")
    }
    lines.append(contentsOf: [
      "log.to = \(tomlString(logPath))",
      "log.level = \"info\"",
      "log.maxDays = 3",
      "",
      "[[proxies]]",
      "name = \(tomlString(cfg.proxyName))",
      "type = \"tcp\"",
      "localIP = \"127.0.0.1\"",
      "localPort = \(cfg.localPort)",
      "remotePort = \(cfg.remotePort)",
      "",
    ])
    return lines.joined(separator: "\n")
  }

  static func serverTOML(_ config: FRPTunnelConfig) -> String {
    let cfg = config.normalized()
    var lines = [
      "# Generated by Gemini Worker. Official frps TOML; run this on the CVM.",
      "bindAddr = \"0.0.0.0\"",
      "bindPort = \(cfg.serverPort)",
      "proxyBindAddr = \"127.0.0.1\"",
      "auth.method = \"token\"",
      "auth.token = \(tomlString(cfg.authToken))",
    ]
    if cfg.tlsVerifyDomainCert {
      lines.append("transport.tls.force = true")
      lines.append("transport.tls.certFile = \(tomlString(cfg.tlsCertFile))")
      lines.append("transport.tls.keyFile = \(tomlString(cfg.tlsKeyFile))")
    } else {
      lines.append("transport.tls.force = false")
    }
    lines.append("")
    return lines.joined(separator: "\n")
  }

  static func randomToken() throws -> String {
    "gwfrp_" + RemoteMCPSecurity.hexString(try RemoteMCPSecurity.randomBytes(24))
  }

}

enum FRPLoopback {
  static func portIsOpen(_ port: Int) -> Bool {
    guard (1...65535).contains(port) else { return false }
    let fd = socket(AF_INET, SOCK_STREAM, 0)
    guard fd >= 0 else { return false }
    defer { close(fd) }
    var timeout = timeval(tv_sec: 0, tv_usec: 200_000)
    _ = setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
    var addr = sockaddr_in()
    addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = UInt16(port).bigEndian
    guard inet_pton(AF_INET, "127.0.0.1", &addr.sin_addr) == 1 else { return false }
    let rc = withUnsafePointer(to: &addr) { ptr -> Int32 in
      ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        Darwin.connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
      }
    }
    return rc == 0
  }
}

struct FRPTunnelStatus: Equatable {
  var state: String
  var message: String
  var frpcPath: String
  var frpcPID: Int32
  var mcpHTTPOwned: Bool
  var mcpHTTPListening: Bool
  var localPort: Int
  var remotePort: Int
  var updatedAt: Double

  func asJSON() -> [String: Any] {
    [
      "state": state,
      "message": message,
      "frpc_path": frpcPath,
      "frpc_pid": Int(frpcPID),
      "mcp_http_owned": mcpHTTPOwned,
      "mcp_http_listening": mcpHTTPListening,
      "local_port": localPort,
      "remote_port": remotePort,
      "updated_at": updatedAt,
    ]
  }
}

final class FRPTunnelRuntime {
  static let shared = FRPTunnelRuntime()

  private let lock = NSLock()
  private var dataDir: URL = WorkerPaths.data
  private var configURL: URL = WorkerPaths.config
  private var mcpServer: RemoteMCPHTTPServer?
  private var mcpOwned = false
  private var clientStarted = false
  private var stopping = false
  private var restartWork: DispatchWorkItem?
  private var generation = 0
  private var lastStatus = FRPTunnelStatus(
    state: "stopped", message: "", frpcPath: "", frpcPID: 0, mcpHTTPOwned: false,
    mcpHTTPListening: false, localPort: 18488, remotePort: 18488, updatedAt: 0)
  private var observing = false

  func configure(dataDir: URL, configURL: URL) {
    lock.lock()
    self.dataDir = dataDir
    self.configURL = configURL
    lock.unlock()
  }

  func attachMenuBar(
    dataDir: URL = WorkerPaths.data, configURL: URL = WorkerPaths.config
  ) {
    configure(dataDir: dataDir, configURL: configURL)
    lock.lock()
    let shouldObserve = !observing
    observing = true
    lock.unlock()
    if shouldObserve {
      DistributedNotificationCenter.default().addObserver(
        forName: FRPTunnelNotification.reload, object: nil, queue: nil
      ) { [weak self] _ in
        self?.applySavedConfig()
      }
    }
    applySavedConfig()
  }

  func applySavedConfig() {
    do {
      let cfg = try FRPTunnelStore.load(in: currentDataDir())
      if cfg.enabled {
        try start(config: cfg)
      } else {
        stop(message: "disabled")
      }
    } catch let e as Problem {
      publish(state: "error", message: e.message)
    } catch {
      publish(state: "error", message: error.localizedDescription)
    }
  }

  func start(config: FRPTunnelConfig) throws {
    let cfg = config.normalized()
    try cfg.validate(requireReady: true)
    let dir = currentDataDir()
    try FRPTunnelStore.save(cfg, in: dir)

    lock.lock()
    stopping = false
    generation += 1
    let gen = generation
    restartWork?.cancel()
    restartWork = nil
    lock.unlock()

    stopFRPC()
    try ensureMCPHTTP(config: cfg, dataDir: dir)
    try launchFRPC(config: cfg, dataDir: dir, generation: gen)
  }

  func stop(message: String = "stopped") {
    lock.lock()
    stopping = true
    generation += 1
    restartWork?.cancel()
    restartWork = nil
    lock.unlock()
    stopFRPC()
    stopOwnedMCPHTTP()
    publish(state: "stopped", message: message)
  }

  func snapshot() -> FRPTunnelStatus {
    lock.lock()
    defer { lock.unlock() }
    var status = lastStatus
    status.mcpHTTPListening = FRPLoopback.portIsOpen(status.localPort)
    if FRPEmbeddedClient.isRunning {
      status.frpcPath = "embedded"
      status.frpcPID = 0
      if status.state != "error" { status.state = "running" }
    } else if status.state == "running" {
      status.state = stopping ? "stopped" : "starting"
      status.frpcPID = 0
      let err = FRPEmbeddedClient.lastError
      if !err.isEmpty { status.message = err }
    }
    return status
  }

  func currentDataDir() -> URL {
    lock.lock()
    defer { lock.unlock() }
    return dataDir
  }

  private func currentConfigURL() -> URL {
    lock.lock()
    defer { lock.unlock() }
    return configURL
  }

  private func ensureMCPHTTP(config: FRPTunnelConfig, dataDir: URL) throws {
    if FRPLoopback.portIsOpen(config.localPort) {
      lock.lock()
      mcpOwned = false
      lock.unlock()
      return
    }
    guard config.startMCPHTTP else {
      throw Problem(
        "Local MCP HTTP is not listening on 127.0.0.1:\(config.localPort). Enable auto-start in Settings."
      )
    }
    _ = try RemoteMCPConfigStore.loadOrInit(in: dataDir)
    var opts = RemoteMCPServerOptions()
    opts.host = "127.0.0.1"
    opts.port = UInt16(config.localPort)
    opts.idleTimeoutSeconds = 0
    let client = WorkerClient(
      dataDir: dataDir, configURL: currentConfigURL(), allowLaunch: false)
    let server = try RemoteMCPHTTPServer(client: client, options: opts)
    try server.start()
    let queue = DispatchQueue(label: "GeminiWorker.frp-mcp-http")
    queue.async { server.serveLoop() }
    lock.lock()
    mcpServer = server
    mcpOwned = true
    lock.unlock()
    for _ in 0..<20 {
      if FRPLoopback.portIsOpen(config.localPort) { return }
      Thread.sleep(forTimeInterval: 0.05)
    }
    throw Problem("Timed out waiting for local MCP HTTP on 127.0.0.1:\(config.localPort)")
  }

  private func launchFRPC(config: FRPTunnelConfig, dataDir: URL, generation gen: Int) throws {
    let logPath = FRPTunnelStore.logURL(in: dataDir).path
    let toml = FRPConfigRenderer.clientTOML(config, logPath: logPath)
    let tomlURL = FRPTunnelStore.clientTOMLURL(in: dataDir)
    try FRPTunnelStore.writePrivateFile(toml, to: tomlURL)
    try FRPTunnelStore.writePrivateFile(
      FRPConfigRenderer.serverTOML(config), to: FRPTunnelStore.serverTOMLURL(in: dataDir))

    if !FileManager.default.fileExists(atPath: logPath) {
      FileManager.default.createFile(
        atPath: logPath, contents: nil, attributes: [.posixPermissions: 0o600])
    }
    try FRPEmbeddedClient.start(configPath: tomlURL.path)
    lock.lock()
    clientStarted = true
    lock.unlock()
    publish(
      state: "running",
      message: "embedded FRP client connecting toward \(config.serverAddr):\(config.serverPort)",
      frpcPath: "embedded",
      frpcPID: 0,
      localPort: config.localPort,
      remotePort: config.remotePort
    )
    scheduleClientWatch(generation: gen)
  }

  private func scheduleClientWatch(generation gen: Int) {
    let work = DispatchWorkItem { [weak self] in
      guard let self else { return }
      self.lock.lock()
      let active = !self.stopping && gen == self.generation && self.clientStarted
      self.lock.unlock()
      guard active else { return }
      if FRPEmbeddedClient.isRunning {
        self.scheduleClientWatch(generation: gen)
        return
      }
      let err = FRPEmbeddedClient.lastError
      self.publish(
        state: "starting",
        message: err.isEmpty ? "embedded FRP client stopped; reconnecting" : err,
        frpcPID: 0
      )
      do {
        let cfg = try FRPTunnelStore.load(in: self.currentDataDir())
        guard cfg.enabled else { return }
        try self.ensureMCPHTTP(config: cfg, dataDir: self.currentDataDir())
        try self.launchFRPC(config: cfg, dataDir: self.currentDataDir(), generation: gen)
      } catch let e as Problem {
        self.publish(state: "error", message: e.message)
      } catch {
        self.publish(state: "error", message: error.localizedDescription)
      }
    }
    lock.lock()
    restartWork?.cancel()
    restartWork = work
    lock.unlock()
    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 2.0, execute: work)
  }

  private func stopFRPC() {
    lock.lock()
    clientStarted = false
    lock.unlock()
    FRPEmbeddedClient.stop()
  }

  private func stopOwnedMCPHTTP() {
    lock.lock()
    let server = mcpOwned ? mcpServer : nil
    mcpServer = nil
    mcpOwned = false
    lock.unlock()
    server?.stop()
  }

  private func publish(
    state: String,
    message: String,
    frpcPath: String? = nil,
    frpcPID: Int32? = nil,
    localPort: Int? = nil,
    remotePort: Int? = nil
  ) {
    lock.lock()
    if let frpcPath { lastStatus.frpcPath = frpcPath }
    if let frpcPID { lastStatus.frpcPID = frpcPID }
    if let localPort { lastStatus.localPort = localPort }
    if let remotePort { lastStatus.remotePort = remotePort }
    lastStatus.state = state
    lastStatus.message = message
    lastStatus.mcpHTTPOwned = mcpOwned
    lastStatus.mcpHTTPListening = FRPLoopback.portIsOpen(lastStatus.localPort)
    lastStatus.updatedAt = Date().timeIntervalSince1970
    let status = lastStatus
    let dir = dataDir
    lock.unlock()
    if let data = try? JSONSerialization.data(withJSONObject: status.asJSON(), options: [.prettyPrinted, .sortedKeys])
    {
      try? FRPTunnelStore.writePrivateFile(String(decoding: data, as: UTF8.self) + "\n", to: FRPTunnelStore.statusURL(in: dir))
    }
  }
}

enum FRPTunnelCLI {
  static func run(_ args: [String]) throws -> Int32 {
    guard let sub = args.first else {
      throw CLIUsageError(
        "Usage: GeminiWorker frp <status|start|stop|serve|render-client|render-server|init-token>")
    }
    let dataDir = WorkerPaths.resolvedClientData()
    FRPTunnelRuntime.shared.configure(
      dataDir: dataDir, configURL: WorkerPaths.resolvedClientConfig())
    switch sub {
    case "status":
      try printJSON(statusPayload(dataDir: dataDir))
      return 0
    case "init-token":
      var cfg = try FRPTunnelStore.load(in: dataDir)
      cfg.authToken = try FRPConfigRenderer.randomToken()
      try FRPTunnelStore.save(cfg, in: dataDir)
      try printJSON(["auth_token": cfg.authToken, "config_path": FRPTunnelStore.configURL(in: dataDir).path])
      return 0
    case "render-client":
      let cfg = try FRPTunnelStore.load(in: dataDir)
      try cfg.validate(requireReady: true)
      let toml = FRPConfigRenderer.clientTOML(cfg, logPath: FRPTunnelStore.logURL(in: dataDir).path)
      try FRPTunnelStore.writePrivateFile(toml, to: FRPTunnelStore.clientTOMLURL(in: dataDir))
      print(toml, terminator: "")
      return 0
    case "render-server":
      let cfg = try FRPTunnelStore.load(in: dataDir)
      try cfg.validate(requireReady: true)
      let toml = FRPConfigRenderer.serverTOML(cfg)
      try FRPTunnelStore.writePrivateFile(toml, to: FRPTunnelStore.serverTOMLURL(in: dataDir))
      print(toml, terminator: "")
      return 0
    case "start":
      var cfg = try FRPTunnelStore.load(in: dataDir)
      cfg.enabled = true
      try FRPTunnelStore.save(cfg, in: dataDir)
      if menuBarIsRunning(dataDir: dataDir) {
        DistributedNotificationCenter.default().post(name: FRPTunnelNotification.reload, object: nil)
        try printJSON(["started": true, "owner": "menu-bar"])
        return 0
      }
      throw Problem(
        "Menu-bar app is not running. Launch Gemini Worker.app, or run `GeminiWorker frp serve`.")
    case "stop":
      var cfg = try FRPTunnelStore.load(in: dataDir)
      cfg.enabled = false
      try FRPTunnelStore.save(cfg, in: dataDir)
      if menuBarIsRunning(dataDir: dataDir) {
        DistributedNotificationCenter.default().post(name: FRPTunnelNotification.reload, object: nil)
      } else {
        FRPTunnelRuntime.shared.stop()
      }
      try printJSON(["stopped": true])
      return 0
    case "serve":
      if menuBarIsRunning(dataDir: dataDir) {
        throw Problem("Gemini Worker menu-bar app is running; enable the tunnel from Settings instead.")
      }
      var cfg = try FRPTunnelStore.load(in: dataDir)
      cfg.enabled = true
      try FRPTunnelRuntime.shared.start(config: cfg)
      fputs((try formatWorkerJSON(statusPayload(dataDir: dataDir), pretty: false)) + "\n", stderr)
      signal(SIGINT) { _ in
        FRPTunnelRuntime.shared.stop()
        _exit(130)
      }
      while true { Thread.sleep(forTimeInterval: 1) }
    default:
      throw CLIUsageError("Unknown frp subcommand '\(sub)'.")
    }
  }

  private static func menuBarIsRunning(dataDir: URL) -> Bool {
    let lockPath = dataDir.appendingPathComponent("runner.lock").path
    let fd = Darwin.open(lockPath, O_CREAT | O_RDWR | O_CLOEXEC, 0o600)
    guard fd >= 0 else { return false }
    let rc = flock(fd, LOCK_EX | LOCK_NB)
    let err = errno
    if rc == 0 {
      flock(fd, LOCK_UN)
      close(fd)
      return false
    }
    close(fd)
    return err == EWOULDBLOCK || err == EAGAIN
  }

  private static func statusPayload(dataDir: URL) throws -> [String: Any] {
    let cfg = try FRPTunnelStore.load(in: dataDir)
    var payload: [String: Any] = [
      "enabled": cfg.enabled,
      "server_addr": cfg.serverAddr,
      "server_port": cfg.serverPort,
      "local_port": cfg.localPort,
      "remote_port": cfg.remotePort,
      "start_mcp_http": cfg.startMCPHTTP,
      "token_configured": !cfg.authToken.isEmpty,
      "frpc_path": "embedded",
      "config_path": FRPTunnelStore.configURL(in: dataDir).path,
    ]
    let live = FRPTunnelRuntime.shared.snapshot()
    payload["runtime"] = live.asJSON()
    if let remote = try? RemoteMCPConfigStore.load(in: dataDir) {
      payload["mcp_local_url"] = "http://127.0.0.1:\(cfg.localPort)/\(remote.path_secret)/mcp"
      payload["mcp_cvm_url"] = "http://127.0.0.1:\(cfg.remotePort)/\(remote.path_secret)/mcp"
    }
    return payload
  }

  private static func printJSON(_ value: Any) throws {
    print(try formatWorkerJSON(value, pretty: true))
  }
}
