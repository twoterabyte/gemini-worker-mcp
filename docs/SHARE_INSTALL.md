# 给其他人安装这份 Gemini Worker

这份说明给拿到安装包的人用。Worker 必须装在**已经登录官方 Gemini 桌面版的 Mac** 上，用来驱动那台 Mac 自己的 Gemini。不要把别人的密钥、穿透配置或 Gemini 登录态拷过来。

## 对方电脑需要什么

- Apple Silicon Mac，macOS 14 或更新
- 已安装并登录 [Gemini macOS 桌面客户端](https://gemini.google.com/)
- 本安装包里的 `Gemini Worker.app`

Windows、Linux，或没有 Gemini 桌面版的电脑不能运行 Worker。

## 安装

1. 把 `Gemini Worker.app` 拖到“应用程序”。
2. 打开 Gemini Worker。菜单栏会出现图标。
3. 按系统提示，给 `Gemini Worker` 打开辅助功能权限。如果当前系统的“辅助功能”页加不进去，到“系统与 App 保护覆盖”里添加 `/Applications/Gemini Worker.app`，并允许它控制 `Gemini.app`。
4. 打开 Gemini，保持完整主窗口展开、左侧边栏打开。可以放在后台，但不要最小化、不要 `⌘H` 隐藏、不要缩成迷你窗。
5. 检查是否就绪：

```sh
"/Applications/Gemini Worker.app/Contents/MacOS/GeminiWorker" health
```

看到 `"state": "ready"` 就可以用。

这份安装包如果是临时签名，换电脑或更新后可能要重新授权辅助功能。

## 只在这台 Mac 上用

本机 AI 客户端走 stdio MCP 即可，不必开远程穿透。

```sh
"/Applications/Gemini Worker.app/Contents/MacOS/GeminiWorker" connect agy --write
```

把 `agy` 换成对方实际使用的客户端。也可以在 Worker 设置的“MCP 接入”页完成。

## 还要从另一台电脑或 CVM 调用

Worker 的 HTTP MCP 只监听这台 Mac 的 `127.0.0.1`。远程机器不要直接访问 Mac 的局域网 IP，也不要把 MCP 端口暴露到公网。

1. 在远程机器上运行官方 `frps`。
2. 打开 Gemini Worker 设置 → 远程穿透。
3. 填写远程地址、frps 端口，生成自己的 Token。
4. 复制 `frps.toml` 到远程机器并启动 `frps`。
5. 打开“启用穿透”，保存并应用。
6. 复制“完整 MCP 配置”，写到远程机器的 AI 客户端里。

每个人都用自己的 Token、主密钥和隐藏路径。第一次启动 HTTP MCP 时会自动生成，不要复用别人的配置。

远程 HTTP 默认会隐藏本机附件、导出目录、`project` 和 `folder`。`submit` 默认最多等待 120 秒；并行任务可传 `wait_seconds=0`。

更完整的穿透说明见 [FRP_TUNNEL.md](FRP_TUNNEL.md)。
