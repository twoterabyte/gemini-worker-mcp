# FRP 穿透（fork 扩展）

这是 `gemini-worker-mcp` fork 上的可选能力，用来把 Mac 本机的 HTTP MCP 送到远程 CVM。协议完全复用官方 FRP：客户端代码编译进 Gemini Worker 进程，CVM 运行官方 `frps`。Mac 上不需要单独安装或启动 `frpc`。给其他人安装时，先看 [SHARE_INSTALL.md](SHARE_INSTALL.md)。

## 设计边界

- Gemini Worker 的 MCP 仍然只监听 `127.0.0.1`。
- CVM 上的映射端口由 `proxyBindAddr = "127.0.0.1"` 限制在 CVM 本机。
- 配置单独保存在 `~/Library/Application Support/Gemini Worker/frp-tunnel.json`，不写入上游 `settings.json`。
- HTTP MCP 工具面单独保存在 `http-mcp-surface.json`。默认裁切 `attachments`、`output_dir`、`project`、`folder`；也可按工具隐藏。本机 stdio MCP 仍返回完整工具。
- 核心 AX / 队列代码不依赖 FRP。上游合并时，主要看这些挂钩：
  - `App/Settings.swift`：新增“远程穿透”页
  - `App/GeminiMenu.swift`：启动/退出时挂接隧道
  - `App/AppEntry.swift`：`frp` 子命令
  - `App/MCPServer.swift`：HTTP `tools/list` / `tools/call` 按工具面裁切
  - `App/RemoteMCPServer.swift`：启用 HTTP 工具面
  - `scripts/build.sh`：编译并链接内置 FRP 客户端库

## Mac 上启用

构建需要本机已安装 Go。`scripts/build.sh` 会自动执行 `scripts/build-frpembed.sh`，把官方 `github.com/fatedier/frp` 客户端库链进 `GeminiWorker`。

日常使用走设置页，不必再跑启动命令。

1. 打开 Gemini Worker 设置 → 远程穿透。
2. 填写 CVM 域名或地址、frps 端口，生成 Token。
3. 如有域名证书，打开“使用域名证书校验 TLS”，填写 CVM 上的证书和私钥路径。
4. 如需代理，打开“通过代理连接 CVM”，填写 HTTP 或 SOCKS5 代理。
5. 复制 `frps.toml` 到 CVM。
6. 打开“启用穿透”，点“保存并应用”。这时会自动初始化并启动本机 HTTP MCP。
7. 在“CVM 接入”里复制 MCP 地址、主密钥或 AGY 接入命令。
8. 如需让远程继续传 Mac 路径，或对 HTTP 隐藏某些工具，在“HTTP MCP 工具面”里调整。改完立即生效，不必重启穿透。

命令行只留给脚本和排障，不是日常开关。

## CVM 上启动 frps

CVM 只需官方 `frps` 和 Worker 生成的 `frps.toml`。从 [FRP Releases](https://github.com/fatedier/frp/releases) 下载对应 Linux 包后：

```sh
./frps -c ./frps.toml
```

CVM 安全组只需放行设置页里的 `frps` 端口（默认 7000）。MCP 映射端口不要对公网开放。

`agy` 在 CVM 上连接：

```text
http://127.0.0.1:18488/<path_secret>/mcp
Authorization: Bearer <gwk_主密钥或短期令牌>
```

## 以后同步上游

```sh
git fetch upstream
git merge upstream/main
```

若上游改了设置页或启动入口，优先保留本 fork 的 FRP 新文件，再手工重放上面那几处挂钩。
