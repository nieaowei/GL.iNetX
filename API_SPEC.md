# GL-MT3600BE 原生 WebUI 后端接口规范 (`API_SPEC.md`)

> 本文档基于 `/Users/nekilc/Downloads/GL.iNetX/sources/mt3600be/www/` 下全量前端源码（`js/app.49f8bf32.js.gz`、58 个 `views/*.common.js(.gz)`、`index.html`、`gl_home.html`、`cgi-bin/` 与 `luci-static/`）提取、校验并汇总而成。
>
> - **严格性原则**：所有请求 `params` 与响应字段均严格依据前端源码中实际构造、解构或访问的属性记录；前端未显式解构或访问响应字段的接口，均明确标注“响应字段未在前端显式解构”，严禁凭空猜测字段。
> - **覆盖范围**：涵盖全部 58 个视图文件（17 个网络模块、5 个无线与客户端模块、14 个官方应用与扩展插件模块、12 个系统管理模块、10 个核心认证/总览/VPN 模块）及核心框架 `app.49f8bf32.js.gz`。

---

## 文档目录（Table of Contents）

- [第 0 章：通用 `/rpc` 协议规范](#第-0-章通用-rpc-协议规范)
  - [0.1 JSON-RPC 2.0 封包与传输规范](#01-json-rpc-20-封包与传输规范)
  - [0.2 挑战码认证与密码哈希算法](#02-挑战码认证与密码哈希算法)
  - [0.3 Session 管理（`Admin-Token`）](#03-session-管理admin-token)
  - [0.4 通用错误码（JSON-RPC 层与 `coreErrTips`）](#04-通用错误码json-rpc-层与-coreerrtips)
  - [0.5 全局公共 RPC 调用（`app.49f8bf32.js.gz`）](#05-全局公共-rpc-调用app49f8bf32jsgz)
  - [0.6 全局上传 / 下载与探活规范](#06-全局上传--下载与探活规范)
- [第 1 章：互联网与网络](#第-1-章互联网与网络)
  - [1.1 互联网接入（以太网 WAN / WISP / Tethering / 蜂窝 / eSIM / Simo）](#11-互联网接入gl-sdk4-ui-internetcommonjsgz)
  - [1.2 蜂窝详情](#12-蜂窝详情gl-sdk4-ui-cellular-detailcommonjsgz)
  - [1.3 NAT / SIP ALG 高级设置](#13-nat--sip-alg-高级设置gl-sdk4-ui-netadvancedcommonjsgz)
  - [1.4 多线负载（Multi-WAN）](#14-多线负载gl-sdk4-ui-multiwancommonjsgz)
  - [1.5 端口转发 / DMZ](#15-端口转发--dmzgl-sdk4-ui-firewallviewcommonjsgz)
  - [1.6 DNS](#16-dnsgl-sdk4-ui-dnsviewcommonjsgz)
  - [1.7 网络模式（Router / AP / Relay / WDS / Passthrough）](#17-网络模式gl-sdk4-ui-bridgecommonjsgz)
  - [1.8 IPv6](#18-ipv6gl-sdk4-ui-ipv6commonjsgz)
  - [1.9 NAT 加速](#19-nat-加速gl-sdk4-ui-netnatcommonjsgz)
  - [1.10 网口管理](#110-网口管理gl-sdk4-ui-ethernet-portcommonjsgz)
  - [1.11 LAN / DHCP / VLAN 子网](#111-lan--dhcp--vlan-子网gl-sdk4-ui-vlancommonjsgz)
  - [1.12 UPnP](#112-upnpgl-sdk4-ui-upnpcommonjsgz)
  - [1.13 IGMP 代理](#113-igmp-代理gl-sdk4-ui-igmpcommonjsgz)
  - [1.14 QoS](#114-qosgl-sdk4-ui-qoscommonjsgz)
  - [1.15 SQM](#115-sqmgl-sdk4-ui-sqmcommonjsgz)
  - [1.16 动态 DNS（DDNS）](#116-动态-dnsgl-sdk4-ui-dynamicdnscommonjsgz)
  - [1.17 网络质量监测](#117-网络质量监测gl-sdk4-ui-network-qualitycommonjsgz)
- [第 2 章：无线与客户端](#第-2-章无线与客户端)
  - [2.1 无线配置（2.4GHz / 5GHz / 6GHz / S1G / 访客 / Wi-Fi 7 MLO）](#21-无线配置gl-sdk4-ui-wirelesscommonjsgz)
  - [2.2 客户端管理（在线/离线、速率、限速、黑白名单、静态绑定、VPN 分流）](#22-客户端管理gl-sdk4-ui-clientscommonjsgz)
  - [2.3 MAC / IP 访问控制（ACL）](#23-mac--ip-访问控制gl-sdk4-ui-acl-viewcommonjsgz)
  - [2.4 流量统计与 DPI 应用控制](#24-流量统计与-dpi-应用控制gl-sdk4-ui-flowstatisticscommonjsgz)
  - [2.5 Mesh 组网与拓扑管理](#25-mesh-组网与拓扑管理gl-sdk4-ui-meshcommonjsgz)
- [第 3 章：官方应用与插件](#第-3-章官方应用与插件)
  - [3.1 AdGuard Home](#31-adguard-homegl-sdk4-ui-adguardhomecommonjsgz)
  - [3.2 Tailscale](#32-tailscalegl-sdk4-ui-tailscaleviewcommonjsgz)
  - [3.3 ZeroTier](#33-zerotiergl-sdk4-ui-zerotierviewcommonjsgz)
  - [3.4 网络存储（Samba / WebDAV / DLNA）](#34-网络存储gl-sdk4-ui-nasviewcommonjsgz)
  - [3.5 家长控制（Parental Control）](#35-家长控制gl-sdk4-ui-parental-controlcommonjsgz)
  - [3.6 Bark 家长控制](#36-bark-家长控制gl-sdk4-ui-barkcommonjsgz)
  - [3.7 内容保护（Content Protection）](#37-内容保护gl-sdk4-ui-contentprotectioncommonjsgz)
  - [3.8 软件包管理（Plugins）](#38-软件包管理gl-sdk4-ui-pluginscommonjsgz)
  - [3.9 扩展插件：Momo](#39-扩展插件momogl-sdk4-ui-momocommonjs)
  - [3.10 扩展插件：Avahi Daemon](#310-扩展插件avahi-daemongl-sdk4-ui-avahi-daemoncommonjs)
  - [3.11 扩展插件：UDP Discovery Relay](#311-扩展插件udp-discovery-relaygl-sdk4-ui-udp-discovery-relaycommonjs)
  - [3.12 GoodCloud 云日志](#312-goodcloud-云日志gl-sdk4-ui-cloudcommonjsgz)
  - [3.13 AstroWarp / GoodPas](#313-astrowarp--goodpasgl-sdk4-ui-goodpascommonjsgz)
  - [3.14 短信与短信转发（SMS）](#314-短信与短信转发gl-sdk4-ui-smscommonjsgz)
- [第 4 章：系统管理](#第-4-章系统管理)
  - [4.1 固件升级与本地上传](#41-固件升级与本地上传gl-sdk4-ui-upgradecommonjsgz)
  - [4.2 定时任务（LED / 屏幕 / 重启 / Wi-Fi）](#42-定时任务gl-sdk4-ui-timedtaskcommonjsgz)
  - [4.3 时区与 NTP](#43-时区与-ntpgl-sdk4-ui-timezonecommonjsgz)
  - [4.4 侧边物理拨动开关映射](#44-侧边物理拨动开关映射gl-sdk4-ui-btnsettingscommonjsgz)
  - [4.5 系统日志查看与导出](#45-系统日志查看与导出gl-sdk4-ui-logviewcommonjsgz)
  - [4.6 管理员密码修改](#46-管理员密码修改gl-sdk4-ui-admin-passwordcommonjsgz)
  - [4.7 重启与恢复出厂](#47-重启与恢复出厂gl-sdk4-ui-resetcommonjsgz)
  - [4.8 管理访问控制（端口 / HTTPS / SSH / WAN 访问）](#48-管理访问控制gl-sdk4-ui-management-controlcommonjsgz)
  - [4.9 高级设置 / LuCI 安装](#49-高级设置--luci-安装gl-sdk4-ui-advancedcommonjsgz)
  - [4.10 进度等待页（Process）](#410-进度等待页gl-sdk4-ui-processcommonjsgz)
  - [4.11 安全扫描（Security Scan）](#411-安全扫描gl-sdk4-ui-secure-scancommonjsgz)
  - [4.12 账号与云服务解绑](#412-账号与云服务解绑gl-sdk4-ui-accountcommonjsgz)
- [第 5 章：系统总览与 VPN](#第-5-章系统总览与-vpn)
  - [5.1 登录认证（Login）](#51-登录认证gl-sdk4-ui-logincommonjsgz)
  - [5.2 初始化向导（Welcome）](#52-初始化向导gl-sdk4-ui-welcomecommonjsgz)
  - [5.3 系统总览（Overview）](#53-系统总览gl-sdk4-ui-overviewcommonjsgz)
  - [5.4 全局主框架（Home）](#54-全局主框架gl-sdk4-ui-homecommonjsgz)
  - [5.5 VPN Dashboard](#55-vpn-dashboardgl-sdk4-ui-vpndashboardcommonjsgz)
  - [5.6 VPN Client（OpenVPN & WireGuard）](#56-vpn-clientgl-sdk4-ui-vpn-clientcommonjsgz)
  - [5.7 WireGuard Server](#57-wireguard-servergl-sdk4-ui-wgservercommonjsgz)
  - [5.8 OpenVPN Server](#58-openvpn-servergl-sdk4-ui-ovpnservercommonjsgz)
  - [5.9 Tor](#59-torgl-sdk4-ui-torviewcommonjsgz)
  - [5.10 EdgeRouter](#510-edgeroutergl-sdk4-ui-edgeroutercommonjsgz)
- [第 6 章：非 `/rpc` 特殊接口汇总及 OpenWrt `/ubus` / `/cgi-bin/luci` 路由清单](#第-6-章非-rpc-特殊接口汇总及-openwrt-ubus--cgi-binluci-路由清单)
  - [6.1 非 `/rpc` 特殊 HTTP / WebSocket 接口汇总](#61-非-rpc-特殊-http--websocket-接口汇总)
  - [6.2 `www/cgi-bin/` 文件清单](#62-wwwcgi-bin-文件清单)
  - [6.3 OpenWrt `/ubus` 与 `/cgi-bin/luci` 路由路径清单及引用说明](#63-openwrt-ubus-与-cgi-binluci-路由路径清单及引用说明)

---

## 第 0 章：通用 `/rpc` 协议规范

### 0.1 JSON-RPC 2.0 封包与传输规范

- **Endpoint**: `POST /rpc`
- **前端封装函数**: `window.$rpcRequest(method, params, options)`（`Vue.prototype.$rpcRequest`，位于 `js/app.49f8bf32.js.gz` 模块 `485b`）与旧封装 `window.$request` / `$rpc`（模块 `ff66`）。
- **默认超时**: `10000 ms`（若 Vuex `getters.specificTime.api_extra` 存在，额外追加 `api_extra * 1000 ms`；`timeout: 0` 表示不超时）。
- **请求体格式**:
  ```json
  {
    "jsonrpc": "2.0",
    "id": 1,
    "method": "<top_level_method | call>",
    "params": ["<sid>", "<module>", "<method>", { ... }]
  }
  ```
  - 顶层方法（`challenge`、`login`、`alive`、`logout`）的 `params` 为对象 `{ ... }`。
  - 业务模块调用统一使用 `method: "call"`，`params` 为 4 元数组 `["<sid>", "<module>", "<method>", <params_obj>]`（个别无参调用省略第 4 项）。
- **响应体格式**:
  ```json
  {
    "jsonrpc": "2.0",
    "id": 1,
    "result": { ... },
    "error": { "code": -32000, "message": "..." }
  }
  ```
  - 响应拦截器校验 `typeof data === "object" && data.jsonrpc === "2.0"`，否则抛出 `{ type: "rpc", message: "rpc rpcRequest: Invalid msg" }`。
  - 若 `result` 中包含 `err_msg` 或 `err_code`，前端判定为业务错误 `{ type: "api", code: result.err_code, message: result.err_msg, ...rest }`。
  - **实机契约补充**：顶层 RPC `alive` 与 `logout` 在会话有效或登出成功时实机均返回 `{"jsonrpc": "2.0", "id": ..., "result": null}`（非布尔或对象），客户端须兼容 `result: null`（如 `NullResultRepresentable` / `callVoid`）。

### 0.2 挑战码认证与密码哈希算法

定义于 `views/gl-sdk4-ui-login.common.js.gz` 与 `js/app.49f8bf32.js.gz`（模块 `d714`、`db6f`）：

1. 调用顶层 RPC `challenge({ username })` 获取 `{ alg, nonce, salt }`。
2. 使用 Unix Crypt（`this.$up.crypt(password, "$" + alg + "$" + salt + "$")`）生成影子密文 `o`：
   - `alg === 1`: MD5-crypt（`$1$<salt>$`，salt 截断至 8 字符）
   - `alg === 5`: SHA256-crypt（`$5$<salt>$`，salt 截断至 16 字符）
   - `alg === 6`: SHA512-crypt（`$6$<salt>$`，salt 截断至 16 字符）
3. 计算登录哈希：`hash = SHA256_hex(username + ":" + o + ":" + nonce)`（`this.$getHash`）。
4. 调用顶层 RPC `login({ username, hash })` 完成登录并写入 `Admin-Token`。

### 0.3 Session 管理（`Admin-Token`）

- **存储位置**: Cookie `Admin-Token`（通过 `getCookie("Admin-Token")` 读取；登录成功后由服务端 `Set-Cookie` 或 URL `?id=` 参数写入 `document.cookie = "Admin-Token=" + id`）。
- **自动注入规则**:
  - 当 `method === "call"` 且 `Array.isArray(params)` 时：若 `params[0]` 为非空真值（如 `"sid"`），自动替换为 `getCookie("Admin-Token") || ""`；若 `params[0]` 为 `""`（未登录白名单接口，如 `ui.check_initialized`、`ui.get_lang`、`ui.load_locales`、`system.get_timezone_list`、`ui.get_wifi_config_init`、`ui.init`、`screen.get_lock_status`），则保留 `""`。
  - 当 `params` 为对象且包含 `sid` 属性（如 `alive`、`logout`）时，自动将 `params.sid` 替换为 `getCookie("Admin-Token") || ""`。
- **失效处理**: 当响应 `error.message === "Access denied"` 时，清除 `document.cookie = "Admin-Token= "` 并跳转至 `login` 路由（携带 `goBack`）。

### 0.4 通用错误码（JSON-RPC 层与 `coreErrTips`）

#### JSON-RPC 层错误
| 条件 | `error.type` | 前端行为 |
|---|---|---|
| `error.message === "Login fail number over limit"` | `"loginOverLimit"` | 提示 `login.retry_after`（读取 `error.data.wait`） |
| `error.message === "Access denied"` | `"accessDenied"` | 清空 `Admin-Token`，跳转登录页 |
| `error.code === -32602` | `"invalidParams"` | 提示 `err.param_illegal_msg [code]` |
| 请求超时或 `"Network Error"` | `"timeout"` | 30s 节流提示 `msg.request_timeout_tip` |
| 其他 `error` | `"unknown"` | 提示 `msg.unknown_err` |

#### 全局 `coreErrTips` 业务错误码表（`coreErrTips.js`）
| `err_code` | i18n Key | 含义 |
|---|---|---|
| `20001013` | `vpn_err.param_has_rce_risk_msg` | 参数存在 RCE 风险 |
| `20001014` | `vpn_err.get_conf_file_fail_msg` | 获取配置文件失败 |
| `20001015` | `vpn_err.get_conf_fail_msg` | 获取配置失败 |
| `20001017` | `vpn_err.target_if_already_run_msg` | 目标接口已在运行 |
| `20001018` | `vpn_err.no_execute_program_msg` | 缺少可执行程序 |
| `20001020` | `vpn_err.no_key_file_msg` | 缺少密钥文件 |
| `20001021` | `vpn_err.no_cert_key_file_msg` | 缺少证书密钥文件 |
| `20001022` | `vpn_err.no_openssl_tool_msg` | 缺少 OpenSSL 工具 |
| `20001025` | `vpn_err.get_local_ipv4_net_fail_msg` | 获取本地 IPv4 网段失败 |
| `20001026` | `vpn_err.get_local_ipv6_net_fail_msg` | 获取本地 IPv6 网段失败 |
| `20001027` | `vpn_err.conflicts_with_local_addr_v4_msg` | 与本地 IPv4 地址冲突 |
| `20001028` | `vpn_err.conflicts_with_local_addr_v6_msg` | 与本地 IPv6 地址冲突 |
| `20001029` | `vpn_err.client_if_conflict_msg` | 客户端接口冲突 |
| `20001033` | `vpn_err.port_be_used_msg` | 端口已被占用 |
| `20001100` | `vpn_err.invalid_login_info_msg` | 无效的登录信息 |
| `20001102` | `vpn_err.no_passwd_msg` | 未提供密码 |
| `20001103` | `vpn_err.to_many_conf_item_msg` | 配置项过多 |
| `20001104` | `vpn_err.country_count_zero_msg` | 国家数量为 0 |
| `20001105` | `vpn_err.err_auth_type_val_msg` | 认证类型值错误 |
| `20001106` | `vpn_err.invalid_ip_addr_msg` | 无效 IP 地址 |
| `20001107` | `vpn_err.download_conf_fail_msg` | 下载配置失败 |
| `20001203` | `vpn_err.group_auth_conflict_with_users_msg` | 分组认证与用户冲突 |
| `20001206` | `vpn_err.invalid_private_wg_key_msg` | 无效 WireGuard 私钥 |
| `20001207` | `vpn_err.password_too_short_msg` | 密码过短 |
| `20001208` | `vpn_err.username_has_been_token_msg` | 用户名已被占用 |
| `20001209` | `vpn_err.invalid_username_msg` | 无效用户名 |
| `20001210` | `vpn_err.register_account_fail_msg` | 注册账号失败 |
| `20001211` | `vpn_err.get_provider_token_fail_msg` | 获取服务商 Token 失败 |
| `20001212` | `vpn_err.network_abnormal_msg` | 网络异常 |
| `20001213` | `vpn_err.vpn_client_connect_fail_msg` | VPN 客户端连接失败 |
| `20001214` | `vpn_err.connect_server_fail_msg` | 连接服务器失败 |
| `20001215` | `vpn_err.api_limit_triggered_msg` | 触发 API 限流 |
| `20001225` | `vpn_err.premium_account_required_msg` | 需要高级版账号 |
| `20001227` | `vpn_err.provider_token_invalid_msg` | 服务商 Token 无效 |
| `20001228` | `vpn_err.credentials_changed_msg` | 凭据已变更 |
| `20001229` | `vpn_err.account_disabled_msg` | 账号已被禁用 |
| `20001230` | `vpn_err.device_token_expired_msg` | 设备 Token 已过期 |
| `20001231` | `vpn_err.device_bind_failed_msg` | 设备绑定失败 |

### 0.5 全局公共 RPC 调用（`app.49f8bf32.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问及实机字段） |
|---|---|---|---|
| `ui` | `load_locales` | `{ locale: string }` | 响应字段未在前端显式解构（直接透传给 i18n） |
| `ui` | `check_initialized` | `{}`（无 sid） | `initialized` (`boolean`), `hostname` (`string`), `theme_list` (`string[]`), `firmware_category` (`string`, 如 `"2c"`), `model` (`string`), `mac` (`string`), `firmware_version` (`string`), `inited_internet` (`boolean`), `support_screen_init` (`boolean`), `time_info` (`{ api_extra, reboot, init, upgrade }`), `mesh` (`{ enable?, mode? }`), `mesh_node_ui_support` (`boolean`) |
| `ui` | `get_lang` | `{}`（无 sid） | `list: Array<{ id, value, label }>`, `lang: string` |
| `ui` | `set_lang` | `object`（语言参数） | 响应字段未在前端显式解构 |
| `ui` | `get_menu_list` | `{}` | `menus: Array<{ view: string, alias?: string, parent?: string, level?: number, title?: string \| { translate?, "zh-cn"?, en? }, country?: [] \| { exclude?, codes? }, lang_hide?: string[] }>`。**实机兼容注记**：`vpndashboard`/`vpn-client`/`ovpnserver`/`wgserver`/`adguardhome`/`dynamicdns`/`torview` 在实机返回 `lang_hide: ["zh-cn"]` 仅用于官网中文 WebUI 隐藏，原生客户端不可据此屏蔽已启用的后端能力。 |
| `system` | `get_info` | `{}` | `model`, `firmware_version`, `firmware_type`, `firmware_date`, `mac`, `sn`, `ddns`, `cpu_num`, `country_code`, `hidden_features` (`string[]`), `switchable_wan_ports` (`number`), `board_info`, `hardware_feature` (`fan`, `noled`, `lcd_sched`, `screen`, `usb`, `usb3`, `switch_button`, `novlan`, `simo`, `6g`, `s1g` 等), `software_feature` (`ksmbd`, `minimum_temperature`, `mlo`, `bark`, `passthrough`, `astrowarp_lite`, `vpn`, `adguard`, `tor`, `ipv6`, `nas`, `nomwan`, `dfs_support`, `repeater_eap` 等) |
| `system` | `get_status` | `{}` | `network` (`Array`), `wifi` (`Array`, 含 `band: "MLD"`), `service` (`Array<{ name, status }>`), `client` (`Array`), `system`: `{ uptime, timestamp, tzoffset, mode, cpu: { temperature }, load_average, memory_total, memory_free, memory_buff_cache, flash_total, flash_free, flash_app, dpi_info: { status, lib_update_time, lib_version }, netnat_enabled, prio_enabled, qos_enabled, sqm_enabled, flow_statistics_enabled, content_protection_enabled, ipv6_enabled, network_quality_enabled, time_sync_status }` |
| `system` | `get_load` | `{}` | `load_average` (`number[]`), `memory_total` (`number`), `memory_free` (`number`), `memory_buff_cache` (`number`) |
| `system` | `get_timezone_list` | `{}`（无 sid） | `timezone_list: Array<{ timezone: string, zonename: string, links?: string[] }>` |
| `wifi` | `get_config` | `{}` | `dfs_support: boolean`, `bandmode: [] \| { useband?: string, usemode?: string }`（未配置时实机返回空数组 `[]`）, `res: Array<{ band: string, channels: Array<{ channel, dfs? }> }>` |
| `repeater` | `get_channel_prompt` | `{}` | `chan_prompt_en: boolean`, `popup_prompt_en: boolean` |
| `repeater` | `set_channel_prompt` | `{ popup_prompt_en: boolean }` | 响应字段未在前端显式解构 |

### 0.6 全局上传 / 下载与探活规范

- **HTTP -> HTTPS 302 重定向保留**：当客户端通过 HTTP（端口 `80`）向 `POST /rpc` 发送请求时，若路由器开启了强制 HTTPS（`redirect_https: true`），网关会返回 `HTTP 302 Found` 跳转至 HTTPS；客户端必须在局域网重定向时保留 `POST` 方法、请求体及 `Content-Type`（不可降级为 `GET`）。
- **文件上传（`POST /upload`）**：实现于 `js/app.49f8bf32.js.gz` 的 `gl-upload-card` 组件，使用 `multipart/form-data`（`$axios` 发送 `FormData`），表单字段包含 `sid`（`Admin-Token`）、`size`（字节数）、`path`（目标路径或目录+净化文件名）、`file`（二进制文件对象）。错误状态码处理：`507`（内存不足 `meoryLack`）、`413`（文件过大）。
- **文件下载（`POST /download`）**：实现于 `js/app.49f8bf32.js.gz` 的 `$downloadFile(path, filename, isDelete)`，通过隐藏 HTML `<form>` 提交 `application/x-www-form-urlencoded`，表单字段包含 `sid`（`Admin-Token`）、`path`、`filename`，可选 `delete: "1"`。
- **探活与静态资源**：`GET /ping.svg?_t=<timestamp>`（通过 `new Image()` 检测路由器重启/改 IP 后恢复，无需登录态）、`GET /logo.svg`（`Cache-Control: no-cache`，`responseType: "arraybuffer"`）。

---

## 第 1 章：互联网与网络

### 1.1 互联网接入（`gl-sdk4-ui-internet.common.js.gz`）

#### `cable.get_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：
  - `secondwan`: `boolean`（必填）
  - `usbwan`: `boolean`（必填）
- **响应字段**：
  - `protocol`: `string`（枚举/默认：`"dhcp"`、`"pppoe"`、`"static"`）
  - `ipv4`: `object`
  - `ipv6`: `object | array | null`
  - `username`: `string`
  - `password`: `string`
  - `vlanid`: `number | string`
  - `ttl`: `number`
  - `ttl_ipv6`: `number`
  - `mtu`: `number`

#### `cable.set_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：
  - `protocol`: `string`（必填，枚举：`"dhcp"` | `"pppoe"` | `"static"`）
  - `username`: `string`（可选，`protocol === "pppoe"` 时传入）
  - `password`: `string`（可选，`protocol === "pppoe"` 时传入）
  - `ipv4`: `object`（可选，`protocol === "static"` 时传入：`{ ip: string, netmask: string, gateway: string, dns: string[] }`）
  - `secondwan`: `boolean`（可选，常规 WAN 配置弹窗传入）
  - `usbwan`: `boolean`（可选，常规 WAN 配置弹窗传入）
  - 另透传弹窗组件其它表单字段（如 `ipv6`、`vlanid`、`ttl`、`ttl_ipv6`、`mtu` 等）
  - 错误码映射：`-1` (`cable.vlan_id_conflict_tips`)、`-6` (`cable.vlan_lan_subnet_conflict_tips`)
- **响应字段**：响应字段未在前端显式解构

#### `cable.wan_proto_detect`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：
  - `suggest_proto`: `string`（枚举：`"no"`、`"dhcp"`、`"pppoe"` 等）
  - `internet`: `boolean`

#### `cable.init_status`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：
  - `wan`: `boolean`
  - `proto`: `string`（如 `"dhcp"`）
  - `internet`: `boolean`
  - `lan`: `boolean`（`initStatus` 默认对象中包含）

#### `cable.get_status`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz` / 实机探测
- **请求 `params`**：`{}`
- **响应字段**：
  - `status`: `number`（`1`=已连接，`2`=正在连接，`3`=未接入）
  - `mode`: `number`
  - `protocol`: `string`（`"dhcp"` | `"pppoe"` | `"static"`）
  - `ipv4`: `object`（`{ ip?, netmask?, gateway?, dns?: string[] }`）
  - `ipv6`: `array | object | null`
  - `secondwan`: `object`（未接入/未启用时可能返回 `{"err_code": -4, "err_msg": "Unsupported features!"}`）
  - `usbwan`: `object`（无 USB 以太网设备时返回 `{"err_code": -4, "err_msg": "Unsupported features!"}`）

#### `cable.get_ports_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：
  - `ports`: `array`（默认 `[]`），元素对象访问字段：`name` (`string`，前端筛选 `["wan", "secondwan", "usbwan"]`)、`mode` (`string`，如 `"wan"`)、`silk` (`string`)

#### `repeater.get_saved_ap_list`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：`res`: `array`（已保存热点列表）

#### `repeater.scan`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：
  - `all_band`: `boolean`（可选，主卡片扫描时传入，`"" === oldConfig.lock_band`）
  - `refresh`: `boolean`（可选，强制刷新扫描时为 `true`；向导模式仅传 `{ refresh: t }`）
- **响应字段**：`res`: `array`（扫描到的 Wi-Fi 热点列表）

#### `repeater.connect`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：
  - `ssid`: `string`（必填）
  - `remember`: `boolean`（向导模式固定传 `true`）
  - `key`: `string`（可选，加密类型为 `1` 或 `2` 时传入）
  - `identity`: `string`（可选，企业级加密类型为 `2` 时传入）
  - `macaddr`: `object`（可选，`{ macaddr: string, mode: string, update: string }`）
  - 另透传选中 AP 配置字段（主卡片由 `<gl-scan-wifi>` 组件透传 `t`）
- **响应字段**：响应字段未在前端显式解构

#### `repeater.remove_saved_ap`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`ssid`: `string`（必填）
- **响应字段**：响应字段未在前端显式解构

#### `repeater.enter_bare_mode` / `repeater.exit_bare_mode` / `repeater.disconnect`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：响应字段未在前端显式解构

#### `repeater.get_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：`auto` (`boolean`), `lock_band` (`string`), `dfs_support` (`boolean`), `ttl` (`number | null`), `ttl_ipv6` (`number | null`), `mtu` (`number | null`), `macaddr` (`string | object`), `status_interval` (`any`)

#### `repeater.set_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`auto`: `boolean`（必填）、`lock_band`: `string`（可选，非空时传入）
- **响应字段**：响应字段未在前端显式解构

#### `repeater.get_channel_prompt` / `repeater.set_channel_prompt`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `get_channel_prompt`：请求 `{}`；响应 `chan_prompt_en` (`boolean`), `popup_prompt_en` (`boolean`)
- `set_channel_prompt`：请求 `{ chan_prompt_en?: boolean, popup_prompt_en?: boolean }`；响应字段未在前端显式解构

#### `tethering.set_connect`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`device`: `string`（必填）、`ttl` (`number`, 可选)、`ttl_ipv6` (`number`, 可选)、`mtu` (`number`, 可选)
- **响应字段**：响应字段未在前端显式解构

#### `tethering.disconnect`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：响应字段未在前端显式解构

#### `tethering.get_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：`ttl` (`number | null`), `ttl_ipv6` (`number | null`), `mtu` (`number | null`), `device` (`string`)。**实机兼容注记**：未配置或未连接过共享设备时实机直接返回空 JSON 数组 `[]`（客户端须按 `EmptyArrayOrObject` 容错处理）。

#### `tethering.get_status`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：
  - `status`: `number`（枚举：`0`=未连接/断开，`1`=已连接，`2`=连接中）
  - `devices`: `array`，元素字段：`device` (`string`), `use` (`boolean`), `type` (`number`，`0`=Android，`1`=iOS，`2`=未知)
  - `ipv4`: `object`（`{ ip: string, gateway: string, dns: string[] }`）
  - `ipv6`: `object`（`{ ip: string, gateway: string, dns: string[] }`）

#### `modem.get_modems_info`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz` / `InternetViewModel.swift`
- **请求 `params`**：`{}`
- **响应字段**：无 USB 蜂窝调制解调器时返回空数组 `[]`；已插入时返回调制解调器数组 `Array<ModemDeviceInfo>`（或 `{ modems: Array<ModemDeviceInfo> }`，含 `bus`, `name`, `vendor`, `status`, `sim_cards` 等字段）

#### `modem.get_profile_info`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：`eid` (`string`), `iccid` (`string`), `imsi` (`string`), `profile_list` (`array`，元素含 `state`, `iccid`, `sp_name`, `nk_name`), `seed_profile_list` (`array`，元素含 `state`, `iccid`, `seed_profile_info`: `[{ usage_data, total_data, expired_date }]`)

#### `modem.get_cos_version`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`eid`: `string`（必填）
- **响应字段**：`cos`: `string`

#### `modem.set_profile`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：
  - `action`: `number`（必填，`1`=新增/保存，编辑时传入 `2`）
  - `name`: `string`（必填）
  - `apn` (`string`), `ip_type` (`number`), `network_mode` (`"AUTO" | "NR5G" | "LTE"`), `roaming` (`boolean`), `protocol` (`"qcm" | "qmi" | "ncm" | "3g"`), `device` (`string`), `service` (`"LTE/UMTS/GPRS" | "CDMA/EVDO"`), `dial_number` (`string`), `auth` (`"NONE" | "PAP" | "CHAP" | "PAP/CHAP"`), `username` (`string`), `password` (`string`), `ttl` (`number`), `hl` (`number`), `mtu` (`number`), `band_enable` (`boolean`), `band_list` (`{ LTE: any[], "NR-NSA": any[], "NR-SA": any[] }`), `id` (`any`)（均可选/条件传入）
- **响应字段**：响应字段未在前端显式解构

#### `modem.remove_profile`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`id`: `any`（必填）
- **响应字段**：响应字段未在前端显式解构

#### `modem.get_profile_list`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`active_slots`: `array`（元素：`{ bus: string, slot: number, iccid: string }`）
- **响应字段**：`active_slots`: `array`（默认 `[]`）、`custom_profiles`: `array`（默认 `[]`）

#### `modem.set_connect` / `modem.disconnect`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`bus`: `string`（必填）、`slot`: `number`（必填）
- **响应字段**：响应字段未在前端显式解构

#### `modem.get_traffic_config` / `modem.set_traffic_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `get_traffic_config`：请求 `{ bus: string, slot?: number, type?: number }`；响应 `traffic` (`{ slot, type, traffic_total }`), `limit` (`{ enable, threshold, unit, reset_period ("day"|"week"|"month"|"season"|"year"), hour, day, month, slot, type, save_to_flash }`)
- `set_traffic_config`：请求 `{ bus, slot, type, traffic: { traffic_total, ... }, limit: { enable, ... } }`；响应字段未在前端显式解构

#### `modem.set_sim_pin_code`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- **请求 `params`**：`bus` (`string`), `iccid` (`string`), `pin_code` (`string`, 4-8位数字)；错误码 `20002022`（错误对象含 `pin_counter`, `status`）、`20002045`
- **响应字段**：响应字段未在前端显式解构

#### `modem.get_slot_failover_config` / `modem.set_slot_failover_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `get_slot_failover_config`：请求 `{ bus: string }`；响应 `enable_switch` (`boolean`), `slot_priority` (`number[]`), `enable_timing` (`boolean`), `hour` (`string`), `min` (`string`)
- `set_slot_failover_config`：请求 `{ bus, current_sim?, enable_switch?, slot_type?, slot_priority?, enable_timing?, hour?, min? }`；响应字段未在前端显式解构

#### `modem.get_sim_config` / `modem.set_sim_config` / `modem.set_sim_name` / `modem.set_slot_type`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `get_sim_config`：请求 `{ bus, slot, iccid }`；响应 `apn` (`string`) 等配置字段
- `set_sim_config`：请求 `{ bus, slot, iccid, apn, ... }`；响应字段未在前端显式解构
- `set_sim_name`：请求 `{ bus?, slot?, iccid?, name: string }`；响应字段未在前端显式解构
- `set_slot_type`：请求 `{ bus, slot, type: 0 | 1 }`（`0`=实体 SIM，`1`=eSIM）；响应字段未在前端显式解构

#### `modem.send_at_command` / `modem.get_debug_msg` / `modem.reboot_modem`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `send_at_command`：请求 `{ bus, command, slot }`（错误码 `20002005`）；响应 `response` (`string`)
- `get_debug_msg`：请求 `{ bus }`；响应字段未在前端显式解构（直接导出 `modem-debug.json`）
- `reboot_modem`：请求 `{ bus, hw_reboot?: boolean }`；响应 `wait_time` (`number`)

#### `wifi.get_config` / `ui.set_inited_internet` / `mesh.get_lan_status` / `system.set_airplane_mode` / `kmwan.get_config`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `ui.set_inited_internet`：请求 `{ inited_internet: true }`；响应字段未在前端显式解构
- `mesh.get_lan_status`：请求 `{}`；响应 `ip` (`string`), `gateway` (`string`), `dns` (`string[]`)
- `system.set_airplane_mode`：请求 `{ enable: boolean }`；响应字段未在前端显式解构
- `kmwan.get_config`：请求 `{}`；响应字段未在前端显式解构（存入 Vuex）

#### `mvas.switch_sim_slot` / `mvas.set_connect_slot_net` / `mvas.disconnect_slot_net` / `mvas.get_connect_info`
- **所属源码**：`gl-sdk4-ui-internet.common.js.gz`
- `switch_sim_slot`：请求 `{ slot: 1 | 2 | 3 }`（`1`=Physical Card，`2`=eSIM，`3`=vSIM）；响应字段未在前端显式解构
- `set_connect_slot_net` / `disconnect_slot_net`：请求 `{}`；响应字段未在前端显式解构
- `get_connect_info`：请求 `{}`；响应 `status` (`0|1|2`), `slot_types` (`number[]`), `slot_id` (`number`), `ip` (`string`), `gateway` (`string`), `cells_info` (`{ band, ul_bandwidth, dl_bandwidth, rsrp, rssi, rsrq, sinr, rsrp_level, rssi_level, rsrq_level, sinr_level }`)

> 注：`gl-sdk4-ui-internet.common.js.gz` 中还包含 eSIM 管理非 RPC 接口 `POST /sdk/v1`，详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

### 1.2 蜂窝详情（`gl-sdk4-ui-cellular-detail.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `modem` | `get_profile_list` | `{ active_slots: Array<{ bus, slot, iccid }> }` | `custom_profiles` (`array`) |
| `modem` | `apply_profile` | `{ bus, slot, iccid, ...profile }` | 响应字段未在前端显式解构 |
| `modem` | `get_sim_config` | `{ bus, slot, iccid }` | `protocol`, `apn`, `ttl`, `hl`, `mtu`, `ip_type`, `auth`, `username`, `password`, `dial_number`, `roaming`, `rrc_seg`, `device`, `service` |
| `modem` | `set_sim_config` | `{ bus, slot, iccid, apn, ttl, hl, mtu, ip_type, roaming, rrc_seg, protocol?, device?, service?, auth?, username?, password?, dial_number? }` | 响应字段未在前端显式解构 |
| `modem` | `get_band_config` | `{ bus?, slot? }` | `network_mode` (`"AUTO"\|"NR5G"\|"LTE"`), `band_enable` (`boolean`), `band_list` (`{ LTE, "NR-NSA", "NR-SA" }`) |
| `modem` | `set_band_config` | `{ bus, slot, band_enable, network_mode, band_list? }` | 响应字段未在前端显式解构 |
| `modem` | `get_cell_info` | `{ bus?, slot? }` | `network_type` (`2\|3\|4\|41\|5\|51`), `tac`, `cell_id`, `signal` (`[{ band, network_type, bandwidth, bandwidth_ul, bandwidth_dl, earfcn, pci, rsrp, rsrp_level, sinr, sinr_level, rsrq, rsrq_level, rssi, rssi_level }]`) |
| `modem` | `get_signals` | `{ bus?, slot?, time: 180 \| 600 \| 1800 }` | `level` (`object`), `signals` (`[{ timestamp, slot, signal: [{ ca, network_type, rsrp, sinr, rsrq, rssi }] }]`) |
| `modem` | `get_cell_tower` | `{ bus?, slot? }` | `slot` (`{ cellid, network_type, carrier, country, mcc, mnc, band, bandwidth, scs, tac, pci, rsrp, rsrq, srxlev, squal, freq }`) |
| `modem` | `set_cell_tower` | `{ lock: boolean, bus?, slot?, ...towerInfo }`（错误码 `20002044`/`20002050`/`20002052`） | 响应字段未在前端显式解构 |
| `modem` | `scan_cell_tower` | `{ bus?, slot? }` | `towers` (`[{ carrier, mcc, mnc, network_type, band, cellid, pci, strength }]`) |
| `modem` | `get_operator_config` | `{ bus?, slot? }` | `slot` (`{ mode: 0\|1\|4, network_type, long_opername, plmn, manual_unlock_needed }`) |
| `modem` | `set_operator_config` | `{ bus?, slot?, mode: 0\|1\|4, ...operator }`（错误码 `20002043`/`20002049`/`20002051`） | 响应字段未在前端显式解构 |
| `modem` | `scan_operator_list` | `{ bus?, slot? }` | `operators` (`[{ long_opername, plmn, network_type }]`) |
| `modem` | `set_apn_db_update` | `{}`（错误码 `20002053`/`20002054`/`20002055` 前端视为成功提示） | 响应字段未在前端显式解构 |

---

### 1.3 NAT / SIP ALG 高级设置（`gl-sdk4-ui-netadvanced.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `network` | `get_advance_config` | `{}` | `nat_enable` (`0 \| 1`), `sip_enable` (`0 \| 1`) |
| `network` | `set_advance_config` | `{ nat_enable: 0 \| 1, sip_enable: 0 \| 1 }` | 使用 `$request` 并校验 `result.err_code`/`result.err_msg`，提交后锁定 UI `2000ms` 再刷新 `get_advance_config` |

---

### 1.4 多线负载（`gl-sdk4-ui-multiwan.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `kmwan` | `get_status` | `{}` | `interfaces` (`[{ interface, status_v4: 0\|1\|2, status_v6: 0\|1\|2 }]`) |
| `kmwan` | `get_config` | `{}` | 响应字段未在前端显式解构（存入 Vuex `mwanConfig`，watcher 访问 `mode`、`interfaces[]`） |
| `kmwan` | `set_config` | `{ mode: 0 \| 1, interfaces: Array<{ interface, metric? , weight? }> }` | 响应字段未在前端显式解构 |
| `kmwan` | `set_interface` | `{ interface, enable_check, track_proto?: 0\|1\|2, track_method?: number, track_mode?: 0\|1\|2, track_ipv4?: string[], track_ipv6?: string[], enable_ssl?: boolean }` | 响应字段未在前端显式解构 |
| `kmwan` | `get_sensitivity` | `{}` | `sensitivity` (`{ level: "low"\|"medium"\|"high"\|"custom", val: number }`) |
| `kmwan` | `set_sensitivity` | `{ sensitivity: { level: string, val: number } }` | 响应字段未在前端显式解构 |

---

### 1.5 端口转发 / DMZ（`gl-sdk4-ui-firewallview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `firewall` | `get_dmz` | `{}` | `enabled` (`boolean`), `dest_ip?` (`string`), `priority?` (`boolean`)（关闭时实机仅返回 `{"enabled":false}`，省略 `dest_ip` 与 `priority`） |
| `firewall` | `set_dmz` | `{ enabled: boolean, dest_ip?: string, priority?: boolean }` | 响应字段未在前端显式解构 |
| `firewall` | `get_port_forward_list` | `{}` | `res` (`[{ id, name?, proto ("tcp udp"\|"tcp"\|"udp"), src, src_dport, dest, dest_ip, dest_port, enabled }]`) |
| `firewall` | `add_port_forward` | `{ name (!="DMZ"), proto, dest, dest_ip, dest_port, src, src_dport, enabled }`（端口范围跨度 `<= 99` 且外部/内部范围跨度一致） | `id` (`string \| number`) |
| `firewall` | `set_port_forward` | 同 `add_port_forward` + `id` | 响应字段未在前端显式解构 |
| `firewall` | `remove_port_forward` | `{ all: true }` 或 `{ id: string \| number }` | 响应字段未在前端显式解构 |
| `firewall` | `order_port_forward` | `{ id_list: Array<string \| number> }` | 响应字段未在前端显式解构 |
| `firewall` | `get_zone_list` | `{}` | `internals` (`string[]`), `externals` (`string[]`)（MT3600BE 实机返回 `["lan","wan","guest"]`，不含 `"iot"`） |
| `network` | `get_arp_list` | `{}` | `entries` (`[{ ip, mac, device?, online_time?, name? }]`，实机省略 `online_time`/`name`) |
| `clients` | `get_list` | `{}` | `clients` (`[{ ip, mac, online_time, name }]`) |

---

### 1.6 DNS（`gl-sdk4-ui-dnsview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `dns` | `get_info` | `{}`（超时 `20000ms`） | 直接返回数组（9 个服务商，均含 `sup_proto`）：`[{ provider, sup_proto ("dot"\|"doh"\|"doq"\|"odoh"\|"dnscrypt"[]), server_list?: [{ name, description?, address?, address6?, url_dot?, url_doh?, url_doq? }], secure_manual_list?, proto_manual? }]`（`nextdns` 与 `manual` 省略 `server_list`） |
| `dns` | `get_config` | `{}` | `manual_enable`, `override_vpn`, `manual_local_dns`, `manual_type` (`"manual"\|"secure"`), `manual_list`, `mode` (`"auto"\|"secure"\|"manual"\|"proxy"`), `proxy_list` (`string[]`), `servers_list`, `secure_manual_list`, `provider`, `proto`, `proto_manual`, `controld_type`, `controld_id`, `nextdns_id`, `rebind_protection`, `force_dns` |
| `dns` | `set_config` | `{ rebind_protection, force_dns }` 或 `{ override_vpn }` 或 `{ manual_enable, override_vpn, manual_local_dns, mode, manual_list?, provider?, proto?, controld_type?, controld_id?, servers_list?, secure_manual_list?, nextdns_id? }`（超时 `30000ms`，错误码 `-4` 协议不匹配、`-5` 参数校验失败） | 响应字段未在前端显式解构 |
| `dns` | `get_wan_config` | `{}`（每 `10000ms` 轮询） | `wan_dns` (`[{ interface, dns: string[] }]`) |
| `dns` | `get_vpn_dns` | `{}`（每 `10000ms` 轮询） | `vpn_dns` (`[{ tunnel_id, dns: string[] }]`) |
| `dns` | `get_host` | `{}` | `content` (`string`) |
| `dns` | `set_host` | `{ content: string }` | 响应字段未在前端显式解构 |
| `adguardhome` | `get_config` | `{}` | `enabled` (`boolean`), `dns` (`string[]`), `dns_enabled` (`boolean`), `override_vpn` (`boolean`) |

---

### 1.7 网络模式（`gl-sdk4-ui-bridge.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `netmode` | `get_mode` | `{}` | `mode` (`"router"\|"ap"\|"relay"\|"wds"\|"passthrough"`), `mask` (`"auto"\|"24"`), `mac` (`string`) |
| `netmode` | `set_mode` | `{ mode, mask?, mac?, ...wifiParams }`（错误码 `1`, `2`, `3`, `4`） | `lanip` (`string`) |
| `cable` | `get_ports_config` | `{}` | `ports` (`[{ name, silk, mode }]`) |
| `cable` | `get_status` | `{}` | `mode` (`number`), `no_lan` (`number`), `secondwan` (`{ mode }`), `usbwan` (`{ mode }`) |
| `network` | `check_wan_cable` | `{ secondwan?: true, usbwan?: true }` 或 `{}` | `cable_enabled` (`boolean`), `macclone_enabled` (`boolean`) |
| `repeater` | `scan` | `{ all_band: true, dfs: true, refresh?: true }` | `res` (`array`) |

---

### 1.8 IPv6（`gl-sdk4-ui-ipv6.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `ipv6` | `get_ipv6` | `{}`（超时 `30000ms`） | `enable` (`boolean`), `lan_mode` (`"native"\|"relay"\|"nat6"\|"static"`), `lan_dns_mode` (`boolean`), `lan_dns1?` (`string`), `lan_dns2?` (`string`), `lan_ip?` (`string`)（默认/自动模式下实机省略后三项） |
| `ipv6` | `set_ipv6` | `{ enable, lan_mode?, lan_dns_mode?, lan_ip?, lan_dns1?, lan_dns2? }`（`lan_mode == "relay"` 时强制 `lan_dns_mode = true`） | 校验 `result.err_code`/`err_msg`，保存后等待 `10000ms` 轮询重试 `get_ipv6` |

---

### 1.9 NAT 加速（`gl-sdk4-ui-netnat.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `network` | `get_netnat_config` | `{}` | `enable` (`boolean`), `actype` (`0\|1\|2`), `wifi_reload` (`boolean`), `list` (`number[]`), `conflict_features` (`string[]`), `qos_enabled` (`boolean`), `dpi_enabled` (`boolean`) |
| `network` | `set_netnat_config` | `{ enable: boolean, actype: 0\|1\|2, wifi_reload: boolean }`（错误码 `-1` 表示存在家长控制/QoS/DPI 互斥功能未关闭） | 响应字段未在前端显式解构 |

---

### 1.10 网口管理（`gl-sdk4-ui-ethernet-port.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `cable` | `get_ports_config` | `{}` | `ports` (`[{ name, silk, mode ("wan"\|"lan"), default_mode?, support_wan?, port_orientation, port_group, macaddr: { mode ("default"\|"clone"\|"random"), macaddr, defmacaddr, update?, period? } }]`) |
| `cable` | `get_ports_status` | `{}` | `ports` (`[{ name, mode?, speed?, duplex? ("full"\|"half"), pvid?, vlan_mode? ("Standard"\|"Multiple VLANs"), trunk_tag?, sfp_online?, sfp_display_speed? }]`，未连接或 LAN 模式省略 `speed`/`duplex`) |
| `cable` | `set_port_config` | `{ name, mode, macaddr? (mode 仅 `"default"\|"clone"\|"random"`), vlan_mode?, pvid?, trunk_tag? }`（`timeout: 0`；错误码 `-3`, `-4`, `20015003~20015018`, `20014007`） | 响应字段未在前端显式解构 |
| `clients` | `get_list` | `{}` | `clients` (`[{ mac, remote }]`) |
| `vlan_subnet` | `get_subnets` | `{}` | `subnets` (`[{ vlan_id, display_name }]`) |

---

### 1.11 LAN / DHCP / VLAN 子网（`gl-sdk4-ui-vlan.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `network` | `get_recommended_ip` | `{}` | `ip` (`string`) |
| `vlan_subnet` | `get_subnets` | `{}` | `subnets` (`[{ display_name, name, network?, ip, gateway, netmask, vlan_id, enabled, wan_access_mode (0\|1\|2), dhcp_enable, dhcp_start?, dhcp_limit?, dhcp_start_ip, dhcp_end_ip, leasetime, isolate, dns, lpr, transfer_enable? (固定子网实机省略), ifaces?: [{ name, conn_type, state, port_group?, port_index? }] }]`), `bindable_ports` (`[{ name, silk }]`), `vlan_port_bindings` (`[{ vlan_id, bind_ports }]`) |
| `vlan_subnet` | `set_fixed_subnet` | `{ display_name ("main"\|"guest"\|"iot"), ip, gateway, netmask, dhcp_enable, leasetime, isolate, dns, lpr, dhcp_start_ip, dhcp_end_ip, bind_ports }`（`timeout: 0`；仅 `"guest"`/`"iot"` 传 `enabled, vlan_id, transfer_enable, wan_access_mode`，`"main"` 省略；错误码 `-1, -7..-15, 1001..1004, 20016008`） | 响应字段未在前端显式解构 |
| `vlan_subnet` | `add_custom_subnet` | `{ name, ip, gateway, netmask, vlan_id, wan_access_mode, dhcp_enable, leasetime, isolate, dns, lpr, transfer_enable, dhcp_start_ip, dhcp_end_ip, bind_ports }`（不传 `display_name`，传 `name`；`timeout: 0`；错误码同上加 `-18/-19, 1007, 1008`） | 响应字段未在前端显式解构 |
| `vlan_subnet` | `update_custom_subnet` | `{ name, display_name, ... }`（`timeout: 0`；错误码同上加 `-19, -20, 1008`） | 响应字段未在前端显式解构 |
| `vlan_subnet` | `remove_custom_subnet` | `{ name: string }`（`timeout: 0`；错误码 `-1, -16, -17, -20, 1005, 1006, 1008, 20016008`） | 响应字段未在前端显式解构 |
| `vlan_subnet` | `get_wan_info` | `{}` | `wan_info` (`[{ interface, info: { broadcast?, network, netmask?, prefix, ipaddr? } }]`) |
| `vlan_subnet` | `get_static_bind_list` | 无第四参数（`{}` 亦可） | `static_bind_list` (`[{ ip, mac, hostname, name }]`) |
| `vlan_subnet` | `add_static_bind` | `{ mac, ip, hostname, name, display_name }`（错误码 `-1, -23`） | 响应字段未在前端显式解构 |
| `vlan_subnet` | `set_static_bind` | `{ mac, ip, hostname, name, display_name }`（错误码 `-1, -23`） | 响应字段未在前端显式解构 |
| `vlan_subnet` | `remove_static_bind` | `{ mode: 0 \| 1, display_name, mac? }`（错误码 `-1`） | 响应字段未在前端显式解构 |
| `clients` | `get_list` | `{}` | `clients` (`[{ mac, ip, alias, name }]`) |

---

### 1.12 UPnP（`gl-sdk4-ui-upnp.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `upnp` | `get_config` | `{}`（超时 `30000ms`） | `enabled` (`boolean`), `policy_mode` (`string`), `rules` (`array`) |
| `upnp` | `set_config` | `{ enabled: boolean, policy_mode: "all", rules: [] }`（超时 `30000ms`） | 响应字段未在前端显式解构 |
| `upnp` | `get_mapping_list` | `{}`（超时 `30000ms`，开启时每 `5000ms` 轮询） | `mappings` (`[{ description?, protocol, external_port, internal_ip, internal_port, lease? }]`) |
| `upnp` | `delete_mapping` | `{ protocol: string, external_port: number \| string }`（超时 `30000ms`） | 响应字段未在前端显式解构 |

---

### 1.13 IGMP 代理（`gl-sdk4-ui-igmp.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `igmp` | `get_config` | `{}` | `enable` (`boolean`), `version` (`1 \| 2 \| 3`，默认 `3`) |
| `igmp` | `set_config` | `{ enable: boolean, version: 1 \| 2 \| 3 }` | 校验 `result.err_code`/`err_msg`，保存后锁定 UI `15000ms` 再刷新 `get_config` |

---

### 1.14 QoS（`gl-sdk4-ui-qos.common.js.gz`）

> **全局状态门控**：`dpiSubscribeStatus = Number(system.dpi_info?.status ?? 0)`（实机为字符串 `"0"`，未激活时仅展示 DPI 激活引导页）；与 `system.sqm_enabled` 互斥。

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `dpi` | `get_qos` | `{}` | `enable`, `upload` (`number \| ""`，未设置时实机为空字符串 `""`), `download` (`number \| ""`), `active_mode` (`"device"\|"app"\|"advanced"`), `macs`, `app_priority` (`{ mode, high, middle, low }`), `advanced_rules` (`[{ rule_name, proto, src_ip, dest_port }]`) |
| `dpi` | `set_qos` | `{ enable, upload, download, active_mode, macs, app_priority, advanced_rules }` | 响应字段未在前端显式解构 |
| `dpi` | `enable_dpi_base_service` | `{ enable: true, service: "qos"\|"content-protection"\|"flow-statistics" }`（超时 `60000ms`） | `status` (`number`, `0` 成功，错误码 `-1..-5, -7..-10`) |
| `speedtest` | `start` | `{ mode: "all" }`（CN 地区 WebUI 隐藏测速入口） | 响应字段未在前端显式解构 |
| `speedtest` | `get_status` | `{}` | `state` (`"not_found"\|"running"\|"finished"\|"failed"`，空闲实机为 `"not_found"`), `progress`, `upload.average?`, `download.average?` |
| `clients` | `get_list` | `{}` | `clients` (`[{ mac, ip, alias, name, online, remote, class }]`) |
| `vlan_subnet` | `get_subnets` | `{}` | `subnets` (`[{ display_name, name, vlan_id, wan_access_mode, ip, netmask }]`) |

---

### 1.15 SQM（`gl-sdk4-ui-sqm.common.js.gz`）

> **全局状态门控**：与 `qosEnable` 互斥，注意在 `system.get_status.system` 中对应字段为 `prio_enabled`（**非** `qos_enabled`，后者表示客户端限速）。

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `sqm` | `get_config` | `{}` | `enable`, `qdisc` (`"cake"\|"fq_codel"`), `autorate`, `reflectors`, `upload` (`number \| ""`，未设置时实机为 `""`), `download` (`number \| ""`), `ping_interval` (`number`，如 `0.3`), `no_pingers`, `active_thr`, `dl_delay_thr`, `ul_delay_thr` |
| `sqm` | `set_config` | `{ enable, autorate, qdisc, reflectors, upload, download, ping_interval, no_pingers, active_thr, dl_delay_thr, ul_delay_thr }` | 响应字段未在前端显式解构 |
| `sqm` | `reset_config` | `{}` | 响应字段未在前端显式解构 |
| `speedtest` | `start` / `get_status` | 同 1.14 `speedtest`（CN 地区 WebUI 隐藏测速入口） | 同 1.14 `speedtest` |

---

### 1.16 动态 DNS（`gl-sdk4-ui-dynamicdns.common.js.gz`）

> **模块名说明**：实际后端模块名为 **`"ddns"`**（调用 `"dynamicdns"` 会返回 `-32601 Method not found`）。

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `ddns` | `get_config` | `{}` | `device_id` (`string`), `enable_ddns` (`boolean`) |
| `ddns` | `set_config` | `{ enable_ddns: boolean }` | 响应字段未在前端显式解构 |
| `ddns` | `get_status` | `{}` | `ddns?` (`string`), `ddnsv6?` (`string`), `status` (`0\|1\|2`), `ips` (`[{ interface, ip: string[] }]`) |
| `firewall` | `get_wan_access` | `{}` | `enable_https` (`boolean`), `enable_ssh` (`boolean`), `enable_ping?` (`boolean`), `enable_whitelist?` (`boolean`) |

---

### 1.17 网络质量监测（`gl-sdk4-ui-network-quality.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `network-quality` | `get_config` | `{}` | `enabled` (`boolean`), `ethernet_ping_address` (`string`), `dns_probe_domain` (`string`), `preset_targets` (`[{ name, value }]`) |
| `network-quality` | `set_config` | `{ enabled, ethernet_ping_address, dns_probe_domain, preset_targets }`（开启时等待 `3000ms` 再刷新） | 响应字段未在前端显式解构 |
| `network-quality` | `set_speedtest` | `{ enable: boolean }`（超时 `60000ms`；CN 地区 WebUI 隐藏测速卡片） | 响应字段未在前端显式解构；实时遥测通过 WebSocket 主题 `network_quality.status` 推送：`{ score, responsiveness: { score, wan_gateway_latency, internet_latency, dns_lookup_latency, typical_latency, worst_latency, jitter_latency }, reliability: { score, status_label, packet_loss_percent, status[], packet_loss[] }, rate: { upload_list, download_list, upload_current, download_current, total_current }, speedtest: { state, download, upload, download_list, upload_list, ping, bufferbloat } }` |

---

## 第 2 章：无线与客户端

### 2.1 无线配置（`gl-sdk4-ui-wireless.common.js.gz`）

#### `wifi.get_config`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：
  - `err_code` (`number | string`, 可选)、`err_msg` (`string`, 可选)
  - `res` (`Array<Object>`): 射频频段配置列表，每项包含：
    - `band` (`string`): `"2g"` / `"5g"` / `"6g"` / `"s1g"`
    - `device` (`string`): 无线设备名（用于 `wifi.get_status` 匹配及 `set_config`）
    - `txpower` (`string`): `"Max"` | `"High"` | `"Medium"` | `"Low"`
    - `hwmode` (`string`)、`hwmodes` (`Array<string>`, 可选)
    - `htmode` (`string`): `"20"` / `"40"` / `"80"` / `"160"` / `"320"` / `"auto"`
    - `htmodes` (`Object<string, number | boolean>`)
    - `channel` (`number`, `0` 表示自动)、`channels` (`Array<{ channel: number, dfs?: boolean }>`)
    - `channels_by_bw` (`Object<string, Array<Object>>`, 可选，`s1g` 频段使用)
    - `chan_6g_only_psc` (`boolean`, 可选)、`s1g_chanbw` (`string`, 可选)
    - `ifaces` (`Array<Object>`): 虚拟接口列表，每项包含 `name`, `init`, `enabled`, `guest`, `iot`, `ssid`, `encryption` (如 `"none"`, `"sae"`), `encryptions` (`string[]`), `key`, `hidden`, `random_bssid`, `bssid` (可选), `actualChannel` (可选)
  - `bandmode` (`[] | { useband?: string, usemode?: string }`, 可选；实机未设置时可能返回空数组 `[]`)
  - `wireless_country` (`string`, 可选)、`dfs_support` (`boolean`, 可选)

#### `wifi.set_config`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`（超时 `60000ms`）
- **请求 `params`**：`init` (`boolean`, 必填)、`iface_name` (`string`, 必填)、`enabled` (`boolean`, 可选)、`ssid` (`string`, 可选)、`encryption` (`string`, 可选)、`key` (`string`, 可选)、`hidden` (`boolean`, 可选)、`random_bssid` (`boolean`, 可选)、`device` (`string`, 可选)、`txpower` (`"Max"|"High"|"Medium"|"Low"`, 可选)、`hwmode` (`string`, 可选)、`htmode` (`string`, 可选)、`chan_6g_only_psc` (`boolean`, 可选)、`channel` (`number`, 可选)、`s1g_chanbw` (`string`, 可选)、`usemode` (`string`, 可选)
- **响应字段**：`err_code` (`number | string`, 可选)、`err_msg` (`string`, 可选)

#### `wifi.set_txpower`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`（超时 `20000ms`）
- **请求 `params`**：仅在 API 封装对象中定义为透传参数 `t`，前端组件中未见直接调用
- **响应字段**：响应字段未在前端显式解构

#### `wifi.get_status`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：`err_msg` (`string`, 可选)、`res` (`Array<{ name: string, state: string, band?: string, channel?: number }>`)；**实机注记**：MT3600BE 无 HaLow 硬件，若响应包含 `halow0`（`s1g`）条目应由前端按 `hardware_feature` 过滤。

#### `wifi.get_mlo_config`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：
  - `err_msg` (`string`, 可选)
  - `res` (`Object`, 可选):
    - `mlo_bandsupport` (`Array<string>`, 如 `["2g", "5g", "6g"]`)
    - `ifaces` (`Array<Object>`): 每项含 `name`, `mlo_enable` (`boolean`), `mlo_band` (`Array<string>`), `ssid`, `encryption`, `encryptions`, `key`, `hidden`, `random_bssid`, `guest` (可选)

#### `wifi.set_mlo_config`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`（超时 `20000ms`）
- **请求 `params`**：`init` (`boolean`, 必填)、`name` (`string`, 必填)、`mlo_enable` (`boolean`, 可选)、`mlo_band` (`Array<string>`, 可选)、`ssid` (`string`, 可选)、`encryption` (`string`, 可选)、`key` (`string`, 可选)、`hidden` (`boolean`, 可选)、`random_bssid` (`boolean`, 可选)
- **响应字段**：`err_code` (`number | string`, 可选)、`err_msg` (`string`, 可选)

#### `wifi.get_environment_config` / `wifi.set_environment_config`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`
- `get_environment_config`：请求 `{}`；响应 `use_environment`: `1`（Indoor 室内）| `0`（Outdoor 室外）
- `set_environment_config`：请求 `{ use_environment: 1 | 0 }`；响应字段未在前端显式解构

#### `lpm.get_status`
- **所属源码**：`gl-sdk4-ui-wireless.common.js.gz`
- **请求 `params`**：`{}`
- **响应字段**：`wifi_sleep` (`number`, `1` 表示低功耗休眠)。**实机兼容注记**：MT3600BE / 4.11 无低功耗休眠硬件时该接口可能返回 `-32601 Method not found`，前端应容错忽略。

---

### 2.2 客户端管理（`gl-sdk4-ui-clients.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `clients` | `get_list` | `{}`（在 `mesh` 视图传 `{ type: "online" }`） | `clients`: `[{ mac, ip, ipv6?, name, alias, class, type (number), iface? ("mld"\|"cable"\|"2g"\|"5g"), blocked? (boolean), is_mld?, online, remote, online_time, tx, rx, limit_tx, limit_rx, total_tx? (string \| number，实机常返回字符串如 `"130789795"`), total_rx? (string \| number), total_tx_init?, total_rx_init?, last_update_rate? }]` |
| `clients` | `set_info` | `{ mac: string, alias: string (<=32, 无 `,` 和 `"`), class?: string }` | 响应字段未在前端显式解构 |
| `clients` | `clean_traffic` | `{}` | 响应字段未在前端显式解构 |
| `clients` | `remove_offline` | `{ mac: string }`（全部删除传 `"FF:FF:FF:FF:FF:FF"`） | 响应字段未在前端显式解构 |
| `clients` | `get_status` | `{}` | `auto_remove_offline` (`boolean`) |
| `clients` | `set_cache_offline` | `{ auto_remove_offline: boolean }` | 响应字段未在前端显式解构 |
| `qos` | `set_speed_limit_rule` | `{ mac: string, download: number (KB/s, 0=不限), upload: number (KB/s, 0=不限) }`（超时 `30000ms`） | 响应字段未在前端显式解构 |
| `qos` | `remove_speed_limit_rule` | `{ mac: string }`（超时 `30000ms`） | 响应字段未在前端显式解构 |
| `black_white_list` | `get_config` | `{}` | `mode` (`"black"\|"white"`), `black_mac?` (`string[]`), `white_mac?` (`string[]`)（**实机注记**：列表为空时实机省略 `black_mac` / `white_mac` 键，仅返回 `{"mode":"black"}`） |
| `black_white_list` | `set_config` | `{ mode: "black"\|"white", mac: string[] (上限1000) }` | 响应字段未在前端显式解构 |
| `black_white_list` | `set_single_mac` | `{ mode: "black"\|"white", operate: "add"\|"del", mac: string }` | 响应字段未在前端显式解构 |
| `lan` / `vlan_subnet` | `get_static_bind_list` | `{}`（启用 VLAN 特性时模块为 `vlan_subnet`，否则为 `lan`） | `static_bind_list`: `[{ mac, ip }]` |
| `lan` / `vlan_subnet` | `add_static_bind` | `{ name, mac, ip, hostname, one_click?: true }`（错误码 `-21`, `-22`, `-23`） | 响应字段未在前端显式解构 |
| `lan` / `vlan_subnet` | `remove_static_bind` | `{ mac: string, mode: 0 }` | 响应字段未在前端显式解构 |
| `vpn-client` | `get_vpn_using_status` | `{}` | 直接返回数组：`[{ mac: string, status: number \| string }]` |
| `vpn-client` | `get_tunnel` | `{}` | `tunnels`: `[{ tunnel_id, name, from: { type ("default"\|"interface"\|"mac"\|"exclude_mac"), mac_list? } }]` |
| `vpn-client` | `set_single_mac` | `{ mac: string (大写), tunnel_id_list: Array<string \| number> }` | 响应字段未在前端显式解构 |

---

### 2.3 MAC / IP 访问控制（`gl-sdk4-ui-acl-view.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `network` | `get_arp_list` | `{}` | `entries`: `[{ ip, mac, device?, online_time?, name? }]`（实机省略 `online_time`/`name`） |
| `network` | `get_ipv6_neigh_list` | `{}` | `entries`: `[{ ip, mac, device?, online_time?, name? }]`（实机省略 `online_time`/`name`） |
| `firewall` | `get_acl_zone_list` | `{}` | `internals` (`string[]`), `externals` (`string[]`) |
| `firewall` | `get_acl_rule_list` | `{}` | 直接返回数组：`[{ id, name, family ("ipv4 ipv6"\|"ipv4"\|"ipv6"), proto (""\|"tcp"\|"udp"\|"tcp udp"\|"icmp"), src, src_ip (`string[]`), src_port, dest, dest_ip (`string[]`), dest_port, target ("ACCEPT"\|"DROP"), enabled }]` |
| `firewall` | `add_acl_rule` | `{ name (1-32B), family, proto, src, src_ip (`string[]`, `[""]`=Any), src_port?, dest, dest_ip (`string[]`), dest_port?, target, enabled }`（非 TCP/UDP 协议省略 `src_port`/`dest_port`） | 前端仅判断 truthy，响应字段未在前端显式解构 |
| `firewall` | `edit_acl_rule` | 同 `add_acl_rule` + `id` | 响应字段未在前端显式解构 |
| `firewall` | `delete_acl_rule` | `{ id }` 或 `{ all: true }` | 响应字段未在前端显式解构 |
| `firewall` | `order_acl_rule` | `{ id_list: Array<string \| number> }` | 响应字段未在前端显式解构 |

---

### 2.4 流量统计与 DPI 应用控制（`gl-sdk4-ui-flowstatistics.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `flow_statistics` | `get_statistics_rule` | `{ search_client?: string }` | `enable` (`boolean`), `time` (`"hour"\|"day"\|"week"`) |
| `flow_statistics` | `set_statistics_rule` | `{ enable: boolean, time: "hour"\|"day"\|"week", type: "app" }` | 响应字段未在前端显式解构 |
| `flow_statistics` | `clear_statistics` | `{}` | 响应字段未在前端显式解构 |
| `flow_statistics` | `get_top_app_flow_statistics` | `{ top: "10", search_client?: string }` | `max_bytes`, `top_apps` (`[{ application_id (string \| number，如 `"-1"` / `"0"`), application_name, label, total, download, upload, time_series?, clients?/mac_addresses? }]`), `others` (`{ download, upload, total, clients? }`)（**实机注记**：流量统计关闭或无数据时实机直接返回空数组 `[]`） |
| `flow_statistics` | `get_flow_statistics` | `{ search_client?: string }` | `applications` (`[{ application_id, application_name, icon?, total, upload, download }]`) |
| `flow_statistics` | `get_app_flow_statistics` | `{ application_id, application_name, search_client?: string }` | `application_id`, `application_name`, `desc?`, `logo?`, `label?`, `url?`, `max_bytes?`, `total_download`, `total_upload`, `time_series`, `mac_addresses` (`Record<mac, { download, upload }>`) |
| `dpi` | `mod_app_content_protection` | `{ action: "add"\|"del", app: string }` | 响应字段未在前端显式解构 |
| `dpi` | `enable_dpi_base_service` | `{ enable: true, service: "flow_statistics"\|"qos" }`（超时 `60000ms`） | `status` (`number`, `0` 成功) |

> 注：`gl-sdk4-ui-flowstatistics.common.js.gz` 还调用了非 RPC 接口 `POST /logfeedback`，详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

### 2.5 Mesh 组网与拓扑管理（`gl-sdk4-ui-mesh.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `mesh` | `get_config` | `{}` | 响应字段未在 `gl-sdk4-ui-mesh.common.js.gz` 内显式解构（存入 Vuex `mesh.config`） |
| `mesh` | `set_config` | `{ enabled: boolean, mode: string }`（超时 `15000ms`） | `ip` (`string`, 可选，重置模式后跳转用) |
| `mesh` | `get_connection_status` | `{}` | 响应字段未在 `gl-sdk4-ui-mesh.common.js.gz` 内显式解构（存入 Vuex `mesh.status`） |
| `mesh` | `get_topology` | `{}` | 存入 Vuex `mesh.topology`；节点访问字段：`mac`, `factory_mac`, `node_name`, `hostname`, `model`, `ip`, `redirect_https`, `http_port`, `firmware_version`, `uptime`, `level`, `online`, `signal`, `properties`, `clients` (`[{ mac }]`) |
| `mesh` | `start_topology_optimization` | `{}` | 响应字段未在前端显式解构 |
| `mesh` | `trigger_onbd_scan` | `{}` | 响应字段未在前端显式解构 |
| `mesh` | `get_onbd_scan_status` | `{}` | `status` (`"scanning"\|"succ"\|"failed"`), `nodes` (`Array<Object>`) |
| `mesh` | `add_nodes` | `{ maclist: string[] }`（超时 `180000ms`） | 响应字段未在前端显式解构 |
| `mesh` | `remove_nodes` | `{ maclist: string[] }`（超时 `30000ms`） | 响应字段未在前端显式解构 |
| `mesh` | `reboot_nodes` | `{ maclist: string[] }` | 响应字段未在前端显式解构 |
| `mesh` | `node_opt` | `{ mac: string, opts: [{ function: "set_led", params: { enabled: boolean } }] }`（超时 `30000ms`） | 响应字段未在前端显式解构 |
| `mesh` | `set_node_name` | `{ mac: string, node_name: string (1-32字符) }` | 响应字段未在前端显式解构 |
| `mesh` | `query_firmware_versions` | `{}`（超时 `30000ms`） | `err_msg?`, `versions` (`[{ mac, new_version? }]`) |
| `mesh` | `upgrade_start_req` | `{ mac: string }` | 响应字段未在前端显式解构（通过 WebSocket 跟踪） |

> 注：`gl-sdk4-ui-mesh.common.js.gz` 还调用了 `GET /model_image/<model>.svg`，详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

## 第 3 章：官方应用与插件

### 3.1 AdGuard Home（`gl-sdk4-ui-adguardhome.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `adguardhome` | `get_config` | `{}` | `enabled` (`boolean`), `dns_enabled` (`boolean`), `override_vpn` (`boolean`), `err_msg?` |
| `adguardhome` | `set_config` | `{ enabled: boolean, dns_enabled?: boolean, override_vpn?: boolean }` | 仅检查 `err_msg` / `err_code`（`1` 时不弹特定提示），其余响应字段未在前端显式解构 |

> 注：统计图表调用非 RPC 接口 `GET /control/stats_info` 与 `GET /control/stats`（当 AdGuard Home 未开启时路由器返回 **`HTTP 502 Bad Gateway`**），详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

### 3.2 Tailscale（`gl-sdk4-ui-tailscaleview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `tailscale` | `get_config` | `{}` | `enabled`, `wan_enabled`, `lan_enabled`, `exit_node_ip`, `run_exit_node`, `masq`, `lan_ip?` |
| `tailscale` | `set_config` | `{ enabled: boolean, exit_node_ip?, run_exit_node?, wan_enabled?, lan_enabled?, masq? }` | 响应字段未在前端显式解构 |
| `tailscale` | `get_status` | `{}` | `status?` (`1`=需登录授权, `2`=需批准, `3`=已连接, `4`=连接中；停用时实机省略 `status` 仅返回 `{"dns":[...]}`), `login_name?`, `address_v4?`, `dns?` (`string[]`) |
| `tailscale` | `get_auth_url` | `{}`（超时 `30000ms`） | `auth_url` (`string`) |
| `tailscale` | `logout` | `{}` | 响应字段未在前端显式解构 |
| `tailscale` | `get_exit_node_list` | `{}` | `exit_node_list` (`[{ ip, location?, provider? }]`；无节点或未启用时实机直接返回空数组 `[]`) |

---

### 3.3 ZeroTier（`gl-sdk4-ui-zerotierview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `zerotier` | `get_status` | `{}` | 停用/未运行时实机直接返回空数组 `[]`；运行中返回对象：`status` (`0` 映射为运行态 `1`，否则 `2`), `zerotier_ip?`, `lan_ip?`, `wan_ip?`, `wwan_ip?`, `usbwan_ip?`, `secondwan_ip?`, `err_msg?` |
| `zerotier` | `get_config` | `{}` | `id?` (16位十六进制), `enabled?`, `lan_enabled?`, `wan_enabled?`, `err_code?`, `err_msg?` |
| `zerotier` | `set_config` | `{ enabled: boolean, id?, lan_enabled?, wan_enabled? }`（超时 `30000ms`） | 仅检查 `err_code` / `err_msg`，其余响应字段未在前端显式解构 |

---

### 3.4 网络存储（`gl-sdk4-ui-nasview.common.js.gz`）

> **动态模块名**：根据 `systemInfo.software_feature.ksmbd` 决定 `module` 为 `"ksmbd"` 或 `"nas-web"`，以下 15 个 `method` 完全共用。
> **停用态错误行为**：当 `get_status` 返回 `enable == 0`（NAS 未启动）时，`get_proto_config`、`get_user_list`、`get_share_list` 实机会返回 JSON-RPC 错误 `{"code": 1, "message": "Unknown"}`（而 `get_status` 与 `get_disk_list` 可正常返回）。

| `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|
| `get_status` | `{}` | `enable` (`boolean \| number`) |
| `start` | `{}` | 仅检查 `err_msg`，响应字段未在前端显式解构 |
| `get_proto_config` | `{}` | `res` (`[{ name ("samba"\|"webdav"\|"dlna"), share_type (1=支持共享文件夹), enable (1=启用), ... }]`), `err_msg?`（未启动时返回 `error.code = 1`） |
| `set_proto_config` | `{ protos: Array<object> }`（超时 `30000ms`） | 仅检查 `err_code`（`-1` 端口占用）、`err_msg`、`port_msg?` |
| `get_user_list` | `{}` | `list` (`[{ name, password, ... }]`), `err_msg?`（未启动时返回 `error.code = 1`） |
| `add_user` | `{ name (4-64位字母数字), password }` | 仅检查 `err_code` / `err_msg` |
| `set_user_pwd` | `{ name, password }` | 仅检查 `err_code` / `err_msg` |
| `remove_user` | `{ all: 1 }` 或 `{ name }` | 仅检查 `err_code` / `err_msg` |
| `get_disk_list` | `{}` | `disk` (`[{ part: [{ fs_type, disk_name }] }]`), `disk_number` (`number`) |
| `eject_disk` | `{ dev_name: string }`（超时 `20000ms`） | 仅检查 `err_code` / `err_msg` |
| `get_file_list` | `{ path: string }`（根目录传 `""`） | `files` (`[{ n: string, have_dir?: boolean }]`) |
| `get_share_list` | `{}` | `share` (`[{ n, proto, protos: [{ name }], share_id, share_name, file, ... }]`)（未启动时返回 `error.code = 1`） |
| `add_share` | `{ file, proto, share_name? (仅samba), public (0\|1), public_readonly? (0\|1), users? ([{ name, readonly: 0\|1 }]) }`（超时 `35000ms`） | 仅检查 `err_code`（`-2` 超出共享数量限制）、`err_msg` |
| `remove_share` | `{ proto, file, share_id }` | 仅检查 `err_code` / `err_msg` |
| `set_share` | 同 `add_share` + `share_id`（超时 `35000ms`） | 仅检查 `err_code` / `err_msg` |

---

### 3.5 家长控制（`gl-sdk4-ui-parental-control.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `parental-control` | `get_config` | `{}` | `enable`, `init`, `groups` (`[{ id, name, enabled, macs, apps, blacklist, category, schedules_enabled, schedules_days, schedules }]`) |
| `parental-control` | `set_config` | `{ enable: boolean }` | 响应字段未在前端显式解构 |
| `parental-control` | `add_group` | `{ name, enabled, macs (1~128项), apps, blacklist, category, schedules_enabled, schedules_days, schedules }` | 响应字段未在前端显式解构 |
| `parental-control` | `set_group` | 同 `add_group` + `id` 或 `{ id, enabled }` | 响应字段未在前端显式解构 |
| `parental-control` | `remove_group` | `{ id: string \| number }` | 响应字段未在前端显式解构 |
| `parental-control` | `get_app_list` | `{}` | 直接返回数组：`[{ apps: Array<object> }]` |
| `clients` | `get_list` | `{}` | `clients`: `[{ alias, name, ip, mac, remote, online, class }]` |

---

### 3.6 Bark 家长控制（`gl-sdk4-ui-bark.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `bark` | `get_config` | `{}` | `enable` (`boolean`), `ipv6_enable` (`boolean`), `err_msg?` |
| `bark` | `set_config` | `{ enable: boolean, ipv6_enable: boolean }` | 仅检查 `err_code` / `err_msg`，其余响应字段未在前端显式解构 |
| `bark` | `get_status` | `{}` | `status?` (`number`), `pairing_code?` (`string`) |
| `bark` | `logout` | `{}` | 仅检查 `err_code` / `err_msg`，其余响应字段未在前端显式解构 |
| `dns` | `get_config` | `{}` | `force_dns` (`boolean`), `err_msg?` |

---

### 3.7 内容保护（`gl-sdk4-ui-contentprotection.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `dpi` | `get_content_protection` | `{}` | `enable` (`boolean`), `app_list` (`Array<object>`), `category_list` (`string[]`), `domain_list` (`string[]`) |
| `dpi` | `set_content_protection` | `{ enable, app_list (string[]), category_list, domain_list }` | 响应字段未在前端显式解构 |
| `dpi` | `get_apps` | `{}` | `[{ apps: Array<object> }]` |
| `dpi` | `get_dpi_stats` | `{}` | `content_protection_all`, `content_protection_day` |
| `dpi` | `enable_dpi_base_service` | `{ enable: true, service: string }`（超时 `60000ms`） | `status` (`0` 成功) |

> 注：反馈表单调用 `POST /logfeedback`，详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

### 3.8 软件包管理（`gl-sdk4-ui-plugins.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `plugins` | `get_list` | `{ status: 0\|1\|2\|3\|4, limit: number, page: number, search_condition?: string, search_initials?: string }`（**`4` 表示“所有”；传 `""` 会返回 `-32602 Invalid params`**） | `packages` (`[{ name, version, new_version?, size?, status (0\|1\|2\|3), uninstallable }]`), `count_search?` (`number`) |
| `plugins` | `get_repository_status` | `{}` | `count_all`, `count_installed`, `count_not_installed`, `count_reserve`, `count_updatable`, `status` (`0\|1\|2`), `time_last_update`, `time_current`, `err_code?` |
| `plugins` | `update_repository` | `{}`（超时 `180000ms`） | 仅检查 `err_code`（`-2` 无网络）、`err_msg` |
| `plugins` | `get_package_info` | `{ name: string }` | `info?` (`string`) |
| `plugins` | `install_package` | `{ name: string[] }`（超时 `180000ms`；错误码 `20002501` 空间不足） | `info?` (`string`), `err_msg?` (`string`) |
| `plugins` | `remove_package` | `{ name: string, force: boolean }`（超时 `180000ms`） | `info?` (`string`), `err_msg?` (`string`) |
| `plugins` | `get_config` | `{}` | `source` (`[{ name, url, system?: boolean }]`) |
| `plugins` | `set_config` | `{ source: Array<{ name, url }> }`（超时 `180000ms`；需过滤 `system: true` 项） | 仅检查 `err_code` / `err_msg` |

---

### 3.9 扩展插件：Momo（`gl-sdk4-ui-momo.common.js`，未压缩 JS）

调用方式：`window.$rpcRequest("call", ["sid", "momo", method, params], { timeout, isCancel: false })`。

| `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|
| `get_config` | `{}` | `schema` (`{ sections: [{ tab, key, label, groups }], rules: Record<string, { label, fields }>, subscription?: { label, fields } }`), `settings`, `rules` (`{ router_access_control, lan_access_control }`), `profiles` (`[{ value, label }]`), `subscriptions`, `version?` (`{ core, app, ui }`) |
| `set_config` | `{ settings, apply: boolean, rules? }` | 响应字段未在前端显式解构 |
| `get_hints` | `{}` | `mac`, `ip4`, `ip6`, `users`, `cgroups`, `interfaces`, `groups`（均为 `[{ value, label }]`） |
| `get_status` | `{}` | `running`, `ui_version?`, `enabled`, `clash_api` |
| `service` | `{ action: "reload"\|"start"\|"stop"\|"restart" }` | 响应字段未在前端显式解构 |
| `get_dashboard` | `{}` | `host?`, `port`, `secret?` |
| `update_dashboard` | `{}` | 响应字段未在前端显式解构 |
| `get_proxies` | `{}` | `enabled`, `groups` (`string[]`), `proxies` (`Record<string, { type?, name?, all?: string[], now?, delay? }>`), `mode`, `modes` (`string[]`) |
| `select_proxy` | `{ group, name }` | 响应字段未在前端显式解构 |
| `set_clash_mode` | `{ mode }` | 响应字段未在前端显式解构 |
| `test_proxy` | `{ name }` | `delay` (`number`) |
| `save_subscription` | `{ id, name, url, info_url, user_agent, prefer }` | 响应字段未在前端显式解构 |
| `update_subscription` / `delete_subscription` | `{ id }` | 响应字段未在前端显式解构 |
| `reorder_subscriptions` | `{ ids: Array<string\|number> }` | 响应字段未在前端显式解构 |
| `get_profile` | `{ source }` | `text` (`string`) |
| `save_profile` | `{ source, text, prefer_local }` | 响应字段未在前端显式解构 |
| `rename_profile` | `{ name, new_name }` | `source` (`string`) |
| `delete_profile` | `{ name }` | 响应字段未在前端显式解构 |
| `prepare_download` | `{ name, text }` | `path` (`string`, 随后调用 `$downloadFile(path, name, true)` 即 `POST /download`) |
| `get_log` | `{ kind }` | `text` (`string`) |
| `clear_log` | `{ kind }` | 响应字段未在前端显式解构 |
| `debug` | `{}` | `text` (`string`) |

---

### 3.10 扩展插件：Avahi Daemon（`gl-sdk4-ui-avahi-daemon.common.js`，未压缩 JS）

调用方式：`window.$rpcRequest("call", ["sid", "avahi-daemon", method, params], { timeout: 65000, isCancel: false })`。

| `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|
| `get_config` | `{}` | `schema` (`[{ tab, key, label, fields }]`), `settings`, `revision`, `interfaces` (`string[]`) |
| `set_config` | `{ settings, revision, apply }` | `revision`, `stopped?`, `warning?` |
| `get_status` | `{}` | `installed`, `running`, `enabled`, `version`, `ui_version`, `umdns` (`{ installed, running, enabled }`) |
| `service` | `{ action }` | 响应字段未在前端显式解构 |
| `enable_umdns` / `disable_umdns` | `{}` | `missing?` (`boolean`) |
| `get_logs` | `{}` | `text` (`string`) |

---

### 3.11 扩展插件：UDP Discovery Relay（`gl-sdk4-ui-udp-discovery-relay.common.js`，未压缩 JS）

调用方式：`window.$rpcRequest("call", ["sid", "udp-discovery-relay", method, params], { timeout: 30000, isCancel: false })`。

| `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|
| `get_config` | `{}` | `interfaces` (`string[]`), `revision`, `settings` (`{ enabled, log_level, loop_protection, max_packet_size, rules: [{ id, name, enabled, protocol, direction, port, multicast, network, input, output, log_level }] }`) |
| `set_config` | `{ settings, revision, apply }` | `revision`, `applied?`, `warning?` |
| `get_status` | `{}` | `enabled`, `running`, `version`, `metrics_available`, `metrics` (`{ pid, uptime_seconds, rss_bytes, active_rules, received, forwarded, dropped, loop_filtered, interfaces[], recent_errors[], version }`) |
| `reset` | `{ revision }` | 响应字段未在前端显式解构 |
| `service` | `{ action: "start"\|"restart"\|"stop"\|"enable"\|"disable" }` | 响应字段未在前端显式解构 |
| `get_logs` | `{}` | `text` (`string`) |

---

### 3.12 GoodCloud 云服务与日志（`gl-sdk4-ui-cloud.common.js.gz` / `app.49f8bf32.js.gz` / `home`）

> **注意**：后端不存在 `cloud.get_status`（调用会返回 `-32601 Method not found`）；初始云状态通过 `cloud.get_config` 获取，实时状态通过 WebSocket 主题 `cloud.status` 推送。

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `cloud` | `get_config` | `{}` | `cloud_enable` (`boolean`), `cloud_url` (`string`), `aw_url` (`string`), `aw_api_url` (`string`), `token_invalid` (`boolean`), `token_status` (`0..5`), `bindtype` (`string`), `rtty_web` (`boolean`), `rtty_ssh` (`boolean`), `username?` (`string`), `email?` (`string`), `bindtime?` (`number`) |
| `cloud` | `set_config` | `{ cloud_enable: boolean, url?: string }`（CN 默认 `"https://cloud.gl-inet.cn"`，海外默认 `"https://www.goodcloud.xyz"`） | 响应字段未在前端显式解构 |
| `cloud` | `get_bind_url` | `{}` | `url?` (`string`), `rebind?` (`boolean`), `err_code?`（未开启/离线返回 `-1`）, `err_msg?` |
| `cloud` | `unbind` | `{}`（超时 `30000ms`，错误码 `-1` 网络不可达） | 响应字段未在前端显式解构 |
| `logread` | `get_system_log` | `{ module: "gl-cloud" }` | `log?` (`string`) |

---

### 3.13 AstroWarp / GoodPas（`gl-sdk4-ui-goodpas.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `mptun` | `raw_request` | `{ req_method ("GET"\|"POST"\|"PUT"\|"DELETE"), req_path (默认前缀 `/sdwan/sdk-iprb/v1`), query_params?, req_body?, req_header? }` | `body` (`string`, JSON 解析后含 `code`, `msg`, `info`) |
| `mptun` | `start_service` / `pause_service` / `start_connect` / `pause_connect` / `clean_kicked_out_status` / `reset` | `{}` | 响应字段未在前端显式解构 |
| `mptun` | `set_use_exit_node` | `{ enabled: boolean }` | 响应字段未在前端显式解构 |
| `mptun` | `get_token` | `{}`（`timeout: 0`） | `token` (`string`) |
| `mptun` | `get_config` | `{}` | `interfaces` (`Array \| object`) |
| `mptun` | `set_config` | `{ interfaces: Array \| object }` | 响应字段未在前端显式解构 |
| `mptun` | `get_started` | `{ attempt_to_be: string \| number }` | 响应字段未在前端显式解构 |
| `network` | `get_netnat_config` | `{}` | `conflict_features` (`string[]`, 判断是否含 `"mptun"`) |

> 注：经 `mptun.raw_request` 代理的 `/sdwan/sdk-iprb/v1/*` 端点及 `$axios` 直连的 `/sdwan/sdk/v2/*` 端点详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

### 3.14 短信与短信转发（`gl-sdk4-ui-sms.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `modem` | `get_sms_list` | `{ bus: string }` | `list` (`[{ status, phone_number, date, name, ... }]`) |
| `modem` | `set_sms` | `{ bus, name, status: 1 }` 或 `{ bus, status: 6 }` | 响应字段未在前端显式解构 |
| `modem` | `remove_sms` | `{ bus, scope: 10\|1\|12\|13, name? }` | 响应字段未在前端显式解构 |
| `modem` | `send_sms` | `{ slot, bus, phone_number, body, timeout: 0, type, sender? }` | 响应字段未在前端显式解构 |
| `sms-forward` | `get_config` | `{ bus, modem_mode }` | `phone` (`{ enable, phone_numbers: [{ country_code, phone_number }] }`), `email` (`{ enable, emails, account, password, subject, encryption, smtp }`) |
| `sms-forward` | `set_phone_number` | `{ enable, phone_numbers, bus, modem_mode }` | 响应字段未在前端显式解构 |
| `sms-forward` | `set_email` | `{ enable, emails, account, password, subject, encryption, smtp, bus, modem_mode }` | 响应字段未在前端显式解构 |

---

## 第 4 章：系统管理

### 4.1 固件升级与本地上传（`gl-sdk4-ui-upgrade.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `upgrade` | `check_firmware_online` | `{}` | `version_new?` (`string`), `new_firmware_type?` (`string`), `release_note?` (`string`), `release_note_cn?` (`string`) |
| `upgrade` | `get_config` | `{}` | `upgrade_enable?` (`boolean`), `prompt?` (`boolean`) |
| `upgrade` | `set_config` | `{ upgrade_enable?: boolean, prompt?: boolean }` | 响应字段未在前端显式解构 |
| `upgrade` | `check_firmware_local` | `{}`（超时 `180000ms`；需先通过 `POST /upload` 上传至 `/tmp/firmware.img`） | `status` (`0`=校验通过, `1`=旧版本警告, `2`=建议不保留配置警告, `3`=未知版本警告, `4`=固件过大, `5`=未找到固件, `6`=sysupgrade 测试失败, `7`=不支持, `8`=平台校验失败, `9`=非 GL 固件警告, `10`=未知错误, `11`=版本过低禁止降级；`4,5,6,7,8,10,11` 禁止刷入), `version`, `firmware_type?`, `sha256`, `release_note?`, `release_note_cn?` |
| `upgrade` | `upgrade_local` | `{ keep_config: boolean, keep_package: boolean }` | 响应字段未在前端显式解构（成功后跳转 `/process?action=localupgrade&keepSetting=<bool>`） |
| `dpi` | `get_dpi_config` | `{}` | `lib_version`, `ota_version`, `lib_update_auto?` (`boolean`), `ota_update_auto?` (`boolean`) |
| `dpi` | `check_lib_upgrade` | `{}` | `upgrade_available` (`boolean`), `lib_new_version` (`string`) |
| `dpi` | `set_lib_upgrade` | `{}`（超时 `35000ms`） | `status` (`0`=成功, `-8`=已是最新) |

> 注：在线升级执行与轮询（`upgrade.upgrade_online`、`upgrade.get_online_upgrade_status`、`upgrade.upgrade_online_cancel`）委托至 `gl-sdk4-ui-home.common.js.gz`，详见 [5.4 全局主框架](#54-全局主框架gl-sdk4-ui-homecommonjsgz)。

---

### 4.2 定时任务（`gl-sdk4-ui-timedtask.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `timer` | `get_led` | `{}` | `enable`, `turnon_hour` (`"00".."23"` 零填充字符串), `turnon_min` (`"00".."59"`), `turnoff_hour`, `turnoff_min`, `week` (`number[]`, `0`=周日..`6`=周六) |
| `timer` | `set_led` | `{ enable, week, turnon_hour?, turnon_min?, turnoff_hour?, turnoff_min? }` | 响应字段未在前端显式解构 |
| `timer` | `get_screen` | `{}` | `enable`, `turnon_hour`, `turnon_min`, `turnoff_hour`, `turnoff_min`, `week` (`number[]`)（**MT3600BE 排除**：`hardware_feature.lcd_sched == false` 且 `screen == false`，不可调用） |
| `timer` | `set_screen` | `{ enable, week, turnon_hour?, turnon_min?, turnoff_hour?, turnoff_min? }` | 同上（MT3600BE 不可调用） |
| `timer` | `get_reboot` | `{}` | `enable`, `hour` (`"00".."23"` 零填充字符串), `min` (`"00".."59"`), `week` (`number[]`) |
| `timer` | `set_reboot` | `{ enable, hour?, min?, week? }` | 响应字段未在前端显式解构 |
| `timer` | `get_wifi` | `{}` | `wifi`: `[{ band ("2G"\|"5G"\|"MLD", 注意 MLD 仅支持 `turn_onoff`), guest (0\|1), func ("turn_onoff"\|"power_switch"), enable, week, turnon_hour?, turnon_min?, turnoff_hour?, turnoff_min?, switch_hour?, switch_min?, restore_hour?, restore_min?, switch_power?, restore_power? }]`、`wifi_func_2g`, `wifi_func_5g`, `wifi_func_mld` |
| `timer` | `set_wifi` | `{ wifi: Array<object> }` | 响应字段未在前端显式解构 |

---

### 4.3 时区与 NTP（`gl-sdk4-ui-timezone.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问及实机字段） |
|---|---|---|---|
| `system` | `get_timezone_config` | `{}` | `zonename` (`string`), `timezone` (`string`), `tzoffset?` (`string`, 如 `"+0800"`), `autotimezone_enabled?` (`boolean`), `localtime?` (`number`), `timestamp?` (`number`) |
| `system` | `get_timezone_list` | `{}`（无 sid，详见 0.5） | `timezone_list` (`Array<{ timezone: string, zonename: string, links?: string[] }>`) |
| `system` | `set_timezone_config` | `{ zonename: string, timezone: string, localtime?: number }` | 响应字段未在前端显式解构 |

---

### 4.4 侧边物理拨动开关映射（`gl-sdk4-ui-btnsettings.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `switch-button` | `get_funcs` | `{}` | `funcs`: `[{ func ("none"\|"repeater"\|"cellular"\|"wifi"\|"vpn"\|"vpn_client"\|"tor"\|"adguardhome"\|"led"), sub_func?: [{ func }] }]` |
| `switch-button` | `get_config` | `{}` | `func` (`string`), `sub_func?` (`string`) |
| `switch-button` | `check_sync_status` | `{ func: string, sub_func?: string }` | `sync_status` (`0`=需提示同步), `err_code?`, `err_msg?` |
| `switch-button` | `set_config` | `{ func: string, sub_func?: string, sync: boolean }` | `err_code?`, `err_msg?` |
| `vpn-client` | `get_tunnel` | `{}` | `tunnels`: `[{ tunnel_id, name }]` |
| `repeater` | `get_saved_ap_list` | `{}` | `res` (`Array<unknown>`) |

---

### 4.5 系统日志查看与导出（`gl-sdk4-ui-logview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `logread` | `get_system_log` | `{ level ("all"\|"info"\|"error"), module (string[], 默认 `["all"]`), keyword }` 或 `{ module: "gl-cloud" }` | `log` (`string`)（**实机注记**：未过滤时 `log` 可超过 `1.1 MB` 且含 ANSI SGR 转义序列 `\x1B\[[0-9;]*m`，UI 应剥离转义符并做行尾截断显示） |
| `logread` | `get_kernel_log` | `{}` | `log` (`string`) |
| `logread` | `get_crash_log` | `{}` | `log` (`string`) |
| `logread` | `remove_crash_log` | `{}` | 响应字段未在前端显式解构 |
| `logread` | `get_nginx_log` | `{ type: "error" \| string }` | `log` (`string`) |
| `logread` | `get_module_name` | `{}` | `modules` (`string[]`) |
| `logread` | `get_esim_log` | `{}` | `log` (`string`) |
| `logread` | `export_logs` | `{ debug_logs_en: boolean }`（超时 `180000ms`） | 响应字段未在前端显式解构（成功后调用 `$downloadFile("/tmp/logread.tar", "logread.tar", true)`） |
| `logread` | `get_config` / `set_config` | 透传参数 `t`（仅 API 映射中定义，视图从未调用） | **MT3600BE 实机返回 `-32601 Method not found`，客户端绝对不可调用** |

> 注：`gl-sdk4-ui-logview.common.js.gz` 中还调用了 `POST /logfeedback`，详见 [第 6 章](#61-非-rpc-特殊-http--websocket-接口汇总)。

---

### 4.6 管理员密码修改（`gl-sdk4-ui-admin-password.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `system` | `set_password` | `{ old_password: string, new_password: string (10-63), username: string }` | 响应字段未在前端显式解构（错误码 `-1` 旧密码错误；成功后轮询 `/ping.svg`） |

---

### 4.7 重启与恢复出厂（`gl-sdk4-ui-reset.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `system` | `reset_firmware` | `{}` | `err_code?`, `err_msg?`（无错误时跳转 `/process?action=reset`） |

---

### 4.8 管理访问控制（`gl-sdk4-ui-management-control.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `firewall` | `get_rule_list` | `{}` | `res`: `[{ id, name?, gl_prio?, src?, target?, proto ("tcp udp"\|"tcp"\|"udp"), dest_port, enabled }]`（系统内置规则省略 `name` 并含 `gl_prio`, `src`, `target`） |
| `firewall` | `set_rule` | `{ id, name (!="DMZ"), src ("wan"), proto, dest_port, target ("ACCEPT"), enabled }` | 响应字段未在前端显式解构 |
| `firewall` | `add_rule` | 同 `set_rule`（不含 `id`） | `id` (`string \| number`) |
| `firewall` | `remove_rule` | `{ id }` 或 `{ all: true }` | 响应字段未在前端显式解构 |
| `luci` | `get_status` | `{}`（`timeout: 0`） | `status` (`number`, `2`=已安装) |
| `local-access` | `get_config` | `{}` | `redirect_https`, `http_port`, `https_port`, `luci_redirect_https`, `luci_http_port`, `luci_https_port`, `ssh_port`, `session_timeout` (秒), `ssh_enabled` |
| `local-access` | `set_config` | `{ redirect_https, http_port, https_port, luci_redirect_https, luci_http_port, luci_https_port, ssh_port, session_timeout, ssh_enabled }`（错误码：`-1` 管理 HTTP 端口占用、`-2` 管理 HTTPS 端口占用、`-3` 通过 `error.message` 含 `"ssh"`/`"https"` 区分 SSH / LuCI HTTPS / LuCI HTTP 端口占用、`-4` 弱密码不允许开启 SSH） | 响应字段未在前端显式解构 |
| `firewall` | `get_wan_access` | `{}`（`"agent"` 模式下隐藏远程访问卡片；`enable_ssh` 受 `localAccess.ssh_enabled` 门控） | `enable_https`, `enable_ping`, `enable_ssh`, `enable_whitelist`, `whitelist` (`[{ name, ipaddr }]`) |
| `firewall` | `set_wan_access` | `{ enable_https, enable_ping, enable_ssh, enable_whitelist, whitelist }` | 响应字段未在前端显式解构 |

---

### 4.9 高级设置 / LuCI 安装（`gl-sdk4-ui-advanced.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `luci` | `get_status` | `{}`（`timeout: 0`） | `status` (`0`=NOT_INSTALL, `1`=INSTALLING, `2`=INSTALLED, `3`=UNINSTALLING, `4`=DOWNLOAD_FAIL) |
| `luci` | `install_luci` | `{}`（错误码 `20002501` 内存不足） | 响应字段未在前端显式解构 |
| `luci` | `uninstall_luci` | `{}` | 响应字段未在前端显式解构 |
| `local-access` | `get_config` | `{}` | `luci_http_port`, `luci_https_port` |

---

### 4.10 进度等待页（`gl-sdk4-ui-process.common.js.gz`）

- **无 `/rpc` 调用**。仅通过 `GET /ping.svg?_t=<timestamp>` 轮询探测路由器重启/重置/升级是否恢复。

---

### 4.11 安全扫描（`gl-sdk4-ui-secure-scan.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `security-scan` | `scan` | `{}`（超时 `30000ms`） | 响应字段未在前端显式解构（通过 WebSocket `/ws?sid=` 订阅 `security-scan.status`，推送 `{"name":"security-scan.status","data":{score, level ("safe"\|"suggestion"\|"danger"), high_risk_count, medium_risk_count, safe_count, scanning, last_scan_time (string \| number), last_result, items: [{id, status ("1"=扫描中,"2"=修复中,"3"=安全,"4"=建议,"5"=危险), param?, is_jump?}]}}`；19 个已知项含 `wifi_main`, `dmz`, `wan_ssh`, `wan_https`, `wan_ping`, `port_forward`, `acl_wan`, `wan_open_ports`, `upnp`, `samba_wan`, `webdav_wan`, `dpi`, `ddns`, `vpn_killswitch`, `firmware_upgrade`, `latest_version`, `admin_password`, `tailscale`, `zerotier`） |
| `security-scan` | `fix_item` | `{ id: string, param?: object }`（超时 `30000ms`） | 响应字段未在前端显式解构 |

---

### 4.12 账号与云服务解绑（`gl-sdk4-ui-account.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `cloud` | `unbind` | `{}`（超时 `30000ms`，错误码 `-1` 网络不可达） | 响应字段未在前端显式解构 |

---

## 第 5 章：系统总览与 VPN

### 5.1 登录认证（`gl-sdk4-ui-login.common.js.gz`）

| 顶层 RPC / `module.method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|
| `challenge`（顶层） | `{ username: string }` | `alg` (`number \| string`), `nonce` (`string`), `salt` (`string`)；错误时 `data.wait` |
| `login`（顶层） | `{ username: string, hash: string }` | 响应字段未在前端显式解构（通过 Cookie 设置会话） |
| `alive`（顶层） | `{ sid: string }` | 实机返回 `result: null` 表示会话仍存活（失效则返回 `-32000 Access denied`） |
| `ui.check_initialized` | `{}`（无 sid） | `mesh` (`{ enable?, mode? }`), `mesh_node_ui_support` (`boolean`) |

---

### 5.2 初始化向导（`gl-sdk4-ui-welcome.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `ui` | `get_wifi_config_init` | `{}`（无 sid） | `enabled_wifi`, `enabled_wifi_5g`, `enabled_wifi_6g`, `enabled_wifi_mlo`, `enabled_wifi_s1g`, `password_wifi?`, `password_wifi_5g?`, 其余展开至 `setUpWifi` |
| `screen` | `get_lock_status` | `{}`（无 sid） | `locked` (`boolean`) |
| `ui` | `init` | `{ lang, ...timeConfig, ...setUpPassword, enabled_wifi?, enabled_wifi_5g?, ...wifiConfig }` | 响应字段未在前端显式解构 |

---

### 5.3 系统总览（`gl-sdk4-ui-overview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `fan` | `get_status` | `{}` | `speed` (`number`), `status` (`boolean`) |
| `fan` | `get_config` | `{}` | `temperature` (`number`, 目标温控阈值，范围 `software_feature.minimum_temperature` (`70`) .. `90`), `warn_temperature` (`number`, 告警参考阈值) |
| `fan` | `set_config` | `{ temperature: number }` | 响应字段未在前端显式解构 |
| `led` | `get_config` | `{}` | `err_msg?`, `led_enable` (`boolean`) |
| `led` | `set_config` | `{ led_enable: boolean }` | `err_msg?`, `code?` |
| `timer` | `get_led` | `{}` | `err_msg?`, `enable` (`boolean`) |
| `system` | `get_usb_info` | `{}` | 直接返回数组：`[{"value": "usb2.0", "label": "USB 2.0"}, {"value": "usb3.0", "label": "USB 3.0"}]` |
| `system` | `get_usb_config` | `{}` | `protocol` (`string`) |
| `system` | `set_usb_config` | `{ protocol: string }` | 响应字段未在前端显式解构 |
| `system` | `get_load` | `{}` | `load_average` (`number[]`), `memory_total`, `memory_free`, `memory_buff_cache` |
| `ksmbd` / `nas-web` | `get_disk_list` | `{}`（根据 `software_feature.ksmbd` 切换） | `disk` (`Array`), `disk_number` (`number`) |

---

### 5.4 全局主框架（`gl-sdk4-ui-home.common.js.gz`）

| 顶层 / `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| 顶层 RPC | `logout` | `{ sid: string }` | 实机返回 `result: null`（无异常即登出成功） |
| `ui` | `get_lang` / `set_lang` / `get_menu_list` | 同 0.5 全局公共调用 | 同 0.5 |
| `ui` | `get_remote_langs` | `{}` | `list` (`[{ id, value, label }]`), `lang` (`string`) |
| `ui` | `update_langs` | 传参对象 `t` | `list` (`Array`), `lang` (`string`) |
| `system` | `get_status` | `{}` | 详见 0.5（含 `network[]`, `wifi[]`, `service[]`, `client[]`, `system`） |
| `system` | `reboot` | `{ delay: 1 }` | 响应字段未在前端显式解构 |
| `system` | `get_info` | `{}` | 详见 0.5（含 `hardware_feature`, `software_feature`, `country_code` 等） |
| `system` | `get_timezone_config` | `{}` | 响应字段未在前端显式解构 |
| `upgrade` | `get_config` / `set_config` / `check_firmware_online` | `set_config` 传 `{ prompt: false }` | `upgrade_enable?`；`check_firmware_online` 透传至 `updateOnlineUpgradeRes` |
| `upgrade` | `upgrade_online` | `{ keep_config, keep_package, ... }` | `need_reboot_flag?` (`boolean`) |
| `upgrade` | `get_online_upgrade_status` | `{}`（超时 `180000ms`） | `status` (`1`=下载中, `2/5/7/9`=结束/失败, `4/6`=就绪), `percent?` |
| `upgrade` | `upgrade_online_cancel` | `{}` | 响应字段未在前端显式解构 |
| `upgrade` | `upgrade_cellular_online` / `upgrade_cellular_local` / `reset_cellular_upgrade_status` | `{}` | 响应字段未在前端显式解构 |
| `upgrade` | `get_cellular_upgrade_status` | `{}` | `status` (`0`, `1`, `9` 等), `percent?` |
| `dpi` | `get_subscribe_popup` / `set_ignore_subuscribe` | `{}` / `object` | 响应字段未在前端显式解构 |
| `cloud` | `get_bind_url` | `{}` | 响应字段未在前端显式解构 |
| `cloud` | `set_config` | `{ cloud_enable: boolean, url?: string }` | 响应字段未在前端显式解构 |

---

### 5.5 VPN Dashboard（`gl-sdk4-ui-vpndashboard.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `vpn-client` | `get_tunnel` | `{}` | `global_enabled` (`boolean`), `max_tunnels` (`number`), `tunnels` (`[{ id, tunnel_id, name, enabled, killswitch?, from: { type, interface_list?, mac_list? }, to: { manual?, type, domain_list?, domain_list_len?, url? }, via: { type?, via?, configs? }, options }]`), `default_tunnels` (`[{ tunnel_id, id, name, enabled, killswitch, from, to, via: { via } }]`；注意 `default_tunnels` 中 `via` 使用 `"via"` 键而非 `"type"`) |
| `vpn-client` | `set_tunnel` | `{ tunnel_id, enabled, via, from?（注意 `exclude_mac` 模式仍须传 `from.mac_list`，不传 `exclude_mac_list`）, ... }` | 响应字段未在前端显式解构 |
| `vpn-client` | `add_tunnel` | `{ name, from（`exclude_mac` 模式仍传 `mac_list`）, to, via, enabled, ... }` | 响应字段未在前端显式解构 |
| `vpn-client` | `remove_tunnel` | `{ tunnel_id }` | 响应字段未在前端显式解构 |
| `vpn-client` | `order_tunnel` | `{ id_list }` | 响应字段未在前端显式解构 |
| `vpn-client` | `set_default_tunnel` | `{ enabled: boolean }` | 响应字段未在前端显式解构 |
| `vpn-client` | `set_options` | `{ tunnel_id, ...options }` | 响应字段未在前端显式解构 |
| `vpn-client` | `get_all_config_list` | `{}` | `configs`: `{ openvpn: Array, wireguard: Array }` |
| `vpn-client` | `get_connection_methods` | `{}` | `connection_methods` (`Array`), `connection_vlan_infos` (`object \| []`，无自定义 VLAN 时实机返回空数组 `[]`) |
| `vpn-client` | `check_domain_online` | `{ url: string }` | `success`, `failed`, `invalid_lines` |
| `vpn-client` | `set_tap_s2s` | `object` | 响应字段未在前端显式解构 |
| `clients` | `get_list` | `{}` | `clients`: `[{ mac, online, remote, class?, alias?, name? }]` |
| `logread` | `get_system_log` | `{ module: string, lines: number }` | `log` (`string`) |

---

### 5.6 VPN Client（`gl-sdk4-ui-vpn-client.common.js.gz`）

#### 通用隧道控制（`vpn-client`）
| `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|
| `get_tunnel` | `{}` | `tunnels`: `[{ tunnel_id, via: { type, configs } }]` |
| `set_tunnel` | `{ enabled: true, tunnel_id, via: { type, configs: [{ group_id, id_list }] } }` | 响应字段未在前端显式解构 |
| `add_tunnel` | `{ from: { type: "default" }, to: { type: "default" }, via: { type, configs }, name: "Tunnel 1", enabled: true }` | 响应字段未在前端显式解构 |
| `stop` / `set_tap_s2s` | `object` | 响应字段未在前端显式解构 |

#### OpenVPN 客户端（`ovpn-client` & `ovpn_client`）
| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `ovpn-client` | `get_group_list` | `{}` | `groups`: `[{ group_id, group_name, ... }]` |
| `ovpn-client` | `add_group` | `{ group_name }` | 响应字段未在前端显式解构 |
| `ovpn-client` | `set_group` | `object`（含 `group_id`） | 响应字段未在前端显式解构 |
| `ovpn-client` | `remove_group` | `{ group_id }` | 响应字段未在前端显式解构 |
| `ovpn-client` | `get_config_list` | `{ group_id }` | `clients` (`Array`), 其余展开至 `currentConfigData` |
| `ovpn-client` | `check_config` | `{ filename, group_id }` | `needinfo` (`Array`), `needauth` (`Array`) |
| `ovpn-client` | `confirm_config` / `clear_user_pass` | `{ group_id }` | 响应字段未在前端显式解构 |
| `ovpn-client` | `clear_config_list` | `object`（含 `group_id`, `client_id`） | 响应字段未在前端显式解构 |
| `ovpn-client` | `get_third_config` / `get_recommend_config` | `{ group_id, ... }` | 响应字段未在前端显式解构 |
| `ovpn_client` | `set_config_name` | `{ group_id, client_id, name }` | 响应字段未在前端显式解构（其余 OpenVPN RPC 均在 `ovpn-client`） |

#### WireGuard 客户端（`wg-client` & `wg_client`）
> **模块拆分说明**：CRUD 与 AzireVPN/Mullvad 预设（`get_third_config` / `get_recommend_config`）位于 `wg-client`；密钥生成（`gen_key`，`wg-client.gen_key` 会返回 `-32601`）及其他服务商/ExpressVPN 接口位于 `wg_client`。

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `wg-client` | `get_group_list` / `add_group` / `set_group` / `remove_group` | 同 `ovpn-client` | `get_group_list` 返回 `groups`；其余未显式解构 |
| `wg-client` | `get_config_list` | `{ group_id }` | `auth_type`, `public_key`, `peers` (`Array`) |
| `wg-client` | `add_config` / `set_config` | `{ group_id, peer_id?, ...submitData }` | 响应字段未在前端显式解构 |
| `wg-client` | `check_config` / `confirm_config` / `clear_config_list` / `clear_user_pass` | 同 `ovpn-client`（`clear_config_list` 含 `clear_all`） | 响应字段未在前端显式解构 |
| `wg-client` | `get_third_config` / `get_recommend_config` | `{ group_id, ... }`（仅 AzireVPN / Mullvad 使用） | 响应字段未在前端显式解构 |
| `wg_client` | `gen_key` | `{ private_key }` | `public_key`, `private_key` |
| `wg_client` | `create_provider_account` | `{ group_id, username, password }` | `expires_at` (`number \| string`) |
| `wg_client` | `get_max_client` | `{}` | `max_client` (`number`) |
| `wg_client` | `get_provider_user_info` | `{ group_id }` | 透传至 `info`（失败读取 `code`） |
| `wg_client` | `get_provider_server_list` / `generate_provider_config` / `update_provider_config` / `submit_provider_otp` | `{ group_id, ... }` / `object`（非 AzireVPN/Mullvad 服务商使用） | 响应字段未在前端显式解构 |
| `wg_client` | `expressvpn_get_status` | `{}` | 透传 `result` |
| `wg_client` | `expressvpn_check_eligibility` | `{}` | `eligibility` (`"eligible" \| string`) |
| `wg_client` | `expressvpn_request_checkout` | `{ order_id, purchase_source?, order_email? }` | `checkout_url?`, `url?` |
| `wg_client` | `expressvpn_start_login` | `{}` | `verification_uri_complete?`, `verification_uri?` |
| `wg_client` | `expressvpn_get_subscriptions` | `{}` | `account_name`, `expiration_date`, `is_expired`, `status` |

---

### 5.7 WireGuard Server（`gl-sdk4-ui-wgserver.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `wg-server` | `generate_key` | `{}` | 响应字段未在前端显式解构 |
| `wg-server` | `generate_publickey` | `{ private_key }` | `public_key` |
| `wg-server` | `get_config` | `{}` | `initialization`, `address_v4`, `address_v6`, `port`, `private_key`, `public_key`, `obfuscation`, `amnezia` |
| `wg-server` | `set_config` | `{ address_v4, address_v6, port, private_key, obfuscation, amnezia?, ... }` | 错误码 `20001024` 标记私钥错误 |
| `wg-server` | `get_peer_list` | `{}` | `peers` (`[{ peer_id, name, deprecated, ... }]`) |
| `wg-server` | `add_peer` | `{ name, presharedkey?, presharedkey_enable?, ... }` | `peer_id?` |
| `wg-server` | `set_peer` / `remove_peer` | `{ peer_id, name, ... }` / `{ all: true }` 或 `{ peer_id }` | 响应字段未在前端显式解构 |
| `wg-server` | `generate_peer` | `{ peer_id }` | `address`, `allowed_ips`, `dns`, `end_point`, `listen_port`, `persistent_keepalive`, `private_key`, `public_key`, `mtu`, `presharedkey`, `amnezia` |
| `wg-server` | `start` / `stop` / `get_status` | `{}` | `get_status` 返回 `server`, `peers`, `conflict_list` |
| `wg-server` | `get_setting` / `set_setting` | `{}` / `object` | 透传至 `optionsDialog` |
| `wg-server` | `get_route_list` / `add_route` / `set_route` / `remove_route` | 路由规则对象 / `{ rule_id, route_flag: 4 \| 6 }` | `get_route_list` 返回 `ipv4_route_rules`, `ipv6_route_rules` |
| `network` | `get_available_address_list` | `{}` | `domain`, `pub_ip`, `wan_ip` (`string[]`) |
| `logread` | `get_system_log` | `{ module, lines }` | `log` (`string`) |
| `srv_conn_check` | `server_connectivity_check` | `{ interface }` | 透传至 `checkResult` |

---

### 5.8 OpenVPN Server（`gl-sdk4-ui-ovpnserver.common.js.gz`）

> 注：`ovpn-upload-key-wrapper` 通过浏览器 `FileReader.readAsText` 读取本地证书/密钥文本，并非 HTTP 上传。

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `ovpn-server` | `generate_certificate` | `{ ca?: string, dh?: string }` | 响应字段未在前端显式解构 |
| `ovpn-server` | `get_config` | `{}` | `initialization`, `client_auth`, 其余透传至 `ovpnServerConfigData` |
| `ovpn-server` | `set_config` | `mode` 为 `"tun"`/`"tap-s2s"` 时含 `subnetv4`, `mask`, `subnetv6`；为 `"tap"` 时含 `tap_address`, `tap_mask`, `start`, `end` 等 | 响应字段未在前端显式解构 |
| `ovpn-server` | `export_config` | `{ address: string[] }` | 响应字段未在前端显式解构（随后调用 `$downloadFile("/etc/openvpn/ovpn/client.ovpn", "client.ovpn")`） |
| `ovpn-server` | `get_user_list` / `add_user` / `remove_user` | `{}` / `{ username, password }` / `{ all: true }` 或 `{ username, password }` | `get_user_list` 返回 `user_list: [{ username, password }]` |
| `ovpn-server` | `start` / `stop` / `get_status` / `get_setting` / `set_setting` / `get_route_list` / `add_route` / `set_route` / `remove_route` | 同 `wg-server` | 同 `wg-server` |
| `network` | `get_available_address_list` | `{}` | `domain`, `pub_ip`, `wan_ip` (`string[]`) |
| `logread` | `get_system_log` | `{ module, lines }` | `log` (`string`) |
| `srv_conn_check` | `server_connectivity_check` | `{ interface }` | 透传至 `checkResult` |

---

### 5.9 Tor（`gl-sdk4-ui-torview.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `tor` | `get_config` | `{}` | `countries` (`string[]`), `enable` (`boolean`), `manual` (`boolean`) |
| `tor` | `set_config` | `{ countries, enable, manual }` | `err_msg?`, `err_code?` |
| `tor` | `get_status` | `{}` | 停用时实机直接返回空数组 `[]`；运行时返回 `{ status: number, log?: string }` |

---

### 5.10 EdgeRouter（`gl-sdk4-ui-edgerouter.common.js.gz`）

| `module` | `method` | 请求 `params` | 响应字段（前端实际访问） |
|---|---|---|---|
| `edgerouter` | `get_config` | `{}` | `err_msg?`, `enable`, `ignore`, `dns?` (`string[]`), `gateway?`, `ip?`, `netmask?`（禁用时实机省略 `ip`, `netmask`, `gateway`, `dns`） |
| `edgerouter` | `set_config` | 禁用时仅传 `{ enable: false }`；启用时传 `{ enable: true, gateway, ip, netmask, ignore, dns }` | `err_msg?`, `err_code?` |
| `edgerouter` | `get_status` | `{}`（启用时每 `10000ms` 轮询） | `err_msg?`, `detected` (`-1` 加载中, `0` 上级 DHCP 关闭, `1` 上级 DHCP 指向旁路由, `2` 上级 DHCP 运行中, `3` 网线未连接), `valid?`, `gateway?`, `ip?`, `netmask?`, `dns?` |

---

## 第 6 章：非 `/rpc` 特殊接口汇总及 OpenWrt `/ubus` / `/cgi-bin/luci` 路由清单

### 6.1 非 `/rpc` 特殊 HTTP / WebSocket 接口汇总

| 类别 | 方法 / 协议 | URL 路径 | 请求参数 / 表单字段 / 请求体 | 响应 / 说明与触发来源 |
|---|---|---|---|---|
| 全局文件上传 | `POST` (`multipart/form-data`) | `/upload` | `sid` (`Admin-Token`), `size` (字节), `path` (固件 `/tmp/firmware.img`；WG `/tmp/wg_upload/<sanitized>`；OVPN `/tmp/ovpn_upload/<sanitized>`，其中文件名主干需清理 `~`、`..`、`.~.` 与首尾 `.` 且空则回退 `"tmp"`), `file` (`File`) | 状态码 `507`/`413` 错误映射；来源：`app.49f8bf32.js.gz`, `upgrade`, `vpn-client` |
| 全局文件下载 | `POST` (隐藏 `<form>`) | `/download` | `sid` (`Admin-Token`), `path` (如 `/tmp/logread.tar`, `/etc/openvpn/ovpn/client.ovpn`, `momo.prepare_download` 返回路径), `filename`, `delete` (可选 `"1"`) | 触发浏览器下载；来源：`app.49f8bf32.js.gz`, `logview`, `ovpnserver`, `momo` |
| 问题反馈上报 | `POST` (`multipart/form-data`) | `/logfeedback` | `appname` (`flowstatistics`), `subject`, `email` (默认 `default@gl-inet.com`), `description`, `sid`/`withSysLog`/`withDbgInfo`/`privacy` (`logview`), 重复组 `size`, `path` (`/tmp/log_feedback/img/...`), `file` | 响应 `result`: `{ err_code, err_msg, wait_time? }`；来源：`flowstatistics`, `contentprotection`, `logview` |
| eSIM 管理 SDK | `POST` (`application/json`) | `/sdk/v1` | `{ txId, method, ...params }`；`method` 含：`ubus.set`, `info2`, `enable`, `disable`, `delete`, `install`, `progress`, `nick`, `log` | 响应 `{ code, data, message? }`（`log` 直接返回文本）；来源：`internet` |
| AdGuard 统计 | `GET` | `/control/stats_info` | Query: `_=<timestamp>` | AdGuard Home 开启时返回 `200 { interval }`；**未启用时路由器实机返回 `HTTP 502 Bad Gateway`**；来源：`adguardhome` |
| AdGuard 统计 | `GET` | `/control/stats` | Query: `_=<timestamp>` | AdGuard Home 开启时返回 `200`（`time_units`, `num_dns_queries`, `num_blocked_filtering`, `top_queried_domains`, `top_clients`, `top_blocked_domains` 等）；**未启用时返回 `HTTP 502 Bad Gateway`**；来源：`adguardhome` |
| LuCI Cookie 登录 | `POST` (`application/x-www-form-urlencoded`) | `/cgi-bin/luci/`（端口由 `local-access.get_config` 返回：`luci_http_port` / `luci_https_port`） | `luci_username`, `luci_password` | 已安装 LuCI（`luci.get_status.status == 2`）时返回 `HTTP 302` 并携带 `Set-Cookie: sysauth_https` / `sysauth_http`（供原生 `WKWebView` 注入）；未安装（`status == 0`）时在 HTTPS 端口返回 `HTTP 500` |
| AstroWarp 直连 | `GET` / `POST` (`$axios`, Header `aw-device-token`) | `${awSite}/sdwan/sdk/v2/*` | `GET /network/list`, `GET /edge`, `POST /edge/useInternetExit`, `GET /network/share`, `POST /network/autoCreate`, `POST /network/edge/joinAndUseInternetExit`, `GET /network/data/usage`, `GET /network/topology`, `POST /network/remove` | 另 `mptun.raw_request` 代理 `/sdwan/sdk-iprb/v1/*`；来源：`goodpas` |
| 实时状态推送 | `WebSocket` (`ws://`/`wss://`) | `/ws?sid=<Admin-Token>` | 发送 `{"cmd":"subscribe"\|"unsubscribe","name":"<topic>"}` | 接收 `{"name":"<topic>","data":{...}}` JSON 推送（如 `"security-scan.status"`）至状态订阅方；来源：`home`, `secure-scan` |
| 静态 / 探活 | `GET` | `/ping.svg?_t=<timestamp>` | Query `_t` 防缓存 | 网关/重启恢复探活；来源：`process`, `welcome`, `vlan`, `admin-password` |
| 静态资源 | `GET` | `/logo.svg`、`/model_image/<model>.svg` | Header `Cache-Control: no-cache` | Logo 与 Mesh 型号图标；来源：`app.49f8bf32.js.gz`, `mesh` |

### 6.2 `www/cgi-bin/` 文件清单

| 文件名 | 大小 | 说明 |
|---|---|---|
| `cgi-backup` | 20571 B | LuCI CGI 备份下载二进制 |
| `cgi-download` | 20571 B | LuCI CGI 文件下载二进制 |
| `cgi-exec` | 20571 B | LuCI CGI 命令执行二进制 |
| `cgi-upload` | 20571 B | LuCI CGI 文件上传二进制 |
| `glc` | 8155 B | GL.iNet CGI 二进制 |
| `luci` | 660 B | ucode 脚本，调用 `luci.dispatcher` 与 `luci.http` |

### 6.3 OpenWrt `/ubus` 与 `/cgi-bin/luci` 路由路径清单及引用说明

- **原生 GL.iNet WebUI（`www/views/` 全部 58 个视图文件、`www/gl_home.html` 与 `www/js/app.49f8bf32.js.gz`）**：**完全不调用**任何 `/ubus` 或 `/cgi-bin/luci`（或其他 `/cgi-bin/*`）HTTP 路由；所有原生业务均通过 `/rpc`、`/ws` 及 6.1 节所列少数非 `/rpc` 端点完成。
  - 注：`gl-sdk4-ui-internet.common.js.gz` 在 `POST /sdk/v1` 中存在一个名为 `"ubus.set"` 的 JSON 请求 `method` 参数，其 HTTP 目标仍为 `/sdk/v1`，并非 OpenWrt `/ubus` 路由。
- **OpenWrt LuCI 入口与静态资源（`www/index.html` 与 `www/luci-static/resources/`）**：仅用于独立 LuCI 管理界面，与 GL.iNet 原生 Vue WebUI 无关：
  - `cgi-bin/luci/`（`www/index.html` `<meta http-equiv="refresh" content="0; URL=cgi-bin/luci/" />` 与 `<a href="cgi-bin/luci/">` 默认跳转入口）
  - `${L.env.cgi_base}/cgi-download`（`www/luci-static/resources/fs.js`，`POST` `application/x-www-form-urlencoded`）
  - `${L.env.cgi_base}/cgi-exec`（`www/luci-static/resources/fs.js`，`POST` `application/x-www-form-urlencoded`）
  - `${L.env.cgi_base}/cgi-upload`（`www/luci-static/resources/ui.js`，`POST` 文件上传）
  - `admin/ubus` / `env.ubuspath`（`www/luci-static/resources/luci.js`、`rpc.js`，即 `/ubus` 或 `/cgi-bin/luci/admin/ubus`）
