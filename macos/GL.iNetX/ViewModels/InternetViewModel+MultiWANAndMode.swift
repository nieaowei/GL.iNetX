import Foundation

extension InternetViewModel {
    // MARK: - F2.4 Multi-WAN (`kmwan.*`)

    func loadMultiWAN(hiddenFeatures: [String] = []) async {
        multiWANIsLoading = true
        multiWANErrorMessage = nil
        defer { multiWANIsLoading = false }

        do {
            async let configTask: MultiWANConfigResponse = rpcClient.call(
                module: "kmwan",
                method: "get_config"
            )
            async let statusTask: MultiWANStatusResponse = rpcClient.call(
                module: "kmwan",
                method: "get_status"
            )
            async let sensitivityTask: MultiWANSensitivityEnvelope = rpcClient.call(
                module: "kmwan",
                method: "get_sensitivity"
            )

            let config = try await configTask
            let status = try await statusTask
            let sensitivity = try await sensitivityTask

            let hiddenSet = Set(hiddenFeatures)
            let visible = config.interfaces.filter { !hiddenSet.contains($0.interface) }
            let hidden = config.interfaces.filter { hiddenSet.contains($0.interface) }

            multiWANConfig = config
            multiWANMode = MultiWANMode(rawValue: config.mode) ?? .failover
            multiWANPriorityOrder = visible.sorted { $0.metric < $1.metric }.map(\.interface)
            multiWANHiddenInterfaces = hidden.map(\.interface)
            multiWANWeights = Dictionary(visible.map { ($0.interface, $0.weight) }, uniquingKeysWith: { _, latest in latest })
            multiWANStatusByInterface = Dictionary(status.interfaces.map { ($0.interface, $0) }, uniquingKeysWith: { _, latest in latest })
            multiWANSensitivity = sensitivity.sensitivity
        } catch {
            if !error.isCancellationError {
                multiWANErrorMessage = error.localizedDescription
            }
        }
    }

    func moveMultiWANPriority(from source: IndexSet, to destination: Int) {
        var updated = multiWANPriorityOrder
        let items = source.sorted().map { updated[$0] }
        for index in source.sorted(by: >) {
            updated.remove(at: index)
        }
        let adjustedDest = destination - source.filter { $0 < destination }.count
        updated.insert(contentsOf: items, at: max(0, min(adjustedDest, updated.count)))
        multiWANPriorityOrder = updated
    }

    func moveMultiWANInterface(interface: String, delta: Int) {
        guard let currentIndex = multiWANPriorityOrder.firstIndex(of: interface) else { return }
        let targetIndex = currentIndex + delta
        guard targetIndex >= 0 && targetIndex < multiWANPriorityOrder.count else { return }
        multiWANPriorityOrder.swapAt(currentIndex, targetIndex)
    }

    func saveMultiWANConfig(forceLowWeightCount: Bool = false, hiddenFeatures: [String] = []) async {
        if multiWANMode == .loadBalance && !forceLowWeightCount {
            let activeWeightCount = multiWANPriorityOrder.filter { (multiWANWeights[$0] ?? 0) > 0 }.count
            if activeWeightCount < 2 {
                showWeightWarningConfirmation = true
                return
            }
        }

        multiWANIsSaving = true
        defer { multiWANIsSaving = false }

        let updates: [MultiWANInterfaceConfigUpdate]
        switch multiWANMode {
        case .failover:
            let ordered = multiWANPriorityOrder + multiWANHiddenInterfaces
            updates = ordered.enumerated().map { index, iface in
                MultiWANInterfaceConfigUpdate(interface: iface, metric: index + 1)
            }
        case .loadBalance:
            updates = multiWANPriorityOrder.map { iface in
                MultiWANInterfaceConfigUpdate(interface: iface, weight: multiWANWeights[iface] ?? 1)
            }
        }

        let request = MultiWANSetConfigRequest(mode: multiWANMode.rawValue, interfaces: updates)

        do {
            try await rpcClient.callVoid(module: "kmwan", method: "set_config", params: request)
            toastManager.showSuccess("多线负载策略已应用")
            await loadMultiWAN(hiddenFeatures: hiddenFeatures)
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveMultiWANInterfaceTracking(_ draft: MultiWANInterfaceConfig, hiddenFeatures: [String] = []) async -> Bool {
        let ipv4Filtered = draft.trackIPv4
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let ipv6Filtered = draft.trackIPv6
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        if draft.enableCheck {
            if (draft.trackProto == MultiWANTrackProto.ipv4.rawValue
                || draft.trackProto == MultiWANTrackProto.both.rawValue),
               ipv4Filtered.count < 2 {
                toastManager.showError("启用 IPv4 检测时至少需要填写 2 个有效的追踪 IPv4 地址。")
                return false
            }
            if (draft.trackProto == MultiWANTrackProto.ipv6.rawValue
                || draft.trackProto == MultiWANTrackProto.both.rawValue),
               ipv6Filtered.count < 2 {
                toastManager.showError("启用 IPv6 检测时至少需要填写 2 个有效的追踪 IPv6 地址。")
                return false
            }
        }

        multiWANIsSavingInterface = true
        defer { multiWANIsSavingInterface = false }

        let request: MultiWANSetInterfaceRequest
        if !draft.enableCheck {
            request = MultiWANSetInterfaceRequest(
                interface: draft.interface,
                enableCheck: false,
                trackProto: nil,
                trackMethod: nil,
                trackMode: nil,
                trackIPv4: nil,
                trackIPv6: nil,
                enableSSL: nil
            )
        } else {
            let includeIPv4 = draft.trackProto != MultiWANTrackProto.ipv6.rawValue
            let includeIPv6 = draft.trackProto != MultiWANTrackProto.ipv4.rawValue
            let includeSSL = draft.trackMethod == MultiWANTrackMethod.http.rawValue
            request = MultiWANSetInterfaceRequest(
                interface: draft.interface,
                enableCheck: true,
                trackProto: draft.trackProto,
                trackMethod: draft.trackMethod,
                trackMode: draft.trackMode,
                trackIPv4: includeIPv4 ? ipv4Filtered : nil,
                trackIPv6: includeIPv6 ? ipv6Filtered : nil,
                enableSSL: includeSSL ? draft.enableSSL : nil
            )
        }

        do {
            try await rpcClient.callVoid(module: "kmwan", method: "set_interface", params: request)
            toastManager.showSuccess("\(multiWANDisplayName(for: draft.interface)) 状态跟踪设置已保存")
            await loadMultiWAN(hiddenFeatures: hiddenFeatures)
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func saveMultiWANSensitivity(_ sensitivity: MultiWANSensitivity) async -> Bool {
        multiWANIsSavingSensitivity = true
        defer { multiWANIsSavingSensitivity = false }

        var sanitized = sensitivity
        if sanitized.level == MultiWANSensitivityLevel.custom.rawValue {
            sanitized.val = min(90, max(1, sanitized.val))
        }

        do {
            try await rpcClient.callVoid(
                module: "kmwan",
                method: "set_sensitivity",
                params: MultiWANSensitivityEnvelope(sensitivity: sanitized)
            )
            multiWANSensitivity = sanitized
            toastManager.showSuccess("灵敏度设置已更新")
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func multiWANDisplayName(for iface: String) -> String {
        let hasSecondWAN = multiWANConfig?.interfaces.contains(where: { $0.interface == "secondwan" }) ?? false
        switch iface {
        case "wan":
            return hasSecondWAN ? "以太网 WAN 1" : "以太网 WAN"
        case "secondwan":
            return "以太网 WAN 2"
        case "usbwan":
            return "USB 以太网"
        case "wwan":
            return "无线中继"
        case "tethering":
            return "USB 网络共享"
        default:
            if iface.hasPrefix("modem") {
                return "蜂窝网络"
            }
            return iface
        }
    }

    func multiWANHealthTone(
        for config: MultiWANInterfaceConfig
    ) -> (label: String, tone: StatusBadgeView.StatusTone, partialWarning: String?) {
        guard let st = multiWANStatusByInterface[config.interface] else {
            return ("未知", .neutral, nil)
        }
        let v4 = st.statusV4
        let v6 = st.statusV6

        if !config.enableCheck {
            if v4 == 0 || v6 == 0 {
                return ("在线", .positive, nil)
            }
            return ("离线", .neutral, nil)
        }

        switch config.trackProto {
        case MultiWANTrackProto.ipv4.rawValue:
            switch v4 {
            case 0: return ("在线", .positive, nil)
            case 2: return ("异常", .warning, nil)
            default: return ("离线", .neutral, nil)
            }
        case MultiWANTrackProto.ipv6.rawValue:
            switch v6 {
            case 0: return ("在线", .positive, nil)
            case 2: return ("异常", .warning, nil)
            default: return ("离线", .neutral, nil)
            }
        default:
            if v4 == 0 || v6 == 0 {
                let partial: String?
                if v4 == 0 && v6 != 0 {
                    partial = "仅 IPv4 在线，IPv6 离线"
                } else if v6 == 0 && v4 != 0 {
                    partial = "仅 IPv6 在线，IPv4 离线"
                } else {
                    partial = nil
                }
                return ("在线", .positive, partial)
            }
            if v4 == 2 || v6 == 2 {
                return ("异常", .warning, nil)
            }
            return ("离线", .neutral, nil)
        }
    }

    // MARK: - F2.4 Network Mode (`netmode.*`)

    func loadNetworkMode() async {
        netmodeLoadGeneration &+= 1
        let generation = netmodeLoadGeneration
        netmodeIsLoading = true
        netmodeErrorMessage = nil
        defer {
            if netmodeLoadGeneration == generation {
                netmodeIsLoading = false
            }
        }

        do {
            let response: NetmodeGetResponse = try await rpcClient.call(
                module: "netmode",
                method: "get_mode"
            )
            guard !Task.isCancelled, netmodeLoadGeneration == generation else { return }
            let resolved = NetworkModeOption(rawValue: response.mode) ?? .router
            currentNetworkMode = resolved
            selectedNetworkMode = resolved
            networkMode = Self.systemModeInt(for: resolved)
            netmodeMask = response.mask
            netmodeMAC = response.mac
        } catch {
            guard !error.isCancellationError, netmodeLoadGeneration == generation else { return }
            netmodeErrorMessage = error.localizedDescription
        }
    }

    private static func systemModeInt(for option: NetworkModeOption) -> Int {
        switch option {
        case .router: return RouterMode.router.rawValue
        case .wds: return RouterMode.wds.rawValue
        case .relay: return RouterMode.relay.rawValue
        case .ap: return RouterMode.ap.rawValue
        case .passthrough: return RouterMode.passthrough.rawValue
        }
    }

    func validatePreconditionsForMode(_ target: NetworkModeOption, supportsSecondWAN: Bool) async -> String? {
        if target == .router {
            return nil
        }

        do {
            let portsResp: CablePortsConfigResponse = try await rpcClient.call(
                module: "cable",
                method: "get_ports_config"
            )
            let portsByName = Dictionary(portsResp.ports.map { ($0.name, $0) }, uniquingKeysWith: { _, latest in latest })

            let wanCheck: CheckWANCableResponse = try await rpcClient.call(
                module: "network",
                method: "check_wan_cable",
                params: CheckWANCableRequest(),
                timeoutInterval: 20
            )

            let secondwanCheck: CheckWANCableResponse?
            if supportsSecondWAN {
                secondwanCheck = try await rpcClient.call(
                    module: "network",
                    method: "check_wan_cable",
                    params: CheckWANCableRequest(secondwan: true),
                    timeoutInterval: 20
                )
            } else {
                secondwanCheck = nil
            }

            let usbwanCheck: CheckWANCableResponse
            do {
                usbwanCheck = try await rpcClient.call(
                    module: "network",
                    method: "check_wan_cable",
                    params: CheckWANCableRequest(usbwan: true),
                    timeoutInterval: 20
                )
            } catch RPCError.apiError(let code, _) where code == -4 {
                usbwanCheck = CheckWANCableResponse(cableEnabled: false, maccloneEnabled: false)
            }

            if wanCheck.maccloneEnabled {
                return "您正在使用克隆 MAC 地址，切换模式前请先在网口/WAN 设置中恢复出厂 MAC 地址。"
            }

            if target == .ap {
                let wanPort = portsByName["wan"]
                let wanSilk = wanPort?.silk ?? "WAN"
                guard wanPort?.mode == "wan" && wanCheck.cableEnabled else {
                    return "要设置成 AP 模式，请将 \(wanSilk) 配置为 WAN 口并插入网线。"
                }
                if secondwanCheck?.cableEnabled == true {
                    let silk = portsByName["secondwan"]?.silk ?? "WAN2"
                    return "请从 \(silk) 处拔掉以太网网线。"
                }
                if usbwanCheck.cableEnabled {
                    return "请从 USB WAN 处拔掉以太网适配器网线。"
                }
                return nil
            }

            if target == .relay || target == .wds {
                if wanCheck.cableEnabled || secondwanCheck?.cableEnabled == true || usbwanCheck.cableEnabled {
                    return "切换到无线扩展/WDS 模式前，请先拔掉插入 WAN/LAN/USB 网口的以太网网线。"
                }
                return nil
            }

            return nil
        } catch {
            return "预检网口状态失败：\(error.localizedDescription)"
        }
    }

    func scanWiFiForBridgeMode(refresh: Bool = false) async {
        bridgeIsScanning = true
        bridgeScanError = nil
        defer { bridgeIsScanning = false }

        do {
            let response: RepeaterScanResponse = try await rpcClient.call(
                module: "repeater",
                method: "scan",
                params: RepeaterScanParams(allBand: true, refresh: refresh ? true : nil, dfs: true),
                timeoutInterval: 300
            )
            bridgeScanAPs = response.res.sorted { $0.signal > $1.signal }
        } catch {
            bridgeScanError = error.localizedDescription
            toastManager.showError(error.localizedDescription)
        }
    }

    func applyNetworkMode(
        _ target: NetworkModeOption,
        ap: RepeaterScanAP? = nil,
        key: String? = nil,
        identity: String? = nil,
        supportsSecondWAN: Bool = true,
        supportsEAP: Bool = true
    ) async -> Bool {
        let trimmedKey = key?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedIdentity = identity?.trimmingCharacters(in: .whitespacesAndNewlines)
        let hasIdentity = !(trimmedIdentity?.isEmpty ?? true)

        if target == .relay || target == .wds {
            guard let ap else {
                toastManager.showError("请选择要连接的上级 Wi-Fi 网络。")
                return false
            }
            switch ap.securityMode {
            case .open:
                break
            case .psk:
                guard let trimmedKey, !trimmedKey.isEmpty else {
                    toastManager.showError("请输入 Wi-Fi 密码。")
                    return false
                }
            case .enterpriseEAP:
                guard supportsEAP else {
                    toastManager.showError("当前路由器固件不支持 802.1X 企业认证 (EAP) 桥接。")
                    return false
                }
                guard hasIdentity, let trimmedKey, !trimmedKey.isEmpty else {
                    toastManager.showError("802.1X 企业认证需要填写身份与密码。")
                    return false
                }
            }
        }

        if let validationError = await validatePreconditionsForMode(target, supportsSecondWAN: supportsSecondWAN) {
            toastManager.showError(validationError)
            return false
        }

        let request: NetmodeSetRequest
        switch target {
        case .router, .ap, .passthrough:
            request = NetmodeSetRequest(mode: target.rawValue)
        case .relay, .wds:
            guard let ap else {
                toastManager.showError("请选择要连接的上级 Wi-Fi 网络。")
                return false
            }
            request = NetmodeSetRequest(
                mode: target.rawValue,
                ssid: ap.ssid,
                key: (trimmedKey?.isEmpty == false) ? trimmedKey : nil,
                identity: hasIdentity ? trimmedIdentity : nil
            )
        }

        netmodeIsSaving = true
        defer { netmodeIsSaving = false }

        do {
            let response: NetmodeSetResponse = try await rpcClient.call(
                module: "netmode",
                method: "set_mode",
                params: request,
                timeoutInterval: 60
            )
            currentNetworkMode = target
            selectedNetworkMode = target
            networkMode = Self.systemModeInt(for: target)
            if target == .router {
                lastRouterLANIP = response.lanip
                if let lanip = response.lanip, !lanip.isEmpty {
                    toastManager.showSuccess("已切换至路由模式，管理地址：\(lanip)")
                } else {
                    toastManager.showSuccess("已切换至路由模式")
                }
            } else {
                postBridgeAccessGuidance = target == .relay
                    ? "路由器已切换为无线扩展模式 (Relay)。若当前设备丢失连接，请连接上级 Wi-Fi 并通过上级路由器分配的新 IP 访问管理界面。"
                    : "路由器已切换为 \(target.title)。请通过上级路由器分配的新 IP 地址重新访问路由器管理界面。"
                toastManager.showSuccess("已切换至 \(target.title)")
            }
            return true
        } catch RPCError.apiError(let code, let message) {
            toastManager.showError(
                Self.localizedNetmodeErrorMessage(code: code, message: message, hasIdentity: hasIdentity)
            )
            return false
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    static func localizedNetmodeErrorMessage(code: Int, message: String, hasIdentity: Bool) -> String {
        switch code {
        case 1:
            return "连接上级 Wi-Fi 失败。"
        case 2:
            return "获取 IP 地址失败。"
        case 3:
            return "LAN 子网与上级 Wi-Fi 子网冲突，请先修改路由器 LAN 网段。"
        case 4:
            return hasIdentity
                ? "企业级 Wi-Fi 认证失败，请检查用户名和密码。"
                : "Wi-Fi 密码错误，请检查后重试。"
        default:
            return "切换失败 [\(code)]: \(message)"
        }
    }

}
