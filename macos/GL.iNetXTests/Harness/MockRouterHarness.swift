import Foundation
@testable import GL_iNetX

/// Stateful, thread-safe (`NSLock`-guarded, `@unchecked Sendable`) GL-MT3600BE simulator
/// wired to `MockURLProtocol` via session-scoped `X-Mock-Session-ID` routing.
final class MockRouterHarness: @unchecked Sendable {
    struct RecordedRPCCall: Sendable, Equatable {
        let id: Int
        let topLevelMethod: String
        let sid: String?
        let module: String
        let method: String
        let paramsJSON: String
        let timeoutInterval: TimeInterval

        var routeKey: String {
            module.isEmpty ? method : "\(module).\(method)"
        }

        func paramsDictionary() -> [String: Any] {
            guard let data = paramsJSON.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
            else {
                return [:]
            }
            return obj
        }
    }

    struct RecordedHTTPRequest: Sendable, Equatable {
        let method: String
        let urlString: String
        let scheme: String
        let host: String
        let port: Int?
        let path: String
        let query: String?
        let timeoutInterval: TimeInterval
    }

    private struct InjectedRPCError {
        let code: Int
        let message: String
        let wait: Int?
    }

    private struct InjectedAPIError {
        let errCode: Int
        let errMsg: String
    }

    // MARK: - Identity & Locking

    let sessionID: String
    private let lock = NSLock()

    // MARK: - Auth & Transport Configuration

    private var _validUsername: String = "root"
    private var _validPassword: String = "goodpassword"
    private var _challengeAlg: Int = 5
    private var _challengeSalt: String = "D5KGCQ3G3WYN.knW"
    private var _challengeNonce: String = "8ogjdewp2DUnixpw24UR8pRvBfF11Ahr"
    private var _challengeHashMethod: String? = "sha256"
    private var _simulateHTTPToHTTPSRedirect: Bool = false
    private var _simulateUploadRedirect: (statusCode: Int, location: String?)?
    private var _omitLoginSIDUseCookie: Bool = false
    private var _expireNextCall: Bool = false
    private var _invalidateCurrentSID: Bool = false
    private var _rateLimitWaitSeconds: Int?
    private var _preAuthAllowedMethods: Set<String> = [
        "ui.check_initialized",
        "ui.get_lang",
        "system.get_timezone_list",
        "ui.get_wifi_config_init"
    ]
    private var _injectedUploadHTTPStatus: Int?
    private var _pingFailureCount: Int = 0
    private var _luciStatus: Int = 0
    private var _luciAuthShouldFail: Bool = false
    private var _luciShouldReturnHTTP500: Bool = false
    private var _suppressAdGuardErrCode1: Bool = false
    private var _forceAdGuardStats502: Bool = false

    var validUsername: String {
        get { withLock { _validUsername } }
        set { withLock { _validUsername = newValue } }
    }

    var validPassword: String {
        get { withLock { _validPassword } }
        set { withLock { _validPassword = newValue } }
    }

    var challengeAlg: Int {
        get { withLock { _challengeAlg } }
        set { withLock { _challengeAlg = newValue } }
    }

    var challengeSalt: String {
        get { withLock { _challengeSalt } }
        set { withLock { _challengeSalt = newValue } }
    }

    var challengeNonce: String {
        get { withLock { _challengeNonce } }
        set { withLock { _challengeNonce = newValue } }
    }

    var challengeHashMethod: String? {
        get { withLock { _challengeHashMethod } }
        set { withLock { _challengeHashMethod = newValue } }
    }

    var simulateHTTPToHTTPSRedirect: Bool {
        get { withLock { _simulateHTTPToHTTPSRedirect } }
        set { withLock { _simulateHTTPToHTTPSRedirect = newValue } }
    }

    var simulateUploadRedirect: (statusCode: Int, location: String?)? {
        get { withLock { _simulateUploadRedirect } }
        set { withLock { _simulateUploadRedirect = newValue } }
    }

    var omitLoginSIDUseCookie: Bool {
        get { withLock { _omitLoginSIDUseCookie } }
        set { withLock { _omitLoginSIDUseCookie = newValue } }
    }

    var expireNextCall: Bool {
        get { withLock { _expireNextCall } }
        set { withLock { _expireNextCall = newValue } }
    }

    var invalidateCurrentSID: Bool {
        get { withLock { _invalidateCurrentSID } }
        set { withLock { _invalidateCurrentSID = newValue } }
    }

    var rateLimitWaitSeconds: Int? {
        get { withLock { _rateLimitWaitSeconds } }
        set { withLock { _rateLimitWaitSeconds = newValue } }
    }

    var preAuthAllowedMethods: Set<String> {
        get { withLock { _preAuthAllowedMethods } }
        set { withLock { _preAuthAllowedMethods = newValue } }
    }

    var injectedUploadHTTPStatus: Int? {
        get { withLock { _injectedUploadHTTPStatus } }
        set { withLock { _injectedUploadHTTPStatus = newValue } }
    }

    var pingFailureCount: Int {
        get { withLock { _pingFailureCount } }
        set { withLock { _pingFailureCount = newValue } }
    }

    var luciStatus: Int {
        get { withLock { _luciStatus } }
        set { withLock { _luciStatus = newValue } }
    }

    var luciAuthShouldFail: Bool {
        get { withLock { _luciAuthShouldFail } }
        set { withLock { _luciAuthShouldFail = newValue } }
    }

    var luciShouldReturnHTTP500: Bool {
        get { withLock { _luciShouldReturnHTTP500 } }
        set { withLock { _luciShouldReturnHTTP500 = newValue } }
    }

    var suppressAdGuardErrCode1: Bool {
        get { withLock { _suppressAdGuardErrCode1 } }
        set { withLock { _suppressAdGuardErrCode1 = newValue } }
    }

    var forceAdGuardStats502: Bool {
        get { withLock { _forceAdGuardStats502 } }
        set { withLock { _forceAdGuardStats502 = newValue } }
    }

    var usbWANUnsupported: Bool {
        get { withLock { _usbWANUnsupported } }
        set { withLock { _usbWANUnsupported = newValue } }
    }

    // MARK: - Telemetry & In-Memory Storage

    private var _loginCount: Int = 0
    private var _activeSIDs: Set<String> = []
    private var _lastIssuedSID: String?
    private var _recordedRPCCalls: [RecordedRPCCall] = []
    private var _recordedHTTPRequests: [RecordedHTTPRequest] = []
    private var _uploadedFiles: [String: Data] = [:]
    private var _downloadFiles: [String: Data] = [
        "/tmp/logread.tar": MT3600BEFixtures.logreadExportTarBytes
    ]

    var loginCount: Int { withLock { _loginCount } }
    var activeSIDs: Set<String> { withLock { _activeSIDs } }
    var lastIssuedSID: String? { withLock { _lastIssuedSID } }
    var recordedRPCCalls: [RecordedRPCCall] { withLock { _recordedRPCCalls } }
    var recordedHTTPRequests: [RecordedHTTPRequest] { withLock { _recordedHTTPRequests } }

    var uploadedFiles: [String: Data] {
        get { withLock { _uploadedFiles } }
        set { withLock { _uploadedFiles = newValue } }
    }

    var downloadFiles: [String: Data] {
        get { withLock { _downloadFiles } }
        set { withLock { _downloadFiles = newValue } }
    }

    // MARK: - Fault Injection Registries

    private var rpcErrors: [String: InjectedRPCError] = [:]
    private var apiErrors: [String: InjectedAPIError] = [:]
    private var rawJSONOverrides: [String: Data] = [:]
    private var transportErrors: [String: any Error] = [:]

    // MARK: - Stateful Router Domain State (All 39 Features)

    // Auth & System Core
    private var uiCheckInitializedState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.uiCheckInitialized)
    private var systemInfoState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.systemGetInfo)
    private var systemStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.systemGetStatus)
    private var systemLoadState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.systemGetLoad)
    private var uiMenuListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.uiGetMenuList)

    // Internet (#5-#10)
    private var cableConfigs: [String: [String: Any]] = [
        "wan": MT3600BEFixtures.jsonObject(MT3600BEFixtures.cableConfigDHCP),
        "secondwan": MT3600BEFixtures.jsonObject(MT3600BEFixtures.cableConfigDHCP),
        "usbwan": MT3600BEFixtures.jsonObject(MT3600BEFixtures.cableConfigDHCP)
    ]
    private var cableStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.cableStatus)
    private var cableInitStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.cableInitStatus)
    private var cableProtoDetectState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.cableProtoDetect)
    private var checkWANCableState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.checkWANCable)
    private var _usbWANUnsupported: Bool = true

    private var repeaterConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.repeaterConfig)
    private var repeaterStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.repeaterStatusDisconnected)
    private var repeaterScanState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.repeaterScan)
    private var repeaterSavedAPs: [[String: Any]] = []
    private var repeaterChannelPromptState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.repeaterChannelPrompt)

    private var tetheringUnconfigured: Bool = true
    private var tetheringConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.tetheringConfigPopulated)
    private var tetheringStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.tetheringStatusDisconnected)

    private var modemModems: [[String: Any]] = []
    private var modemProfileListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemProfileListEmpty)
    private var modemSimConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemSimConfig)
    private var modemTrafficConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemTrafficConfig)
    private var modemSlotFailoverState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemSlotFailoverConfig)
    private var modemConnected: Bool = false

    private var kmwanConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.kmwanConfig)
    private var kmwanStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.kmwanStatus)
    private var kmwanSensitivityState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.kmwanSensitivity)
    private var netmodeState: String = "router"

    // Wireless (#11-#13)
    private var wifiConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wifiConfigBandmodeEmpty)
    private var wifiStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wifiStatusWithHalowS1G)
    private var wifiMLOConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wifiMLOConfig)
    private var wifiEnvironmentState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wifiEnvironmentConfig)
    private var lpmStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.lpmStatus)

    private var meshConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshConfigDisabled)
    private var meshTopologyState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshTopologyEnabled)
    private var meshConnectionStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshConnectionStatusEnabled)
    private var meshLANStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshLANStatus)
    private var meshOnboardScanState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshOnboardScanSuccess)
    private var meshFirmwareVersionsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshFirmwareVersions)

    // Clients (#14-#16)
    private var clientsListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.clientsListMLOStringTraffic)
    private var clientsStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.clientsStatus)
    private var blackWhiteListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.blackWhiteListOmittedArrays)
    private var vpnUsingStatusState: [[String: Any]] = MT3600BEFixtures.jsonArray(MT3600BEFixtures.vpnUsingStatusDirectArray) as? [[String: Any]] ?? []
    private var flowStatsRuleState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.flowStatsRuleDisabled)
    private var flowStatsEnabled: Bool = false
    private var flowStatsTopAppsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.flowStatsTopAppsPopulated)
    private var flowStatsListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.flowStatsListPopulated)
    private var flowStatsAppDetailState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.flowStatsAppDetail)
    private var dpiStatsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dpiStats)
    private var dpiAppsState: [Any] = MT3600BEFixtures.jsonArray(MT3600BEFixtures.dpiAppsDirectArray)
    private var dpiContentProtectionState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dpiContentProtection)
    private var parentalControlState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.parentalControlConfigEmpty)
    private var nextParentalGroupID: Int = 1

    // VPN (#17-#21)
    private var vpnTunnelsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.vpnDashboardTunnels)
    private var vpnNextTunnelID: Int = 1
    private var vpnConnectionMethodsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.vpnDashboardConnectionMethods)
    private var vpnDomainCheckState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.vpnDashboardCheckDomain)

    private var wgClientGroups: [[String: Any]] = (MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgClientGroups)["groups"] as? [[String: Any]]) ?? []
    private var wgClientPeersByGroup: [Int: [[String: Any]]] = [10009: []]
    private var wgClientMaxClientCount: Int = 10
    private var wgNextGroupID: Int = 10010
    private var wgNextPeerID: Int = 1
    private var wgPendingUploadGroupID: Int?
    private var wgPendingUploadPeerName: String = "wg0"

    private var ovpnClientGroups: [[String: Any]] = (MT3600BEFixtures.jsonObject(MT3600BEFixtures.ovpnClientGroups)["groups"] as? [[String: Any]]) ?? []
    private var ovpnClientConfigsByGroup: [Int: [[String: Any]]] = [42443: []]
    private var ovpnNextGroupID: Int = 42444
    private var ovpnNextClientID: Int = 1
    private var ovpnPendingUploadGroupID: Int?
    private var ovpnPendingUploadName: String = "client.ovpn"
    private var ovpnClientCheckState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ovpnClientCheckConfigPassed)

    private var wgServerConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgServerConfig)
    private var wgServerStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgServerStatusStopped)
    private var wgServerPeers: [[String: Any]] = []
    private var wgServerNextPeerID: Int = 1
    private var wgServerSettingState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgServerSetting)
    private var wgServerRoutesState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgServerRouteListEmpty)

    private var ovpnServerConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ovpnServerConfig)
    private var ovpnServerStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ovpnServerStatusStopped)
    private var ovpnServerUsers: [[String: Any]] = []
    private var ovpnServerSettingState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ovpnServerSetting)
    private var ovpnServerRoutesState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgServerRouteListEmpty)

    private var vpnAvailableAddressState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.vpnAvailableAddressList)
    private var srvConnCheckState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.srvConnCheckReachable)

    private var torConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.torConfig)
    private var torStatusCode: Int? // nil -> returns [] when stopped

    // Applications (#22-#27)
    private var adguardConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.adguardConfigDisabled)
    private var adguardStatsInfoState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.adguardStatsInfo)
    private var adguardStatsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.adguardStats)

    private var tailscaleConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.tailscaleConfigDisabled)
    private var tailscaleStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.tailscaleStatusDisabled)
    private var tailscaleAuthURLState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.tailscaleAuthURL)
    private var tailscaleExitNodesState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.tailscaleExitNodes)

    private var zerotierConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.zerotierConfigDisabled)
    private var zerotierStatusState: [String: Any]? // nil -> returns [] when stopped

    private var nasRunning: Bool = false
    private var nasDiskListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.nasWebDiskListMounted)
    private var nasProtosState: [[String: Any]] = (MT3600BEFixtures.jsonObject(MT3600BEFixtures.nasWebProtoConfig)["res"] as? [[String: Any]]) ?? []
    private var nasUsersState: [[String: Any]] = []
    private var nasSharesState: [[String: Any]] = []
    private var nasNextShareID: Int = 1

    private var ddnsConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ddnsConfig)
    private var ddnsStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ddnsStatusDisabled)

    private var cloudConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.cloudConfig)
    private var cloudBindURLState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.cloudBindURL)

    private var pluginsRepoStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.pluginsRepoStatus)
    private var pluginsConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.pluginsConfig)
    private var pluginsPackages: [[String: Any]] = (MT3600BEFixtures.jsonObject(MT3600BEFixtures.pluginsListStatus4)["packages"] as? [[String: Any]]) ?? []

    private var momoStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoStatus)
    private var momoConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoConfig)
    private var avahiStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.avahiStatus)
    private var avahiConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.avahiConfig)
    private var udpRelayStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.udpRelayStatus)
    private var udpRelayConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.udpRelayConfig)

    // Network (#28-#34)
    private var vlanSubnetsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.vlanSubnets)
    private var recommendedIPState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.recommendedIP)
    private var vlanWANInfoState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.vlanWANInfo)
    private var staticBinds: [[String: Any]] = []

    private var dnsInfoState: [Any] = MT3600BEFixtures.jsonArray(MT3600BEFixtures.dnsInfoDirectArray)
    private var dnsConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dnsConfigAuto)
    private var dnsWANConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dnsWANConfig)
    private var dnsVPNDNSState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dnsVPNDNS)
    private var dnsHostsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dnsHosts)

    private var portsConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.portsConfig)
    private var portsStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.portsStatus)

    private var firewallDMZState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.firewallDMZDisabled)
    private var firewallPortForwards: [[String: Any]] = []
    private var firewallNextPFID: Int = 1
    private var firewallZoneListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.firewallZoneList)
    private var firewallACLZoneListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.firewallACLZoneList)
    private var firewallACLRules: [[String: Any]] = MT3600BEFixtures.jsonArray(MT3600BEFixtures.firewallACLRuleListDirectArray) as? [[String: Any]] ?? []
    private var firewallNextACLID: Int = 1
    private var firewallOpenPortRules: [[String: Any]] = (MT3600BEFixtures.jsonObject(MT3600BEFixtures.firewallRuleList)["res"] as? [[String: Any]]) ?? []
    private var firewallNextOpenPortID: Int = 1
    private var firewallWANAccessState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.firewallWANAccess)
    private var localAccessState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.localAccessConfig)
    private var arpListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.arpList)
    private var ipv6NeighListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ipv6NeighList)

    private var upnpConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.upnpConfig)
    private var upnpMappingsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.upnpMappingList)
    private var ipv6ConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ipv6Config)
    private var igmpConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.igmpConfig)
    private var edgeRouterConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.edgeRouterConfig)
    private var edgeRouterStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.edgeRouterStatus)
    private var netnatConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.netnatConfig)
    private var advanceConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.advanceConfig)
    private var qosConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.qosConfig)
    private var speedtestStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.speedtestStatusFinished)
    private var sqmConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.sqmConfig)
    private var networkQualityConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.networkQualityConfig)

    // System (#35-#39)
    private var fanStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.fanStatus)
    private var fanConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.fanConfig)
    private var ledConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.ledConfig)
    private var usbInfoState: [Any] = MT3600BEFixtures.jsonArray(MT3600BEFixtures.usbInfoDirectArray)
    private var usbConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.usbConfig)

    private var upgradeConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.upgradeConfig)
    private var upgradeOnlineCheckState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.upgradeOnlineAvailable)
    private var upgradeOnlineStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.upgradeOnlineStatusReady)
    private var upgradeLocalCheckState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.upgradeLocalPass)
    private var dpiConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dpiConfig)
    private var dpiLibCheckState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dpiLibCheckAvailable)
    private var dpiLibUpgradeState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.dpiLibUpgradeSuccess)

    private var timezoneConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.timezoneConfig)
    private var timezoneListState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.timezoneList)

    private var timerLEDState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.timerLED)
    private var timerRebootState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.timerReboot)
    private var timerWiFiState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.timerWiFiWithMLD)

    private var switchButtonFuncsState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.switchButtonFuncs)
    private var switchButtonConfigState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.switchButtonConfigNone)
    private var switchButtonSyncStatusState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.switchButtonSyncNeeded)

    private var logModulesState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.logreadModuleList)
    private var systemLogState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.logreadSystemLog)
    private var kernelLogState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.logreadKernelLog)
    private var crashLogState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.logreadCrashLogEmpty)
    private var nginxLogState: [String: Any] = MT3600BEFixtures.jsonObject(MT3600BEFixtures.logreadNginxLog)

    // MARK: - Init & Registration

    init(sessionID: String = UUID().uuidString) {
        self.sessionID = sessionID
        registerHandler()
    }

    deinit {
        HarnessMockURLProtocol.removeHandler(forSessionID: sessionID)
    }

    func registerHandler() {
        HarnessMockURLProtocol.setHandler({ [weak self] request in
            guard let self else {
                return .failure(URLError(.cancelled))
            }
            return try self.handle(request)
        }, forSessionID: sessionID)
    }

    func cleanup() {
        HarnessMockURLProtocol.removeHandler(forSessionID: sessionID)
    }

    func makeSession(useLANTrustDelegate: Bool = true) -> URLSession {
        registerHandler()
        return HarnessMockURLProtocol.makeSession(
            sessionID: sessionID,
            delegate: useLANTrustDelegate ? LANTrustDelegate() : nil
        )
    }

    func makeClient(useLANTrustDelegate: Bool = true) -> (client: RPCClient, sessionID: String) {
        let session = makeSession(useLANTrustDelegate: useLANTrustDelegate)
        let client = RPCClient(session: session)
        return (client, sessionID)
    }

    func makeAuthenticatedClient(
        host: String = "192.168.8.1",
        useHTTPS: Bool = false,
        useLANTrustDelegate: Bool = true
    ) async throws -> RPCClient {
        let (client, _) = makeClient(useLANTrustDelegate: useLANTrustDelegate)
        let creds = RouterCredentials(
            host: host,
            useHTTPS: useHTTPS,
            username: validUsername,
            password: validPassword
        )
        _ = try await client.login(credentials: creds)
        return client
    }

    // MARK: - Fault Injection & Telemetry Helpers

    func injectRPCError(for key: String, code: Int, message: String, wait: Int? = nil) {
        withLock {
            rpcErrors[key] = InjectedRPCError(code: code, message: message, wait: wait)
        }
    }

    func injectAPIError(for key: String, errCode: Int, errMsg: String) {
        withLock {
            apiErrors[key] = InjectedAPIError(errCode: errCode, errMsg: errMsg)
        }
    }

    func injectRawJSON(for key: String, data: Data) {
        withLock {
            rawJSONOverrides[key] = data
        }
    }

    func injectTransportError(for pathOrMethod: String, error: any Error) {
        withLock {
            transportErrors[pathOrMethod] = error
        }
    }

    func clearInjections() {
        withLock {
            rpcErrors.removeAll()
            apiErrors.removeAll()
            rawJSONOverrides.removeAll()
            transportErrors.removeAll()
            _expireNextCall = false
            _invalidateCurrentSID = false
            _rateLimitWaitSeconds = nil
            _injectedUploadHTTPStatus = nil
            _pingFailureCount = 0
            _luciAuthShouldFail = false
            _luciShouldReturnHTTP500 = false
            _suppressAdGuardErrCode1 = false
            _forceAdGuardStats502 = false
        }
    }

    func clearRecordedCalls() {
        withLock {
            _recordedRPCCalls.removeAll()
            _recordedHTTPRequests.removeAll()
        }
    }

    func rpcCalls(for routeKey: String) -> [RecordedRPCCall] {
        withLock {
            _recordedRPCCalls.filter { $0.routeKey == routeKey }
        }
    }

    func hasRPCCall(module: String, method: String? = nil) -> Bool {
        withLock {
            _recordedRPCCalls.contains { call in
                if let method {
                    return call.module == module && call.method == method
                }
                return call.module == module
            }
        }
    }

    // MARK: - Domain State Mutators for Tests

    func setSystemInfoJSON(_ json: String) {
        withLock {
            systemInfoState = MT3600BEFixtures.jsonObject(json)
        }
    }

    func setSystemMode(_ mode: Int) {
        withLock {
            var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
            sys["mode"] = mode
            systemStatusState["system"] = sys
        }
    }

    func setDPIActivated(_ activated: Bool) {
        withLock {
            var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
            var dpi = (sys["dpi_info"] as? [String: Any]) ?? ["lib_version": "20260226_01"]
            dpi["status"] = activated ? 1 : 0
            sys["dpi_info"] = dpi
            sys["flow_statistics_enabled"] = activated
            systemStatusState["system"] = sys
            flowStatsEnabled = activated
        }
    }

    func setUSBModemAttached(_ attached: Bool) {
        withLock {
            if attached {
                modemModems = (MT3600BEFixtures.jsonArray(MT3600BEFixtures.modemModemsInfoAttached) as? [[String: Any]]) ?? []
                modemProfileListState = MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemProfileListActive)
            } else {
                modemModems = []
                modemProfileListState = MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemProfileListEmpty)
            }
        }
    }

    func setNASDisksMounted(_ mounted: Bool) {
        withLock {
            nasDiskListState = MT3600BEFixtures.jsonObject(
                mounted ? MT3600BEFixtures.nasWebDiskListMounted : MT3600BEFixtures.nasWebDiskListEmpty
            )
        }
    }

    func setNASRunning(_ running: Bool) {
        withLock {
            nasRunning = running
        }
    }

    func setSystemLoad(_ loadAverage: [Double], memoryFree: Int64? = nil) {
        withLock {
            systemLoadState["load_average"] = loadAverage
            if let memoryFree {
                systemLoadState["memory_free"] = memoryFree
            }
        }
    }

    func setTorStatusCode(_ code: Int?) {
        withLock {
            torStatusCode = code
        }
    }

    func seedDownloadFile(path: String, data: Data) {
        withLock {
            _downloadFiles[path] = data
        }
    }

    func addIssuedSIDForTest(_ sid: String) {
        withLock {
            _activeSIDs.insert(sid)
            _lastIssuedSID = sid
        }
    }

    func setLocalFirmwareCheckStatus(_ status: Int) {
        withLock {
            upgradeLocalCheckState["status"] = status
        }
    }

    func setSwitchButtonSyncStatus(_ syncStatus: Int) {
        withLock {
            switchButtonSyncStatusState = ["sync_status": syncStatus]
        }
    }

    func setOVPNClientCheckNeedAuth(_ needAuth: Bool) {
        withLock {
            ovpnClientCheckState = MT3600BEFixtures.jsonObject(
                needAuth ? MT3600BEFixtures.ovpnClientCheckConfigNeedAuth : MT3600BEFixtures.ovpnClientCheckConfigPassed
            )
        }
    }

    func setTetheringUnconfigured(_ unconfigured: Bool) {
        withLock {
            tetheringUnconfigured = unconfigured
        }
    }

    func setNetNATEnabled(_ enabled: Bool) {
        withLock {
            netnatConfigState["enable"] = enabled
            var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
            sys["netnat_enabled"] = enabled
            systemStatusState["system"] = sys
        }
    }

    // MARK: - HTTP Request Dispatcher

    private func handle(_ request: URLRequest) throws -> MockHTTPOutcome {
        guard let url = request.url else {
            return .failure(URLError(.badURL))
        }

        let path = url.path
        let scheme = url.scheme?.lowercased() ?? "http"
        let host = url.host ?? "192.168.8.1"
        let port = url.port

        return try withLock {
            _recordedHTTPRequests.append(
                RecordedHTTPRequest(
                    method: request.httpMethod ?? "GET",
                    urlString: url.absoluteString,
                    scheme: scheme,
                    host: host,
                    port: port,
                    path: path,
                    query: url.query,
                    timeoutInterval: request.timeoutInterval
                )
            )

            if let err = transportErrors[path] {
                throw err
            }

            if _simulateHTTPToHTTPSRedirect, scheme == "http", path == "/rpc" {
                let portSuffix = port.map { ":\($0)" } ?? ""
                return .redirect(
                    statusCode: 302,
                    location: "https://\(host)\(portSuffix)\(path)",
                    headers: [:],
                    downgradedMethod: "GET"
                )
            }

            if let uploadRedirect = _simulateUploadRedirect, path == "/upload" {
                let portSuffix = port.map { ":\($0)" } ?? ""
                let targetLocation = uploadRedirect.location ?? "https://\(host)\(portSuffix)\(path)"
                if scheme == "http" || uploadRedirect.location != nil {
                    return .redirect(
                        statusCode: uploadRedirect.statusCode,
                        location: targetLocation,
                        headers: [:],
                        downgradedMethod: "GET"
                    )
                }
            }

            switch path {
            case "/rpc":
                return try handleRPCRequest(request, url: url)
            case "/upload":
                return handleUploadRequest(request)
            case "/download":
                return handleDownloadRequest(request)
            case "/control/stats_info":
                return handleAdGuardStatsRequest(url: url, isInfo: true)
            case "/control/stats":
                return handleAdGuardStatsRequest(url: url, isInfo: false)
            case "/cgi-bin/luci", "/cgi-bin/luci/":
                return handleLuCILoginRequest(request, url: url)
            case "/ping.svg":
                if _pingFailureCount > 0 {
                    _pingFailureCount -= 1
                    throw URLError(.cannotConnectToHost)
                }
                return .response(
                    statusCode: 200,
                    headers: ["Content-Type": "image/svg+xml"],
                    body: Data(MT3600BEFixtures.pingSVG.utf8)
                )
            default:
                return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data("Not Found".utf8))
            }
        }
    }

    // MARK: - /rpc Handler

    private func handleRPCRequest(_ request: URLRequest, url: URL) throws -> MockHTTPOutcome {
        let bodyData = HarnessMockURLProtocol.readBody(from: request)
        guard let json = try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any],
              let id = json["id"] as? Int,
              let topMethod = json["method"] as? String
        else {
            return .response(
                statusCode: 200,
                headers: ["Content-Type": "application/json"],
                body: MT3600BEFixtures.rpcErrorEnvelope(id: 0, code: -32700, message: "Parse error")
            )
        }

        switch topMethod {
        case "challenge":
            let paramsObj = (json["params"] as? [String: Any]) ?? [:]
            recordCall(id: id, topLevelMethod: "challenge", sid: nil, module: "", method: "challenge", paramsObj: paramsObj, timeout: request.timeoutInterval)

            if let err = transportErrors["challenge"] {
                throw err
            }
            if let rpcErr = rpcErrors["challenge"] {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: rpcErr.code, message: rpcErr.message, wait: rpcErr.wait))
            }
            if let wait = _rateLimitWaitSeconds {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Login fail number over limit", wait: wait))
            }
            if let raw = rawJSONOverrides["challenge"] {
                return jsonResponse(wrapRawOverride(raw, id: id))
            }

            var result: [String: Any] = [
                "alg": _challengeAlg,
                "salt": _challengeSalt,
                "nonce": _challengeNonce
            ]
            if let hashMethod = _challengeHashMethod {
                result["hash-method"] = hashMethod
            }
            return jsonResponse(rpcResultData(id: id, result: result))

        case "login":
            let paramsObj = (json["params"] as? [String: Any]) ?? [:]
            recordCall(id: id, topLevelMethod: "login", sid: nil, module: "", method: "login", paramsObj: paramsObj, timeout: request.timeoutInterval)

            if let err = transportErrors["login"] {
                throw err
            }
            if let rpcErr = rpcErrors["login"] {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: rpcErr.code, message: rpcErr.message, wait: rpcErr.wait))
            }
            if let wait = _rateLimitWaitSeconds {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Login fail number over limit", wait: wait))
            }
            if let raw = rawJSONOverrides["login"] {
                return jsonResponse(wrapRawOverride(raw, id: id))
            }

            let user = paramsObj["username"] as? String ?? ""
            let providedHash = paramsObj["hash"] as? String ?? ""
            let expectedHash = try? UnixCrypt.loginHash(
                username: _validUsername,
                password: _validPassword,
                alg: _challengeAlg,
                salt: _challengeSalt,
                nonce: _challengeNonce,
                hashMethod: _challengeHashMethod
            )
            guard user == _validUsername, let expectedHash, providedHash == expectedHash else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Access denied"))
            }

            _loginCount += 1
            let newSID = String(format: "%024x%08x", _loginCount, Int.random(in: 1...Int.max))
            _activeSIDs.insert(newSID)
            _lastIssuedSID = newSID

            let headers: [String: String] = [
                "Content-Type": "application/json",
                "Set-Cookie": "Admin-Token=\(newSID); path=/; HttpOnly"
            ]
            let result: [String: Any] = _omitLoginSIDUseCookie
                ? [:]
                : ["username": user, "sid": newSID]
            return .response(statusCode: 200, headers: headers, body: rpcResultData(id: id, result: result))

        case "alive":
            let paramsObj = (json["params"] as? [String: Any]) ?? [:]
            let sid = paramsObj["sid"] as? String ?? ""
            recordCall(id: id, topLevelMethod: "alive", sid: sid, module: "", method: "alive", paramsObj: paramsObj, timeout: request.timeoutInterval)

            if let rpcErr = rpcErrors["alive"] {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: rpcErr.code, message: rpcErr.message, wait: rpcErr.wait))
            }
            if _invalidateCurrentSID {
                _invalidateCurrentSID = false
                _activeSIDs.remove(sid)
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Access denied"))
            }
            guard !sid.isEmpty, _activeSIDs.contains(sid) else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Access denied"))
            }
            return jsonResponse(rpcNullData(id: id))

        case "logout":
            let paramsObj = (json["params"] as? [String: Any]) ?? [:]
            let sid = paramsObj["sid"] as? String ?? ""
            recordCall(id: id, topLevelMethod: "logout", sid: sid, module: "", method: "logout", paramsObj: paramsObj, timeout: request.timeoutInterval)
            _activeSIDs.remove(sid)
            return jsonResponse(rpcNullData(id: id))

        case "call":
            guard let paramsArray = json["params"] as? [Any], paramsArray.count >= 3 else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32602, message: "Invalid params"))
            }
            let sid = paramsArray[0] as? String ?? ""
            let module = paramsArray[1] as? String ?? ""
            let rpcMethod = paramsArray[2] as? String ?? ""
            let paramsObj: Any = paramsArray.count > 3 ? paramsArray[3] : [String: Any]()
            let routeKey = "\(module).\(rpcMethod)"

            recordCall(id: id, topLevelMethod: "call", sid: sid, module: module, method: rpcMethod, paramsObj: paramsObj, timeout: request.timeoutInterval)

            if let err = transportErrors[routeKey] {
                throw err
            }

            if _expireNextCall {
                _expireNextCall = false
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Access denied"))
            }
            if _invalidateCurrentSID {
                _invalidateCurrentSID = false
                _activeSIDs.remove(sid)
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Access denied"))
            }

            if !_preAuthAllowedMethods.contains(routeKey) {
                guard !sid.isEmpty, _activeSIDs.contains(sid) else {
                    return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32000, message: "Access denied"))
                }
            }

            if let rpcErr = rpcErrors[routeKey] {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: rpcErr.code, message: rpcErr.message, wait: rpcErr.wait))
            }
            if let apiErr = apiErrors[routeKey] {
                return jsonResponse(rpcResultData(id: id, result: ["err_code": apiErr.errCode, "err_msg": apiErr.errMsg]))
            }
            if let raw = rawJSONOverrides[routeKey] {
                return jsonResponse(wrapRawOverride(raw, id: id))
            }

            let paramsDict = (paramsObj as? [String: Any]) ?? [:]
            return dispatchModuleRPC(id: id, module: module, method: rpcMethod, params: paramsDict)

        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    // MARK: - Stateful Module RPC Dispatch

    private func dispatchModuleRPC(
        id: Int,
        module: String,
        method: String,
        params: [String: Any]
    ) -> MockHTTPOutcome {
        switch module {
        case "ui":
            switch method {
            case "check_initialized":
                return jsonResponse(rpcResultData(id: id, result: uiCheckInitializedState))
            case "get_menu_list":
                return jsonResponse(rpcResultData(id: id, result: uiMenuListState))
            case "get_lang":
                return jsonResponse(rpcResultData(id: id, result: ["lang": "zh-cn"]))
            case "get_wifi_config_init":
                return jsonResponse(rpcResultData(id: id, result: ["configured": true]))
            default:
                break
            }

        case "system":
            switch method {
            case "get_info":
                return jsonResponse(rpcResultData(id: id, result: systemInfoState))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: systemStatusState))
            case "get_load":
                return jsonResponse(rpcResultData(id: id, result: systemLoadState))
            case "get_usb_info":
                return jsonResponse(rpcResultData(id: id, result: usbInfoState))
            case "get_usb_config":
                return jsonResponse(rpcResultData(id: id, result: usbConfigState))
            case "set_usb_config":
                if let proto = params["protocol"] as? String {
                    usbConfigState["protocol"] = proto
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_timezone_config":
                return jsonResponse(rpcResultData(id: id, result: timezoneConfigState))
            case "set_timezone_config":
                for (k, v) in params {
                    timezoneConfigState[k] = v
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_timezone_list":
                return jsonResponse(rpcResultData(id: id, result: timezoneListState))
            case "set_password":
                let oldPwd = params["old_password"] as? String ?? ""
                let newPwd = params["new_password"] as? String ?? ""
                guard oldPwd == _validPassword else {
                    return jsonResponse(rpcResultData(id: id, result: ["err_code": -1, "err_msg": "Incorrect current password"]))
                }
                _validPassword = newPwd
                return jsonResponse(rpcNullData(id: id))
            case "reboot", "reset_firmware":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "cable":
            switch method {
            case "get_config":
                let isSecond = (params["secondwan"] as? Bool) == true
                let isUSB = (params["usbwan"] as? Bool) == true
                if isUSB && _usbWANUnsupported {
                    return jsonResponse(rpcResultData(id: id, result: ["err_code": -4, "err_msg": "Unsupported features!"]))
                }
                let key = isUSB ? "usbwan" : (isSecond ? "secondwan" : "wan")
                return jsonResponse(rpcResultData(id: id, result: cableConfigs[key] ?? [:]))
            case "set_config":
                let isSecond = (params["secondwan"] as? Bool) == true
                let isUSB = (params["usbwan"] as? Bool) == true
                if isUSB && _usbWANUnsupported {
                    return jsonResponse(rpcResultData(id: id, result: ["err_code": -4, "err_msg": "Unsupported features!"]))
                }
                let key = isUSB ? "usbwan" : (isSecond ? "secondwan" : "wan")
                var updated = cableConfigs[key] ?? [:]
                for (k, v) in params where k != "secondwan" && k != "usbwan" {
                    updated[k] = v
                }
                cableConfigs[key] = updated
                if key == "wan", let proto = params["protocol"] as? String {
                    cableStatusState["protocol"] = proto
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: cableStatusState))
            case "init_status":
                return jsonResponse(rpcResultData(id: id, result: cableInitStatusState))
            case "wan_proto_detect":
                return jsonResponse(rpcResultData(id: id, result: cableProtoDetectState))
            case "get_ports_config":
                return jsonResponse(rpcResultData(id: id, result: portsConfigState))
            case "get_ports_status":
                return jsonResponse(rpcResultData(id: id, result: portsStatusState))
            case "set_port_config":
                return handleSetPortConfig(id: id, params: params)
            default:
                break
            }

        case "network":
            switch method {
            case "check_wan_cable":
                if (params["secondwan"] as? Bool) == true || (params["usbwan"] as? Bool) == true {
                    return jsonResponse(rpcResultData(id: id, result: [
                        "cable_enabled": false,
                        "cable_inserted": false,
                        "macclone_enabled": false
                    ]))
                }
                return jsonResponse(rpcResultData(id: id, result: checkWANCableState))
            case "get_available_address_list":
                return jsonResponse(rpcResultData(id: id, result: vpnAvailableAddressState))
            case "get_recommended_ip":
                return jsonResponse(rpcResultData(id: id, result: recommendedIPState))
            case "get_arp_list":
                return jsonResponse(rpcResultData(id: id, result: arpListState))
            case "get_ipv6_neigh_list":
                return jsonResponse(rpcResultData(id: id, result: ipv6NeighListState))
            case "get_netnat_config":
                return jsonResponse(rpcResultData(id: id, result: netnatConfigState))
            case "set_netnat_config":
                let conflicts = (netnatConfigState["conflict_features"] as? [String]) ?? []
                if (params["enable"] as? Bool) == true && !conflicts.isEmpty {
                    return jsonResponse(rpcResultData(id: id, result: ["err_code": -1, "err_msg": "Conflict with \(conflicts.joined(separator: ", "))"]))
                }
                for (k, v) in params { netnatConfigState[k] = v }
                var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
                sys["netnat_enabled"] = (netnatConfigState["enable"] as? Bool) ?? false
                systemStatusState["system"] = sys
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_advance_config":
                return jsonResponse(rpcResultData(id: id, result: advanceConfigState))
            case "set_advance_config":
                for (k, v) in params { advanceConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "repeater":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: repeaterConfigState))
            case "set_config":
                for (k, v) in params { repeaterConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: repeaterStatusState))
            case "scan":
                return jsonResponse(rpcResultData(id: id, result: repeaterScanState))
            case "get_saved_ap_list":
                return jsonResponse(rpcResultData(id: id, result: ["res": repeaterSavedAPs]))
            case "connect":
                let ssid = params["ssid"] as? String ?? ""
                let remember = (params["remember"] as? Bool) ?? true
                repeaterStatusState = [
                    "state": 2,
                    "running": true,
                    "ssid": ssid,
                    "bssid": params["bssid"] as? String ?? "AA:BB:CC:11:22:33",
                    "channel": params["channel"] as? Int ?? 36,
                    "band": params["band"] as? String ?? "5g",
                    "signal": -52,
                    "ipv4": ["ip": "192.168.10.20", "gateway": "192.168.10.1", "dns": ["192.168.10.1"]]
                ]
                if remember && !ssid.isEmpty {
                    repeaterSavedAPs.removeAll { ($0["ssid"] as? String) == ssid }
                    var saved: [String: Any] = ["ssid": ssid]
                    for k in ["bssid", "band", "channel", "key", "identity"] {
                        if let v = params[k] { saved[k] = v }
                    }
                    repeaterSavedAPs.append(saved)
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "disconnect":
                repeaterStatusState = ["state": 0, "running": false]
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "remove_saved_ap":
                let ssid = params["ssid"] as? String ?? ""
                repeaterSavedAPs.removeAll { ($0["ssid"] as? String) == ssid }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_channel_prompt":
                return jsonResponse(rpcResultData(id: id, result: repeaterChannelPromptState))
            case "set_channel_prompt":
                for (k, v) in params { repeaterChannelPromptState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "enter_bare_mode", "exit_bare_mode":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "tethering":
            switch method {
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: tetheringStatusState))
            case "get_config":
                if tetheringUnconfigured {
                    return jsonResponse(rpcResultData(id: id, result: []))
                }
                return jsonResponse(rpcResultData(id: id, result: tetheringConfigState))
            case "set_connect":
                tetheringUnconfigured = false
                for (k, v) in params { tetheringConfigState[k] = v }
                let device = params["device"] as? String ?? "usb0"
                tetheringStatusState = [
                    "status": 1,
                    "devices": [["device": device, "use": true, "type": 1]],
                    "ipv4": ["ip": "172.20.10.2", "gateway": "172.20.10.1", "dns": ["172.20.10.1"]],
                    "ipv6": [["ip": "fe80::1234", "gateway": "fe80::1", "dns": ["fe80::1"]]]
                ]
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "disconnect":
                tetheringStatusState["status"] = 0
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "modem":
            switch method {
            case "get_modems_info":
                return jsonResponse(rpcResultData(id: id, result: modemModems))
            case "get_profile_list":
                return jsonResponse(rpcResultData(id: id, result: modemProfileListState))
            case "get_sim_config":
                return jsonResponse(rpcResultData(id: id, result: modemSimConfigState))
            case "set_sim_config":
                for (k, v) in params { modemSimConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "set_connect":
                modemConnected = true
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "disconnect":
                modemConnected = false
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "set_sim_pin_code":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "send_at_command":
                return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.modemATCommandResponse)))
            case "get_traffic_config":
                return jsonResponse(rpcResultData(id: id, result: modemTrafficConfigState))
            case "set_traffic_config":
                for (k, v) in params { modemTrafficConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_slot_failover_config":
                return jsonResponse(rpcResultData(id: id, result: modemSlotFailoverState))
            case "set_slot_failover_config":
                for (k, v) in params { modemSlotFailoverState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "set_profile", "remove_profile", "reboot_modem":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_debug_msg":
                return jsonResponse(rpcResultData(id: id, result: ["debug_msg": "modem connected: \(modemConnected)"]))
            default:
                break
            }

        case "kmwan":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: kmwanConfigState))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: kmwanStatusState))
            case "set_config":
                if let mode = params["mode"] { kmwanConfigState["mode"] = mode }
                if let interfaces = params["interfaces"] as? [[String: Any]] {
                    var existing = (kmwanConfigState["interfaces"] as? [[String: Any]]) ?? []
                    for upd in interfaces {
                        if let name = upd["interface"] as? String,
                           let idx = existing.firstIndex(where: { ($0["interface"] as? String) == name }) {
                            for (k, v) in upd { existing[idx][k] = v }
                        } else {
                            existing.append(upd)
                        }
                    }
                    kmwanConfigState["interfaces"] = existing
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "set_interface":
                if let name = params["interface"] as? String,
                   var existing = kmwanConfigState["interfaces"] as? [[String: Any]],
                   let idx = existing.firstIndex(where: { ($0["interface"] as? String) == name }) {
                    for (k, v) in params { existing[idx][k] = v }
                    kmwanConfigState["interfaces"] = existing
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_sensitivity":
                return jsonResponse(rpcResultData(id: id, result: kmwanSensitivityState))
            case "set_sensitivity":
                kmwanSensitivityState = params
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "netmode":
            switch method {
            case "get_mode":
                return jsonResponse(rpcResultData(id: id, result: ["mode": netmodeState]))
            case "set_mode":
                let target = params["mode"] as? String ?? "router"
                netmodeState = target
                var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
                sys["mode"] = (target == "router") ? 0 : 1
                systemStatusState["system"] = sys
                return jsonResponse(rpcResultData(id: id, result: ["lanip": "192.168.1.2"]))
            default:
                break
            }

        case "wifi":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: wifiConfigState))
            case "set_config":
                handleWifiSetConfig(params: params)
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "set_txpower":
                if let dev = params["device"] as? String,
                   let tx = params["txpower"] as? String,
                   var bands = wifiConfigState["res"] as? [[String: Any]] {
                    for i in bands.indices where (bands[i]["device"] as? String) == dev {
                        bands[i]["txpower"] = tx
                    }
                    wifiConfigState["res"] = bands
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: wifiStatusState))
            case "get_mlo_config":
                return jsonResponse(rpcResultData(id: id, result: wifiMLOConfigState))
            case "set_mlo_config":
                if var res = wifiMLOConfigState["res"] as? [String: Any],
                   var ifaces = res["ifaces"] as? [[String: Any]],
                   !ifaces.isEmpty {
                    for (k, v) in params where k != "init" {
                        ifaces[0][k] = v
                    }
                    res["ifaces"] = ifaces
                    wifiMLOConfigState["res"] = res
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_environment_config":
                return jsonResponse(rpcResultData(id: id, result: wifiEnvironmentState))
            case "set_environment_config":
                for (k, v) in params { wifiEnvironmentState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "lpm":
            if method == "get_status" {
                return jsonResponse(rpcResultData(id: id, result: lpmStatusState))
            }

        case "mesh":
            return handleMeshRPC(id: id, method: method, params: params)

        case "clients":
            return handleClientsRPC(id: id, method: method, params: params)

        case "qos":
            return handleQoSSpeedLimitRPC(id: id, method: method, params: params)

        case "black_white_list":
            return handleBlackWhiteListRPC(id: id, method: method, params: params)

        case "flow_statistics":
            return handleFlowStatsRPC(id: id, method: method, params: params)

        case "dpi":
            return handleDPIRPC(id: id, method: method, params: params)

        case "parental-control":
            return handleParentalControlRPC(id: id, method: method, params: params)

        case "vpn-client":
            return handleVPNClientRPC(id: id, method: method, params: params)

        case "wg-client", "wg_client":
            return handleWGClientRPC(id: id, method: method, params: params)

        case "ovpn-client", "ovpn_client":
            return handleOVPNClientRPC(id: id, method: method, params: params)

        case "wg-server":
            return handleWGServerRPC(id: id, method: method, params: params)

        case "ovpn-server":
            return handleOVPNServerRPC(id: id, method: method, params: params)

        case "srv_conn_check":
            if method == "server_connectivity_check" {
                return jsonResponse(rpcResultData(id: id, result: srvConnCheckState))
            }

        case "tor":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: torConfigState))
            case "set_config":
                for (k, v) in params { torConfigState[k] = v }
                let enable = (torConfigState["enable"] as? Bool) ?? false
                torStatusCode = enable ? 1 : nil
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                if let code = torStatusCode {
                    return jsonResponse(rpcResultData(id: id, result: ["status": code, "log": "Bootstrapped"]))
                }
                return jsonResponse(rpcResultData(id: id, result: []))
            default:
                break
            }

        case "adguardhome":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: adguardConfigState))
            case "set_config":
                if _suppressAdGuardErrCode1 {
                    return jsonResponse(rpcResultData(id: id, result: ["err_code": 1, "err_msg": "dns disabled"]))
                }
                for (k, v) in params { adguardConfigState[k] = v }
                let agEnabled = (adguardConfigState["enabled"] as? Bool) ?? false
                if var services = systemStatusState["service"] as? [[String: Any]] {
                    for serviceName in ["adguard", "adguardhome"] {
                        if let idx = services.firstIndex(where: { ($0["name"] as? String) == serviceName }) {
                            services[idx]["status"] = agEnabled ? 1 : 0
                        } else {
                            services.append(["name": serviceName, "status": agEnabled ? 1 : 0])
                        }
                    }
                    systemStatusState["service"] = services
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "tailscale":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: tailscaleConfigState))
            case "set_config":
                for (k, v) in params { tailscaleConfigState[k] = v }
                let enabled = (tailscaleConfigState["enabled"] as? Bool) ?? false
                if !enabled {
                    tailscaleStatusState = ["dns": ["192.168.1.1"]]
                } else if tailscaleStatusState["status"] == nil {
                    tailscaleStatusState["status"] = 1
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: tailscaleStatusState))
            case "get_auth_url":
                return jsonResponse(rpcResultData(id: id, result: tailscaleAuthURLState))
            case "get_exit_node_list":
                return jsonResponse(rpcResultData(id: id, result: tailscaleExitNodesState))
            case "logout":
                tailscaleStatusState = ["status": 4, "dns": []]
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "zerotier":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: zerotierConfigState))
            case "set_config":
                for (k, v) in params { zerotierConfigState[k] = v }
                let enabled = (zerotierConfigState["enabled"] as? Bool) ?? false
                zerotierStatusState = enabled
                    ? MT3600BEFixtures.jsonObject(MT3600BEFixtures.zerotierStatusConnected)
                    : nil
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                if let status = zerotierStatusState {
                    return jsonResponse(rpcResultData(id: id, result: status))
                }
                return jsonResponse(rpcResultData(id: id, result: []))
            default:
                break
            }

        case "nas-web", "ksmbd":
            return handleNASRPC(id: id, method: method, params: params)

        case "ddns":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: ddnsConfigState))
            case "set_config":
                for (k, v) in params { ddnsConfigState[k] = v }
                let enabled = (ddnsConfigState["enable_ddns"] as? Bool) ?? false
                ddnsStatusState = MT3600BEFixtures.jsonObject(
                    enabled ? MT3600BEFixtures.ddnsStatusActive : MT3600BEFixtures.ddnsStatusDisabled
                )
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: ddnsStatusState))
            default:
                break
            }

        case "dynamicdns":
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))

        case "cloud":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: cloudConfigState))
            case "set_config":
                for (k, v) in params {
                    if k == "url" { cloudConfigState["cloud_url"] = v }
                    else { cloudConfigState[k] = v }
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_bind_url":
                return jsonResponse(rpcResultData(id: id, result: cloudBindURLState))
            case "unbind":
                cloudConfigState["bindtype"] = "none"
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "plugins":
            return handlePluginsRPC(id: id, method: method, params: params)

        case "momo":
            return handleMomoRPC(id: id, method: method, params: params)

        case "avahi-daemon":
            return handleAvahiRPC(id: id, method: method, params: params)

        case "udp-discovery-relay":
            return handleUDPRelayRPC(id: id, method: method, params: params)

        case "vlan_subnet", "lan":
            return handleVLANSubnetRPC(id: id, method: method, params: params)

        case "dns":
            switch method {
            case "get_info":
                return jsonResponse(rpcResultData(id: id, result: dnsInfoState))
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: dnsConfigState))
            case "set_config":
                for (k, v) in params { dnsConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_wan_config":
                return jsonResponse(rpcResultData(id: id, result: dnsWANConfigState))
            case "get_vpn_dns":
                return jsonResponse(rpcResultData(id: id, result: dnsVPNDNSState))
            case "get_host":
                return jsonResponse(rpcResultData(id: id, result: dnsHostsState))
            case "set_host":
                if let content = params["content"] as? String {
                    dnsHostsState["content"] = content
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "firewall":
            return handleFirewallRPC(id: id, method: method, params: params)

        case "local-access":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: localAccessState))
            case "set_config":
                for (k, v) in params { localAccessState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "upnp":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: upnpConfigState))
            case "set_config":
                for (k, v) in params { upnpConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_mapping_list":
                return jsonResponse(rpcResultData(id: id, result: upnpMappingsState))
            case "delete_mapping":
                let extPort = params["external_port"] as? Int
                var mappings = (upnpMappingsState["mappings"] as? [[String: Any]]) ?? []
                mappings.removeAll { ($0["external_port"] as? Int) == extPort }
                upnpMappingsState["mappings"] = mappings
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "ipv6":
            switch method {
            case "get_ipv6":
                return jsonResponse(rpcResultData(id: id, result: ipv6ConfigState))
            case "set_ipv6":
                for (k, v) in params { ipv6ConfigState[k] = v }
                var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
                sys["ipv6_enabled"] = (ipv6ConfigState["enable"] as? Bool) ?? false
                systemStatusState["system"] = sys
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "igmp":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: igmpConfigState))
            case "set_config":
                for (k, v) in params { igmpConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "edgerouter":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: edgeRouterConfigState))
            case "set_config":
                for (k, v) in params { edgeRouterConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: edgeRouterStatusState))
            default:
                break
            }

        case "speedtest":
            switch method {
            case "start":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: speedtestStatusState))
            default:
                break
            }

        case "sqm":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: sqmConfigState))
            case "set_config":
                for (k, v) in params { sqmConfigState[k] = v }
                let enabled = (sqmConfigState["enable"] as? Bool) ?? false
                syncTrafficControlConflicts(sqmEnabled: enabled, qosEnabled: nil)
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "reset_config":
                sqmConfigState = MT3600BEFixtures.jsonObject(MT3600BEFixtures.sqmConfig)
                syncTrafficControlConflicts(sqmEnabled: false, qosEnabled: nil)
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "network-quality":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: networkQualityConfigState))
            case "set_config":
                for (k, v) in params { networkQualityConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "set_speedtest":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "fan":
            switch method {
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: fanStatusState))
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: fanConfigState))
            case "set_config":
                for (k, v) in params { fanConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "led":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: ledConfigState))
            case "set_config":
                for (k, v) in params { ledConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "upgrade":
            switch method {
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: upgradeConfigState))
            case "set_config":
                for (k, v) in params { upgradeConfigState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "check_firmware_online":
                return jsonResponse(rpcResultData(id: id, result: upgradeOnlineCheckState))
            case "upgrade_online":
                return jsonResponse(rpcResultData(id: id, result: ["need_reboot_flag": true]))
            case "get_online_upgrade_status":
                return jsonResponse(rpcResultData(id: id, result: upgradeOnlineStatusState))
            case "upgrade_online_cancel":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "check_firmware_local":
                return jsonResponse(rpcResultData(id: id, result: upgradeLocalCheckState))
            case "upgrade_local":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "timer":
            switch method {
            case "get_led":
                return jsonResponse(rpcResultData(id: id, result: timerLEDState))
            case "set_led":
                for (k, v) in params { timerLEDState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_reboot":
                return jsonResponse(rpcResultData(id: id, result: timerRebootState))
            case "set_reboot":
                for (k, v) in params { timerRebootState[k] = v }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_wifi":
                return jsonResponse(rpcResultData(id: id, result: timerWiFiState))
            case "set_wifi":
                if let items = params["wifi"] {
                    timerWiFiState["wifi"] = items
                }
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "switch-button":
            switch method {
            case "get_funcs":
                return jsonResponse(rpcResultData(id: id, result: switchButtonFuncsState))
            case "get_config":
                return jsonResponse(rpcResultData(id: id, result: switchButtonConfigState))
            case "check_sync_status":
                return jsonResponse(rpcResultData(id: id, result: switchButtonSyncStatusState))
            case "set_config":
                var next: [String: Any] = ["func": params["func"] ?? "none"]
                if let sub = params["sub_func"] {
                    next["sub_func"] = sub
                }
                switchButtonConfigState = next
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "logread":
            switch method {
            case "get_module_name":
                return jsonResponse(rpcResultData(id: id, result: logModulesState))
            case "get_system_log":
                if (params["module"] as? String) == "gl-cloud" {
                    return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.cloudSystemLog)))
                }
                return jsonResponse(rpcResultData(id: id, result: systemLogState))
            case "get_kernel_log":
                return jsonResponse(rpcResultData(id: id, result: kernelLogState))
            case "get_crash_log":
                return jsonResponse(rpcResultData(id: id, result: crashLogState))
            case "remove_crash_log":
                crashLogState = ["log": ""]
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "get_nginx_log":
                return jsonResponse(rpcResultData(id: id, result: nginxLogState))
            case "export_logs":
                _downloadFiles["/tmp/logread.tar"] = MT3600BEFixtures.logreadExportTarBytes
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "security-scan":
            switch method {
            case "scan", "fix_item":
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        case "luci":
            switch method {
            case "get_status":
                return jsonResponse(rpcResultData(id: id, result: ["status": _luciStatus]))
            case "install_luci":
                _luciStatus = 2
                return jsonResponse(rpcResultData(id: id, result: [:]))
            case "uninstall_luci":
                _luciStatus = 0
                return jsonResponse(rpcResultData(id: id, result: [:]))
            default:
                break
            }

        default:
            break
        }

        return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
    }

    // MARK: - Domain Helpers

    private func handleWifiSetConfig(params: [String: Any]) {
        guard var bands = wifiConfigState["res"] as? [[String: Any]] else { return }
        let targetDevice = params["device"] as? String
        let targetIface = params["iface_name"] as? String
        for i in bands.indices {
            let bandDev = bands[i]["device"] as? String
            var ifaces = (bands[i]["ifaces"] as? [[String: Any]]) ?? []
            let hasIface = targetIface.map { name in ifaces.contains { ($0["name"] as? String) == name } } ?? false
            guard bandDev == targetDevice || hasIface else { continue }
            for k in ["txpower", "hwmode", "htmode", "channel"] {
                if let v = params[k] { bands[i][k] = v }
            }
            if let targetIface,
               let ifaceIdx = ifaces.firstIndex(where: { ($0["name"] as? String) == targetIface }) {
                for k in ["enabled", "ssid", "encryption", "key", "hidden", "random_bssid"] {
                    if let v = params[k] { ifaces[ifaceIdx][k] = v }
                }
                bands[i]["ifaces"] = ifaces
            }
        }
        wifiConfigState["res"] = bands
    }

    private func handleMeshRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        let enabled = (meshConfigState["enabled"] as? Bool) ?? false
        switch method {
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: meshConfigState))
        case "set_config":
            for (k, v) in params { meshConfigState[k] = v }
            return jsonResponse(rpcResultData(id: id, result: ["ip": "192.168.8.1"]))
        case "get_connection_status":
            if !enabled {
                return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshConnectionStatusDisabledErr)))
            }
            return jsonResponse(rpcResultData(id: id, result: meshConnectionStatusState))
        case "get_topology":
            if !enabled {
                return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.meshTopologyDisabledErr)))
            }
            return jsonResponse(rpcResultData(id: id, result: meshTopologyState))
        case "get_lan_status":
            return jsonResponse(rpcResultData(id: id, result: meshLANStatusState))
        case "trigger_onbd_scan", "start_topology_optimization", "reboot_nodes", "upgrade_start_req":
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_onbd_scan_status":
            return jsonResponse(rpcResultData(id: id, result: meshOnboardScanState))
        case "add_nodes":
            let macs = (params["maclist"] as? [String]) ?? []
            var sons = (meshTopologyState["son_nodes"] as? [[String: Any]]) ?? []
            for mac in macs where !sons.contains(where: { ($0["mac"] as? String)?.uppercased() == mac.uppercased() }) {
                sons.append([
                    "mac": mac.uppercased(),
                    "node_name": "Agent-\(mac.suffix(2))",
                    "model": "mt3600be",
                    "ip": "192.168.8.121",
                    "online": true,
                    "level": 1,
                    "properties": ["led": ["enabled": true]],
                    "clients": [],
                    "son_nodes": []
                ])
            }
            meshTopologyState["son_nodes"] = sons
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_nodes":
            let macs = Set(((params["maclist"] as? [String]) ?? []).map { $0.uppercased() })
            var sons = (meshTopologyState["son_nodes"] as? [[String: Any]]) ?? []
            sons.removeAll { macs.contains((($0["mac"] as? String) ?? "").uppercased()) }
            meshTopologyState["son_nodes"] = sons
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_node_name":
            let mac = (params["mac"] as? String ?? "").uppercased()
            let newName = params["node_name"] as? String ?? ""
            if ((meshTopologyState["mac"] as? String)?.uppercased()) == mac {
                meshTopologyState["node_name"] = newName
            } else if var sons = meshTopologyState["son_nodes"] as? [[String: Any]] {
                for i in sons.indices where ((sons[i]["mac"] as? String)?.uppercased()) == mac {
                    sons[i]["node_name"] = newName
                }
                meshTopologyState["son_nodes"] = sons
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "node_opt":
            let mac = (params["mac"] as? String ?? "").uppercased()
            if let opts = params["opts"] as? [[String: Any]],
               let ledOpt = opts.first(where: { ($0["function"] as? String) == "set_led" }),
               let ledParams = ledOpt["params"] as? [String: Any],
               let ledEnabled = ledParams["enabled"] as? Bool {
                if ((meshTopologyState["mac"] as? String)?.uppercased()) == mac {
                    meshTopologyState["properties"] = ["led": ["enabled": ledEnabled]]
                } else if var sons = meshTopologyState["son_nodes"] as? [[String: Any]] {
                    for i in sons.indices where ((sons[i]["mac"] as? String)?.uppercased()) == mac {
                        sons[i]["properties"] = ["led": ["enabled": ledEnabled]]
                    }
                    meshTopologyState["son_nodes"] = sons
                }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "query_firmware_versions":
            return jsonResponse(rpcResultData(id: id, result: meshFirmwareVersionsState))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleClientsRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_list":
            return jsonResponse(rpcResultData(id: id, result: clientsListState))
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: clientsStatusState))
        case "set_info":
            let mac = (params["mac"] as? String ?? "").uppercased()
            var list = (clientsListState["clients"] as? [[String: Any]]) ?? []
            for i in list.indices where ((list[i]["mac"] as? String)?.uppercased()) == mac {
                if let alias = params["alias"] { list[i]["alias"] = alias }
                if let cls = params["class"] { list[i]["class"] = cls }
            }
            clientsListState["clients"] = list
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_offline":
            let mac = (params["mac"] as? String ?? "").uppercased()
            var list = (clientsListState["clients"] as? [[String: Any]]) ?? []
            if mac == "FF:FF:FF:FF:FF:FF" {
                list.removeAll { ($0["online"] as? Bool) == false }
            } else {
                list.removeAll { (($0["mac"] as? String)?.uppercased()) == mac }
            }
            clientsListState["clients"] = list
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "clean_traffic":
            var list = (clientsListState["clients"] as? [[String: Any]]) ?? []
            for i in list.indices {
                list[i]["total_tx"] = "0"
                list[i]["total_rx"] = "0"
            }
            clientsListState["clients"] = list
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_cache_offline":
            if let autoRemove = params["auto_remove_offline"] as? Bool {
                clientsStatusState["auto_remove_offline"] = autoRemove
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleQoSSpeedLimitRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        let mac = (params["mac"] as? String ?? "").uppercased()
        var list = (clientsListState["clients"] as? [[String: Any]]) ?? []
        switch method {
        case "set_speed_limit_rule":
            let dl = params["download"] as? Int ?? 0
            let ul = params["upload"] as? Int ?? 0
            for i in list.indices where ((list[i]["mac"] as? String)?.uppercased()) == mac {
                list[i]["limit_rx"] = dl
                list[i]["limit_tx"] = ul
            }
            clientsListState["clients"] = list
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_speed_limit_rule":
            for i in list.indices where ((list[i]["mac"] as? String)?.uppercased()) == mac {
                list[i]["limit_rx"] = 0
                list[i]["limit_tx"] = 0
            }
            clientsListState["clients"] = list
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleBlackWhiteListRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: blackWhiteListState))
        case "set_config":
            let mode = params["mode"] as? String ?? "black"
            let macs = (params["mac"] as? [String]) ?? []
            blackWhiteListState["mode"] = mode
            if mode == "black" {
                blackWhiteListState["black_mac"] = macs
            } else {
                blackWhiteListState["white_mac"] = macs
            }
            syncClientsBlockedState()
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_single_mac":
            let mode = params["mode"] as? String ?? (blackWhiteListState["mode"] as? String ?? "black")
            let operate = params["operate"] as? String ?? "add"
            let mac = (params["mac"] as? String ?? "").uppercased()
            let key = mode == "white" ? "white_mac" : "black_mac"
            var macs = (blackWhiteListState[key] as? [String]) ?? []
            if operate == "add" {
                if !macs.contains(where: { $0.uppercased() == mac }) {
                    macs.append(mac)
                }
            } else {
                macs.removeAll { $0.uppercased() == mac }
            }
            blackWhiteListState[key] = macs
            syncClientsBlockedState()
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func syncClientsBlockedState() {
        let mode = (blackWhiteListState["mode"] as? String) ?? "black"
        let blackSet = Set(((blackWhiteListState["black_mac"] as? [String]) ?? []).map { $0.uppercased() })
        let whiteSet = Set(((blackWhiteListState["white_mac"] as? [String]) ?? []).map { $0.uppercased() })
        var list = (clientsListState["clients"] as? [[String: Any]]) ?? []
        for i in list.indices {
            let mac = ((list[i]["mac"] as? String) ?? "").uppercased()
            list[i]["blocked"] = (mode == "black") ? blackSet.contains(mac) : !whiteSet.contains(mac)
        }
        clientsListState["clients"] = list
    }

    private func handleFlowStatsRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_statistics_rule":
            return jsonResponse(rpcResultData(id: id, result: flowStatsRuleState))
        case "set_statistics_rule":
            for (k, v) in params { flowStatsRuleState[k] = v }
            if let en = params["enable"] as? Bool {
                flowStatsEnabled = en
                var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
                sys["flow_statistics_enabled"] = en
                systemStatusState["system"] = sys
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_top_app_flow_statistics":
            if !flowStatsEnabled {
                return jsonResponse(rpcResultData(id: id, result: []))
            }
            return jsonResponse(rpcResultData(id: id, result: flowStatsTopAppsState))
        case "get_flow_statistics":
            if !flowStatsEnabled {
                return jsonResponse(rpcResultData(id: id, result: ["applications": []]))
            }
            return jsonResponse(rpcResultData(id: id, result: flowStatsListState))
        case "get_app_flow_statistics":
            return jsonResponse(rpcResultData(id: id, result: flowStatsAppDetailState))
        case "clear_statistics":
            flowStatsTopAppsState = ["max_bytes": 0, "top_apps": [], "others": ["download": 0, "upload": 0, "total": 0]]
            flowStatsListState = ["applications": []]
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleDPIRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_dpi_stats":
            return jsonResponse(rpcResultData(id: id, result: dpiStatsState))
        case "get_apps":
            return jsonResponse(rpcResultData(id: id, result: dpiAppsState))
        case "get_content_protection":
            return jsonResponse(rpcResultData(id: id, result: dpiContentProtectionState))
        case "set_content_protection":
            for (k, v) in params { dpiContentProtectionState[k] = v }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "mod_app_content_protection":
            let appName = params["application_name"] as? String ?? ""
            let block = (params["block"] as? Bool) ?? true
            var apps = (dpiContentProtectionState["app_list"] as? [String]) ?? []
            if block {
                if !apps.contains(appName) { apps.append(appName) }
            } else {
                apps.removeAll { $0 == appName }
            }
            dpiContentProtectionState["app_list"] = apps
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "enable_dpi_base_service":
            let enable = (params["enable"] as? Bool) ?? true
            let service = params["service"] as? String ?? ""
            var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
            var dpiInfo = (sys["dpi_info"] as? [String: Any]) ?? ["lib_version": "20260226_01"]
            if enable { dpiInfo["status"] = 1 }
            sys["dpi_info"] = dpiInfo
            switch service {
            case "flow-statistics":
                flowStatsEnabled = enable
                sys["flow_statistics_enabled"] = enable
            case "content-protection":
                sys["content_protection_enabled"] = enable
            case "qos":
                sys["qos_enabled"] = enable
                sys["prio_enabled"] = enable
            default:
                break
            }
            systemStatusState["system"] = sys
            return jsonResponse(rpcResultData(id: id, result: ["status": 0]))
        case "get_qos":
            return jsonResponse(rpcResultData(id: id, result: qosConfigState))
        case "set_qos":
            for (k, v) in params { qosConfigState[k] = v }
            let enabled = (qosConfigState["enable"] as? Bool) ?? false
            syncTrafficControlConflicts(sqmEnabled: nil, qosEnabled: enabled)
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_dpi_config":
            return jsonResponse(rpcResultData(id: id, result: dpiConfigState))
        case "check_lib_upgrade":
            return jsonResponse(rpcResultData(id: id, result: dpiLibCheckState))
        case "set_lib_upgrade":
            if let newVer = dpiLibCheckState["lib_new_version"] as? String, !newVer.isEmpty {
                dpiConfigState["lib_version"] = newVer
            }
            return jsonResponse(rpcResultData(id: id, result: dpiLibUpgradeState))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func syncTrafficControlConflicts(sqmEnabled: Bool?, qosEnabled: Bool?) {
        var sys = (systemStatusState["system"] as? [String: Any]) ?? [:]
        if let sqmEnabled { sys["sqm_enabled"] = sqmEnabled }
        if let qosEnabled {
            sys["qos_enabled"] = qosEnabled
            sys["prio_enabled"] = qosEnabled
        }
        systemStatusState["system"] = sys

        let isQos = (sys["qos_enabled"] as? Bool) ?? false
        let isSqm = (sys["sqm_enabled"] as? Bool) ?? false
        netnatConfigState["qos_enabled"] = isQos
        var conflicts: [String] = []
        if isQos { conflicts.append("qos") }
        if isSqm { conflicts.append("sqm") }
        netnatConfigState["conflict_features"] = conflicts
    }

    private func handleParentalControlRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: parentalControlState))
        case "set_config":
            for (k, v) in params { parentalControlState[k] = v }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_app_list":
            return jsonResponse(rpcResultData(id: id, result: dpiAppsState))
        case "add_group":
            var groups = (parentalControlState["groups"] as? [[String: Any]]) ?? []
            var group = params
            let gid = "\(nextParentalGroupID)"
            nextParentalGroupID += 1
            group["id"] = gid
            groups.append(group)
            parentalControlState["groups"] = groups
            return jsonResponse(rpcResultData(id: id, result: ["id": gid]))
        case "set_group":
            let gid = (params["id"]).map { "\($0)" } ?? ""
            var groups = (parentalControlState["groups"] as? [[String: Any]]) ?? []
            if let idx = groups.firstIndex(where: { ($0["id"]).map({ "\($0)" }) == gid }) {
                for (k, v) in params { groups[idx][k] = v }
                parentalControlState["groups"] = groups
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_group":
            let gid = (params["id"]).map { "\($0)" } ?? ""
            var groups = (parentalControlState["groups"] as? [[String: Any]]) ?? []
            groups.removeAll { ($0["id"]).map({ "\($0)" }) == gid }
            parentalControlState["groups"] = groups
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleVPNClientRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_tunnel":
            return jsonResponse(rpcResultData(id: id, result: vpnTunnelsState))
        case "get_all_config_list":
            let wgGroups: [[String: Any]] = wgClientGroups.compactMap { group -> [String: Any]? in
                let gid = (group["group_id"] as? Int) ?? 0
                let peers = (wgClientPeersByGroup[gid] ?? []).map { p -> [String: Any] in
                    ["peer_id": p["peer_id"] ?? 0, "name": p["name"] ?? "", "deprecated": false]
                }
                guard !peers.isEmpty else { return nil }
                return [
                    "group_id": gid,
                    "group_name": group["group_name"] ?? "",
                    "group_type": group["group_type"] ?? 3,
                    "peers": peers
                ]
            }
            let ovpnGroups: [[String: Any]] = ovpnClientGroups.compactMap { group -> [String: Any]? in
                let gid = (group["group_id"] as? Int) ?? 0
                let clients = (ovpnClientConfigsByGroup[gid] ?? []).map { c -> [String: Any] in
                    ["client_id": c["client_id"] ?? 0, "name": c["name"] ?? "", "deprecated": false]
                }
                guard !clients.isEmpty else { return nil }
                return [
                    "group_id": gid,
                    "group_name": group["group_name"] ?? "",
                    "group_type": group["group_type"] ?? 3,
                    "clients": clients
                ]
            }
            return jsonResponse(rpcResultData(id: id, result: ["configs": ["wireguard": wgGroups, "openvpn": ovpnGroups]]))
        case "get_connection_methods":
            return jsonResponse(rpcResultData(id: id, result: vpnConnectionMethodsState))
        case "add_tunnel":
            var tunnels = (vpnTunnelsState["tunnels"] as? [[String: Any]]) ?? []
            let tid = vpnNextTunnelID
            vpnNextTunnelID += 1
            var tunnel: [String: Any] = [
                "id": "cfg\(tid)",
                "tunnel_id": tid,
                "name": params["name"] ?? "Tunnel \(tid)",
                "enabled": params["enabled"] ?? true,
                "killswitch": false,
                "from": params["from"] ?? [:],
                "to": params["to"] ?? [:],
                "via": params["via"] ?? [:]
            ]
            if (params["enabled"] as? Bool) == true {
                vpnTunnelsState["global_enabled"] = true
            }
            tunnel["options"] = ["mtu": 1420, "local_access": false, "masq": true, "service_policy": false]
            tunnels.append(tunnel)
            vpnTunnelsState["tunnels"] = tunnels
            return jsonResponse(rpcResultData(id: id, result: ["tunnel_id": tid]))
        case "set_tunnel":
            let tid = params["tunnel_id"] as? Int ?? 0
            var tunnels = (vpnTunnelsState["tunnels"] as? [[String: Any]]) ?? []
            if let idx = tunnels.firstIndex(where: { ($0["tunnel_id"] as? Int) == tid }) {
                for (k, v) in params { tunnels[idx][k] = v }
                vpnTunnelsState["tunnels"] = tunnels
            } else if var defaults = vpnTunnelsState["default_tunnels"] as? [[String: Any]],
                      let idx = defaults.firstIndex(where: { ($0["tunnel_id"] as? Int) == tid }) {
                for (k, v) in params { defaults[idx][k] = v }
                vpnTunnelsState["default_tunnels"] = defaults
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_tunnel":
            let tid = params["tunnel_id"] as? Int ?? 0
            var tunnels = (vpnTunnelsState["tunnels"] as? [[String: Any]]) ?? []
            tunnels.removeAll { ($0["tunnel_id"] as? Int) == tid }
            vpnTunnelsState["tunnels"] = tunnels
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "order_tunnel":
            let ids = (params["id_list"] as? [Int]) ?? []
            let tunnels = (vpnTunnelsState["tunnels"] as? [[String: Any]]) ?? []
            let byID = Dictionary(tunnels.compactMap { t in (t["tunnel_id"] as? Int).map { ($0, t) } }, uniquingKeysWith: { a, _ in a })
            let reordered = ids.compactMap { byID[$0] }
            if !reordered.isEmpty {
                vpnTunnelsState["tunnels"] = reordered
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_default_tunnel":
            let enabled = (params["enabled"] as? Bool) ?? true
            if var defaults = vpnTunnelsState["default_tunnels"] as? [[String: Any]], !defaults.isEmpty {
                defaults[0]["enabled"] = enabled
                vpnTunnelsState["default_tunnels"] = defaults
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_options":
            let tid = params["tunnel_id"] as? Int ?? 0
            var tunnels = (vpnTunnelsState["tunnels"] as? [[String: Any]]) ?? []
            if let idx = tunnels.firstIndex(where: { ($0["tunnel_id"] as? Int) == tid }) {
                tunnels[idx]["options"] = params
                if let ks = params["killswitch"] { tunnels[idx]["killswitch"] = ks }
                vpnTunnelsState["tunnels"] = tunnels
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "check_domain_online":
            return jsonResponse(rpcResultData(id: id, result: vpnDomainCheckState))
        case "set_tap_s2s", "stop":
            vpnTunnelsState["global_enabled"] = false
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_vpn_using_status":
            return jsonResponse(rpcResultData(id: id, result: vpnUsingStatusState))
        case "set_single_mac":
            let mac = (params["mac"] as? String ?? "").uppercased()
            let tids = (params["tunnel_id_list"] as? [Int]) ?? []
            vpnUsingStatusState.removeAll { (($0["mac"] as? String)?.uppercased()) == mac }
            if let first = tids.first {
                vpnUsingStatusState.append(["mac": mac, "status": 1, "tunnel_id": first])
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleWGClientRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_group_list":
            return jsonResponse(rpcResultData(id: id, result: ["groups": wgClientGroups]))
        case "get_max_client":
            return jsonResponse(rpcResultData(id: id, result: ["max_client": wgClientMaxClientCount]))
        case "add_group":
            let gid = wgNextGroupID
            wgNextGroupID += 1
            wgClientGroups.append([
                "group_id": gid,
                "group_name": params["group_name"] ?? "Group \(gid)",
                "group_type": 3,
                "peer_count": 0,
                "auth_type": 1,
                "procedure": 0,
                "show": false,
                "username": "",
                "password": ""
            ])
            wgClientPeersByGroup[gid] = []
            return jsonResponse(rpcResultData(id: id, result: ["group_id": gid]))
        case "set_group":
            let gid = params["group_id"] as? Int ?? 0
            if let idx = wgClientGroups.firstIndex(where: { ($0["group_id"] as? Int) == gid }) {
                for (k, v) in params { wgClientGroups[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_group":
            let gid = params["group_id"] as? Int ?? 0
            wgClientGroups.removeAll { ($0["group_id"] as? Int) == gid }
            wgClientPeersByGroup.removeValue(forKey: gid)
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_config_list":
            let gid = params["group_id"] as? Int ?? (wgClientGroups.first?["group_id"] as? Int ?? 10009)
            let peers = wgClientPeersByGroup[gid] ?? []
            return jsonResponse(rpcResultData(id: id, result: ["auth_type": 1, "public_key": "", "peers": peers]))
        case "gen_key":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgClientGenKey)))
        case "add_config", "set_config":
            let gid = params["group_id"] as? Int ?? 10009
            var peers = wgClientPeersByGroup[gid] ?? []
            if method == "add_config" {
                let pid = wgNextPeerID
                wgNextPeerID += 1
                var item = params
                item["peer_id"] = pid
                peers.append(item)
            } else if let pid = params["peer_id"] as? Int,
                      let idx = peers.firstIndex(where: { ($0["peer_id"] as? Int) == pid }) {
                for (k, v) in params { peers[idx][k] = v }
            }
            wgClientPeersByGroup[gid] = peers
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "check_config":
            wgPendingUploadGroupID = params["group_id"] as? Int ?? 10009
            wgPendingUploadPeerName = params["filename"] as? String ?? "wg0.conf"
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgClientCheckConfigPassed)))
        case "confirm_config":
            let gid = params["group_id"] as? Int ?? wgPendingUploadGroupID ?? 10009
            var peers = wgClientPeersByGroup[gid] ?? []
            let pid = wgNextPeerID
            wgNextPeerID += 1
            peers.append([
                "peer_id": pid,
                "name": wgPendingUploadPeerName,
                "address_v4": "10.0.0.2/32",
                "private_key": "cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ=",
                "public_key": "cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk=",
                "end_point": "198.51.100.1:51820",
                "allowed_ips": "0.0.0.0/0"
            ])
            wgClientPeersByGroup[gid] = peers
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_config":
            let gid = params["group_id"] as? Int ?? 10009
            let clearAll = (params["clear_all"] as? Bool) ?? false
            if clearAll {
                wgClientPeersByGroup[gid] = []
            } else if let pid = params["peer_id"] as? Int {
                wgClientPeersByGroup[gid]?.removeAll { ($0["peer_id"] as? Int) == pid }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "clear_config_list":
            let gid = params["group_id"] as? Int ?? 10009
            wgClientPeersByGroup[gid] = []
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "create_provider_account", "update_provider_config", "clear_user_pass":
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_recommend_config":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgClientRecommendConfig)))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleOVPNClientRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_group_list":
            return jsonResponse(rpcResultData(id: id, result: ["groups": ovpnClientGroups]))
        case "add_group":
            let gid = ovpnNextGroupID
            ovpnNextGroupID += 1
            ovpnClientGroups.append([
                "group_id": gid,
                "group_name": params["group_name"] ?? "OVPN \(gid)",
                "group_type": 3,
                "client_count": 0,
                "auth_type": 1,
                "work_mode": "modern",
                "askpass_exist": false
            ])
            ovpnClientConfigsByGroup[gid] = []
            return jsonResponse(rpcResultData(id: id, result: ["group_id": gid]))
        case "set_group":
            let gid = params["group_id"] as? Int ?? 0
            if let idx = ovpnClientGroups.firstIndex(where: { ($0["group_id"] as? Int) == gid }) {
                for (k, v) in params { ovpnClientGroups[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_group":
            let gid = params["group_id"] as? Int ?? 0
            ovpnClientGroups.removeAll { ($0["group_id"] as? Int) == gid }
            ovpnClientConfigsByGroup.removeValue(forKey: gid)
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_config_list":
            let gid = params["group_id"] as? Int ?? (ovpnClientGroups.first?["group_id"] as? Int ?? 42443)
            return jsonResponse(rpcResultData(id: id, result: ["clients": ovpnClientConfigsByGroup[gid] ?? []]))
        case "check_config":
            ovpnPendingUploadGroupID = params["group_id"] as? Int ?? 42443
            ovpnPendingUploadName = params["filename"] as? String ?? "client.ovpn"
            return jsonResponse(rpcResultData(id: id, result: ovpnClientCheckState))
        case "confirm_config":
            let gid = params["group_id"] as? Int ?? ovpnPendingUploadGroupID ?? 42443
            var list = ovpnClientConfigsByGroup[gid] ?? []
            let cid = ovpnNextClientID
            ovpnNextClientID += 1
            list.append([
                "client_id": cid,
                "name": ovpnPendingUploadName,
                "proto": "udp",
                "port": 1194,
                "deprecated": false
            ])
            ovpnClientConfigsByGroup[gid] = list
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_config_name":
            let gid = params["group_id"] as? Int ?? 42443
            let cid = params["client_id"] as? Int ?? 0
            if var list = ovpnClientConfigsByGroup[gid],
               let idx = list.firstIndex(where: { ($0["client_id"] as? Int) == cid }) {
                list[idx]["name"] = params["name"] ?? list[idx]["name"]
                ovpnClientConfigsByGroup[gid] = list
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "clear_config_list":
            let gid = params["group_id"] as? Int ?? 42443
            if let cid = params["client_id"] as? Int {
                ovpnClientConfigsByGroup[gid]?.removeAll { ($0["client_id"] as? Int) == cid }
            } else {
                ovpnClientConfigsByGroup[gid] = []
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "clear_user_pass":
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleWGServerRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: wgServerConfigState))
        case "set_config":
            for (k, v) in params { wgServerConfigState[k] = v }
            wgServerConfigState["initialization"] = true
            if var srv = wgServerStatusState["server"] as? [String: Any] {
                srv["initialization"] = true
                wgServerStatusState["server"] = srv
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "generate_key":
            let key = "cGFzc3dvcmRwYXNzd29yZHBhc3N3b3JkcGFzc3dvcmQ="
            let pub = "cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk="
            wgServerConfigState["private_key"] = key
            wgServerConfigState["public_key"] = pub
            wgServerConfigState["initialization"] = true
            return jsonResponse(rpcResultData(id: id, result: ["private_key": key, "public_key": pub]))
        case "generate_publickey":
            return jsonResponse(rpcResultData(id: id, result: ["public_key": "cHVibGlja2V5cHVibGlja2V5cHVibGlja2V5cHVibGk="]))
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: wgServerStatusState))
        case "start":
            if var srv = wgServerStatusState["server"] as? [String: Any] {
                srv["status"] = 1
                srv["initialization"] = true
                srv["tunnel_ip"] = wgServerConfigState["address_v4"] ?? "10.1.0.1/24"
                wgServerStatusState["server"] = srv
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "stop":
            if var srv = wgServerStatusState["server"] as? [String: Any] {
                srv["status"] = 0
                wgServerStatusState["server"] = srv
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_peer_list":
            return jsonResponse(rpcResultData(id: id, result: ["peers": wgServerPeers]))
        case "add_peer":
            let pid = wgServerNextPeerID
            wgServerNextPeerID += 1
            var peer = params
            peer["peer_id"] = pid
            peer["address_v4"] = "10.1.0.\(pid + 1)/32"
            wgServerPeers.append(peer)
            return jsonResponse(rpcResultData(id: id, result: ["peer_id": pid]))
        case "set_peer":
            let pid = params["peer_id"] as? Int ?? 0
            if let idx = wgServerPeers.firstIndex(where: { ($0["peer_id"] as? Int) == pid }) {
                for (k, v) in params { wgServerPeers[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_peer":
            if (params["all"] as? Bool) == true {
                wgServerPeers.removeAll()
            } else if let pid = params["peer_id"] as? Int {
                wgServerPeers.removeAll { ($0["peer_id"] as? Int) == pid }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "generate_peer":
            var cfg = MT3600BEFixtures.jsonObject(MT3600BEFixtures.wgServerGeneratedPeerConfig)
            if let pid = params["peer_id"] as? Int,
               let peer = wgServerPeers.first(where: { ($0["peer_id"] as? Int) == pid }),
               let addr = peer["address_v4"] as? String {
                cfg["address"] = addr
            }
            return jsonResponse(rpcResultData(id: id, result: cfg))
        case "get_setting":
            return jsonResponse(rpcResultData(id: id, result: wgServerSettingState))
        case "set_setting":
            for (k, v) in params { wgServerSettingState[k] = v }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_route_list":
            return jsonResponse(rpcResultData(id: id, result: wgServerRoutesState))
        case "set_route", "add_route":
            var v4 = (wgServerRoutesState["ipv4_route_rules"] as? [[String: Any]]) ?? []
            var rule = params
            if rule["rule_id"] == nil { rule["rule_id"] = v4.count + 1 }
            v4.append(rule)
            wgServerRoutesState["ipv4_route_rules"] = v4
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_route":
            let rid = params["rule_id"] as? Int ?? 0
            var v4 = (wgServerRoutesState["ipv4_route_rules"] as? [[String: Any]]) ?? []
            v4.removeAll { ($0["rule_id"] as? Int) == rid }
            wgServerRoutesState["ipv4_route_rules"] = v4
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleOVPNServerRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: ovpnServerConfigState))
        case "set_config":
            for (k, v) in params { ovpnServerConfigState[k] = v }
            ovpnServerConfigState["initialization"] = true
            ovpnServerStatusState["initialization"] = true
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "generate_certificate":
            ovpnServerConfigState["ca"] = "-----BEGIN CERTIFICATE-----\nMOCKCA\n-----END CERTIFICATE-----"
            ovpnServerConfigState["cert"] = "-----BEGIN CERTIFICATE-----\nMOCKCERT\n-----END CERTIFICATE-----"
            ovpnServerConfigState["key"] = "-----BEGIN PRIVATE KEY-----\nMOCKKEY\n-----END PRIVATE KEY-----"
            ovpnServerConfigState["initialization"] = true
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: ovpnServerStatusState))
        case "start":
            ovpnServerStatusState["status"] = 1
            ovpnServerStatusState["initialization"] = true
            ovpnServerStatusState["tunnel_ip"] = "10.8.0.1"
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "stop":
            ovpnServerStatusState["status"] = 0
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "export_config":
            _downloadFiles["/etc/openvpn/ovpn/client.ovpn"] = MT3600BEFixtures.ovpnServerClientOVPNData
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_user_list":
            return jsonResponse(rpcResultData(id: id, result: ["user_list": ovpnServerUsers]))
        case "add_user":
            ovpnServerUsers.append(["username": params["username"] ?? "", "password": params["password"] ?? ""])
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_user":
            if (params["all"] as? Bool) == true {
                ovpnServerUsers.removeAll()
            } else if let uname = params["username"] as? String {
                ovpnServerUsers.removeAll { ($0["username"] as? String) == uname }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_setting":
            return jsonResponse(rpcResultData(id: id, result: ovpnServerSettingState))
        case "set_setting":
            for (k, v) in params { ovpnServerSettingState[k] = v }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_route_list":
            return jsonResponse(rpcResultData(id: id, result: ovpnServerRoutesState))
        case "remove_route":
            let rid = params["rule_id"] as? Int ?? 0
            var v4 = (ovpnServerRoutesState["ipv4_route_rules"] as? [[String: Any]]) ?? []
            v4.removeAll { ($0["rule_id"] as? Int) == rid }
            ovpnServerRoutesState["ipv4_route_rules"] = v4
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleNASRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: ["enable": nasRunning ? 1 : 0]))
        case "start":
            nasRunning = true
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_disk_list":
            return jsonResponse(rpcResultData(id: id, result: nasDiskListState))
        case "eject_disk":
            let dev = params["dev_name"] as? String ?? ""
            if var disks = nasDiskListState["disk"] as? [[String: Any]] {
                disks.removeAll { disk in
                    let parts = (disk["part"] as? [[String: Any]]) ?? []
                    return parts.contains { ($0["dev_name"] as? String) == dev }
                }
                nasDiskListState["disk"] = disks
                nasDiskListState["disk_number"] = disks.count
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_file_list":
            let path = params["path"] as? String ?? ""
            if path.isEmpty || path == "/" {
                return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.nasWebFileListRoot)))
            }
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.nasWebFileListSDA1)))
        case "get_proto_config":
            guard nasRunning else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: 1, message: "Unknown"))
            }
            return jsonResponse(rpcResultData(id: id, result: ["res": nasProtosState]))
        case "set_proto_config":
            guard nasRunning else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: 1, message: "Unknown"))
            }
            if let protos = params["protos"] as? [[String: Any]] {
                nasProtosState = protos
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_user_list":
            guard nasRunning else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: 1, message: "Unknown"))
            }
            return jsonResponse(rpcResultData(id: id, result: ["list": nasUsersState]))
        case "add_user":
            nasUsersState.append(["name": params["name"] ?? "", "password": params["password"] ?? ""])
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_user_pwd":
            let uname = params["name"] as? String ?? ""
            if let idx = nasUsersState.firstIndex(where: { ($0["name"] as? String) == uname }) {
                nasUsersState[idx]["password"] = params["password"] ?? ""
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_user":
            if (params["all"] as? Int) == 1 || (params["all"] as? Bool) == true {
                nasUsersState.removeAll()
            } else if let uname = params["name"] as? String {
                nasUsersState.removeAll { ($0["name"] as? String) == uname }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_share_list":
            guard nasRunning else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: 1, message: "Unknown"))
            }
            return jsonResponse(rpcResultData(id: id, result: ["share": nasSharesState]))
        case "add_share":
            let sid = "\(nasNextShareID)"
            nasNextShareID += 1
            let path = params["file"] as? String ?? "/mnt/sda1/Public"
            let proto = params["proto"] as? String ?? "samba"
            let shareName = params["share_name"] as? String ?? "Public"
            let protoEntry: [String: Any] = [
                "name": proto,
                "share_name": shareName,
                "public": params["public"] ?? 1,
                "public_readonly": params["public_readonly"] ?? 0,
                "enable": 1,
                "users": params["users"] ?? []
            ]
            nasSharesState.append([
                "share_id": sid,
                "n": path,
                "file_ok": 1,
                "protos": [protoEntry]
            ])
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_share":
            let targetID = (params["share_id"]).map { "\($0)" } ?? ""
            let proto = params["proto"] as? String ?? "samba"
            if let idx = nasSharesState.firstIndex(where: { ($0["share_id"]).map({ "\($0)" }) == targetID }) {
                var protos = (nasSharesState[idx]["protos"] as? [[String: Any]]) ?? []
                let updatedProto: [String: Any] = [
                    "name": proto,
                    "share_name": params["share_name"] ?? "Public",
                    "public": params["public"] ?? 1,
                    "public_readonly": params["public_readonly"] ?? 0,
                    "enable": 1,
                    "users": params["users"] ?? []
                ]
                if let pidx = protos.firstIndex(where: { ($0["name"] as? String) == proto }) {
                    protos[pidx] = updatedProto
                } else {
                    protos.append(updatedProto)
                }
                nasSharesState[idx]["protos"] = protos
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_share":
            if (params["all"] as? Int) == 1 || (params["all"] as? Bool) == true {
                nasSharesState.removeAll()
            } else if let targetID = params["share_id"].map({ "\($0)" }) {
                nasSharesState.removeAll { ($0["share_id"]).map({ "\($0)" }) == targetID }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handlePluginsRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_repository_status":
            return jsonResponse(rpcResultData(id: id, result: pluginsRepoStatusState))
        case "update_repository":
            pluginsRepoStatusState["status"] = 0
            pluginsRepoStatusState["time_last_update"] = 1795668267
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: pluginsConfigState))
        case "set_config":
            if let src = params["source"] {
                pluginsConfigState["source"] = src
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_list":
            guard let statusInt = params["status"] as? Int, (0...4).contains(statusInt) else {
                return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32602, message: "Invalid params"))
            }
            let filtered = statusInt == 4
                ? pluginsPackages
                : pluginsPackages.filter { ($0["status"] as? Int) == statusInt }
            return jsonResponse(rpcResultData(id: id, result: ["packages": filtered, "count_search": filtered.count]))
        case "get_package_info":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.pluginsPackageInfo)))
        case "install_package":
            let names = (params["name"] as? [String]) ?? []
            for i in pluginsPackages.indices where names.contains(packageName(pluginsPackages[i])) {
                pluginsPackages[i]["status"] = 1
            }
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.pluginsActionSuccess)))
        case "remove_package":
            let name = params["name"] as? String ?? ""
            for i in pluginsPackages.indices where packageName(pluginsPackages[i]) == name {
                pluginsPackages[i]["status"] = 0
            }
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.pluginsActionSuccess)))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func packageName(_ item: [String: Any]) -> String {
        (item["name"] as? String) ?? ""
    }

    private func handleMomoRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: momoStatusState))
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: momoConfigState))
        case "set_config":
            if let settings = params["settings"] { momoConfigState["settings"] = settings }
            if let rules = params["rules"] { momoConfigState["rules"] = rules }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_hints":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoHints)))
        case "get_dashboard":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoDashboard)))
        case "update_dashboard", "select_proxy", "set_clash_mode", "save_subscription", "update_subscription",
             "delete_subscription", "reorder_subscriptions", "save_profile", "delete_profile", "clear_log":
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_proxies":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoProxies)))
        case "test_proxy":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoTestProxy)))
        case "get_profile", "debug", "get_log":
            return jsonResponse(rpcResultData(id: id, result: MT3600BEFixtures.jsonObject(MT3600BEFixtures.momoTextOK)))
        case "rename_profile":
            return jsonResponse(rpcResultData(id: id, result: ["name": params["new_name"] ?? "renamed.yaml"]))
        case "prepare_download":
            let path = "/tmp/momo_export.yaml"
            _downloadFiles[path] = Data("port: 7890\n".utf8)
            return jsonResponse(rpcResultData(id: id, result: ["path": path]))
        case "service":
            let action = params["action"] as? String ?? "restart"
            if action == "stop" { momoStatusState["running"] = false }
            else { momoStatusState["running"] = true }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleAvahiRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: avahiStatusState))
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: avahiConfigState))
        case "set_config":
            if let settings = params["settings"] { avahiConfigState["settings"] = settings }
            return jsonResponse(rpcResultData(id: id, result: ["revision": "rev2", "stopped": false]))
        case "get_logs":
            return jsonResponse(rpcResultData(id: id, result: ["text": "avahi-daemon[101]: Server startup complete."]))
        case "service":
            let action = params["action"] as? String ?? "restart"
            if action == "stop" { avahiStatusState["running"] = false }
            else { avahiStatusState["running"] = true }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "umdns_enable", "umdns_disable":
            return jsonResponse(rpcResultData(id: id, result: ["missing": false]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleUDPRelayRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_status":
            return jsonResponse(rpcResultData(id: id, result: udpRelayStatusState))
        case "get_config":
            return jsonResponse(rpcResultData(id: id, result: udpRelayConfigState))
        case "set_config":
            if let settings = params["settings"] { udpRelayConfigState["settings"] = settings }
            return jsonResponse(rpcResultData(id: id, result: ["revision": "rev2", "applied": true]))
        case "reset":
            udpRelayConfigState = MT3600BEFixtures.jsonObject(MT3600BEFixtures.udpRelayConfig)
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_logs":
            return jsonResponse(rpcResultData(id: id, result: ["text": "udp-discovery-relay: forwarding 53317"]))
        case "service":
            let action = params["action"] as? String ?? "restart"
            if action == "stop" { udpRelayStatusState["running"] = false }
            else { udpRelayStatusState["running"] = true }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleVLANSubnetRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_subnets":
            return jsonResponse(rpcResultData(id: id, result: vlanSubnetsState))
        case "get_wan_info":
            return jsonResponse(rpcResultData(id: id, result: vlanWANInfoState))
        case "set_fixed_subnet":
            let displayName = params["display_name"] as? String ?? "main"
            var subnets = (vlanSubnetsState["subnets"] as? [[String: Any]]) ?? []
            if let idx = subnets.firstIndex(where: { ($0["display_name"] as? String) == displayName }) {
                for (k, v) in params { subnets[idx][k] = v }
                vlanSubnetsState["subnets"] = subnets
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "add_custom_subnet":
            var subnets = (vlanSubnetsState["subnets"] as? [[String: Any]]) ?? []
            var item = params
            item["display_name"] = params["name"] ?? "vlan\(subnets.count + 1)"
            item["enabled"] = true
            subnets.append(item)
            vlanSubnetsState["subnets"] = subnets
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "update_custom_subnet":
            let name = params["name"] as? String ?? ""
            var subnets = (vlanSubnetsState["subnets"] as? [[String: Any]]) ?? []
            guard let idx = subnets.firstIndex(where: { ($0["name"] as? String) == name }) else {
                return jsonResponse(rpcResultData(id: id, result: ["err_code": -20, "err_msg": "Subnet not found"]))
            }
            for (k, v) in params { subnets[idx][k] = v }
            vlanSubnetsState["subnets"] = subnets
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_custom_subnet":
            let name = params["name"] as? String ?? ""
            if ["main", "guest", "iot"].contains(name) {
                return jsonResponse(rpcResultData(id: id, result: ["err_code": -17, "err_msg": "Fixed subnet cannot be deleted"]))
            }
            var subnets = (vlanSubnetsState["subnets"] as? [[String: Any]]) ?? []
            subnets.removeAll { ($0["name"] as? String) == name }
            vlanSubnetsState["subnets"] = subnets
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_static_bind_list":
            return jsonResponse(rpcResultData(id: id, result: ["static_bind_list": staticBinds]))
        case "add_static_bind":
            staticBinds.append(params)
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "set_static_bind":
            let mac = (params["mac"] as? String ?? "").uppercased()
            if let idx = staticBinds.firstIndex(where: { (($0["mac"] as? String)?.uppercased()) == mac }) {
                for (k, v) in params { staticBinds[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_static_bind":
            if let mode = params["mode"] as? Int, mode == 1 {
                staticBinds.removeAll()
            } else if let mac = (params["mac"] as? String)?.uppercased() {
                staticBinds.removeAll { (($0["mac"] as? String)?.uppercased()) == mac }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    private func handleSetPortConfig(id: Int, params: [String: Any]) -> MockHTTPOutcome {
        let portName = params["name"] as? String ?? ""
        let mode = params["mode"] as? String ?? "lan"

        if var ports = portsConfigState["ports"] as? [[String: Any]],
           let idx = ports.firstIndex(where: { ($0["name"] as? String) == portName }) {
            ports[idx]["mode"] = mode
            if let mac = params["macaddr"] { ports[idx]["macaddr"] = mac }
            portsConfigState["ports"] = ports
        }
        if var statuses = portsStatusState["ports"] as? [[String: Any]],
           let idx = statuses.firstIndex(where: { ($0["name"] as? String) == portName }) {
            statuses[idx]["mode"] = mode
            if let pvid = params["pvid"] { statuses[idx]["pvid"] = pvid }
            if let vlanMode = params["vlan_mode"] { statuses[idx]["vlan_mode"] = vlanMode }
            if let trunk = params["trunk_tag"] { statuses[idx]["trunk_tag"] = trunk }
            portsStatusState["ports"] = statuses
        }

        if portName == "secondwan" {
            // Pairwise T3-02: switching secondwan between lan <-> wan updates kmwan & vlan_port_bindings
            var bindings = (vlanSubnetsState["vlan_port_bindings"] as? [[String: Any]]) ?? []
            if mode == "wan" {
                for i in bindings.indices {
                    var bound = (bindings[i]["bind_ports"] as? [String]) ?? []
                    bound.removeAll { $0 == "secondwan" }
                    bindings[i]["bind_ports"] = bound
                }
                if var kmIfaces = kmwanStatusState["interfaces"] as? [[String: Any]],
                   let idx = kmIfaces.firstIndex(where: { ($0["interface"] as? String) == "secondwan" }) {
                    kmIfaces[idx]["status_v4"] = 0
                    kmIfaces[idx]["status_v6"] = 0
                    kmwanStatusState["interfaces"] = kmIfaces
                }
            } else {
                if !bindings.isEmpty {
                    var bound = (bindings[0]["bind_ports"] as? [String]) ?? []
                    if !bound.contains("secondwan") { bound.append("secondwan") }
                    bindings[0]["bind_ports"] = bound
                }
                if var kmIfaces = kmwanStatusState["interfaces"] as? [[String: Any]],
                   let idx = kmIfaces.firstIndex(where: { ($0["interface"] as? String) == "secondwan" }) {
                    kmIfaces[idx]["status_v4"] = 2
                    kmIfaces[idx]["status_v6"] = 2
                    kmwanStatusState["interfaces"] = kmIfaces
                }
            }
            vlanSubnetsState["vlan_port_bindings"] = bindings
        }
        return jsonResponse(rpcResultData(id: id, result: [:]))
    }

    private func handleFirewallRPC(id: Int, method: String, params: [String: Any]) -> MockHTTPOutcome {
        switch method {
        case "get_dmz":
            return jsonResponse(rpcResultData(id: id, result: firewallDMZState))
        case "set_dmz":
            firewallDMZState = params
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_zone_list":
            return jsonResponse(rpcResultData(id: id, result: firewallZoneListState))
        case "get_port_forward_list":
            return jsonResponse(rpcResultData(id: id, result: ["res": firewallPortForwards]))
        case "add_port_forward":
            let fid = "pf\(firewallNextPFID)"
            firewallNextPFID += 1
            var item = params
            item["id"] = fid
            firewallPortForwards.append(item)
            return jsonResponse(rpcResultData(id: id, result: ["id": fid]))
        case "set_port_forward":
            let fid = (params["id"]).map { "\($0)" } ?? ""
            if let idx = firewallPortForwards.firstIndex(where: { ($0["id"]).map({ "\($0)" }) == fid }) {
                for (k, v) in params { firewallPortForwards[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_port_forward":
            if (params["all"] as? Bool) == true {
                firewallPortForwards.removeAll()
            } else if let fid = params["id"].map({ "\($0)" }) {
                firewallPortForwards.removeAll { ($0["id"]).map({ "\($0)" }) == fid }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "order_port_forward":
            let ids = ((params["id_list"] as? [Any]) ?? []).map { "\($0)" }
            let byID = Dictionary(firewallPortForwards.compactMap { r in r["id"].map { ("\($0)", r) } }, uniquingKeysWith: { a, _ in a })
            let reordered = ids.compactMap { byID[$0] }
            if !reordered.isEmpty { firewallPortForwards = reordered }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_acl_zone_list":
            return jsonResponse(rpcResultData(id: id, result: firewallACLZoneListState))
        case "get_acl_rule_list":
            return jsonResponse(rpcResultData(id: id, result: firewallACLRules))
        case "add_acl_rule":
            let aid = "acl\(firewallNextACLID)"
            firewallNextACLID += 1
            var item = params
            item["id"] = aid
            firewallACLRules.append(item)
            return jsonResponse(rpcResultData(id: id, result: ["id": aid]))
        case "edit_acl_rule":
            let aid = (params["id"]).map { "\($0)" } ?? ""
            if let idx = firewallACLRules.firstIndex(where: { ($0["id"]).map({ "\($0)" }) == aid }) {
                for (k, v) in params { firewallACLRules[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "delete_acl_rule":
            if (params["all"] as? Bool) == true {
                firewallACLRules.removeAll()
            } else if let aid = params["id"].map({ "\($0)" }) {
                firewallACLRules.removeAll { ($0["id"]).map({ "\($0)" }) == aid }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "order_acl_rule":
            let ids = ((params["id_list"] as? [Any]) ?? []).map { "\($0)" }
            let byID = Dictionary(firewallACLRules.compactMap { r in r["id"].map { ("\($0)", r) } }, uniquingKeysWith: { a, _ in a })
            let reordered = ids.compactMap { byID[$0] }
            if !reordered.isEmpty { firewallACLRules = reordered }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_rule_list":
            return jsonResponse(rpcResultData(id: id, result: ["res": firewallOpenPortRules]))
        case "add_rule":
            let rid = "open\(firewallNextOpenPortID)"
            firewallNextOpenPortID += 1
            var item = params
            item["id"] = rid
            firewallOpenPortRules.append(item)
            return jsonResponse(rpcResultData(id: id, result: ["id": rid]))
        case "set_rule":
            let rid = (params["id"]).map { "\($0)" } ?? ""
            if let idx = firewallOpenPortRules.firstIndex(where: { ($0["id"]).map({ "\($0)" }) == rid }) {
                for (k, v) in params { firewallOpenPortRules[idx][k] = v }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "remove_rule":
            if (params["all"] as? Bool) == true {
                firewallOpenPortRules.removeAll()
            } else if let rid = params["id"].map({ "\($0)" }) {
                firewallOpenPortRules.removeAll { ($0["id"]).map({ "\($0)" }) == rid }
            }
            return jsonResponse(rpcResultData(id: id, result: [:]))
        case "get_wan_access":
            return jsonResponse(rpcResultData(id: id, result: firewallWANAccessState))
        case "set_wan_access":
            firewallWANAccessState = params
            return jsonResponse(rpcResultData(id: id, result: [:]))
        default:
            return jsonResponse(MT3600BEFixtures.rpcErrorEnvelope(id: id, code: -32601, message: "Method not found"))
        }
    }

    // MARK: - /upload, /download, /control/stats*, /cgi-bin/luci/

    private func handleUploadRequest(_ request: URLRequest) -> MockHTTPOutcome {
        if let injectedStatus = _injectedUploadHTTPStatus {
            return .response(
                statusCode: injectedStatus,
                headers: ["Content-Type": "application/json"],
                body: Data(#"{"err_code":\#(injectedStatus),"err_msg":"Upload rejected"}"#.utf8)
            )
        }

        let contentType = request.value(forHTTPHeaderField: "Content-Type") ?? ""
        guard let boundaryRange = contentType.range(of: "boundary=") else {
            return .response(statusCode: 400, headers: ["Content-Type": "text/plain"], body: Data("Missing boundary".utf8))
        }
        let boundary = String(contentType[boundaryRange.upperBound...])
            .trimmingCharacters(in: CharacterSet(charactersIn: "\" "))
        let body = HarnessMockURLProtocol.readBody(from: request)
        let parts = parseMultipartParts(body: body, boundary: boundary)

        let sid = parts["sid"].flatMap { String(data: $0, encoding: .utf8) } ?? ""
        guard !sid.isEmpty, _activeSIDs.contains(sid) else {
            return .response(statusCode: 403, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcErrorEnvelope(id: 0, code: -32000, message: "Access denied"))
        }
        guard let remotePathData = parts["path"],
              let remotePath = String(data: remotePathData, encoding: .utf8),
              !remotePath.isEmpty,
              let fileData = parts["file"]
        else {
            return .response(statusCode: 400, headers: ["Content-Type": "text/plain"], body: Data("Invalid multipart fields".utf8))
        }

        _uploadedFiles[remotePath] = fileData
        return .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: Data(#"{"code":0}"#.utf8))
    }

    private func handleDownloadRequest(_ request: URLRequest) -> MockHTTPOutcome {
        let body = HarnessMockURLProtocol.readBody(from: request)
        let fields = parseFormURLEncoded(body: body)
        let sid = fields["sid"] ?? ""
        guard !sid.isEmpty, _activeSIDs.contains(sid) else {
            return .response(statusCode: 403, headers: ["Content-Type": "application/json"], body: MT3600BEFixtures.rpcErrorEnvelope(id: 0, code: -32000, message: "Access denied"))
        }

        let remotePath = fields["path"] ?? ""
        guard let fileData = _downloadFiles[remotePath] else {
            return .response(statusCode: 404, headers: ["Content-Type": "text/plain"], body: Data("Not Found".utf8))
        }
        if fields["delete"] == "1" {
            _downloadFiles.removeValue(forKey: remotePath)
        }
        return .response(
            statusCode: 200,
            headers: ["Content-Type": "application/octet-stream"],
            body: fileData
        )
    }

    private func handleAdGuardStatsRequest(url: URL, isInfo: Bool) -> MockHTTPOutcome {
        let adguardEnabled = (adguardConfigState["enabled"] as? Bool) ?? false
        guard adguardEnabled && !_forceAdGuardStats502 else {
            return .response(
                statusCode: 502,
                headers: ["Content-Type": "text/html"],
                body: Data(MT3600BEFixtures.adguardStatsHTTP502Body.utf8)
            )
        }
        _ = url
        let payload = isInfo ? MT3600BEFixtures.adguardStatsInfo : MT3600BEFixtures.adguardStats
        return .response(
            statusCode: 200,
            headers: ["Content-Type": "application/json"],
            body: Data(payload.utf8)
        )
    }

    private func handleLuCILoginRequest(_ request: URLRequest, url: URL) -> MockHTTPOutcome {
        let isHTTPS = url.scheme?.lowercased() == "https"
        let expectedPort = isHTTPS
            ? (localAccessState["luci_https_port"] as? Int ?? 8443)
            : (localAccessState["luci_http_port"] as? Int ?? 8080)
        if let actualPort = url.port, actualPort != expectedPort {
            return .failure(URLError(.cannotConnectToHost))
        }

        if _luciShouldReturnHTTP500 || _luciStatus != 2 {
            return .response(
                statusCode: 500,
                headers: ["Content-Type": "text/plain"],
                body: Data("Failed to load template 'themes/bootstrap/header'".utf8)
            )
        }

        let fields = parseFormURLEncoded(body: HarnessMockURLProtocol.readBody(from: request))
        let user = fields["luci_username"] ?? ""
        let pass = fields["luci_password"] ?? ""
        guard !_luciAuthShouldFail, user == _validUsername, pass == _validPassword else {
            return .response(statusCode: 403, headers: ["Content-Type": "text/html"], body: Data("Forbidden".utf8))
        }

        let cookieName = isHTTPS ? "sysauth_https" : "sysauth_http"
        let secureAttr = isHTTPS ? "; Secure" : ""
        let cookieValue = "luci-sid-\(_loginCount + 1)"
        return .redirect(
            statusCode: 302,
            location: "/cgi-bin/luci/",
            headers: ["Set-Cookie": "\(cookieName)=\(cookieValue); path=/cgi-bin/luci/; HttpOnly\(secureAttr)"],
            downgradedMethod: "GET"
        )
    }

    // MARK: - Low-level Parsing & Serialization Utilities

    private func withLock<T>(_ body: () throws -> T) rethrows -> T {
        lock.lock()
        defer { lock.unlock() }
        return try body()
    }

    private func recordCall(
        id: Int,
        topLevelMethod: String,
        sid: String?,
        module: String,
        method: String,
        paramsObj: Any,
        timeout: TimeInterval
    ) {
        let paramsJSON: String
        if JSONSerialization.isValidJSONObject(paramsObj),
           let data = try? JSONSerialization.data(withJSONObject: paramsObj, options: [.sortedKeys]),
           let str = String(data: data, encoding: .utf8) {
            paramsJSON = str
        } else {
            paramsJSON = "{}"
        }
        _recordedRPCCalls.append(
            RecordedRPCCall(
                id: id,
                topLevelMethod: topLevelMethod,
                sid: sid,
                module: module,
                method: method,
                paramsJSON: paramsJSON,
                timeoutInterval: timeout
            )
        )
    }

    private func jsonResponse(_ data: Data) -> MockHTTPOutcome {
        .response(statusCode: 200, headers: ["Content-Type": "application/json"], body: data)
    }

    private func rpcResultData(id: Int, result: Any) -> Data {
        let payload: [String: Any] = ["jsonrpc": "2.0", "id": id, "result": result]
        return (try? JSONSerialization.data(withJSONObject: payload)) ?? Data()
    }

    private func rpcNullData(id: Int) -> Data {
        Data(#"{"jsonrpc":"2.0","id":\#(id),"result":null}"#.utf8)
    }

    private func wrapRawOverride(_ raw: Data, id: Int) -> Data {
        if let obj = try? JSONSerialization.jsonObject(with: raw) as? [String: Any],
           obj["jsonrpc"] != nil {
            return raw
        }
        let rawString = String(decoding: raw, as: UTF8.self)
        return Data(#"{"jsonrpc":"2.0","id":\#(id),"result":\#(rawString)}"#.utf8)
    }

    private func parseFormURLEncoded(body: Data) -> [String: String] {
        let raw = String(decoding: body, as: UTF8.self)
        var result: [String: String] = [:]
        for pair in raw.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard let rawKey = parts.first else { continue }
            let key = String(rawKey).replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? String(rawKey)
            let rawVal = parts.count > 1 ? String(parts[1]) : ""
            let val = rawVal.replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? rawVal
            result[key] = val
        }
        return result
    }

    private func parseMultipartParts(body: Data, boundary: String) -> [String: Data] {
        let boundaryMarker = Data("--\(boundary)".utf8)
        let headerBodySeparator = Data("\r\n\r\n".utf8)
        let crlf = Data("\r\n".utf8)
        var result: [String: Data] = [:]

        var searchStart = body.startIndex
        var partRanges: [Range<Data.Index>] = []
        while let found = body.range(of: boundaryMarker, in: searchStart..<body.endIndex) {
            if searchStart > body.startIndex {
                partRanges.append(searchStart..<found.lowerBound)
            }
            searchStart = found.upperBound
        }

        for range in partRanges {
            var partData = body[range]
            if partData.starts(with: crlf) {
                partData = partData.dropFirst(2)
            }
            if partData.starts(with: Data("--".utf8)) {
                continue
            }
            guard let sepRange = partData.range(of: headerBodySeparator) else { continue }
            let headerData = partData[partData.startIndex..<sepRange.lowerBound]
            var content = Data(partData[sepRange.upperBound..<partData.endIndex])
            if content.suffix(2) == crlf {
                content.removeLast(2)
            }
            let headerStr = String(decoding: headerData, as: UTF8.self)
            if let nameStart = headerStr.range(of: "name=\""),
               let nameEnd = headerStr.range(of: "\"", range: nameStart.upperBound..<headerStr.endIndex) {
                let fieldName = String(headerStr[nameStart.upperBound..<nameEnd.lowerBound])
                result[fieldName] = content
            }
        }
        return result
    }
}
