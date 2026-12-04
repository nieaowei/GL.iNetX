import Foundation
import XCTest
@testable import GL_iNetX

@MainActor
final class VPNTests: XCTestCase {
    override func tearDown() {
        M2MockURLProtocol.reset()
        super.tearDown()
    }

    // MARK: - 1. Live Payload Decoding Edge Cases

    func testDecodeLiveVPNDashboardGetTunnelWithViaViaNovpnAndGlobalEnabled() throws {
        let json = #"""
        {
          "max_tunnels": 5,
          "global_enabled": false,
          "tunnels": [
            {
              "tunnel_id": 1,
              "id": "cfg03548b",
              "name": "Work WG",
              "enabled": true,
              "killswitch": true,
              "from": { "type": "exclude_mac", "mac_list": ["aa:bb:cc:dd:ee:ff"] },
              "to": { "type": "domain", "manual": true, "domain_list": "example.com", "domain_list_len": 1 },
              "via": { "type": "wireguard", "configs": [{ "group_id": 10, "id_list": [101] }] },
              "options": { "mtu": 1420, "local_access": true, "masq": true, "service_policy": false }
            }
          ],
          "default_tunnels": [
            {
              "tunnel_id": 100,
              "id": "cfg02548a",
              "name": "last sort default policy",
              "enabled": true,
              "killswitch": false,
              "from": { "type": "default" },
              "to": { "manual": true, "type": "default", "domain_list": "", "domain_list_len": 0 },
              "via": { "via": "novpn" }
            }
          ]
        }
        """#

        let decoded = try JSONDecoder().decode(VPNDashboardTunnelListResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.maxTunnels, 5)
        XCTAssertFalse(decoded.globalEnabled)
        XCTAssertEqual(decoded.tunnels.count, 1)
        XCTAssertEqual(decoded.tunnels[0].id, "cfg03548b")
        XCTAssertEqual(decoded.tunnels[0].from.macList, ["AA:BB:CC:DD:EE:FF"])
        XCTAssertEqual(decoded.tunnels[0].via.type, "wireguard")
        XCTAssertEqual(decoded.tunnels[0].via.configs.first?.idList, [101])
        XCTAssertEqual(decoded.defaultTunnels.count, 1)
        XCTAssertEqual(decoded.defaultTunnels[0].via.type, "novpn")
        XCTAssertEqual(decoded.defaultTunnels[0].via.policyType, .novpn)
        XCTAssertTrue(decoded.defaultTunnels[0].enabled)
    }

    func testDecodeConnectionMethodsWithEmptyArrayVLANInfos() throws {
        let json = #"""
        {
          "connection_methods": ["lan", "guest"],
          "connection_vlan_infos": []
        }
        """#

        let decoded = try JSONDecoder().decode(VPNDashboardConnectionMethodsResponse.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.connectionMethods, ["lan", "guest"])
        XCTAssertTrue(decoded.connectionVLANInfos.isEmpty)
    }

    func testDecodeTorStatusEmptyArrayAndRunningObject() throws {
        let stopped = try JSONDecoder().decode(EmptyArrayOrObject<TorStatusPayload>.self, from: Data("[]".utf8))
        XCTAssertNil(stopped.value)

        let runningJSON = #"{"status": 1, "log": "Bootstrapped 100% (done): Done"}"#
        let running = try JSONDecoder().decode(EmptyArrayOrObject<TorStatusPayload>.self, from: Data(runningJSON.utf8))
        XCTAssertEqual(running.value?.status, 1)
        XCTAssertEqual(running.value?.log, "Bootstrapped 100% (done): Done")
    }

    // MARK: - 2. Encoding & Validator Contracts

    func testExcludeMACEncodesUnderMacListUppercase() throws {
        let from = VPNDashboardPolicyFrom(
            type: "exclude_mac",
            macList: ["aa:bb:cc:11:22:33"]
        )
        let data = try JSONEncoder().encode(from)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(obj["type"] as? String, "exclude_mac")
        XCTAssertEqual(obj["mac_list"] as? [String], ["AA:BB:CC:11:22:33"])
        XCTAssertNil(obj["exclude_mac_list"])
    }

    func testWireGuardINIParserNormalizesCIDRAndAmnezia() {
        let ini = """
        [Interface]
        Address = 10.7.0.2, fd00::2
        ListenPort = 51821
        PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
        DNS = 1.1.1.1
        MTU = 1380
        Jc = 4
        Jmin = 40
        Jmax = 70

        [Peer]
        PublicKey = BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=
        PresharedKey = CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC=
        AllowedIPs = 0.0.0.0/0, ::/0
        Endpoint = vpn.example.com:51820
        PersistentKeepalive = 25
        """
        let parsed = WireGuardConfigParser.parse(ini)
        XCTAssertEqual(parsed.addressV4, "10.7.0.2/32")
        XCTAssertEqual(parsed.addressV6, "fd00::2/128")
        XCTAssertEqual(parsed.listenPort, 51821)
        XCTAssertEqual(parsed.mtu, 1380)
        XCTAssertEqual(parsed.persistentKeepalive, 25)
        XCTAssertEqual(parsed.endPoint, "vpn.example.com:51820")
        XCTAssertTrue(parsed.amnezia.contains("Jc = 4"))
        XCTAssertTrue(parsed.amnezia.contains("Jmax = 70"))
    }

    func testValidatorsAndFilenameSanitization() {
        XCTAssertNotNil(VPNValidation.validateTunnelName("   "))
        XCTAssertNotNil(VPNValidation.validateTunnelName(".hidden"))
        XCTAssertNotNil(VPNValidation.validateTunnelName("bad~name"))
        XCTAssertNotNil(VPNValidation.validateTunnelName("bad..name"))
        XCTAssertNotNil(VPNValidation.validateTunnelName(String(repeating: "a", count: 65)))
        XCTAssertNotNil(VPNValidation.validateTunnelName("Work", existingNames: ["Work"]))
        XCTAssertNil(VPNValidation.validateTunnelName("Work", existingNames: ["Work"], currentName: "Work"))
        XCTAssertNil(VPNValidation.validateTunnelName("Tunnel 1", existingNames: ["Work"]))

        XCTAssertEqual(VPNValidation.sanitizeUploadFilename("..~..my.conf"), "my.conf")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename("...~~~.ovpn"), "tmp.ovpn")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename("office-vpn.conf"), "office-vpn.conf")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename(" . .conf"), "tmp.conf")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename(" .hidden.conf"), "hidden.conf")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename(".conf"), "tmp.conf")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename("   "), "tmp")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename(". .hidden.conf"), "hidden.conf")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename("."), "tmp")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename(".."), "tmp")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename(""), "tmp")
        XCTAssertEqual(VPNValidation.sanitizeUploadFilename("/tmp/dir/ . .conf"), "tmp.conf")

        XCTAssertNil(VPNValidation.validateMTU(0, allowZero: true))
        XCTAssertNil(VPNValidation.validateMTU(1420, allowZero: true))
        XCTAssertNotNil(VPNValidation.validateMTU(67, allowZero: true))
        XCTAssertNotNil(VPNValidation.validateMTU(65536, allowZero: true))

        XCTAssertEqual(VPNValidation.cidrPrefixToNetmask(24), "255.255.255.0")
        XCTAssertEqual(VPNValidation.netmaskToCIDRPrefix("255.255.255.0"), 24)
    }

    // MARK: - 3. ViewModel Mock RPC Flows & Module Routing

    func testVPNDashboardOrderTunnelUsesUCISectionIDsAndModuleRouting() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "vpn-client.get_tunnel":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"""
                {
                  "max_tunnels": 5,
                  "global_enabled": true,
                  "tunnels": [
                    {"tunnel_id": 1, "id": "cfg_a", "name": "Alpha", "enabled": true, "killswitch": false, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"type": "wireguard", "configs": [{"group_id": 1, "id_list": [1]}]}},
                    {"tunnel_id": 2, "id": "cfg_b", "name": "Beta", "enabled": false, "killswitch": false, "from": {"type": "exclude_mac", "mac_list": ["AA:BB:CC:DD:EE:FF"]}, "to": {"type": "default"}, "via": {"type": "novpn"}}
                  ],
                  "default_tunnels": [{"tunnel_id": 100, "id": "cfg_def", "name": "default", "enabled": true, "from": {"type": "default"}, "to": {"type": "default"}, "via": {"via": "novpn"}}]
                }
                """#)
            case "vpn-client.get_all_config_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"configs":{"wireguard":[],"openvpn":[]}}"#)
            case "vpn-client.get_connection_methods":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"connection_methods":["lan"],"connection_vlan_infos":[]}"#)
            case "clients.get_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"clients":[]}"#)
            case "vpn-client.order_tunnel", "vpn-client.set_default_tunnel":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let toast = ToastManager()
        let vm = VPNViewModel(rpcClient: client, toastManager: toast)
        await vm.loadDashboardData()
        XCTAssertEqual(vm.tunnelResponse.tunnels.map(\.cfgID), ["cfg_a", "cfg_b"])

        let reversed = Array(vm.tunnelResponse.tunnels.reversed())
        let reordered = await vm.reorderTunnels(reversed)
        XCTAssertTrue(reordered)

        let orderCall = try XCTUnwrap(recorder.calls(for: "vpn-client.order_tunnel").first)
        let orderParams = try orderCall.paramsJSONObject()
        XCTAssertEqual(orderParams["id_list"] as? [String], ["cfg_b", "cfg_a"])

        let fallbackOK = await vm.setDefaultTunnelFallback(enabled: false)
        XCTAssertTrue(fallbackOK)
        let defCall = try XCTUnwrap(recorder.calls(for: "vpn-client.set_default_tunnel").first)
        XCTAssertEqual(try defCall.paramsJSONObject()["enabled"] as? Bool, false)
    }

    func testWGAndOVPNClientModuleSplitAndGenKeyAndRename() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wg-client.get_group_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"groups":[{"group_id":10,"group_name":"CustomWG","group_type":3,"auth_type":0,"peer_count":1,"procedure":0,"show":true}]}"#)
            case "wg_client.get_max_client":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"max_client":2}"#)
            case "wg-client.get_config_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"auth_type":0,"peers":[{"peer_id":101,"name":"Node1","address_v4":"10.0.0.2/32","private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=","allowed_ips":"0.0.0.0/0","end_point":"1.2.3.4:51820"}]}"#)
            case "wg_client.gen_key":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=","private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA="}"#)
            case "ovpn-client.get_group_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"groups":[{"group_id":20,"group_name":"CustomOVPN","group_type":3,"auth_type":0,"client_count":1,"askpass_exist":false,"askpass":"","username":"","password":"","procedure":0,"show":true,"work_mode":"modern"}]}"#)
            case "ovpn-client.get_config_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"clients":[{"client_id":201,"name":"OldName","proto":"udp","port":1194,"host":"vpn.test"}]}"#)
            case "ovpn_client.set_config_name":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let vm = VPNViewModel(rpcClient: client, toastManager: ToastManager())
        await vm.loadWGClientData()
        XCTAssertEqual(vm.wgMaxClient, 2)
        XCTAssertEqual(vm.wgConfigList.peers.first?.name, "Node1")

        let generated = await vm.generateWGKeypair()
        XCTAssertEqual(generated?.publicKey, "BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=")
        XCTAssertEqual(recorder.calls(for: "wg_client.gen_key").count, 1)
        XCTAssertEqual(recorder.calls(for: "wg-client.gen_key").count, 0)

        await vm.loadOVPNClientData()
        let renamed = await vm.renameOVPNConfig(groupID: 20, clientID: 201, newName: "NewName", currentName: "OldName")
        XCTAssertTrue(renamed)
        XCTAssertEqual(recorder.calls(for: "ovpn_client.set_config_name").count, 1)
    }

    func testWGServerError20001024AndTorValidation() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wg-server.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"initialization":true,"address_v4":"10.0.0.1/24","address_v6":"","port":51820,"private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=","obfuscation":0,"local_access":false}"#)
            case "wg-server.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"server":{"status":0,"initialization":true,"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","log":""},"peers":[],"conflict_list":[]}"#)
            case "wg-server.get_peer_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"peers":[]}"#)
            case "wg-server.get_setting":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mtu":0,"local_access":false,"masq":true,"client_to_client":false}"#)
            case "wg-server.get_route_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ipv4_route_rules":[],"ipv6_route_rules":[]}"#)
            case "network.get_available_address_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"domain":[],"pub_ip":["1.2.3.4"],"wan_ip":["192.168.1.2"]}"#)
            case "wg-server.set_config":
                return try M2MockURLProtocol.apiError(id: call.id, errCode: 20001024, errMsg: "invalid private key")
            case "tor.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"enable":false,"manual":false,"countries":[]}"#)
            case "tor.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: "[]")
            case "tor.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let toast = ToastManager()
        let svm = VPNServerViewModel(rpcClient: client, toastManager: toast)
        await svm.loadWGServerData()
        XCTAssertTrue(svm.wgConfig.initialization)

        let wgSaveOK = await svm.saveWGServerConfig(
            addressV4: "10.0.0.1/24",
            addressV6: "",
            port: 51820,
            privateKey: "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertFalse(wgSaveOK)
        XCTAssertTrue(toast.currentToast?.message.contains("20001024") == true)

        await svm.loadTorData()
        XCTAssertNil(svm.torStatus)

        let invalidTor = await svm.saveTorConfig(enable: true, manual: true, countries: [])
        XCTAssertFalse(invalidTor)
        XCTAssertEqual(recorder.calls(for: "tor.set_config").count, 0)

        let validTor = await svm.saveTorConfig(enable: true, manual: true, countries: ["US", "JP"])
        XCTAssertTrue(validTor)
        let torSetCall = try XCTUnwrap(recorder.calls(for: "tor.set_config").first)
        XCTAssertEqual(try torSetCall.paramsJSONObject()["countries"] as? [String], ["US", "JP"])
    }

    // MARK: - 4. Custom URLProtocol /upload & /download Flows

    func testWGAndOVPNUploadAndOpenVPNServerExportDownload() async throws {
        let uploadPaths = LockedArray<String>()
        let downloadBodies = LockedArray<String>()
        let rpcMethods = LockedArray<String>()

        let session = makeCustomVPNSession { request in
            let path = request.url?.path ?? ""
            if path == "/upload" {
                let bodyText = String(decoding: M2MockURLProtocol.readBody(from: request), as: UTF8.self)
                uploadPaths.append(bodyText)
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
                return (resp, Data("{}".utf8))
            }
            if path == "/download" {
                let bodyText = String(decoding: M2MockURLProtocol.readBody(from: request), as: UTF8.self)
                downloadBodies.append(bodyText)
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/octet-stream"])!
                return (resp, Data("client\ndev tun\n".utf8))
            }

            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            if call.topLevelMethod == "challenge" {
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"])
            }
            if call.topLevelMethod == "login" {
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-vpn-upload"])
            }
            rpcMethods.append(call.routeKey)
            switch call.routeKey {
            case "wg-client.check_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"passed":["wg.conf"],"unpassed":[],"conflict":false}"#)
            case "wg-client.confirm_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "wg-client.get_group_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"groups":[]}"#)
            case "wg_client.get_max_client":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"max_client":1}"#)
            case "ovpn-client.check_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"passed":["office.ovpn"],"unpassed":[],"needinfo":["office.ovpn"],"needauth":["office.ovpn"],"rootcert":[],"conflict":false,"rootcert_status":0}"#)
            case "ovpn-client.set_group", "ovpn-client.confirm_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "ovpn-client.get_group_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"groups":[]}"#)
            case "ovpn-server.export_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let vm = VPNViewModel(rpcClient: client, toastManager: ToastManager())
        let wgCheck = await vm.uploadWGConfigFile(filename: "..~wg.conf", data: Data("[Interface]\n".utf8), groupID: 10)
        XCTAssertEqual(wgCheck?.passed, ["wg.conf"])
        XCTAssertTrue(rpcMethods.items.contains("wg-client.confirm_config"))

        let ovpnCheck = await vm.uploadOVPNConfigFile(filename: "office.ovpn", data: Data("client\n".utf8), groupID: 20)
        XCTAssertEqual(ovpnCheck?.requiresAskpass, true)
        XCTAssertEqual(ovpnCheck?.requiresAuth, true)
        let ovpnConfirmed = await vm.confirmOVPNUpload(
            groupID: 20,
            groupName: "Office",
            askpass: "keypass",
            username: "alice",
            password: "secret"
        )
        XCTAssertTrue(ovpnConfirmed)
        XCTAssertTrue(rpcMethods.items.contains("ovpn-client.set_group"))
        XCTAssertTrue(rpcMethods.items.contains("ovpn-client.confirm_config"))

        let uploads = uploadPaths.items
        XCTAssertEqual(uploads.count, 2)
        XCTAssertTrue(uploads[0].contains("name=\"path\"\r\n\r\n/tmp/wg_upload/wg.conf"))
        XCTAssertTrue(uploads[1].contains("name=\"path\"\r\n\r\n/tmp/ovpn_upload/office.ovpn"))

        let svm = VPNServerViewModel(rpcClient: client, toastManager: ToastManager())
        let exported = await svm.exportAndDownloadOVPNConfig(addresses: ["vpn.example.com"])
        XCTAssertEqual(String(decoding: exported ?? Data(), as: UTF8.self), "client\ndev tun\n")
        let dlBody = try XCTUnwrap(downloadBodies.items.first)
        XCTAssertTrue(dlBody.contains("path=%2Fetc%2Fopenvpn%2Fovpn%2Fclient.ovpn"))
        XCTAssertTrue(dlBody.contains("filename=client.ovpn"))
    }

    // MARK: - 5. M3a Iteration 2 Regression Tests

    func testOVPNGroupSwitchClearsPendingUploadCheckAndPartialUnpassedSkipsAutoConfirm() async throws {
        let rpcMethods = LockedArray<String>()
        let session = makeCustomVPNSession { request in
            let path = request.url?.path ?? ""
            if path == "/upload" {
                let resp = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
                return (resp, Data("{}".utf8))
            }

            let call = try M2MockURLProtocol.parseRPCCall(from: request)
            if call.topLevelMethod == "challenge" {
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["alg": 1, "salt": "12345678", "hash-method": "sha256", "nonce": "nonce123"])
            }
            if call.topLevelMethod == "login" {
                return try M2MockURLProtocol.jsonResult(id: call.id, result: ["sid": "sid-ovpn-regress"])
            }
            rpcMethods.append(call.routeKey)

            switch call.routeKey {
            case "ovpn-client.get_config_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"clients":[]}"#)
            case "ovpn-client.check_config":
                let groupID = (try? call.paramsJSONObject()["group_id"] as? Int) ?? 0
                if groupID == 20 {
                    // Partial upload failure without auth prompts: must NOT auto-confirm!
                    return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"passed":["good.ovpn"],"unpassed":["bad.ovpn"],"needinfo":[],"needauth":[],"rootcert":[],"conflict":false,"rootcert_status":0}"#)
                }
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"passed":["a.ovpn"],"unpassed":[],"needinfo":[],"needauth":["a.ovpn"],"rootcert":[],"conflict":false,"rootcert_status":0}"#)
            case "ovpn-client.confirm_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let client = RPCClient(session: session)
        let credentials = RouterCredentials(host: "192.168.8.1", useHTTPS: false, username: "root", password: "goodpassword")
        _ = try await client.login(credentials: credentials)

        let vm = VPNViewModel(rpcClient: client, toastManager: ToastManager())
        vm.selectedOVPNGroupID = 20

        // Partial upload failure (unpassed non-empty) must NOT auto-confirm
        let partialCheck = await vm.uploadOVPNConfigFile(filename: "bundle.zip", data: Data("zip".utf8), groupID: 20)
        XCTAssertEqual(partialCheck?.passed, ["good.ovpn"])
        XCTAssertEqual(partialCheck?.unpassed, ["bad.ovpn"])
        XCTAssertFalse(rpcMethods.items.contains("ovpn-client.confirm_config"))
        XCTAssertNotNil(vm.ovpnPendingUploadCheck)
        XCTAssertEqual(vm.ovpnPendingUploadGroupID, 20)

        // Switching to group 21 must clear ovpnPendingUploadCheck & ovpnPendingUploadGroupID
        await vm.loadOVPNConfigs(forGroupID: 21)
        XCTAssertEqual(vm.selectedOVPNGroupID, 21)
        XCTAssertNil(vm.ovpnPendingUploadCheck)
        XCTAssertNil(vm.ovpnPendingUploadGroupID)

        // Explicit OVPNAuthPromptMode differentiates pendingUpload vs editGroup
        let checkWithAuth = OVPNClientCheckConfigResponse(passed: ["a.ovpn"], needauth: ["a.ovpn"])
        let groupItem = OVPNClientGroupItem(groupID: 21, groupName: "Group21", authType: 1)
        let uploadMode = OVPNAuthPromptMode.pendingUpload(groupID: 20, groupName: "Group20", check: checkWithAuth)
        let editMode = OVPNAuthPromptMode.editGroup(groupItem)
        XCTAssertNotEqual(uploadMode, editMode)
        XCTAssertEqual(uploadMode.id, "pendingUpload-20")
        XCTAssertEqual(editMode.id, "editGroup-21")

        // Cancelling / clearing pending upload clears both fields
        _ = await vm.uploadOVPNConfigFile(filename: "a.ovpn", data: Data("client\n".utf8), groupID: 21)
        XCTAssertNotNil(vm.ovpnPendingUploadCheck)
        vm.clearPendingOVPNUpload()
        XCTAssertNil(vm.ovpnPendingUploadCheck)
        XCTAssertNil(vm.ovpnPendingUploadGroupID)
    }

    func testWGServerSetConfigExplicitlyEncodesEmptyAddressV6WhenCleared() async throws {
        let directParams = WGServerSetConfigParams(
            addressV4: "10.0.0.1/24",
            addressV6: "",
            port: 51820,
            privateKey: "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
            obfuscation: 0,
            amnezia: nil
        )
        let directData = try JSONEncoder().encode(directParams)
        let directObj = try XCTUnwrap(JSONSerialization.jsonObject(with: directData) as? [String: Any])
        XCTAssertEqual(directObj["address_v6"] as? String, "")

        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wg-server.set_config":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "wg-server.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"initialization":true,"address_v4":"10.0.0.1/24","address_v6":"","port":51820,"private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=","obfuscation":0,"local_access":false}"#)
            case "wg-server.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"server":{"status":0,"initialization":true,"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","log":""},"peers":[]}"#)
            case "wg-server.get_peer_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"peers":[]}"#)
            case "wg-server.get_setting":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mtu":0,"local_access":false,"masq":true,"client_to_client":false}"#)
            case "wg-server.get_route_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ipv4_route_rules":[],"ipv6_route_rules":[]}"#)
            case "network.get_available_address_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"domain":[],"pub_ip":[],"wan_ip":[]}"#)
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }

        let svm = VPNServerViewModel(rpcClient: client, toastManager: ToastManager())
        let saved = await svm.saveWGServerConfig(
            addressV4: "10.0.0.1/24",
            addressV6: "   ",
            port: 51820,
            privateKey: "AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=",
            obfuscationEnabled: false,
            amnezia: "",
            supportsObfuscation: false
        )
        XCTAssertTrue(saved)
        let setCall = try XCTUnwrap(recorder.calls(for: "wg-server.set_config").first)
        let setParams = try setCall.paramsJSONObject()
        XCTAssertTrue(setParams.keys.contains("address_v6"))
        XCTAssertEqual(setParams["address_v6"] as? String, "")
    }

    func testAmneziaSignatureValidationCaseInsensitiveINIAndNumericParsing() {
        // AmneziaWG I1..I5 CPS regex validation
        XCTAssertNil(VPNValidation.validateAmnezia("I1 = <b 0x1234abCD><r 16><t><rc 100><rd 1000>"))
        XCTAssertNil(VPNValidation.validateAmnezia("i2 = <r>"))
        XCTAssertNotNil(VPNValidation.validateAmnezia("I1 = "))
        XCTAssertNotNil(VPNValidation.validateAmnezia("I1 = garbage"))
        XCTAssertNotNil(VPNValidation.validateAmnezia("I1 = <r 0>"))
        XCTAssertNotNil(VPNValidation.validateAmnezia("I1 = <r 1001>"))

        // Case-insensitive AmneziaWG INI keys & inline '#' comment stripping
        let ini = """
        [Interface] # interface section
        Address = 10.7.0.2, fd00::2 # dual-stack
        ListenPort = 51821 # custom port
        PrivateKey = AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=
        MTU = 1380 # clamp mtu
        jc = 4 # junk count
        jmin = 40
        jmax = 70
        s1 = 10
        s2 = 20
        s3 = 30
        s4 = 5
        h1 = 100
        h2 = 200
        h3 = 300
        h4 = 400
        i1 = <b 0xdeadbeef> # signature
        i5 = <t>

        [Peer]
        PublicKey = BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB= # server key
        AllowedIPs = 0.0.0.0/0
        Endpoint = vpn.example.com:51820 # endpoint comment
        PersistentKeepalive = 25 # keepalive
        """
        let parsed = WireGuardConfigParser.parse(ini)
        XCTAssertEqual(parsed.addressV4, "10.7.0.2/32")
        XCTAssertEqual(parsed.addressV6, "fd00::2/128")
        XCTAssertEqual(parsed.listenPort, 51821)
        XCTAssertEqual(parsed.mtu, 1380)
        XCTAssertEqual(parsed.endPoint, "vpn.example.com:51820")
        XCTAssertEqual(parsed.persistentKeepalive, 25)
        XCTAssertTrue(parsed.amnezia.contains("Jc = 4"))
        XCTAssertTrue(parsed.amnezia.contains("Jmin = 40"))
        XCTAssertTrue(parsed.amnezia.contains("Jmax = 70"))
        XCTAssertTrue(parsed.amnezia.contains("S1 = 10"))
        XCTAssertTrue(parsed.amnezia.contains("S4 = 5"))
        XCTAssertTrue(parsed.amnezia.contains("H1 = 100"))
        XCTAssertTrue(parsed.amnezia.contains("H4 = 400"))
        XCTAssertTrue(parsed.amnezia.contains("I1 = <b 0xdeadbeef>"))
        XCTAssertTrue(parsed.amnezia.contains("I5 = <t>"))
        XCTAssertFalse(parsed.amnezia.contains("#"))
        XCTAssertNil(VPNValidation.validateAmnezia(parsed.amnezia))

        // Numeric field helpers reject non-numeric non-empty text instead of coercing to 0 / nil
        let emptyDefault = VPNValidation.parseIntField("   ", defaultValue: 0, fieldName: "MTU")
        XCTAssertEqual(emptyDefault.value, 0)
        XCTAssertNil(emptyDefault.error)

        let validDefault = VPNValidation.parseIntField(" 1420 ", defaultValue: 0, fieldName: "MTU")
        XCTAssertEqual(validDefault.value, 1420)
        XCTAssertNil(validDefault.error)

        let invalidDefault = VPNValidation.parseIntField("1420x", defaultValue: 0, fieldName: "MTU")
        XCTAssertNotNil(invalidDefault.error)

        let emptyOpt = VPNValidation.parseOptionalIntField("  ", fieldName: "ListenPort")
        XCTAssertNil(emptyOpt.value)
        XCTAssertNil(emptyOpt.error)

        let validOpt = VPNValidation.parseOptionalIntField("51820", fieldName: "ListenPort")
        XCTAssertEqual(validOpt.value, 51820)
        XCTAssertNil(validOpt.error)

        let invalidOpt = VPNValidation.parseOptionalIntField("abc", fieldName: "ListenPort")
        XCTAssertNil(invalidOpt.value)
        XCTAssertNotNil(invalidOpt.error)
    }

    // MARK: - 6. M3a Iteration 3 Regression Tests

    func testWGServerPeerRejectsInvalidPersistentKeepaliveWithZeroRPCCalls() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wg-server.add_peer":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"peer_id":7}"#)
            case "wg-server.generate_peer":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"address":"10.0.0.2/32","allowed_ips":"0.0.0.0/0","end_point":"1.2.3.4:51820","private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB="}"#)
            case "wg-server.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"initialization":true,"address_v4":"10.0.0.1/24","address_v6":"","port":51820,"private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=","obfuscation":0,"local_access":false}"#)
            case "wg-server.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"server":{"status":0,"initialization":true,"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","log":""},"peers":[],"conflict_list":[]}"#)
            case "wg-server.get_peer_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"peers":[]}"#)
            case "wg-server.get_setting":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mtu":0,"local_access":false,"masq":true,"client_to_client":false}"#)
            case "wg-server.get_route_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ipv4_route_rules":[],"ipv6_route_rules":[]}"#)
            case "network.get_available_address_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"domain":[],"pub_ip":[],"wan_ip":[]}"#)
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }
        recorder.reset()

        let toast = ToastManager()
        let svm = VPNServerViewModel(rpcClient: client, toastManager: toast)

        for invalidKeepalive in [-5, 0, 65536] {
            toast.dismiss()
            let savedAdd = await svm.addOrUpdateWGServerPeer(
                peerID: nil,
                name: "SrvPeerBadKA",
                allowedIPs: "",
                dns: "",
                presharedKeyEnable: false,
                presharedKey: "",
                persistentKeepalive: invalidKeepalive,
                mtu: nil
            )
            XCTAssertFalse(savedAdd, "Should reject persistentKeepalive=\(invalidKeepalive) on add")
            XCTAssertEqual(toast.currentToast?.style, .error)

            toast.dismiss()
            let savedEdit = await svm.addOrUpdateWGServerPeer(
                peerID: 1,
                name: "SrvPeerBadKA",
                currentName: "SrvPeerBadKA",
                allowedIPs: "",
                dns: "",
                presharedKeyEnable: false,
                presharedKey: "",
                persistentKeepalive: invalidKeepalive,
                mtu: nil
            )
            XCTAssertFalse(savedEdit, "Should reject persistentKeepalive=\(invalidKeepalive) on edit")
            XCTAssertEqual(toast.currentToast?.style, .error)
        }
        XCTAssertEqual(recorder.calls.count, 0)

        let validSaved = await svm.addOrUpdateWGServerPeer(
            peerID: nil,
            name: "SrvPeerGoodKA",
            allowedIPs: "",
            dns: "",
            presharedKeyEnable: false,
            presharedKey: "",
            persistentKeepalive: 25,
            mtu: nil
        )
        XCTAssertTrue(validSaved)
        let addCall = try XCTUnwrap(recorder.calls(for: "wg-server.add_peer").first)
        XCTAssertEqual(try addCall.paramsJSONObject()["persistent_keepalive"] as? Int, 25)
    }

    func testServerSaveRouteRejectsNegativeMetricAndInvalidMTUWithZeroRPCCalls() async throws {
        let recorder = M2RPCCallRecorder()
        let client = try await makeMockRPCClient(recorder: recorder) { call in
            switch call.routeKey {
            case "wg-server.add_route", "ovpn-server.add_route":
                return try M2MockURLProtocol.jsonResult(id: call.id, result: [:])
            case "wg-server.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"initialization":true,"address_v4":"10.0.0.1/24","address_v6":"","port":51820,"private_key":"AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=","public_key":"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB=","obfuscation":0,"local_access":false}"#)
            case "wg-server.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"server":{"status":0,"initialization":true,"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","log":""},"peers":[],"conflict_list":[]}"#)
            case "wg-server.get_peer_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"peers":[]}"#)
            case "wg-server.get_setting":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mtu":0,"local_access":false,"masq":true,"client_to_client":false}"#)
            case "wg-server.get_route_list", "ovpn-server.get_route_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"ipv4_route_rules":[],"ipv6_route_rules":[]}"#)
            case "ovpn-server.get_config":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"initialization":true,"mode":"tun","proto":"tcp","port":1194,"subnetv4":"10.8.0.0","mask":"255.255.255.0"}"#)
            case "ovpn-server.get_status":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"status":0,"initialization":true,"rx_bytes":0,"tx_bytes":0,"tunnel_ip":"","log":""}"#)
            case "ovpn-server.get_user_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"user_list":[]}"#)
            case "ovpn-server.get_setting":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"mtu":0,"local_access":false,"masq":true}"#)
            case "network.get_available_address_list":
                return M2MockURLProtocol.jsonResultString(id: call.id, rawJSON: #"{"domain":[],"pub_ip":[],"wan_ip":[]}"#)
            default:
                return try M2MockURLProtocol.rpcError(id: call.id, code: -32601, message: "Method not found")
            }
        }
        recorder.reset()

        let toast = ToastManager()
        let svm = VPNServerViewModel(rpcClient: client, toastManager: toast)

        let negMetric = VPNServerSaveRouteParams(
            ruleID: nil, dest: "192.168.50.0/24", gateway: "", metric: -1, mtu: 0, scope: "global", routeFlag: 4
        )
        let wgNegMetricOK = await svm.saveWGServerRoute(negMetric)
        XCTAssertFalse(wgNegMetricOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        let ovpnNegMetricOK = await svm.saveOVPNServerRoute(negMetric)
        XCTAssertFalse(ovpnNegMetricOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let lowMTU = VPNServerSaveRouteParams(
            ruleID: nil, dest: "192.168.50.0/24", gateway: "", metric: 0, mtu: 67, scope: "global", routeFlag: 4
        )
        toast.dismiss()
        let wgLowMTUOK = await svm.saveWGServerRoute(lowMTU)
        XCTAssertFalse(wgLowMTUOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        toast.dismiss()
        let ovpnLowMTUOK = await svm.saveOVPNServerRoute(lowMTU)
        XCTAssertFalse(ovpnLowMTUOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        let highMTU = VPNServerSaveRouteParams(
            ruleID: nil, dest: "192.168.50.0/24", gateway: "", metric: 0, mtu: 65536, scope: "global", routeFlag: 4
        )
        toast.dismiss()
        let wgHighMTUOK = await svm.saveWGServerRoute(highMTU)
        XCTAssertFalse(wgHighMTUOK)
        XCTAssertEqual(toast.currentToast?.style, .error)

        XCTAssertEqual(recorder.calls.count, 0)

        let validRoute = VPNServerSaveRouteParams(
            ruleID: nil, dest: "192.168.50.0/24", gateway: "", metric: 10, mtu: 1420, scope: "global", routeFlag: 4
        )
        let wgValidOK = await svm.saveWGServerRoute(validRoute)
        XCTAssertTrue(wgValidOK)
        XCTAssertEqual(recorder.calls(for: "wg-server.add_route").count, 1)

        let ovpnValidOK = await svm.saveOVPNServerRoute(validRoute)
        XCTAssertTrue(ovpnValidOK)
        XCTAssertEqual(recorder.calls(for: "ovpn-server.add_route").count, 1)
    }

    // MARK: - Local Custom URLProtocol Session Helper

    private func makeCustomVPNSession(
        handler: @escaping @Sendable (URLRequest) throws -> (HTTPURLResponse, Data)
    ) -> URLSession {
        VPNMockProtocol.setHandler(handler)
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [VPNMockProtocol.self]
        config.httpShouldSetCookies = false
        config.httpCookieAcceptPolicy = .never
        return URLSession(configuration: config)
    }
}

private final class LockedArray<T: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [T] = []
    func append(_ value: T) {
        lock.lock()
        storage.append(value)
        lock.unlock()
    }
    var items: [T] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }
}

private final class VPNMockProtocol: URLProtocol, @unchecked Sendable {
    private static let lock = NSLock()
    private nonisolated(unsafe) static var handler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?

    static func setHandler(_ newHandler: (@Sendable (URLRequest) throws -> (HTTPURLResponse, Data))?) {
        lock.lock()
        handler = newHandler
        lock.unlock()
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lock.lock()
        let current = Self.handler
        Self.lock.unlock()

        guard let current else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        do {
            let (response, data) = try current(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
