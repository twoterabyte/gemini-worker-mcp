import AppKit
import SwiftUI

struct FRPSettingsView: View {
  let language: AppLanguage

  @State private var enabled = false
  @State private var serverAddr = ""
  @State private var serverPort = "7000"
  @State private var authToken = ""
  @State private var localPort = "18488"
  @State private var remotePort = "18488"
  @State private var startMCPHTTP = true
  @State private var pruneLocalFields = true
  @State private var pruneWorkspaceFields = true
  @State private var hiddenTools: Set<String> = []
  @State private var surfaceReady = false
  @State private var proxyEnabled = false
  @State private var proxyType = "http"
  @State private var proxyHost = "127.0.0.1"
  @State private var proxyPort = "7890"
  @State private var proxyUser = ""
  @State private var proxyPassword = ""
  @State private var tlsVerifyDomainCert = false
  @State private var tlsCertFile = ""
  @State private var tlsKeyFile = ""
  @State private var notice = ""
  @State private var statusText = ""
  @State private var mcpCVMURL = ""
  @State private var mcpMasterKey = ""
  @State private var agyCommand = ""
  @State private var mcpJSON = ""
  @State private var aiSetupText = ""
  @State private var serverTOML = ""
  @State private var timer: Timer?

  private func t(_ zh: String, _ en: String) -> String {
    L(zh, en, lang: language)
  }

  var body: some View {
    Form {
      Section(t("FRP 穿透", "FRP Tunnel")) {
        Toggle(t("启用穿透", "Enable tunnel"), isOn: $enabled)
        TextField(t("CVM 地址或域名", "CVM address or domain"), text: $serverAddr)
        TextField(t("frps 端口", "frps port"), text: $serverPort)
        SecureField(t("认证 Token", "Auth token"), text: $authToken)
        HStack {
          Button(t("生成 Token", "Generate token")) { generateToken() }
          Button(t("复制 Token", "Copy token")) {
            copy(authToken, label: t("Token", "Token"))
          }
          .disabled(authToken.isEmpty)
        }
        TextField(t("本机 MCP 端口", "Local MCP port"), text: $localPort)
        TextField(t("CVM 本机映射端口", "CVM loopback port"), text: $remotePort)
        Toggle(t("自动启动本机 HTTP MCP", "Auto-start local HTTP MCP"), isOn: $startMCPHTTP)
      }
      Section(t("HTTP MCP 工具面", "HTTP MCP tool surface")) {
        Toggle(
          t("裁切本机附件和导出目录", "Hide local attachments and output_dir"),
          isOn: $pruneLocalFields
        )
        .onChange(of: pruneLocalFields) { _, _ in saveSurfaceIfReady() }
        Toggle(
          t("裁切 project 和 folder", "Hide project and folder"),
          isOn: $pruneWorkspaceFields
        )
        .onChange(of: pruneWorkspaceFields) { _, _ in saveSurfaceIfReady() }
        Text(
          t(
            "HTTP 调用方看不到被裁切的参数；如果仍传入，服务会直接拒绝。本机 stdio MCP 不受影响。",
            "HTTP callers will not see pruned parameters. Passing them anyway is rejected. Local stdio MCP is unchanged."
          )
        )
        .foregroundStyle(.secondary)
        DisclosureGroup(t("对 HTTP 暴露的工具", "Tools exposed over HTTP")) {
          ForEach(httpToolNames, id: \.self) { name in
            Toggle(name, isOn: toolExposedBinding(name))
          }
        }
        Text(
          t(
            "关掉的工具会从 HTTP tools/list 里消失，直接调用也会被拒绝。",
            "Hidden tools disappear from HTTP tools/list and are rejected if called directly."
          )
        )
        .foregroundStyle(.secondary)
      }
      Section(t("TLS 证书", "TLS certificate")) {
        Toggle(t("使用域名证书校验 TLS", "Verify TLS with the domain certificate"), isOn: $tlsVerifyDomainCert)
        if tlsVerifyDomainCert {
          TextField(t("CVM 证书路径", "CVM certificate path"), text: $tlsCertFile)
          TextField(t("CVM 私钥路径", "CVM private key path"), text: $tlsKeyFile)
          Button(t("按域名填入默认证书路径", "Fill default certificate paths")) {
            fillDefaultCertPaths()
          }
          .disabled(!FRPTunnelConfig.default.looksLikeDomain(serverAddr))
          Text(
            t(
              "frps 使用该域名证书，Mac 用系统 CA 校验。证书文件必须放在 CVM 上，路径也是 CVM 路径。",
              "frps presents this domain certificate, and Mac verifies it with system CAs. Certificate files stay on the CVM."
            )
          )
          .foregroundStyle(.secondary)
        }
      }
      Section(t("连接代理", "Connection proxy")) {
        Toggle(t("通过代理连接 CVM", "Connect to CVM through a proxy"), isOn: $proxyEnabled)
        if proxyEnabled {
          Picker(t("代理类型", "Proxy type"), selection: $proxyType) {
            Text("HTTP").tag("http")
            Text("SOCKS5").tag("socks5")
          }
          .pickerStyle(.segmented)
          TextField(t("代理地址", "Proxy host"), text: $proxyHost)
          TextField(t("代理端口", "Proxy port"), text: $proxyPort)
          TextField(t("代理用户名（可选）", "Proxy username (optional)"), text: $proxyUser)
          SecureField(t("代理密码（可选）", "Proxy password (optional)"), text: $proxyPassword)
          Text(
            t(
              "仅用于 Mac 连接 CVM 上的 frps。支持 HTTP 与 SOCKS5，对应官方 transport.proxyURL。",
              "Used only when Mac connects to frps on the CVM. HTTP and SOCKS5 map to official transport.proxyURL."
            )
          )
          .foregroundStyle(.secondary)
        }
      }
      Section(t("状态", "Status")) {
        Text(statusText.isEmpty ? t("尚未启动", "Not started") : statusText)
          .foregroundStyle(.secondary)
          .textSelection(.enabled)
      }
      Section(t("CVM 接入", "CVM client setup")) {
        Text(
          t(
            "这些信息给 CVM 上的 agy 用。保存并应用后会自动准备 HTTP MCP，不必再跑命令。",
            "Use these values for agy on the CVM. Save & Apply prepares HTTP MCP automatically; no CLI is required."
          )
        )
        .foregroundStyle(.secondary)
        Button(t("准备 HTTP MCP 接入信息", "Prepare HTTP MCP credentials")) {
          prepareHTTPMCP()
        }
        if !mcpCVMURL.isEmpty {
          LabeledContent(t("CVM 上的 MCP 地址", "MCP URL on CVM")) {
            Button(t("复制", "Copy")) { copy(mcpCVMURL, label: t("CVM MCP 地址", "CVM MCP URL")) }
          }
          Text(mcpCVMURL)
            .font(.caption.monospaced())
            .foregroundStyle(.secondary)
            .textSelection(.enabled)
        }
        if !mcpMasterKey.isEmpty {
          LabeledContent(t("访问主密钥", "Master key")) {
            Button(t("复制", "Copy")) { copy(mcpMasterKey, label: t("主密钥", "Master key")) }
          }
        }
        if !agyCommand.isEmpty {
          LabeledContent(t("AGY 接入命令", "AGY setup command")) {
            Button(t("复制", "Copy")) { copy(agyCommand, label: t("AGY 接入命令", "AGY setup command")) }
          }
        }
        if !mcpJSON.isEmpty {
          LabeledContent(t("完整 MCP 配置", "Complete MCP config")) {
            Button(t("复制", "Copy")) { copy(mcpJSON, label: t("完整 MCP 配置", "Complete MCP config")) }
          }
        }
        if !aiSetupText.isEmpty {
          LabeledContent(t("发给 AI 的接入说明", "Setup text for AI")) {
            Button(t("复制", "Copy")) { copy(aiSetupText, label: t("AI 接入说明", "AI setup text")) }
          }
        }
      }
      Section(t("CVM 侧 frps 配置", "CVM frps config")) {
        Text(
          t(
            "把下面配置存到 CVM，并运行官方 frps。映射端口只绑在 CVM 的 127.0.0.1，不会对公网开放 MCP。",
            "Save this config on the CVM and run official frps. The mapped port binds only to CVM 127.0.0.1, so MCP is not exposed publicly."
          )
        )
        .foregroundStyle(.secondary)
        Button(t("复制 frps.toml", "Copy frps.toml")) {
          refreshServerTOML()
          copy(serverTOML, label: "frps.toml")
        }
        .disabled(authToken.isEmpty)
      }
      HStack {
        Button(t("保存并应用", "Save & Apply")) { saveAndApply() }
        Button(t("停止穿透", "Stop tunnel")) { stopTunnel() }
        Spacer()
      }
      if !notice.isEmpty {
        Text(notice).font(.callout).foregroundStyle(.secondary)
      }
      Text(
        t(
          "FRP 客户端已内置在 Gemini Worker 进程中，无需单独运行 frpc。CVM 仍需运行官方 frps。MCP 只在本机 127.0.0.1 提供。",
          "The FRP client is embedded in the Gemini Worker process. You do not run frpc separately. The CVM still runs official frps. MCP stays on local 127.0.0.1."
        )
      )
      .foregroundStyle(.secondary)
    }
    .formStyle(.grouped)
    .onAppear {
      load()
      refreshStatus()
      timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
        refreshStatus()
      }
    }
    .onDisappear {
      timer?.invalidate()
      timer = nil
    }
  }

  private func load() {
    loadSurface()
    do {
      let cfg = try FRPTunnelStore.load(in: WorkerPaths.data)
      enabled = cfg.enabled
      serverAddr = cfg.serverAddr
      serverPort = String(cfg.serverPort)
      authToken = cfg.authToken
      localPort = String(cfg.localPort)
      remotePort = String(cfg.remotePort)
      startMCPHTTP = cfg.startMCPHTTP
      proxyEnabled = cfg.proxyEnabled
      proxyType = cfg.proxyType
      proxyHost = cfg.proxyHost
      proxyPort = String(cfg.proxyPort)
      proxyUser = cfg.proxyUser
      proxyPassword = cfg.proxyPassword
      tlsVerifyDomainCert = cfg.tlsVerifyDomainCert
      tlsCertFile = cfg.tlsCertFile
      tlsKeyFile = cfg.tlsKeyFile
      refreshServerTOML()
      refreshMCPAccess()
    } catch {
      notice = error.localizedDescription
    }
  }

  private func currentConfig(enabled overrideEnabled: Bool? = nil) throws -> FRPTunnelConfig {
    guard let serverPortValue = Int(serverPort), let localPortValue = Int(localPort),
      let remotePortValue = Int(remotePort), let proxyPortValue = Int(proxyPort)
    else {
      throw Problem(t("端口必须是数字。", "Ports must be numbers."))
    }
    var cfg = FRPTunnelConfig(
      enabled: overrideEnabled ?? enabled,
      serverAddr: serverAddr,
      serverPort: serverPortValue,
      authToken: authToken,
      localPort: localPortValue,
      remotePort: remotePortValue,
      frpcPath: "",
      startMCPHTTP: startMCPHTTP,
      proxyName: "gemini-worker-mcp",
      proxyEnabled: proxyEnabled,
      proxyType: proxyType,
      proxyHost: proxyHost,
      proxyPort: proxyPortValue,
      proxyUser: proxyUser,
      proxyPassword: proxyPassword,
      tlsVerifyDomainCert: tlsVerifyDomainCert,
      tlsCertFile: tlsCertFile,
      tlsKeyFile: tlsKeyFile
    )
    cfg = cfg.normalized()
    try cfg.validate(requireReady: cfg.enabled)
    return cfg
  }

  private func fillDefaultCertPaths() {
    let domain = serverAddr.trimmingCharacters(in: .whitespacesAndNewlines)
    tlsCertFile = FRPTunnelConfig.defaultCertFile(for: domain)
    tlsKeyFile = FRPTunnelConfig.defaultKeyFile(for: domain)
    notice = t("已填入默认证书路径，请确认 CVM 上文件存在。", "Filled default certificate paths. Confirm the files exist on the CVM.")
  }

  private func generateToken() {
    do {
      authToken = try FRPConfigRenderer.randomToken()
      notice = t("已生成新 Token，保存后生效。", "Generated a new token. Save to apply.")
    } catch {
      notice = error.localizedDescription
    }
  }

  private func saveAndApply() {
    do {
      let cfg = try currentConfig()
      try FRPTunnelStore.save(cfg, in: WorkerPaths.data)
      if cfg.enabled {
        try FRPTunnelRuntime.shared.start(config: cfg)
        notice = t("穿透已启动。", "Tunnel started.")
      } else {
        FRPTunnelRuntime.shared.stop(message: "disabled")
        notice = t("配置已保存，穿透保持关闭。", "Saved. Tunnel remains off.")
      }
      refreshServerTOML()
      refreshMCPAccess()
      refreshStatus()
    } catch let e as Problem {
      notice = e.message
    } catch {
      notice = error.localizedDescription
    }
  }

  private func prepareHTTPMCP() {
    do {
      _ = try RemoteMCPConfigStore.loadOrInit(in: WorkerPaths.data)
      refreshMCPAccess()
      notice = t("HTTP MCP 接入信息已准备好。", "HTTP MCP credentials are ready.")
    } catch let e as Problem {
      notice = e.message
    } catch {
      notice = error.localizedDescription
    }
  }

  private func stopTunnel() {
    do {
      var cfg = try currentConfig(enabled: false)
      cfg.enabled = false
      try FRPTunnelStore.save(cfg, in: WorkerPaths.data)
      enabled = false
      FRPTunnelRuntime.shared.stop(message: "disabled")
      notice = t("穿透已停止。", "Tunnel stopped.")
      refreshMCPAccess()
      refreshStatus()
    } catch let e as Problem {
      notice = e.message
    } catch {
      notice = error.localizedDescription
    }
  }

  private func refreshStatus() {
    let snap = FRPTunnelRuntime.shared.snapshot()
    statusText =
      "\(snap.state) · MCP \(snap.mcpHTTPListening ? "on" : "off") · "
      + t("内置 FRP 客户端", "embedded FRP client")
      + (snap.message.isEmpty ? "" : " · \(snap.message)")
    refreshMCPAccess()
  }

  private func refreshMCPAccess() {
    guard let remote = try? RemoteMCPConfigStore.load(in: WorkerPaths.data),
      let port = Int(remotePort)
    else {
      mcpCVMURL = ""
      mcpMasterKey = ""
      agyCommand = ""
      mcpJSON = ""
      aiSetupText = ""
      return
    }
    mcpCVMURL = "http://127.0.0.1:\(port)/\(remote.path_secret)/mcp"
    mcpMasterKey = remote.master_key
    agyCommand =
      "agy mcp add gemini_worker \"\(mcpCVMURL)\" -H \"Authorization: Bearer \(remote.master_key)\""
    mcpJSON = """
      {
        "mcpServers": {
          "gemini_worker": {
            "serverUrl": "\(mcpCVMURL)",
            "headers": {
              "Authorization": "Bearer \(remote.master_key)"
            },
            "timeoutSeconds": 3600
          }
        }
      }
      """
    aiSetupText = """
      请在当前环境接入 Gemini Worker 的 HTTP MCP，服务名使用 gemini_worker。
      这是 CVM 本机地址，经 FRP 转到 Mac 上的 Gemini Worker。
      请写入 MCP 配置，不要改地址和请求头。

      \(mcpJSON)

      如果当前客户端用命令接入，也可以执行：
      \(agyCommand)
      """
  }

  private func refreshServerTOML() {
    guard let cfg = try? currentConfig(enabled: false) else {
      serverTOML = ""
      return
    }
    serverTOML = FRPConfigRenderer.serverTOML(cfg)
  }

  private func copy(_ text: String, label: String) {
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setString(text, forType: .string)
    notice = t("已复制：\(label)", "Copied: \(label)")
  }

  private var httpToolNames: [String] {
    MCPServer.toolDefinitions.compactMap { $0["name"] as? String }
  }

  private func toolExposedBinding(_ name: String) -> Binding<Bool> {
    Binding(
      get: { !hiddenTools.contains(name) },
      set: { exposed in
        if exposed {
          hiddenTools.remove(name)
        } else {
          hiddenTools.insert(name)
        }
        saveSurfaceIfReady()
      }
    )
  }

  private func loadSurface() {
    surfaceReady = false
    let cfg = HTTPMCPSurfaceStore.load(in: WorkerPaths.data)
    pruneLocalFields = cfg.pruneLocalFields
    pruneWorkspaceFields = cfg.pruneWorkspaceFields
    hiddenTools = cfg.hiddenToolSet
    surfaceReady = true
  }

  private func saveSurfaceIfReady() {
    guard surfaceReady else { return }
    do {
      try HTTPMCPSurfaceStore.save(
        HTTPMCPSurfaceConfig(
          pruneLocalFields: pruneLocalFields,
          pruneWorkspaceFields: pruneWorkspaceFields,
          hiddenTools: Array(hiddenTools)
        ),
        in: WorkerPaths.data
      )
    } catch {
      notice = error.localizedDescription
    }
  }
}
