import Foundation
import XCTest

@testable import GeminiWorkerCore

final class FRPTunnelTests: XCTestCase {
  private func makeTempDir() throws -> URL {
    let dir = FileManager.default.temporaryDirectory
      .appendingPathComponent("gw-frp-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
    return dir
  }

  func testDefaultConfigIsDisabledAndValidWhenOff() throws {
    let cfg = FRPTunnelConfig.default
    XCTAssertFalse(cfg.enabled)
    XCTAssertNoThrow(try cfg.validate(requireReady: false))
    XCTAssertThrowsError(try cfg.validate(requireReady: true))
  }

  func testRejectsPublicLookingInvalidAddressAndShortToken() throws {
    var cfg = FRPTunnelConfig.default
    cfg.serverAddr = "bad addr"
    cfg.authToken = "short"
    XCTAssertThrowsError(try cfg.validate(requireReady: true))
    cfg.serverAddr = "cvm.example"
    XCTAssertThrowsError(try cfg.validate(requireReady: true))
    cfg.authToken = "long-enough-token"
    XCTAssertNoThrow(try cfg.validate(requireReady: true))
  }

  func testClientAndServerTOMLReuseOfficialFRPFields() throws {
    var cfg = FRPTunnelConfig.default
    cfg.serverAddr = "203.0.113.10"
    cfg.authToken = "gwfrp_test_token_value"
    cfg.localPort = 18488
    cfg.remotePort = 18488
    let client = FRPConfigRenderer.clientTOML(cfg, logPath: "/tmp/frp-tunnel.log")
    XCTAssertTrue(client.contains("serverAddr = \"203.0.113.10\""))
    XCTAssertTrue(client.contains("serverPort = 7000"))
    XCTAssertTrue(client.contains("auth.method = \"token\""))
    XCTAssertTrue(client.contains("auth.token = \"gwfrp_test_token_value\""))
    XCTAssertTrue(client.contains("type = \"tcp\""))
    XCTAssertTrue(client.contains("localIP = \"127.0.0.1\""))
    XCTAssertTrue(client.contains("localPort = 18488"))
    XCTAssertTrue(client.contains("remotePort = 18488"))
    XCTAssertTrue(client.contains("loginFailExit = false"))
    XCTAssertFalse(client.contains("transport.proxyURL"))

    let server = FRPConfigRenderer.serverTOML(cfg)
    XCTAssertTrue(server.contains("bindPort = 7000"))
    XCTAssertTrue(server.contains("transport.tls.force = false"))
    XCTAssertTrue(server.contains("proxyBindAddr = \"127.0.0.1\""))
    XCTAssertTrue(server.contains("auth.token = \"gwfrp_test_token_value\""))
  }

  func testProxyURLIsWrittenOnlyWhenEnabled() throws {
    var cfg = FRPTunnelConfig.default
    cfg.serverAddr = "cvm.example"
    cfg.authToken = "long-enough-token"
    cfg.proxyEnabled = true
    cfg.proxyType = "socks5"
    cfg.proxyHost = "127.0.0.1"
    cfg.proxyPort = 7890
    cfg.proxyUser = "user name"
    cfg.proxyPassword = "p@ss:word"
    let url = try cfg.proxyURL()
    XCTAssertEqual(url, "socks5://user%20name:p%40ss%3Aword@127.0.0.1:7890")
    let client = FRPConfigRenderer.clientTOML(cfg, logPath: "/tmp/frp-tunnel.log")
    XCTAssertTrue(client.contains("transport.protocol = \"tcp\""))
    XCTAssertTrue(
      client.contains("transport.proxyURL = \"socks5://user%20name:p%40ss%3Aword@127.0.0.1:7890\""))
  }

  func testDomainCertificateTLSWritesOfficialFields() throws {
    var cfg = FRPTunnelConfig.default
    cfg.serverAddr = "frp.example.com"
    cfg.serverPort = 7443
    cfg.authToken = "long-enough-token"
    cfg.tlsVerifyDomainCert = true
    cfg.tlsCertFile = "/etc/letsencrypt/live/frp.example.com/fullchain.pem"
    cfg.tlsKeyFile = "/etc/letsencrypt/live/frp.example.com/privkey.pem"
    try cfg.validate(requireReady: true)
    let client = FRPConfigRenderer.clientTOML(cfg, logPath: "/tmp/frp-tunnel.log")
    XCTAssertTrue(client.contains("serverAddr = \"frp.example.com\""))
    XCTAssertTrue(client.contains("serverPort = 7443"))
    XCTAssertTrue(client.contains("transport.tls.useSystemCa = true"))
    XCTAssertTrue(client.contains("transport.tls.serverName = \"frp.example.com\""))
    let server = FRPConfigRenderer.serverTOML(cfg)
    XCTAssertTrue(server.contains("bindPort = 7443"))
    XCTAssertTrue(server.contains("transport.tls.force = true"))
    XCTAssertTrue(
      server.contains("transport.tls.certFile = \"/etc/letsencrypt/live/frp.example.com/fullchain.pem\""))
    XCTAssertTrue(
      server.contains("transport.tls.keyFile = \"/etc/letsencrypt/live/frp.example.com/privkey.pem\""))
  }

  func testTOMLEscapesQuotesInToken() {
    XCTAssertEqual(FRPConfigRenderer.tomlString("a\"b\\c"), "\"a\\\"b\\\\c\"")
  }

  func testStoreRoundTripUsesPrivatePermissions() throws {
    let dir = try makeTempDir()
    var cfg = FRPTunnelConfig.default
    cfg.serverAddr = "cvm.example"
    cfg.authToken = "long-enough-token"
    try FRPTunnelStore.save(cfg, in: dir)
    let loaded = try FRPTunnelStore.load(in: dir)
    XCTAssertEqual(loaded.serverAddr, "cvm.example")
    XCTAssertEqual(loaded.authToken, "long-enough-token")
    let attrs = try FileManager.default.attributesOfItem(
      atPath: FRPTunnelStore.configURL(in: dir).path)
    XCTAssertEqual(attrs[.posixPermissions] as? Int, 0o600)
  }
}
