import Foundation

extension InternetViewModel {
    // MARK: - F2.1 Cable Form & Actions

    func selectCableWAN(_ wanType: CableWANType) {
        selectedCableWAN = wanType
        syncCableForm(for: wanType)
    }

    func syncCableForm(for wanType: CableWANType) {
        let cfg = cableConfigs[wanType]
        let proto = cfg?.protocolType.lowercased() ?? "dhcp"
        cableProtocol = CableProtocol(rawValue: proto) ?? .dhcp

        pppoeUsername = cfg?.username ?? ""
        pppoePassword = cfg?.password ?? ""

        staticIPv4 = cfg?.ipv4?.ip ?? ""
        staticNetmask = cfg?.ipv4?.netmask ?? ""
        staticGateway = cfg?.ipv4?.gateway ?? ""
        let dns = cfg?.ipv4?.dns ?? []
        staticDNS1 = dns.first ?? ""
        staticDNS2 = dns.count > 1 ? dns[1] : ""

        staticIPv6 = cfg?.ipv6?.ip ?? ""
        staticIPv6Gateway = cfg?.ipv6?.gateway ?? ""
        let dns6 = cfg?.ipv6?.dns ?? []
        staticIPv6DNS1 = dns6.first ?? ""
        staticIPv6DNS2 = dns6.count > 1 ? dns6[1] : ""

        cableVlanID = cfg?.vlanid.map { String($0.value) } ?? ""
        cableTTL = cfg?.ttl.map { String($0.value) } ?? ""
        cableTTLIPv6 = cfg?.ttlIPv6.map { String($0.value) } ?? ""
        cableMTU = cfg?.mtu.map { String($0.value) } ?? ""
    }

    func detectWANProtocol() async {
        isDetectingProto = true
        defer { isDetectingProto = false }

        do {
            let result: CableProtoDetectResponse = try await rpcClient.call(
                module: "cable",
                method: "wan_proto_detect"
            )
            protoDetectResult = result
            if let suggested = result.suggestProto?.lowercased(),
               let parsed = CableProtocol(rawValue: suggested) {
                cableProtocol = parsed
                toastManager.showInfo("检测到推荐协议：\(parsed.title)")
            } else {
                toastManager.showInfo("未检测到可用的自动协议建议")
            }
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func saveCableConfig() async {
        let trimmedVlan = cableVlanID.trimmingCharacters(in: .whitespacesAndNewlines)
        var parsedVlan: Int?
        if !trimmedVlan.isEmpty {
            guard let v = Int(trimmedVlan), (1...4094).contains(v) else {
                toastManager.showError("VLAN ID 必须在 1 到 4094 之间。")
                return
            }
            parsedVlan = v
        }

        let parsedTTL = parseOptionalInt(cableTTL, range: 1...255, label: "TTL")
        if let err = parsedTTL.error {
            toastManager.showError(err)
            return
        }
        let parsedTTL6 = parseOptionalInt(cableTTLIPv6, range: 1...255, label: "IPv6 HL")
        if let err = parsedTTL6.error {
            toastManager.showError(err)
            return
        }
        let parsedMTU = parseOptionalInt(cableMTU, range: 576...9200, label: "MTU")
        if let err = parsedMTU.error {
            toastManager.showError(err)
            return
        }

        let ttlVal = parsedTTL.value
        let ttl6Val = parsedTTL6.value
        let mtuVal = parsedMTU.value

        var username: String?
        var password: String?
        var ipv4: CableIPv4Config?
        var ipv6: CableIPv6Config?

        switch cableProtocol {
        case .dhcp:
            break
        case .pppoe:
            let user = pppoeUsername.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !user.isEmpty else {
                toastManager.showError("请输入 PPPoE 用户名。")
                return
            }
            username = user
            password = pppoePassword
        case .staticIP:
            let ip = staticIPv4.trimmingCharacters(in: .whitespacesAndNewlines)
            let mask = staticNetmask.trimmingCharacters(in: .whitespacesAndNewlines)
            let gw = staticGateway.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ip.isEmpty, !mask.isEmpty, !gw.isEmpty else {
                toastManager.showError("静态 IP 模式下请填写 IP 地址、子网掩码和默认网关。")
                return
            }
            guard NetworkValidation.isValidIPv4(ip) else {
                toastManager.showError("静态 IPv4 地址格式无效。")
                return
            }
            guard NetworkValidation.isValidIPv4(mask) else {
                toastManager.showError("子网掩码格式无效。")
                return
            }
            guard NetworkValidation.isValidIPv4(gw) else {
                toastManager.showError("默认网关 IPv4 地址格式无效。")
                return
            }
            let dns = [staticDNS1, staticDNS2]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            for entry in dns where !NetworkValidation.isValidIPv4(entry) {
                toastManager.showError("DNS 服务器 IPv4 地址无效：\(entry)")
                return
            }
            ipv4 = CableIPv4Config(ip: ip, netmask: mask, gateway: gw, dns: dns)

            let ip6 = staticIPv6.trimmingCharacters(in: .whitespacesAndNewlines)
            let gw6 = staticIPv6Gateway.trimmingCharacters(in: .whitespacesAndNewlines)
            let dns6 = [staticIPv6DNS1, staticIPv6DNS2]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if !ip6.isEmpty && !NetworkValidation.isValidIPv6(ip6) && !VPNValidation.isValidIPv6CIDR(ip6) {
                toastManager.showError("静态 IPv6 地址格式无效。")
                return
            }
            if !gw6.isEmpty && !NetworkValidation.isValidIPv6(gw6) {
                toastManager.showError("IPv6 默认网关格式无效。")
                return
            }
            for entry in dns6 where !NetworkValidation.isValidIPv6(entry) {
                toastManager.showError("IPv6 DNS 地址无效：\(entry)")
                return
            }
            if !ip6.isEmpty || !gw6.isEmpty || !dns6.isEmpty {
                ipv6 = CableIPv6Config(ip: ip6, gateway: gw6, dns: dns6)
            }
        }

        guard !isSavingCable else { return }
        isSavingCable = true
        defer { isSavingCable = false }

        let targetWAN = selectedCableWAN
        let params = CableSetConfigParams(
            protocolType: cableProtocol.rawValue,
            secondwan: targetWAN.isSecondWAN,
            usbwan: targetWAN.isUSBWAN,
            username: username,
            password: password,
            ipv4: ipv4,
            ipv6: ipv6,
            vlanid: parsedVlan,
            ttl: ttlVal,
            ttlIPv6: ttl6Val,
            mtu: mtuVal
        )

        do {
            try await rpcClient.callVoid(module: "cable", method: "set_config", params: params)
            if let refreshedStatus: CableStatusResponse = try? await rpcClient.call(module: "cable", method: "get_status") {
                cableStatus = refreshedStatus
            }
            if let refreshedConfig: CableConfigResponse = try? await rpcClient.call(
                module: "cable",
                method: "get_config",
                params: CableGetConfigParams(secondwan: targetWAN.isSecondWAN, usbwan: targetWAN.isUSBWAN)
            ) {
                cableConfigs[targetWAN] = refreshedConfig
                if selectedCableWAN == targetWAN {
                    syncCableForm(for: targetWAN)
                }
            }
            toastManager.showSuccess("\(targetWAN.title)配置已应用")
        } catch RPCError.apiError(let code, let message) {
            toastManager.showError(Self.localizedCableErrorMessage(code: code, message: message))
        } catch {
            if !error.isCancellationError {
                toastManager.showError(error.localizedDescription)
            }
        }
    }

    static func localizedCableErrorMessage(code: Int, message: String) -> String {
        switch code {
        case -1:
            return "VLAN ID 冲突，请更换其他 VLAN ID。"
        case -6:
            return "VLAN 网段与 LAN 子网冲突，请调整配置。"
        default:
            return "以太网 WAN 配置失败 [\(code)]: \(message)"
        }
    }

    // MARK: - F2.2 Repeater Form & Actions

    func syncRepeaterConfigForm() {
        repeaterAutoSwitch = repeaterConfig?.auto ?? true
        repeaterLockBand = repeaterConfig?.lockBand ?? ""
    }

    func saveRepeaterConfig() async {
        isSavingRepeaterConfig = true
        defer { isSavingRepeaterConfig = false }

        let trimmedBand = repeaterLockBand.trimmingCharacters(in: .whitespacesAndNewlines)
        let params = RepeaterSetConfigParams(
            auto: repeaterAutoSwitch,
            lockBand: trimmedBand.isEmpty ? nil : trimmedBand
        )

        do {
            try await rpcClient.callVoid(module: "repeater", method: "set_config", params: params)
            if let cfg: RepeaterConfigResponse = try? await rpcClient.call(module: "repeater", method: "get_config") {
                repeaterConfig = cfg
                syncRepeaterConfigForm()
            }
            toastManager.showSuccess("中继选项已保存")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func scanRepeater(refresh: Bool, dfsSupport: Bool? = nil) async {
        isScanningRepeater = true
        repeaterScanError = nil
        defer { isScanningRepeater = false }

        let isAllBand = repeaterLockBand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let params = RepeaterScanParams(
            allBand: isAllBand ? true : nil,
            refresh: refresh ? true : nil,
            dfs: dfsSupport
        )

        do {
            let response: RepeaterScanResponse = try await rpcClient.call(
                module: "repeater",
                method: "scan",
                params: params,
                timeoutInterval: 300
            )
            guard !Task.isCancelled else { return }
            repeaterScanAPs = response.res.sorted { $0.signal > $1.signal }
            repeaterScanError = nil
        } catch RPCError.apiError(let code, let message) {
            let msg: String
            switch code {
            case -1:
                msg = "DFS 信道检测失败，请重试。"
            case -2:
                msg = "信道探测失败，请检查无线状态。"
            default:
                msg = "扫描周围 Wi-Fi 失败 [\(code)]: \(message)"
            }
            repeaterScanError = msg
            toastManager.showError(msg)
        } catch {
            guard !error.isCancellationError else { return }
            repeaterScanError = error.localizedDescription
            toastManager.showError(error.localizedDescription)
        }
    }

    static func generateRandomLocallyAdministeredMAC() -> String {
        let hex = Array("0123456789ABCDEF")
        let localUnicastNibbles = Array("26AE")
        var octets: [String] = []
        octets.reserveCapacity(6)
        for index in 0..<6 {
            let high = hex.randomElement() ?? "0"
            let low = index == 0 ? (localUnicastNibbles.randomElement() ?? "2") : (hex.randomElement() ?? "0")
            octets.append(String([high, low]))
        }
        return octets.joined(separator: ":")
    }

    func regenerateConnectRandomMac() {
        connectRandomMac = Self.generateRandomLocallyAdministeredMAC()
    }

    func prepareConnectSheet(for ap: RepeaterScanAP) {
        selectedRepeaterAP = ap
        connectSSID = ap.ssid
        connectBSSID = ap.bssid
        connectKey = ""
        connectIdentity = ""
        connectRemember = true
        connectLockBSSID = false
        connectProtocol = .dhcp
        connectMacMode = "default"
        connectManualMac = ""
        connectRandomMac = Self.generateRandomLocallyAdministeredMAC()
        connectRandomUpdate = "none"
        connectRandomPeriodDays = 1
        connectDisguise = false
        connectAutoPortal = false
        connectTTL = ""
        connectTTLIPv6 = ""
        connectMTU = ""
        connectStaticIP = ""
        connectStaticNetmask = ""
        connectStaticGateway = ""
        connectStaticDNS1 = ""
        connectStaticDNS2 = ""
    }

    func connectRepeater(_ params: RepeaterConnectParams) async -> Bool {
        isConnectingRepeater = true
        defer { isConnectingRepeater = false }

        do {
            try await rpcClient.callVoid(
                module: "repeater",
                method: "connect",
                params: params,
                timeoutInterval: 30
            )
            async let stTask: RepeaterStatusResponse? = try? await rpcClient.call(module: "repeater", method: "get_status")
            async let savedTask: RepeaterSavedAPListResponse? = try? await rpcClient.call(module: "repeater", method: "get_saved_ap_list")
            repeaterStatus = await stTask
            repeaterSavedAPs = (await savedTask)?.res ?? repeaterSavedAPs
            toastManager.showSuccess("已连接至 \(params.ssid)")
            return true
        } catch {
            toastManager.showError(error.localizedDescription)
            return false
        }
    }

    func connectRepeaterFromForm(supportsEAP: Bool = true) async -> Bool {
        let ssid = connectSSID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ssid.isEmpty else {
            toastManager.showError("请选择或输入 Wi-Fi 名称 (SSID)。")
            return false
        }

        let mode = selectedRepeaterAP?.securityMode ?? (connectIdentity.isEmpty ? (connectKey.isEmpty ? .open : .psk) : .enterpriseEAP)
        if mode == .enterpriseEAP && !supportsEAP {
            toastManager.showError("当前路由器固件不支持 802.1X 企业认证 (EAP) Wi-Fi 中继。")
            return false
        }
        if mode == .psk && connectKey.isEmpty {
            toastManager.showError("请输入 Wi-Fi 密码。")
            return false
        }
        if mode == .enterpriseEAP && (connectIdentity.isEmpty || connectKey.isEmpty) {
            toastManager.showError("802.1X 企业认证需要填写身份与密码。")
            return false
        }

        let ttl = parseOptionalInt(connectTTL, range: 1...255, label: "TTL")
        if let err = ttl.error { toastManager.showError(err); return false }
        let ttl6 = parseOptionalInt(connectTTLIPv6, range: 1...255, label: "IPv6 HL")
        if let err = ttl6.error { toastManager.showError(err); return false }
        let mtu = parseOptionalInt(connectMTU, range: 576...9200, label: "MTU")
        if let err = mtu.error { toastManager.showError(err); return false }

        var macConfig: RepeaterMacConfig?
        if !connectDisguise {
            switch connectMacMode {
            case "clone":
                let mac = connectManualMac.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !mac.isEmpty else {
                    toastManager.showError("请输入要克隆的 MAC 地址。")
                    return false
                }
                macConfig = RepeaterMacConfig(mode: "clone", macaddr: mac)
            case "random":
                let trimmedRandom = connectRandomMac.trimmingCharacters(in: .whitespacesAndNewlines)
                let resolvedRandom = trimmedRandom.isEmpty ? Self.generateRandomLocallyAdministeredMAC() : trimmedRandom
                let isAutoUpdate = connectRandomUpdate != "none"
                let period = connectRandomUpdate == "time" ? max(1, connectRandomPeriodDays) * 24 : nil
                macConfig = RepeaterMacConfig(
                    mode: "random",
                    macaddr: resolvedRandom,
                    update: isAutoUpdate ? connectRandomUpdate : "none",
                    period: period
                )
            default:
                macConfig = RepeaterMacConfig(mode: "default")
            }
        }

        var staticIP: String?
        var staticMask: String?
        var staticGW: String?
        var staticDNS: [String]?
        if connectProtocol == .staticIP {
            let ip = connectStaticIP.trimmingCharacters(in: .whitespacesAndNewlines)
            let mask = connectStaticNetmask.trimmingCharacters(in: .whitespacesAndNewlines)
            let gw = connectStaticGateway.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !ip.isEmpty, !mask.isEmpty, !gw.isEmpty else {
                toastManager.showError("静态 IP 模式下请填写 IP、掩码与网关。")
                return false
            }
            staticIP = ip
            staticMask = mask
            staticGW = gw
            let dnsList = [connectStaticDNS1, connectStaticDNS2]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            staticDNS = dnsList.isEmpty ? nil : dnsList
        }

        let params = RepeaterConnectParams(
            ssid: ssid,
            remember: connectRemember,
            protocolType: connectProtocol == .staticIP ? "static" : "dhcp",
            disguise: connectDisguise,
            autoPortal: connectAutoPortal,
            key: connectKey.isEmpty ? nil : connectKey,
            identity: connectIdentity.isEmpty ? nil : connectIdentity,
            bssid: connectLockBSSID && !connectBSSID.isEmpty ? connectBSSID : nil,
            band: selectedRepeaterAP?.band,
            channel: selectedRepeaterAP?.channel,
            device: selectedRepeaterAP?.device,
            macaddr: macConfig,
            ip: staticIP,
            netmask: staticMask,
            gateway: staticGW,
            dns: staticDNS,
            ttl: ttl.value,
            ttlIPv6: ttl6.value,
            mtu: mtu.value
        )
        return await connectRepeater(params)
    }

    func connectSavedAP(_ saved: RepeaterSavedAP) async {
        let params = RepeaterConnectParams(
            ssid: saved.ssid,
            remember: true,
            protocolType: saved.protocolType ?? "dhcp",
            disguise: saved.disguise ?? false,
            autoPortal: saved.autoPortal ?? false,
            key: saved.key,
            identity: saved.identity,
            bssid: saved.bssid,
            band: saved.band,
            channel: saved.channel,
            device: nil,
            macaddr: saved.macaddr,
            ip: saved.ip,
            netmask: saved.netmask,
            gateway: saved.gateway,
            dns: saved.dns,
            ttl: saved.ttl?.value,
            ttlIPv6: saved.ttlIPv6?.value,
            mtu: saved.mtu?.value
        )
        _ = await connectRepeater(params)
    }

    func disconnectRepeater() async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(module: "repeater", method: "disconnect")
            repeaterStatus = try? await rpcClient.call(module: "repeater", method: "get_status")
            toastManager.showInfo("已断开中继连接")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func removeSavedAP(ssid: String) async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(
                module: "repeater",
                method: "remove_saved_ap",
                params: RepeaterRemoveSavedAPParams(ssid: ssid)
            )
            repeaterSavedAPs.removeAll { $0.ssid == ssid }
            toastManager.showSuccess("已移除保存的网络 \(ssid)")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func setChannelPrompt(chanPromptEn: Bool?, popupPromptEn: Bool?) async {
        do {
            let params = RepeaterChannelPrompt(chanPromptEn: chanPromptEn, popupPromptEn: popupPromptEn)
            try await rpcClient.callVoid(module: "repeater", method: "set_channel_prompt", params: params)
            repeaterChannelPrompt = params
            toastManager.showSuccess("DFS 信道提示设置已更新")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func enterBareMode() async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(module: "repeater", method: "enter_bare_mode")
            repeaterStatus = try? await rpcClient.call(module: "repeater", method: "get_status")
            toastManager.showInfo("已进入无干扰认证模式 (Bare Mode)")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func exitBareMode() async {
        isRunningRepeaterAction = true
        defer { isRunningRepeaterAction = false }

        do {
            try await rpcClient.callVoid(module: "repeater", method: "exit_bare_mode")
            repeaterStatus = try? await rpcClient.call(module: "repeater", method: "get_status")
            toastManager.showInfo("已退出无干扰认证模式")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    // MARK: - F2.3 Tethering Form & Actions

    func syncTetheringForm() {
        let activeDev = tetheringStatus?.devices.first(where: { $0.use })?.device
            ?? tetheringConfig?.device
            ?? tetheringStatus?.devices.first?.device
            ?? ""
        tetheringSelectedDevice = activeDev
        tetheringTTL = tetheringConfig?.ttl.map { String($0.value) } ?? ""
        tetheringTTLIPv6 = tetheringConfig?.ttlIPv6.map { String($0.value) } ?? ""
        tetheringMTU = tetheringConfig?.mtu.map { String($0.value) } ?? ""
    }

    func connectTethering() async {
        let device = tetheringSelectedDevice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !device.isEmpty else {
            toastManager.showError("请先插入并选择支持 USB 网络共享的手机设备。")
            return
        }

        let ttl = parseOptionalInt(tetheringTTL, range: 1...255, label: "TTL")
        if let err = ttl.error { toastManager.showError(err); return }
        let ttl6 = parseOptionalInt(tetheringTTLIPv6, range: 1...255, label: "IPv6 HL")
        if let err = ttl6.error { toastManager.showError(err); return }
        let mtu = parseOptionalInt(tetheringMTU, range: 576...9200, label: "MTU")
        if let err = mtu.error { toastManager.showError(err); return }

        isSavingTethering = true
        defer { isSavingTethering = false }

        let params = TetheringConnectParams(
            device: device,
            ttl: ttl.value,
            ttlIPv6: ttl6.value,
            mtu: mtu.value
        )
        do {
            try await rpcClient.callVoid(module: "tethering", method: "set_connect", params: params)
            tetheringStatus = try? await rpcClient.call(module: "tethering", method: "get_status")
            let cfg: EmptyArrayOrObject<TetheringConfig>? = try? await rpcClient.call(module: "tethering", method: "get_config")
            tetheringConfig = cfg?.value
            toastManager.showSuccess("USB 网络共享已连接")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

    func disconnectTethering() async {
        isSavingTethering = true
        defer { isSavingTethering = false }

        do {
            try await rpcClient.callVoid(module: "tethering", method: "disconnect")
            tetheringStatus = try? await rpcClient.call(module: "tethering", method: "get_status")
            toastManager.showInfo("USB 网络共享已断开")
        } catch {
            toastManager.showError(error.localizedDescription)
        }
    }

}
