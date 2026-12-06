# macOS 客户端二次审查报告

- 审查日期：2026-12-06
- 审查基线：`881e80b fix(macos): remediate code review security, localization, upload, and UX issues`
- 审查范围：`macos/` SwiftUI 客户端（172 个 Swift 文件，约 7.8 万行）；`windows/` 目前只有 README
- 审查方式：只读审查，未修改任何代码；未执行固件刷写或修改路由器配置
- 前次报告：`CODE_REVIEW_macOS.md`（工作区中已被删除，本次未恢复、未覆盖）

## 审查结论

上一轮修复整体有效：默认 HTTPS、scheme 归一化、核心导航/卡片/Toast 本地化、命令菜单未保存确认、取消与轮询测试等都已落地，测试也能稳定通过。

但本轮发现 **一个高优先级功能回归**：固件上传改为流式 `session.upload(for:fromFile:)` 后，在 HTTP → HTTPS 的 301/302 重定向下会丢失文件 body，目标端收到 **0 字节**。此外，退出应用时没有未保存草稿确认，英文本地化仍有枚举/筛选文案回退中文，保存的 HTTP 凭据会在没有明文警告的情况下自动连接。

| 级别 | 问题 |
|---|---|
| 高（功能回归） | HTTP→HTTPS 301/302 重定向后，固件上传变成 0 字节 |
| 中高（数据丢失） | 退出应用没有未保存草稿确认，Cmd-Q 可直接丢失编辑内容 |
| 中（体验） | 英文界面仍有大量枚举/筛选/模式文案显示中文 |
| 中（安全/UX） | 保存的 HTTP 凭据自动连接，明文警告仅在设置页可见 |
| 低（架构风险） | 多处直接写 `selectedDestination`，绕过未保存导航守卫 |
| 低（代码质量） | 2 类 Swift 编译警告 |

---

## 1. 高：HTTP→HTTPS 301/302 重定向会让固件上传变成 0 字节（回归）

**相关位置**

- `macos/GL.iNetX/Core/Network/RPCClient.swift:176-180`：重定向时只复制 `originalRequest.httpBody`
- `macos/GL.iNetX/Core/Network/RPCClient.swift:1160`：流式上传调用 `session.upload(for:fromFile:)`
- `macos/GL.iNetX/Core/Network/RPCClient.swift:837-872`：生成临时 multipart 文件并发起上传
- `macos/GL.iNetX/ViewModels/SystemAdminViewModel+UpgradeAndReset.swift:201-245`：文件选择后的生产上传路径
- `macos/GL.iNetX/Views/System/FirmwareUpgradeView.swift:53`：UI 最终调用 `uploadAndCheckLocalFirmware(fileURL:)`

**原因**

`LANTrustDelegate` 允许同主机的 HTTP→HTTPS 重定向，并强制保持 `POST`，但只把 `originalRequest.httpBody` 复制到新请求。`upload(for:fromFile:)` 的请求体来自临时文件，`httpBody` 为 `nil`；在 301/302 重定向后，URLSession 也不会自动把原文件重新绑定到新请求。因此新请求方法仍是 POST，但 body 为空。

我用与 `LANTrustDelegate` 相同逻辑的本地 URLSession 实验复现：

- 301/302 重定向后，目标端收到 **0 字节**
- 307/308 重定向后，目标端完整收到 1 MiB 测试文件

实机只读验证也确认了触发条件：

```text
HEAD http://192.168.8.1/upload
HTTP/1.1 302 Moved Temporarily
Location: https://192.168.8.1/upload
```

因此，只要使用已保存的 HTTP 凭据或手动关闭 HTTPS，固件上传就会命中该路径。

**影响**

- 固件文件没有真正上传成功，随后 `check_firmware_local` 失败，用户只看到校验失败。
- 可能在路由器 `/tmp/firmware.img` 留下空文件或旧文件，增加误判。
- 这是 `881e80b` 引入的回归：旧 `uploadData` 路径把 multipart 放进 `Data`，`httpBody` 在重定向时可被复制，因此旧实现没有这个问题。

**测试缺口**

现有固件测试主要调用 `uploadAndCheckLocalFirmwareData(filename:data:)`，走的是旧的 `uploadData` 路径，例如：

- `macos/GL.iNetXTests/SystemAdminTests.swift:426`
- `macos/GL.iNetXTests/E2E/Tier1_HappyPath/T1_SystemTests.swift:169`
- `macos/GL.iNetXTests/E2E/Tier4_RealWorldAndLive/T4_RealWorldWorkflowTests.swift:911`

生产 UI 使用的 `uploadAndCheckLocalFirmware(fileURL:)` 没有覆盖重定向场景，所以 711 个测试全绿仍不能发现该问题。

**建议**

1. 上传前把 `/upload` 端点规范化为 HTTPS，避免先走明文再重定向；
2. 或在重定向回调中针对文件上传重新构造 multipart 请求体，而不是只复制 `httpBody`；
3. 增加一个 301/302 重定向的文件上传回归测试，断言目标端收到的字节数与文件一致；
4. 不建议为了修复重定向而把整个固件重新读入内存，否则会重新引入大文件内存峰值。

---

## 2. 中高：退出应用时没有未保存草稿确认

**相关位置**

- `macos/GL.iNetX/ViewModels/RouterAppViewModel.swift:62-90`：未保存状态和 `requestNavigation` 守卫
- `macos/GL.iNetX/App/GLiNetXApp.swift:32-36`：只有 `Window` scene，没有应用终止或窗口关闭代理
- `macos/GL.iNetX/Views/ContentView.swift:90-105`：只在页面切换时弹出“放弃未保存的更改？”
- `macos/GL.iNetX/Features/Applications/AvahiDaemonPluginView.swift:110-113`
- `macos/GL.iNetX/Features/Network/QoSAndSQMViews.swift:164-167`
- `macos/GL.iNetX/Features/Applications/MomoPluginView.swift:168-171`
- `macos/GL.iNetX/Features/Applications/UDPDiscoveryRelayPluginView.swift:108-111`

**问题**

当前守卫只覆盖 `requestNavigation(to:)` 这一条页面切换路径。项目中没有：

- `NSApplicationDelegateAdaptor`
- `applicationShouldTerminate`
- `NSWindowDelegate`
- `windowShouldClose`

因此：

- 用户按 Cmd-Q 退出应用时，不会收到任何未保存提示，草稿直接丢失；
- 关闭窗口时也不会提示；活跃页面的 `.onDisappear` 还会执行 `setUnsavedChanges(false, ...)`，清除 `unsavedChangesPageTitle`；
- 如果用户先关闭窗口再退出应用，连后续的页面切换守卫也不会再拦截。

**影响**

Avahi、Momo、UDP 中继、QoS、SQM、DNS 等页面都可能包含用户刚编辑但尚未应用的配置。应用退出或窗口关闭时没有任何确认，属于实际的数据丢失风险。

**建议**

- 增加 `NSApplicationDelegate` 的 `applicationShouldTerminate`，在 `unsavedChangesPageTitle != nil` 时返回 `.terminateCancel` 并弹出确认；
- 增加窗口关闭代理或 SwiftUI 等价机制，在关闭前复用同一确认对话框；
- 确认“放弃并退出/关闭”后再清除未保存状态，避免 `onDisappear` 提前清标记。

---

## 3. 中：英文界面仍有大量动态枚举/筛选文案未本地化

**相关位置**

- `macos/GL.iNetX/Features/Clients/ClientsListView.swift:328,335,348`
- `macos/GL.iNetX/Features/System/SecurityScanView.swift:218`
- `macos/GL.iNetX/Features/System/SystemLogView.swift:224`
- `macos/GL.iNetX/Features/Network/QoSAndSQMViews.swift:313,615`
- `macos/GL.iNetX/Features/Network/IPv6SettingsView.swift:109`
- `macos/GL.iNetX/Features/Network/DNSSettingsView.swift:270`
- `macos/GL.iNetX/Features/Network/EthernetPortsView.swift:359,440`
- `macos/GL.iNetX/Features/Network/VLANSettingsView.swift:683`
- `macos/GL.iNetX/Features/Clients/ClientEditSheets.swift:531`
- `macos/GL.iNetX/Features/Clients/ParentalControlView.swift:578`
- `macos/GL.iNetX/Features/VPN/VPNDashboardView.swift:546,645`
- `macos/GL.iNetX/Features/Wireless/EasyMeshView.swift:193`
- `macos/GL.iNetX/Features/Internet/NetworkModeView.swift:379`
- `macos/GL.iNetX/Features/Internet/CableWANSectionView.swift:172`
- `macos/GL.iNetX/Features/Internet/MultiWANView.swift:45,300,306,312`
- `macos/GL.iNetX/Features/System/TimedTaskView.swift:305`
- `macos/GL.iNetX/Features/System/SwitchButtonView.swift:422`
- `macos/GL.iNetX/Features/Wireless/WirelessBandSectionView.swift:180`

**问题**

这些位置统一使用 `Text(filter.title)`、`Text(mode.title)`、`Text(option.label)` 等形式。`title` / `label` 是运行时 `String`，`Text(String)` 走 verbatim 初始化器，不查询语言包。

这不是 catalog 缺翻译。大量对应 key 已有英文，例如：

- `全部` → `All`
- `仅在线` → `Online Only`
- `全部级别` → `All Levels`
- `信息 (Info)` → `Info`
- `错误 (Error)` → `Error`
- `工作模式` → `Operating Mode`
- `连接协议` → `Connection Protocol`
- `设备角色` → `Device Role`
- `控制模式` → `Control Mode`

但英文界面下，客户端快速筛选、系统日志级别、安全扫描过滤、QoS 调度模式、IPv6/DNS/VLAN 模式、访问控制模式、VPN 策略类型、EasyMesh 角色、多 WAN 检测协议等仍会显示中文。

**AdGuard 插值字幕**

`macos/GL.iNetX/Features/Applications/AdGuardHomeView.swift:209-217` 先拼接：

```swift
let intervalText = viewModel.adGuardStatsIntervalDays <= 1
    ? "最近 24 小时"
    : "最近 \(viewModel.adGuardStatsIntervalDays) 天"

subtitle: "\(intervalText) · 平均处理耗时 \(String(format: "%.2f", stats.avgProcessingTimeMs)) ms"
```

然后传给 `SectionCardView` 的 `String` 重载。`localizedDisplayString` 只做完整 key 的精确查找，而 catalog 里分别有“最近 24 小时”和“%@ · 平均处理耗时 %@ ms”等 key，却无法匹配运行时拼接后的完整字符串，因此英文界面仍显示中文。

**建议**

- 枚举/筛选属性统一改为 `LocalizedStringResource`，或在使用处显式走 `localizedDisplayString`；
- 对 `Text` 使用可本地化的 key 入口，而不是 `Text(String)`；
- 插值文案使用带格式参数的本地化 key，不要先拼好中文再传给 String 重载；
- 增加英文环境 UI 测试，至少覆盖上述筛选器和 Picker。

---

## 4. 中：保存的 HTTP 凭据会自动连接，明文警告不可见

**相关位置**

- `macos/GL.iNetX/ViewModels/RouterAppViewModel.swift:39`：默认 `useHTTPS = true`
- `macos/GL.iNetX/ViewModels/RouterAppViewModel.swift:279-286`：加载已保存凭据，保留 `useHTTPS = false`
- `macos/GL.iNetX/ViewModels/RouterAppViewModel.swift:272-283`：启动时自动连接
- `macos/GL.iNetX/ViewModels/RouterAppViewModel.swift:316-362`：连接成功后直接切到概览
- `macos/GL.iNetX/Views/ConnectionSettingsView.swift:43-49`：明文 HTTP 警告

**问题**

默认 HTTPS 已修复，但已保存的 HTTP 配置不会被迁移或重新确认：

1. `loadSavedCredentialsIntoForm()` 读取 `saved.useHTTPS`，如果旧配置是 HTTP，就继续保持 HTTP；
2. `bootstrapIfNeeded()` 检测到已保存凭据和密码后直接调用 `connectAndSave`；
3. 连接成功后 `selectedDestination` 从 `.connectionSettings` 切到 `.overview`，设置页的明文警告根本不会被用户看到。

即使路由器会把 HTTP 请求 302 到 HTTPS，初始的登录 POST 和凭据已经在明文 HTTP 上发出。对于局域网内的被动监听者，这仍然暴露管理员密码和会话材料。

**建议**

- 检测到 HTTP 连接时，在主界面或状态栏持续显示明文警告，而不是只在设置页显示；
- 首次使用已保存 HTTP 凭据自动连接前，要求用户确认一次，或提示迁移到 HTTPS；
- 在路由器支持的前提下，把旧 HTTP 凭据迁移为 HTTPS，并保留证书 pin 校验。

---

## 5. 低：直接写 `selectedDestination` 绕过未保存导航守卫

**相关位置**

- `macos/GL.iNetX/Views/SystemOverviewView.swift:208-210`
- `macos/GL.iNetX/Views/SystemOverviewView.swift:260,280`
- `macos/GL.iNetX/Features/Applications/DDNSView.swift:99,302`
- `macos/GL.iNetX/Features/VPN/VPNDashboardView.swift:221,287`
- `macos/GL.iNetX/Features/System/SwitchButtonView.swift:77`
- `macos/GL.iNetX/Features/System/ResetAndRebootView.swift:183,192`
- `macos/GL.iNetX/Features/System/SecurityScanView.swift:313`

**问题**

这些视图直接赋值：

```swift
viewModel.selectedDestination = destination
```

而不是调用：

```swift
viewModel.requestNavigation(to: destination)
```

因此不会经过 `unsavedChangesPageTitle` 检查。当前这些入口大多来自概览、安全扫描等只读页面，实际影响有限；但这是一个容易扩散的架构缺口，一旦从可编辑页面跳转就会直接丢草稿。

**建议**

- 把 `selectedDestination` 改为 `private(set)`，只允许 ViewModel 内部或 `requestNavigation` 修改；
- 保留一个专供测试/特殊流程的显式方法；
- 将所有视图跳转统一收敛到 `requestNavigation(to:)`。

---

## 6. 低：2 类 Swift 编译警告

构建成功，但仍有 2 个根因的警告：

### 6.1 `@preconcurrency` 对 `Equatable` 无效果

`macos/GL.iNetX/Features/Clients/ClientsListView.swift:538`

```swift
private struct ClientRowView: View, @preconcurrency Equatable {
```

编译器提示：

```text
warning: '@preconcurrency' on conformance to 'Equatable' has no effect
```

`ClientRowView` 的 `Equatable` 合成不涉及需要 `@preconcurrency` 的协议要求，直接移除该标注即可。

### 6.2 `DispatchWorkItem` 在 `@Sendable` 闭包中被捕获

`macos/GL.iNetX/Core/Network/RPCClient.swift:1723`

```swift
let fallbackCancel = DispatchWorkItem { [task] in
    task.cancel(with: .normalClosure, reason: nil)
}
DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 1.5, execute: fallbackCancel)
task.send(.string(unsubscribePayload)) { [task] _ in
    fallbackCancel.cancel()
    task.cancel(with: .normalClosure, reason: nil)
}
```

编译器提示：

```text
warning: capture of 'fallbackCancel' with non-Sendable type 'DispatchWorkItem'
in a '@Sendable' closure [#SendableClosureCaptures]
```

同时提示可对 `Dispatch` 使用 `@preconcurrency import`。当前没有观察到运行时问题，但在 Swift 6 严格并发检查下需要处理。建议用可取消的 `Task`/原子标志替代 `DispatchWorkItem` 捕获，或明确隔离该取消逻辑。

---

## 已确认有效的修复

| 上轮问题 | 本轮结果 |
|---|---|
| 默认明文 HTTP | 已改为 HTTPS 默认（`RouterAppViewModel.swift:39`、`RouterCredentials.swift:20`） |
| host 中显式 scheme 覆盖 HTTPS 开关 | 已做 scheme 归一化，保存/加载均保留显式 scheme |
| 侧边栏、卡片、Toast 核心文案不本地化 | 已改为 `String(localized:)`、`LocalizedStringResource` 和 `localizedDisplayString` 重载 |
| 命令菜单绕过未保存确认 | 已改为 `requestNavigation`，并有回归测试 |
| 固件上传 2–3 倍内存峰值 | 正常 HTTPS 路径已改为流式临时文件；但重定向路径引入第 1 节回归 |
| Keychain 可访问性 | 已说明 macOS 登录钥匙串对 `kSecAttrAccessible` 的限制，并关闭同步 |
| 轮询/取消泄漏 | 已有 generation/cancellation 测试覆盖 |

---

## 验证与限制

- 构建：`xcodebuild` Debug 构建成功。
- 测试：711 个测试执行，3 个 live 测试按环境条件跳过，0 失败。
- 测试签名使用：`CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY="-" DEVELOPMENT_TEAM=""`。
- 编译器警告：2 个根因，详见第 6 节。
- 实机只读验证：`HEAD http://192.168.8.1/upload` 返回 `302`，`Location: https://192.168.8.1/upload`。
- 重定向回归：使用与 `LANTrustDelegate` 相同逻辑的本地 URLSession 实验复现，301/302 为 0 字节，307/308 保留完整文件。
- 未执行真实固件上传或刷写，避免改变路由器状态；live 测试因环境条件未在本次测试进程中执行。
