# macOS 客户端代码审查报告

- 审查日期：2026-12-06
- 审查范围：`macos/` 下的 SwiftUI 客户端（172 个 Swift 文件，约 7.8 万行）；`windows/` 目前只有 README
- 审查方式：只读审查，未修改任何文件

## 审查结论

整体质量高于一般客户端项目：网络层是 actor，轮询有 generation/cancellation 机制，TLS、重定向和密钥存储都做了针对性加固。**未发现可直接远程利用的严重漏洞**，但有几项需要优先处理，尤其是英文本地化在运行时大面积失效，以及默认明文 HTTP。

| 级别 | 问题 |
|---|---|
| 高（体验） | 英文界面运行时大量回退中文 |
| 中高（安全） | 默认使用明文 HTTP 传输管理员凭据 |
| 中（安全/正确性） | “使用 HTTPS”开关会被 host 中的显式 scheme 覆盖 |
| 中低（安全取舍） | TOFU 首次连接无条件信任任意证书，pin 存 UserDefaults |
| 低 | Keychain 的 `WhenUnlockedThisDeviceOnly` 实际未生效 |
| 低 | 固件上传存在 2–3 倍文件大小的内存峰值 |
| 低 | 命令菜单绕过“未保存修改”确认 |
| 低 | 两段轮询逻辑与流式上传 API 是死代码 |

---

## 1. 英文界面运行时大量回退中文

**这不是 String Catalog 缺翻译，而是大量文案没有走本地化入口。**

静态文案覆盖其实很好：`Localizable.xcstrings` 有 1,631 个 key，其中 1,481 个有英文；**所有含中文的 key 都有英文**，剩下 150 个没有英文的都是 `%@`、`%lld °C` 这类纯格式串。问题在于运行时：

- 侧边栏用 `Label(destination.title, systemImage:)`，而 `title` 是 `String`（`Views/ContentView.swift:135`、`Core/Models/SidebarNavigation.swift:14`）。SwiftUI 会走 `Text(String)` / `Label(String)` 的 **verbatim** 初始化器，不查语言包。
- 共享组件同样把标题定义成 `String`：`SectionCardView.title`（`Views/Components/SectionCardView.swift:180, 216`）、`KeyValueRow.label`（`:294, 329`）、`RevealableSecureField.title/prompt`（`:594, 621`）、`ToastManager` 的 message（`Views/Components/ToastManager.swift:45-59`）。因此卡片标题、key-value 标签、密码框占位符、所有 toast 都不会翻译。
- 大量状态文案来自 ViewModel 计算属性：`RouterAppViewModel` 的 `"未连接" / "正在连接..." / "已连接"`（`ViewModels/RouterAppViewModel.swift:13-17`）、`ContentView.statusSubtitle` 的 `"未连接 · 点击配置"`（`Views/ContentView.swift:423-433`）、仪表盘的 `"运行中" / "已停用"` 等。
- 结果是一个很直观的混合界面：`.navigationTitle("客户端管理")` 在英文系统显示 “Client Management”，但同一页面的侧边栏和卡片标题仍是中文。侧边栏里的 `"应用程序"` 甚至没有语言包条目。

量化结果：

- 源码中共有 **3,869** 个不同的中文字符串字面量，其中 **2,565 个（66%）** 不在语言包中；高频例子包括 `"已连接"`（15 处）、`"正在保存..."`（15 处）、`"运行中"`（10 处）。
- 但只在 `Text("...")` / `Button("...")` 这类简单可本地化调用中，1,590 个中文字面量只有 19 个缺失（1.2%）。说明缺口确实集中在“动态字符串 + 自定义组件 String 参数”，不是漏提取静态 UI。

另外 `Info.plist` 的 `NSLocalNetworkUsageDescription` 只有中文，没有 `InfoPlist.xcstrings`，英文系统首次弹本地网络权限时也会显示中文。

**建议**：把共享组件的标题/标签参数改成 `LocalizedStringKey` 或 `LocalizedStringResource`；数据型文案保留 `Text(verbatim:)`；ViewModel 中的用户可见文案改为 `String(localized:)`；在 CI 增加“中文字面量必须存在于语言包”的检查；补 `InfoPlist.xcstrings`。

---

## 2. 默认使用明文 HTTP 传输管理员凭据

`RouterAppViewModel.useHTTPS` 和 `RouterCredentials` 的默认值都是 `false`（`ViewModels/RouterAppViewModel.swift:39`、`Core/Models/RouterCredentials.swift:20`），连接页只写“使用 HTTPS（自动信任局域网自签名证书）”（`Views/ConnectionSettingsView.swift:15`），没有任何明文风险提示。

在这条默认路径上：

- JSON-RPC 登录会发送密码哈希；`challenge` 的 salt 来自路由器，哈希在 salt 不变时可重放，并不等于“安全”。
- LuCI 登录直接把 `luci_username` / `luci_password` 作为表单发送（`Core/Network/RPCClient.swift:703-715`）。当 `luci_redirect_https` 为 false 时就是 `http://`，管理员密码在局域网内可被嗅探。
- ATS 只开了 `NSAllowsLocalNetworking`，这允许局域网 HTTP，但不会提供加密。

对家庭/办公 LAN，这意味着同一网段内被入侵的 IoT 设备、访客网络中的设备都有可能截获路由器管理员密码。虽然原版 WebUI 也常以 HTTP 工作，但桌面客户端完全可以做得更安全。

**建议**：默认 HTTPS；首次连接展示证书指纹供核对；HTTP 模式下显示显著警告，或至少不要静默把 LuCI 登录放在 HTTP 上；若设备支持 `luci_redirect_https`，自动跟随。

---

## 3. “使用 HTTPS”开关会被 host 中的显式 scheme 覆盖

`RouterCredentials.normalizedBaseComponents` 只要 host 以 `http://` 或 `https://` 开头，就直接沿用该 scheme（`Core/Models/RouterCredentials.swift:93-97`），不再看 `useHTTPS`。实测：

```text
RouterCredentials(host: "http://192.168.8.1", useHTTPS: true).rpcURL
  -> http://192.168.8.1/rpc
RouterCredentials(host: "https://192.168.8.1", useHTTPS: false).rpcURL
  -> https://192.168.8.1/rpc
```

也就是说，用户如果把 `http://192.168.8.1` 粘贴进地址栏，再把“使用 HTTPS”打开，界面显示 HTTPS 已启用，实际 RPC 仍然是明文 HTTP；保存后每次启动都会继续保持这种不一致。LuCI 的 `luciBaseURL(useHTTPS:)` 又会按开关强制改 scheme，可能造成 RPC 走 HTTP、LuCI 走 HTTPS 的割裂状态。

**建议**：解析后按 `useHTTPS` 统一设置 scheme，或在检测到冲突时明确提示并要求用户确认；更简单的是输入框只接受 host/IP，不保存 scheme。

---

## 4. TOFU 首次连接无条件信任任意证书

`LANTrustDelegate.handleAuthenticationChallenge` 对局域网主机只做叶子证书 SHA-256 指纹的 TOFU：首次见到任意证书就 pin 并放行（`Core/Network/RPCClient.swift:102-107`），不校验证书主机名、有效期或链。pin 存在 `UserDefaults`（`Core/Network/RouterCertificatePinStore.swift:157`），同用户的其他进程可以改写。

这是局域网自签场景下合理的取舍，且后续指纹不匹配时的处理做得不错：取消连接、弹出指纹对比、用户确认后才更新 pin 并重连（`ContentView.swift:68-90`、`RouterAppViewModel.swift:746-758`）。但首次连接仍是典型的 TOFU 盲区，且 pin 的完整性没有保护。

**建议**：首次信任时展示指纹，允许用户与路由器后台核对；把 pin 移到 Keychain 或至少加完整性校验；如果产品接受该风险，在文档中明确说明。

---

## 5. Keychain 的 `WhenUnlockedThisDeviceOnly` 实际未生效

`KeychainStore` 在 add/update 时设置了：

```swift
kSecAttrAccessible = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
```

（`Core/Storage/KeychainStore.swift:175, 187`）

但 `baseQuery` 没有设置 `kSecUseDataProtectionKeychain`（`:222-232`）。macOS 的 legacy login keychain 会忽略 `kSecAttrAccessible`。我用相同 query 做了实测：`SecItemAdd` 成功，但读回的属性中没有 `pdmn`；加上 `kSecUseDataProtectionKeychain` 后返回 `-34018`（缺少 entitlement）。发布流程使用 ad-hoc 签名（`.github/workflows/release.yml`），Data Protection Keychain 在那种签名下不可用，所以不能简单加参数。

实际影响有限：条目仍在 Keychain 加密保存，且 `kSecAttrSynchronizable = false` 阻止了 iCloud 同步；只是“仅本机、解锁时可访问”的额外保证没有真正落地。**建议**：要么在团队签名构建中启用 Data Protection Keychain 并对 ad-hoc 构建降级处理，要么删掉这个不会生效的属性并在注释中说明。

---

## 6. 固件上传的内存峰值

`uploadAndCheckLocalFirmware` 先把整个固件读进 `Data`（`ViewModels/SystemAdminViewModel+UpgradeAndReset.swift:202-219`），随后 `RPCClient.uploadDataInternal` 又把它 append 到内存中的 multipart `body`，最后赋给 `request.httpBody`（`Core/Network/RPCClient.swift:934-950`）。峰值约为固件大小的 2–3 倍；对 50–100 MB 的固件尚可接受，但属于不必要的内存压力。

代码里其实已经有流式实现 `upload(toRemotePath:fileURL:)`（`RPCClient.swift:508-519`、`:835+`），会写临时 multipart 文件后 `session.upload(for:fromFile:)`，但目前**没有任何调用方**。建议固件上传改走该路径。注意：如果后续依赖 HTTP→HTTPS 重定向，当前重定向代理只保留 `originalRequest.httpBody`（`:178`），上传任务的 body 不在 `httpBody` 中，需要单独验证。

---

## 7. 命令菜单绕过未保存修改确认

侧边栏和 tab 切换都走 `requestNavigation`，会检查 `unsavedChangesPageTitle`（`RouterAppViewModel.swift:70-77`）。但 App 的命令菜单直接赋值：

- `⌘,` 连接设置：`App/GLiNetXApp.swift:42`
- `⌘1` 系统概览：`App/GLiNetXApp.swift:50`

复现：在 DNS 页面修改配置但不保存（`Features/Network/DNSSettingsView.swift:160` 已注册 dirty 状态），按 `⌘1`，页面直接切走，草稿丢失，没有“放弃未保存的更改？”提示。属于低概率但真实的数据丢失路径。建议命令菜单也调用 `requestNavigation`。

---

## 8. 死代码 / 重复逻辑

- `ClientsViewModel.runClientsPollingLoop`（`:421`）和 `runFlowPollingLoop`（`:1086`）没有任何调用方；真正的轮询逻辑内联在 `startClientsPolling` / `startFlowPolling` 中，两套逻辑已经出现细节差异（例如对 `isAutoRefreshEnabled` 的处理）。后续很容易改错地方。
- `RPCClient.upload(toRemotePath:fileURL:)`（`:508`）同样没有调用方。

建议删除或让实际轮询调用这些函数，避免维护两份逻辑。

---

## 已验证的优点

- **构建与静态分析干净**：`xcodebuild build`、`xcodebuild analyze` 均成功，0 warning。
- **测试**：708 个测试全部通过（3 个 skipped，其中 2 个是 live 测试）；用 `TEST_RUNNER_GLINETX_LIVE_*` 注入环境变量后，2 个实机只读契约测试在 MT3600BE 上通过（12.2 秒），覆盖 7 大类别和实机 quirk。
- **加密实现**：MD5/SHA-256/SHA-512 crypt 及 `rounds=` 前缀与 OpenSSL 输出逐字节一致。
- **并发与生命周期**：`RPCClient` 是 actor；`PollingTaskBox` 线程安全并在 `deinit` 取消任务；各 ViewModel 使用 generation 丢弃过期响应；轮询在 `onDisappear` / 连接状态变化时停止。
- **网络加固**：禁止跨主机重定向、禁止 HTTPS→HTTP 降级、同主机 POST 保留 body；TOFU 按 host+port 分键；WKWebView 与 RPC 共用 pin；证书不匹配弹窗提供指纹对比。
- **凭据保护**：`RouterCredentials` 的 `description` 已做密码 REDACTED；无 `print`/`NSLog`/`Logger` 输出；复制的敏感内容使用 `org.nspasteboard.ConcealedType` 并定时清除；Keychain 条目关闭 iCloud 同步。
- **健壮性**：大量 `decodeLossy...` 兼容实机字段类型漂移；IPv4/IPv6 校验边界处理严谨；未发现产品代码中的 `fatalError`、`try!` 或裸强制解包。

---

## 建议处理顺序

1. **本地化基础设施**：共享组件改用 `LocalizedStringKey`，ViewModel 文案改 `String(localized:)`，加 CI 检查。
2. **HTTPS 默认值与开关一致性**：默认 HTTPS + 首次指纹确认 + HTTP 警告；修复显式 scheme 覆盖开关的问题。
3. **TOFU 首次信任体验**：展示指纹、pin 完整性。
4. **固件流式上传**，复用现有 `upload(fileURL:)`。
5. 清理死代码、修复命令菜单的未保存确认。

---

## 验证环境说明

当前 `macos/GL.iNetX.xcodeproj/project.pbxproj` 有一处未提交的本地签名修改（`Apple Development` + 团队 ID）。直接用项目现状跑 `xcodebuild test` 会因 app 与 test bundle 的 Team ID 不一致而加载失败；使用 CI 同样的 `CODE_SIGN_IDENTITY="-" CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=""` 覆盖后 708 个测试全部通过。建议把本地团队配置放到 xcconfig，避免误提交。
