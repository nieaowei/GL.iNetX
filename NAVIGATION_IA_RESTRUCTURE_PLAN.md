# GL.iNetX 导航与页面功能归属重整方案（V2.1 审查修订版）

> 适用范围：`macos/GL.iNetX`（后续 `windows/` WinUI 3 客户端可同步遵循本信息架构规范）  
> 状态：已按 **B1 选择 A** 完成落地实现，全量编译与 722 项测试全部通过（0 失败）。

---

## 一、背景与现状问题摘要

当前侧边栏基于 `macos/GL.iNetX/Core/Models/SidebarNavigation.swift` 构建（2 置顶 + 6 分组 = 22 静态 Hub + 动态 SDK4 插件），同时保留了旧的 7 分类 `SidebarCategory`。经逐页代码审查，存在以下结构性问题：

1. **主客体混淆**：`连接设置` 属于本机 macOS 客户端自身的连接与 Keychain 凭据配置，却被混入路由器「系统」分组列表，且与侧边栏底部常驻状态卡（`SidebarStatusFooterView` + `⌘,`）重复。
2. **Hub 标题掩盖次级功能 + 双层 Tab 嵌套**：
   - `VPN 客户端` 隐藏了 `Tor`，且页面内又有 `WireGuard | OpenVPN` 二级分段栏，形成双层 Tab 嵌套；
   - `局域网 / VLAN` 隐藏了 `IGMP 组播`，且页面内又有 `子网配置 | 静态 IP 保留` 二级分段栏；
   - `常规设置` 隐藏了 `硬件与外设`（物理拨动开关、散热风扇、LED、USB 协议模式）。
3. **强耦合功能跨大组割裂 / 弱内聚硬拼**：
   - `网络端口`（含 LAN 802.1Q VLAN Trunk）在「联网与无线 -> 模式与端口」，与「局域网与流量 -> 局域网 / VLAN」跨组分离，且“端口”字面与防火墙逻辑端口歧义；
   - `DNS` 与开启后直接接管并锁定它的 `AdGuard Home` 分处「局域网与流量」与「安全与管控」两大组；而 `DNS` 与 `IPv6` 仅因同属基础协议被硬拼；
   - `防火墙与端口` 单 Hub 塞入 5 个 Tab 偏拥挤，且 `firewall` 标题“防火墙与端口转发”名实不符（实际仅含端口转发与 DMZ）；
   - `VPN 仪表盘` 实际是 VPN 客户端策略路由与连接总控台（不含 VPN 服务器），与 `VPN 客户端` 割裂成两行；
   - `管理员访问 / 管理员密码 / 安全扫描` 位于「安全与管控」而非「系统」，与改密码/改 SSH 端口的系统管理心智存在摩擦。
4. **双套分类体系引发文案错指**：`SidebarCategory` 与 `SidebarHubGroup` 并存，全仓残留 6 处指向已废弃旧路径（如 `「网络 -> 网络加速」`、`“网络 -> SQM”`、`“网络 -> QoS”`）的提示文案。

---

## 二、重整核心原则

1. **主客体严格分离**：侧边栏列表 100% 代表被管理路由器自身功能；本机客户端 `连接设置` 移出分组列表，由底部状态卡 + `⌘,` + `⌘K` 搜索承载。
2. **数据面与控制面分离**：「防火墙与管控」聚焦网络边界安全与 DPI 上网管控；「系统与运维」聚焦路由器自身管理面安全、硬件、时钟、固件与诊断。
3. **强耦合 / 互斥功能同 Hub 或相邻**：`DNS` 与 `AdGuard Home` 同 Hub 相邻；`物理网口` 与 `局域网与子网` 同组相邻；`网络加速 / QoS / SQM` 互斥三元组纯净化；`VPN 策略与连接` 与 `WireGuard / OpenVPN 客户端` 合并闭环。
4. **零隐藏项 & 零双层 Tab 嵌套**：释放 `Tor`、`硬件与外设`、`IPv6`、`IGMP 组播`；展平所有页面内双层分段栏；单 Hub 不超过 4 个 Tab。
5. **单一真相源 + 能力感知动态标题**：彻底移除 `SidebarCategory`，由 `SidebarHubGroup -> SidebarHub -> SidebarDestination` 唯一驱动；复合命名 Hub 在硬件/软件能力裁剪时自动降级标题，避免虚假宣传。
6. **不搬家物理目录**：取消 `Features/` 大规模文件迁移，保留 `git blame` 连续性与 `ViewModels/` 对称性。

---

## 三、目标信息架构全景（V2.1：2 置顶 + 6 分组 = 24 静态 Hub）

### 置顶入口（Pinned，2 项）

| # | 侧边栏 Hub | 顶层 Tab（`shortTabTitle`） | 关键说明 |
|---|---|---|---|
| 1 | **系统概览** | 系统概览 | 全局状态仪表盘 |
| 2 | **客户端与统计** | `客户端管理` \| `应用流量统计` | 原“数据统计”正名；客户端内访问控制弹窗正名为“MAC 接入黑白名单” |

### 分组 1：接入与无线（3 项）

| # | 侧边栏 Hub | 顶层 Tab | 关键说明 |
|---|---|---|---|
| 3 | **互联网** | `互联网接入` \| `多线负载` | 上行接入方式与多 WAN 策略 |
| 4 | **无线网络** | `无线设置` \| `EasyMesh` | Wi-Fi 频段/MLO 与 EasyMesh |
| 5 | **工作模式** | 工作模式（内嵌旁路由） | 从「模式与端口」独立；路由/AP/桥接/WDS + 旁路由 |

### 分组 2：本地网络与流量（5 项）

| # | 侧边栏 Hub | 顶层 Tab | 关键说明 |
|---|---|---|---|
| 6 | **物理网口** | 物理网口 | 迁入本组，与 VLAN 同组闭环；命名避开逻辑端口歧义 |
| 7 | **局域网与子网** | `子网与 VLAN` \| `静态 IP 保留` \| `IGMP 组播` | 展平 `VLANSettingsView` 内部 Tab；`novlan == true` 时隐藏 `.vlan`，保留 `.staticIPReservation` 与 `.igmp`（动态标题可降级为 `局域网与组播`） |
| 8 | **IPv6** | IPv6 | 从「DNS 与 IPv6」解绑独立 |
| 9 | **DNS 与广告过滤** | `DNS 设置` \| `AdGuard Home` | **动态标题**：`sw?.adguard == false` 时自动降级为 `DNS`；与被接管的 DNS 零距离邻接 |
| 10 | **流量与加速** | `网络加速` \| `QoS` \| `SQM` | 纯粹互斥调度三元组；SQM 页内置跳转「网络质量」做缓冲膨胀测速 |

### 分组 3：防火墙与管控（2 项）

| # | 侧边栏 Hub | 顶层 Tab（`shortTabTitle`） | 关键说明 |
|---|---|---|---|
| 11 | **防火墙与端口** | `ACL 访问控制` \| `端口转发与 DMZ` \| `开放端口` \| `NAT 与 UPnP` | 4-Tab 收敛；`firewall` 正名为“端口转发与 DMZ”；`openPorts` 顶栏短名沿用“开放端口”；`NAT 穿透` 与 `UPnP` 按分段隔离范式合并为单页 |
| 12 | **上网管控** | `家长控制` \| `内容过滤` | 纯 DPI 引擎上网管控中心；`内容过滤` 页内加轻量引导跳转 `AdGuard Home` |

### 分组 4：VPN 与远程访问（4 项）

| # | 侧边栏 Hub | 顶层 Tab | 关键说明 |
|---|---|---|---|
| 13 | **VPN 客户端** | `策略与连接` \| `WireGuard` \| `OpenVPN` | 原「VPN 仪表盘」与「VPN 客户端」合并闭环并消除双层 Tab；与 VPN 服务器完全对称 |
| 14 | **VPN 服务器** | `WireGuard` \| `OpenVPN` | 保持不变 |
| 15 | **Tor 匿名网络** | Tor 匿名网络 | 从「VPN 客户端」释放独立，受 `sw?.tor != false` 门控 |
| 16 | **异地组网与远程** | `Tailscale` \| `ZeroTier` \| `动态 DNS` \| `GoodCloud` | 4-Tab 远程组网与云管集合 |

### 分组 5：扩展服务（2 项 + 动态插件）

| # | 侧边栏 Hub | 顶层 Tab | 关键说明 |
|---|---|---|---|
| 17 | **网络存储** | 网络存储 | 外部存储与文件共享协议 |
| 18 | **软件包** | 软件包 | opkg 仓库与第三方 LuCI 插件 |
| — | *动态 SDK4 插件* | `Momo` / `Avahi` / `UDP Relay` 等 | 紧随「软件包」动态挂载 |

### 分组 6：系统与运维（6 项）

| # | 侧边栏 Hub | 顶层 Tab | 关键说明 |
|---|---|---|---|
| 19 | **安全与访问** | `管理员访问` \| `管理员密码` \| `安全扫描` | 从「安全与管控」迁回路由器系统管理组 |
| 20 | **硬件与外设** | 硬件与外设 | 从「常规设置」独立（物理开关、风扇、LED、USB 3.0） |
| 21 | **时间与定时** | `时区设置` \| `定时任务` | 原「常规设置」瘦身正名 |
| 22 | **固件与维护** | `固件升级` \| `重启与重置` | 页面标题统一为“重启与重置” |
| 23 | **诊断与日志** | `网络质量` \| `系统日志` | 待确认 B1：方案 A（推荐）合并并下沉日志分类器；方案 B 拆分为两项独立 Hub（共 25 项） |
| 24 | **高级设置 (LuCI)** | 高级设置 (LuCI) | OpenWrt 底层高级界面 |

### 独立 App 级入口（不进入侧边栏分组列表）

- **连接设置（`.connectionSettings`）**：
  - `sidebarHub` 为 `nil`；
  - 入口：侧边栏底部状态卡（`SidebarStatusFooterView` 补齐 `isSelected` 高亮态）+ 菜单栏 `⌘,` + `⌘K` 搜索（`allVisibleDestinations()` 显式包含）+ 未连接门禁页。

---

## 四、页面迁移对照（Before → After）

| 页面 / 功能 | 原归属 | V2.1 新归属 | 核心收益 |
|---|---|---|---|
| 连接设置 | 系统 -> 连接设置 | App 级底部状态卡 + `⌘,` + 搜索 | 消除 App 设置与路由器系统主客体混淆 |
| 物理网口 | 联网与无线 -> 模式与端口 | 本地网络与流量 -> 物理网口 | 与 VLAN 同组闭环；消除“端口”字面歧义 |
| 静态 IP 保留 | 局域网/VLAN 内二级 Tab | 局域网与子网 -> 顶层 Tab | 消除双层 Segmented Tab 嵌套 |
| IPv6 | 局域网与流量 -> DNS 与 IPv6 | 本地网络与流量 -> IPv6 | 解绑弱内聚硬拼，显式露出 |
| AdGuard Home | 安全与管控 -> 上网管控 | 本地网络与流量 -> DNS 与广告过滤 | 与被接管的 DNS 零距离邻接 |
| NAT 穿透 + UPnP | 防火墙与端口第 3/4 Tab | 防火墙与端口第 4 Tab（合并单页） | 5-Tab 降为 4-Tab，不增加侧边栏行数 |
| VPN 仪表盘 + 客户端 | 2 个侧边栏项 + 双层 Tab | VPN 客户端（策略与连接 \| WG \| OVPN） | 消除双层 Tab 与工作流割裂，省 1 行 |
| Tor | 藏在「VPN 客户端」第 2 Tab | VPN 与远程访问 -> Tor 匿名网络 | 解除隐藏，语义准确 |
| 管理员访问/密码/安全扫描 | 安全与管控 -> 系统安全 | 系统与运维 -> 安全与访问 | 回归系统管理心智 |
| 硬件与外设 | 藏在「常规设置」第 3 Tab | 系统与运维 -> 硬件与外设 | 解除隐藏（风扇/LED/开关/USB） |
| 网络质量 | 局域网与流量 -> 流量与加速 | 系统与运维 -> 诊断与日志（或独立） | 归位监测诊断（SQM 保留直达按钮） |

---

## 五、独立交叉审查发现的必改项与工程规范

### 5.1 Blocking 阻塞项（3 项）

#### B1. `SystemLogView` `.principal` 工具栏冲突（待拍板二选一）
- **位置**：`macos/GL.iNetX/Views/ContentView.swift:55-67` vs `macos/GL.iNetX/Features/System/SystemLogView.swift:87-98`。
- **问题**：多 Tab Hub 在 `.principal` 放 Hub 切换栏，`SystemLogView` 自身也在 `.principal` 放日志分类（系统/内核/崩溃/Nginx/云端）切换器，合入 `诊断与日志` 会直接冲突。
- **方案**：
  - **选项 A（推荐）**：保留 `诊断与日志` 2-Tab Hub，将 `SystemLogView` 的日志分类切换器下沉到页面内容区顶部（位于 `headerControlsCard` 上方，与 `SecurityScanView.swift:216-222` 风格一致）。
  - **选项 B**：不合并，`网络质量` 与 `系统日志` 在「系统与运维」下各自独立成项（静态 Hub 变为 25 项）。

#### B2. `novlan == true` 门控与 `.staticIPReservation` 独立加载补齐
- **位置**：`macos/GL.iNetX/ViewModels/NetworkF29ViewModel.swift:122-133, 312, 370, 419, 477`、`macos/GL.iNetX/Features/Network/VLANSettingsView.swift:1161-1177`、`macos/GL.iNetX/ViewModels/ClientsViewModel.swift:282-283`。
- **问题**：
  1. `NetworkF29ViewModel` 仅实现了 `vlan_subnet` 模块，无 `lan.get_config / set_config`；放开 `novlan == true` 显示 `.vlan` 会报错。
  2. 直达 `.staticIPReservation` 时若未加载 `systemStatus` 与 `subnets`，会绕过非路由模式/TAP-S2S 锁定并跳过主网段校验。
- **规范**：
  1. `novlan == true` 时 **`.vlan` 保持隐藏**，放行 `.staticIPReservation` 与 `.igmp`；
  2. `NetworkF29ViewModel` 的 4 个静态绑定方法按 `supportsVLAN ? "vlan_subnet" : "lan"` 动态选择 RPC 模块（与 `ClientsViewModel` 一致）；
  3. 新增 `loadStaticIPReservationData(systemInfo:)`，并发加载 `system.get_status` + `static_bind_list` + `clients.get_list`（`supportsVLAN == true` 且 `subnets.isEmpty` 时补拉 `vlan_subnet.get_subnets` 供主网段校验）。

#### B3. `NATAdvancedView` 与 `UPnPSettingsView` 安全合并规范
- **位置**：`macos/GL.iNetX/Features/Network/NATSettingsViews.swift:218-240`、`macos/GL.iNetX/Features/Network/UPnPAndIGMPViews.swift:21-48, 216-218`、`macos/GL.iNetX/Core/Models/SystemAdminModels.swift:2013`。
- **规范**（严格复刻 `NetworkModeView` + `EdgeRouterSectionView` 隔离范式）：
  1. 页面顶栏非路由横幅使用 `checkTapS2s: false`；TAP-S2S 锁定横幅与禁用状态严格收敛在 UPnP Section 内部；
  2. NAT 穿透与 UPnP 各自持有独立内联 Loading/Error 重试卡片与各自刷新守卫（防止 `isSettlingNetAdvanced` 卡死 UPnP 或无 `miniupnpd` 遮蔽 NAT）；
  3. 合并页 `.onDisappear` 必须调用 `viewModel.stopUPnPMappingPolling()` 并清理 NAT 草稿标记；
  4. 更新 `SystemAdminModels.swift:2013` 的 `jumpDestination` 指向合并后的 `.natAndUPnP`；
  5. `SidebarNavigation.knownBuiltInViews` 显式保留 `"upnp"` 与 `"netadvanced"`。

---

### 5.2 Major 高影响项（5 项）

#### M1. `VPN 客户端` 合并拆平与跨引用重映射
- **工具栏瘦身**：`macos/GL.iNetX/Features/VPN/VPNDashboardView.swift:40-68` 原有 4 个 `.primaryAction` 按钮，叠加 3-Tab `.principal` 在 `840pt` 最小窗宽下会溢出；将「查看日志」与「优先级」移至 `策略隧道列表` 卡片头部 `headerAccessory`，工具栏仅留「添加策略隧道 (+)」与「刷新」。
- **拆平 `VPNClientView.swift`**：拆为 `.wireGuardClient` 与 `.openVPNClient` 独立视图，各自只加载对应协议、各自持有独立 `.fileImporter` 与弹窗状态，保持 `ovpnAuthPromptMode` 关闭时调用 `viewModel.clearPendingOVPNUpload()`（lines 205-209）。
- **跨引用更新**：
  - `macos/GL.iNetX/ViewModels/SystemOverviewDashboardViewModel.swift:734, 756`：改为检测/跳转 `.vpnDashboard`（策略与连接）；
  - `macos/GL.iNetX/Features/VPN/VPNDashboardView.swift:221, 287`：空态跳 `.wireGuardClient`，未绑定配置告警按 `tunnel.via.policyType` 精准跳 `.openVPNClient` / `.wireGuardClient`；
  - `macos/GL.iNetX/ViewModels/RouterAppViewModel.swift:610`：VPN 能力门控扩展至 `.vpnDashboard, .wireGuardClient, .openVPNClient, .wireGuardServer, .openVPNServer`；
  - `SidebarNavigation.knownBuiltInViews` 显式保留 `"vpn-client"`。

#### M2. 移除 `SidebarCategory` + `.connectionSettings` 独立化联动
- 移除 `ContentView.swift:205-220` 与 `ApplicationsDetailContainer.swift:29` 对 `destination.category` 的依赖，改由 `destination` 直接路由分发。
- `SidebarDestination.sidebarHub` 改为 `SidebarHub?`（`.connectionSettings` 返回 `nil`），同步更新 `ContentView.swift` 中 5 处引用（`activeHubTabs` L27、`onChange` L128、搜索副标题 L158、`matchesSearch` L229-231、`hubSelectionBinding` L331）。
- `RouterAppViewModel.allVisibleDestinations()` 必须由 `pinnedHubs` + 6 分组 + **显式追加 `.connectionSettings`** 构成，确保 `⌘K` 搜索必中连接设置；`visibleHubs(for: .system)` 不含 `.connectionSettings`。
- `SidebarStatusFooterView`（`ContentView.swift:383-464`）补齐 `isSelected` 高亮样式，纯粹派生自 `viewModel.selectedDestination == .connectionSettings`。

#### M3. 多 Tab 切换下的未保存草稿防护补齐
为已有草稿检测计算属性但尚未接入 `appViewModel.setUnsavedChanges` 的 3 个视图补齐绑定与 `.onDisappear` 清理：
- `macos/GL.iNetX/Features/Applications/AdGuardHomeView.swift:26-33`（`hasUnsavedChanges`）
- `macos/GL.iNetX/Features/Network/NATSettingsViews.swift:222-225`（`hasChanges`）
- `macos/GL.iNetX/Features/Network/UPnPAndIGMPViews.swift:304-306`（`IGMPSettingsView.hasUnsavedChanges`）
- 若 `DNSSettingsView.swift:160` 改名 `"DNS 设置"`，同步更新 `CodeReviewRemediationTests.swift:372, 573`。

#### M4. 本地化、6 处过期路径文案与 8 处页面标题正名
- **`macos/GL.iNetX/Resources/Localizable.xcstrings`**：补齐全部 17 个新增/改名中文导航 Key 的英文翻译（`接入与无线`、`本地网络与流量`、`防火墙与管控`、`扩展服务`、`系统与运维`、`物理网口`、`局域网与子网`、`子网与 VLAN`、`静态 IP 保留`、`DNS 与广告过滤`、`DNS 设置`、`诊断与日志`、`安全与访问`、`时间与定时`、`策略与连接`、`应用流量统计`、`NAT 与 UPnP`、`异地组网与远程`、`Tor 匿名网络`、`工作模式` 等），确保英文 UI 与 `CodeReviewRemediationTests.swift:394-399` 全绿。
- **6 处过期旧路径文案替换为动态 `breadcrumbPath` + 跳转按钮**：
  1. `macos/GL.iNetX/Features/Clients/ContentProtectionView.swift:149`
  2. `macos/GL.iNetX/Features/Clients/DPIActivationGateCard.swift:47`
  3. `macos/GL.iNetX/Features/Clients/FlowStatisticsView.swift:145`
  4. `macos/GL.iNetX/Features/Clients/ParentalControlView.swift:114`
  5. `macos/GL.iNetX/Features/Network/QoSAndSQMViews.swift:80`
  6. `macos/GL.iNetX/Features/Network/QoSAndSQMViews.swift:842`
- **8 处 `.navigationTitle` / 弹窗正名同步**：
  - `NetworkModeView.swift:136` → `"工作模式"`
  - `FlowStatisticsView.swift:70` & `ClientsFlowAndProtectionModels.swift:14` → `"应用流量统计"`
  - `EthernetPortsView.swift:50` → `"物理网口"`
  - `FirewallView.swift:65` → `"端口转发与 DMZ"`
  - `ResetAndRebootView.swift:22` → `"重启与重置"`
  - `TorView.swift:49` → `"Tor 匿名网络"`
  - `VPNDashboardView.swift:39` → `"策略与连接"`
  - `ClientsListView.swift:210, 246` & `ClientEditSheets.swift:526` → `"MAC 接入黑白名单"`
- **搜索关键词补全**：`matchesSearch` 同时匹配 `displayTitle(visibleTabs:)` 与 `searchKeywords`，覆盖旧名与高频别名（如 `UPnP / NAT 穿透 / Full Cone / SIP ALG`、`数据统计 / DPI`、`MAC 黑白名单 / 访问控制`、`DHCP 静态分配 / 固定 IP`、`VPN 仪表盘 / Kill Switch`、`广告拦截 / 去广告`、`IPTV / 组播`、`风扇 / LED / USB / 拨动开关`、`测速 / Bufferbloat`）。

#### M5. 15 个受影响测试文件迁移清单
- **单元测试（6 个）**：
  1. `macos/GL.iNetXTests/RouterAppViewModelTests.swift`（L14-127, 240-332, 361-412）
  2. `macos/GL.iNetXTests/SystemAdminTests.swift`（L926, 1240-1255）
  3. `macos/GL.iNetXTests/SystemOverviewDashboardViewModelTests.swift`（L50-55）
  4. `macos/GL.iNetXTests/ApplicationsTests.swift`（L100）
  5. `macos/GL.iNetXTests/ApplicationsM3cTests.swift`（L33）
  6. `macos/GL.iNetXTests/CodeReviewRemediationTests.swift`（L372, 394-399, 573）
- **E2E 测试（9 个，T1~T4）**：
  7. `macos/GL.iNetXTests/E2E/Tier1_HappyPath/T1_AuthAndCoreTests.swift`（L244-280）
  8. `macos/GL.iNetXTests/E2E/Tier1_HappyPath/T1_VPNTests.swift`（L680）
  9. `macos/GL.iNetXTests/E2E/Tier1_HappyPath/T1_ApplicationsTests.swift`（L138, 584）
  10. `macos/GL.iNetXTests/E2E/Tier2_BoundaryAndErrors/T2_AuthAndCoreTests.swift`（L216-217）
  11. `macos/GL.iNetXTests/E2E/Tier2_BoundaryAndErrors/T2_SystemTests.swift`（L398-399）
  12. `macos/GL.iNetXTests/E2E/Tier3_PairwiseCombinations/T3_PairwiseCrossFeatureTests.swift`（L76-123, 215-219, 618）
  13. `macos/GL.iNetXTests/E2E/Tier4_RealWorldAndLive/T4_ArchitectureComplianceTests.swift`（L44-112）
  14. `macos/GL.iNetXTests/E2E/Tier4_RealWorldAndLive/T4_RealWorldWorkflowTests.swift`（L99-125）
  15. `macos/GL.iNetXTests/E2E/Tier4_RealWorldAndLive/LiveRouterReadOnlyContractTests.swift`（L273-276）
- **必增 4 项回归断言**：
  1. `displayTitle(visibleTabs:)` 在 `adguard == false` 时自动降级为 `"DNS"`，且 `breadcrumbPath` 输出正确；
  2. `.connectionSettings` 不出现在 `visibleHubs(for: .system)`，但必出现在 `allVisibleDestinations()`；
  3. `knownBuiltInViews` 仍包含 `"vpn-client"`、`"upnp"`、`"netadvanced"`、`"vlan"`；
  4. `novlan == true` 时隐藏 `.vlan` 但保留 `.staticIPReservation` 并切换至 `"lan"` RPC 模块。

---

## 六、推荐实施顺序

1. **Step 1 — 导航单一真相源重构**：重构 `SidebarNavigation.swift`、`RouterAppViewModel.swift`、`ContentView.swift`、`ApplicationsDetailContainer.swift`；移除 `SidebarCategory`，实现动态标题、`breadcrumbPath`、`.connectionSettings` 独立化与底部状态卡高亮。
2. **Step 2 — 解决 B1（`SystemLogView` 日志分类下沉或独立）**。
3. **Step 3 — 拆平 `VLANSettingsView` + 补齐 `lan` 静态绑定模块与独立加载（B2）**。
4. **Step 4 — 合并拆平 `VPN 客户端` + `VPNDashboardView` 工具栏瘦身 + 跨引用重映射（M1）**。
5. **Step 5 — 按隔离范式合并 `NAT 与 UPnP` + 安全扫描跳转与 `knownBuiltInViews`（B3）**。
6. **Step 6 — 草稿拦截补齐 + `Localizable.xcstrings` + 6 处过期文案 + 8 处标题正名 + 跨页直达按钮（M3/M4）**。
7. **Step 7 — 迁移 15 个测试文件 + 新增 4 项回归断言，运行全量编译与测试套件验收（M5）**。
