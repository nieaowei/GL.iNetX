# GL.iNetX

[![macOS Unit Tests](https://github.com/nieaowei/GL.iNetX/actions/workflows/test.yml/badge.svg)](https://github.com/nieaowei/GL.iNetX/actions/workflows/test.yml)
[![Release](https://img.shields.io/github/v/release/nieaowei/GL.iNetX?include_prereleases)](https://github.com/nieaowei/GL.iNetX/releases)
![Platform](https://img.shields.io/badge/macOS-14.0%2B-blue)
![Swift](https://img.shields.io/badge/Swift-6.0-orange)

**GL.iNetX** 是为 GL.iNet **MT3600BE**（及兼容 GL.iNet SDK 4 固件）路由器打造的原生桌面端管理客户端，完整重建路由器原生 WebUI 的全部核心管理体验。

- **macOS 客户端**（`macos/`）：基于 SwiftUI + Swift 6 构建的原生应用，支持 Apple Silicon 与 Intel Universal Binary。
- **Windows 客户端**（`windows/`）：规划中，拟采用 C# / WinUI 3 (Windows App SDK) 复刻 macOS 客户端能力。
- **协议文档**（[`API_SPEC.md`](API_SPEC.md)）：基于 MT3600BE 原生 WebUI 全部 58 个视图源码完整逆向与校验整理的 JSON-RPC 2.0 / HTTP / WebSocket 接口规范。

![GL.iNetX 系统总览](docs/screenshot-overview.jpg)

---

## 核心特性

### 完整覆盖路由器管理功能

侧边栏采用分组信息架构，并根据已连接路由器的软硬件能力动态适配展示：

| 功能分组 | 包含模块 |
| --- | --- |
| **置顶入口** | 系统总览（CPU/内存/网络实时状态）、客户端管理（在线/离线、限速、黑白名单、VPN 分流）、应用流量统计（DPI） |
| **接入与无线** | 互联网接入（以太网 WAN / WISP 中继 / USB 共享 / 蜂窝调制解调器）、多线负载（Multi-WAN）、Wi-Fi 设置（2.4GHz / 5GHz / 6GHz / 访客 / Wi-Fi 7 MLO）、EasyMesh、网络模式（Router / AP / 中继 / WDS / Drop-in Gateway） |
| **本地网络与流量** | 网口管理、LAN / DHCP / VLAN 子网、静态 IP 绑定、IGMP 组播代理、IPv6、DNS 设置（DoT / DoH / Hosts）、AdGuard Home、NAT 硬件加速、QoS、SQM |
| **防火墙与管控** | 端口转发 / DMZ、路由器开放端口、NAT 高级设置与 UPnP、MAC / IP 访问控制（ACL）、家长控制、内容保护 |
| **VPN 与远程访问** | VPN 仪表盘与分流策略、WireGuard 客户端/服务端、OpenVPN 客户端/服务端、Tor、Tailscale、ZeroTier、动态 DNS（DDNS）、GoodCloud |
| **扩展服务** | 网络存储（Samba / WebDAV / DLNA）、软件包管理（opkg）、动态 SDK4 扩展插件（内置 Momo、Avahi Daemon、UDP Discovery Relay 专属视图及通用插件视图） |
| **系统与运维** | 管理访问控制、管理员密码、安全扫描、硬件外设（物理开关 / LED / 风扇 / USB）、时区与 NTP、定时任务、固件升级、重启与恢复出厂、网络质量监测（WebSocket 实时测速与延迟图表）、系统日志查看与导出、高级设置（内置 LuCI WebView） |

### 原生体验与安全设计

- **原生认证协议**：完整实现 GL.iNet `/rpc` 挑战码登录流程，支持 MD5-crypt（`$1$`）、SHA256-crypt（`$5$`）与 SHA512-crypt（`$6$`）密码哈希及 SHA-256 Nonce 签名。
- **凭据与传输安全**：
  - 路由器连接配置与密码安全存储在 macOS Keychain。
  - 基于 `(host, port)` 的 **TOFU（Trust-On-First-Use）SHA-256 证书指纹固定**，独立校验路由器 `/rpc`（`:443`）与 LuCI（`:8443`）自签名证书，发现指纹变更立即告警；阻断跨主机重定向与 HTTPS → HTTP 降级。
- **中英文双语**：采用 Xcode String Catalog（`Localizable.xcstrings`）与强类型 `L10n` 封装，支持英文与简体中文。
- **高效桌面交互**：
  - 未保存草稿防误关/防误退拦截。
  - 全局快捷键：`⌘1` 系统总览、`⌘K` 搜索侧边栏功能、`⌘R` 刷新状态、`⌘,` 连接设置。

---

## 目录结构

```text
GL.iNetX/
├── macos/                               # macOS 原生 SwiftUI 客户端
│   ├── project.yml                      # XcodeGen 工程配置
│   ├── GL.iNetX.xcodeproj/              # Xcode 工程文件
│   ├── GL.iNetX/
│   │   ├── App/                         # 应用入口、窗口关闭守卫与菜单快捷键
│   │   ├── Core/                        # RPC 客户端、UnixCrypt、TOFU 证书固定、Keychain、模型与 L10n
│   │   ├── ViewModels/                  # 各功能模块状态管理
│   │   ├── Features/                    # 按业务域划分的 SwiftUI 页面
│   │   ├── Views/                       # 主导航壳、连接设置、系统总览与通用组件
│   │   └── Resources/                   # Localizable.xcstrings 等资源文件
│   └── GL.iNetXTests/                   # 单元测试、Mock 路由器测试套件与分层 E2E 测试
├── windows/                             # Windows 客户端目录（WinUI 3，规划中）
├── sources/mt3600be/                    # GL-MT3600BE 原生 WebUI 源码参考
├── API_SPEC.md                          # 路由器 JSON-RPC / HTTP / WebSocket 接口规范
├── NAVIGATION_IA_RESTRUCTURE_PLAN.md    # 导航信息架构设计文档
└── .github/workflows/                   # CI 自动化测试与 macOS Universal Release 发布流水线
```

---

## 安装与使用（macOS）

### 下载预构建版本

前往 [GitHub Releases](https://github.com/nieaowei/GL.iNetX/releases) 下载对应版本的 Universal 安装包（同时支持 Apple Silicon 与 Intel Mac）：

- `GL.iNetX-<tag>-macOS-universal.dmg`
- `GL.iNetX-<tag>-macOS-universal.zip`

> **提示**：当前发布版本使用 Ad-hoc 签名（未经过 Apple Developer 公证）。首次打开如遇 macOS Gatekeeper 拦截，可在「系统设置 → 隐私与安全性」中选择「仍要打开」，或在终端执行：
> ```bash
> xattr -dr com.apple.quarantine /Applications/GL.iNetX.app
> ```

### 系统要求

- **运行环境**：macOS 14.0 (Sonoma) 及以上
- **开发环境**：Xcode 16.0+、Swift 6.0、（可选）[XcodeGen](https://github.com/yonaskolb/XcodeGen)

---

## 本地构建与测试

### 1. 克隆仓库

```bash
git clone https://github.com/nieaowei/GL.iNetX.git
cd GL.iNetX
```

### 2. （可选）通过 XcodeGen 重新生成工程

如果修改了 `macos/project.yml` 或新增了源码文件：

```bash
cd macos && xcodegen generate
```

### 3. 构建 macOS 应用

可以直接使用 Xcode 打开 `macos/GL.iNetX.xcodeproj` 运行，或通过命令行构建：

```bash
xcodebuild \
  -project macos/GL.iNetX.xcodeproj \
  -scheme GL.iNetX \
  -configuration Debug \
  -derivedDataPath build/DerivedData \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  DEVELOPMENT_TEAM="" \
  build
```

### 4. 运行单元测试与离线 E2E 测试

项目内置完整的 Mock 路由器 Harness 与单元测试/E2E 测试，无需连接真机即可运行（与 GitHub Actions CI 一致）：

```bash
xcodebuild \
  -project macos/GL.iNetX.xcodeproj \
  -scheme GL.iNetX \
  -configuration Debug \
  -derivedDataPath build/DerivedData \
  CODE_SIGN_STYLE=Manual \
  CODE_SIGN_IDENTITY="-" \
  DEVELOPMENT_TEAM="" \
  test \
  -skip-testing:GL.iNetXTests/LiveRouterReadOnlyContractTests
```

---

## 相关文档

- [接口规范 `API_SPEC.md`](API_SPEC.md) — GL-MT3600BE 路由器全部 `/rpc`、特殊 HTTP、WebSocket 及 LuCI 路由契约说明
- [导航信息架构 `NAVIGATION_IA_RESTRUCTURE_PLAN.md`](NAVIGATION_IA_RESTRUCTURE_PLAN.md) — 桌面端侧边栏分组与中心页架构说明
- [Windows 端规划 `windows/README.md`](windows/README.md) — C# / WinUI 3 客户端目录规划与参考索引
