import SwiftUI
import UniformTypeIdentifiers

struct FirmwareUpgradeView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var showFirmwareFileImporter = false
    @State private var showLocalInstallConfirmation = false
    @State private var showOnlineUpgradeConfirmation = false

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingUpgrade && !viewModel.hasLoadedUpgrade,
            errorMessage: viewModel.hasLoadedUpgrade ? nil : viewModel.upgradeErrorMessage,
            loadingMessage: L10n.System.Upgrade.loadingFirmwareUpgradeInfo,
            retryAction: { await viewModel.loadUpgradeState() }
        ) {
            PageScrollContainer(maxWidth: .standard, spacing: 18) {
                autoUpgradeCard
                onlineUpgradeCard
                localUpgradeCard
                dpiLibraryCard
            }
        }
        .navigationTitle(L10n.Common.firmwareUpgrade)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                ToolbarRefreshControls(isRefreshing: viewModel.isLoadingUpgrade) {
                    await viewModel.loadUpgradeState()
                }
            }
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            await viewModel.loadUpgradeState()
        }
        .onDisappear {
            viewModel.stopUpgradePolling()
            if !appViewModel.isAwaitingRebootRecovery {
                viewModel.stopPingPolling()
            }
        }
        .fileImporter(
            isPresented: $showFirmwareFileImporter,
            allowedContentTypes: [.data, .item],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                Task {
                    await viewModel.uploadAndCheckLocalFirmware(fileURL: url)
                }
            case .failure(let error):
                viewModel.toastManager.showError(L10n.System.Upgrade.failedToSelectFirmwareFile(error.localizedDescription))
            }
        }
        .confirmationDialog(
            L10n.System.Upgrade.flashLocalFirmware,
            isPresented: $showLocalInstallConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.System.Upgrade.startUpgradeReboot, role: .destructive) {
                Task {
                    await viewModel.startLocalUpgrade(
                        keepConfig: viewModel.localUpgradeKeepConfig,
                        keepPackage: viewModel.localUpgradeKeepPackage
                    )
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Upgrade.doNotPowerOffWhile)
        }
        .confirmationDialog(
            L10n.System.Upgrade.performOnlineFirmwareUpgrade,
            isPresented: $showOnlineUpgradeConfirmation,
            titleVisibility: .visible
        ) {
            Button(L10n.System.Upgrade.downloadUpgrade, role: .destructive) {
                Task {
                    await viewModel.startOnlineUpgrade(
                        keepConfig: viewModel.onlineUpgradeKeepConfig,
                        keepPackage: viewModel.onlineUpgradeKeepPackage
                    )
                }
            }
            Button(L10n.Common.cancel, role: .cancel) {}
        } message: {
            Text(L10n.System.Upgrade.onlineUpgradeWillDownloadVerify)
        }
    }

    private var reloadTrigger: SystemAdminReloadTrigger {
        SystemAdminReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo,
            hasUSBPowerPlugin: appViewModel.hasUSBPowerPlugin
        )
    }

    private var autoUpgradeCard: some View {
        let hasFirmwareInfo = appViewModel.systemInfo?.firmwareVersion != nil
            || !(appViewModel.systemInfo?.firmwareType?.isEmpty ?? true)
            || !(appViewModel.systemInfo?.firmwareDate?.isEmpty ?? true)

        return SectionCardView(
            title: L10n.System.Upgrade.autoUpdateCheck,
            systemImage: "arrow.triangle.2.circlepath",
            subtitle: L10n.System.Upgrade.periodicallyCheckGlInetServers,
            showsContent: hasFirmwareInfo,
            headerAccessory: {
                HStack(spacing: 8) {
                    if viewModel.isSavingUpgradeConfig {
                        ProgressView()
                            .controlSize(.small)
                    }
                    Toggle(
                        L10n.System.Upgrade.autoCheckFirmwareUpdates,
                        isOn: Binding(
                            get: { viewModel.upgradeAutoCheckDraft },
                            set: { newValue in
                                Task {
                                    await viewModel.saveUpgradeAutoCheck(newValue)
                                }
                            }
                        )
                    )
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .disabled(viewModel.isSavingUpgradeConfig)
                }
            }
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let current = appViewModel.systemInfo?.firmwareVersion {
                    KeyValueRow(label: L10n.System.Upgrade.currentFirmwareVersion, value: current, monospaced: true)
                }
                if let type = appViewModel.systemInfo?.firmwareType, !type.isEmpty {
                    KeyValueRow(label: L10n.System.Upgrade.firmwareType, value: type)
                }
                if let date = appViewModel.systemInfo?.firmwareDate, !date.isEmpty {
                    KeyValueRow(label: L10n.Common.buildDate, value: date, monospaced: true)
                }
            }
        }
    }

    private var onlineUpgradeCard: some View {
        SectionCardView(
            title: L10n.System.Upgrade.onlineFirmwareUpgrade,
            systemImage: "icloud.and.arrow.down",
            subtitle: L10n.System.Upgrade.checkDownloadLatestFirmwareGl
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        Task { await viewModel.checkFirmwareOnline() }
                    } label: {
                        HStack(spacing: 6) {
                            if viewModel.isCheckingOnlineFirmware {
                                ProgressView().controlSize(.small)
                            }
                            Text(viewModel.isCheckingOnlineFirmware ? L10n.Common.checking : L10n.System.Upgrade.checkForUpdates)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.isCheckingOnlineFirmware || viewModel.isOnlineUpgrading)

                    if viewModel.hasCheckedOnline && viewModel.onlineCheckResult?.hasNewVersion != true {
                        StatusBadgeView(text: L10n.Common.upToDate, tone: .positive, systemImage: "checkmark.circle")
                    }
                }

                if let online = viewModel.onlineCheckResult, online.hasNewVersion {
                    Divider()
                    KeyValueRow(label: L10n.System.Upgrade.newVersionAvailable, value: online.versionNew ?? "--", monospaced: true)
                    if let type = online.newFirmwareType, !type.isEmpty {
                        KeyValueRow(label: L10n.System.Upgrade.releaseType, value: type)
                    }
                    if let note = online.preferredReleaseNote {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    Toggle(L10n.System.Upgrade.keepCurrentSettings, isOn: $viewModel.onlineUpgradeKeepConfig)
                        .toggleStyle(.switch)
                    Toggle(L10n.System.Upgrade.keepInstalledOpkgPackages, isOn: $viewModel.onlineUpgradeKeepPackage)
                        .toggleStyle(.switch)

                    HStack {
                        Spacer()

                        if viewModel.isOnlineUpgrading {
                            Button(L10n.System.Upgrade.cancelDownload, role: .destructive) {
                                Task { await viewModel.cancelOnlineUpgrade() }
                            }
                            .buttonStyle(.bordered)
                        }

                        Button(L10n.System.Upgrade.startOnlineUpgrade) {
                            showOnlineUpgradeConfirmation = true
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isOnlineUpgrading)
                    }
                }

                if let status = viewModel.onlineUpgradeStatus {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(status.statusDescription)
                            .font(.callout)
                        if let percent = status.percent {
                            ProgressView(value: Double(max(0, min(100, percent))) / 100.0)
                        } else if viewModel.isOnlineUpgrading {
                            ProgressView()
                        }
                    }
                }

                if viewModel.onlineUpgradeNeedsReboot {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: L10n.System.Upgrade.insufficientRouterMemoryRebootDevice
                    )
                }
            }
        }
    }

    private var localUpgradeCard: some View {
        SectionCardView(
            title: L10n.System.Upgrade.localFirmwareUpgrade,
            systemImage: "doc.badge.arrow.up",
            subtitle: L10n.System.Upgrade.selectLocalImgBinTar
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    Button {
                        showFirmwareFileImporter = true
                    } label: {
                        Label(L10n.System.Upgrade.chooseFirmwareFile, systemImage: "folder")
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isUploadingLocalFirmware || viewModel.isCheckingLocalFirmware || viewModel.isStartingLocalUpgrade)

                    if let filename = viewModel.localSelectedFilename {
                        Text(filename)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }

                if viewModel.isUploadingLocalFirmware {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(L10n.System.Upgrade.uploadingFirmwareToRouter)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } else if viewModel.isCheckingLocalFirmware {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(L10n.System.Upgrade.verifyingFirmwareIntegrityPlatform)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if let check = viewModel.localCheckResult {
                    let status = check.checkStatus
                    Divider()

                    InlineBannerView(
                        tone: status == .pass ? .positive : (status.isWarning ? .warning : .critical),
                        title: "",
                        message: status.message
                    )

                    if let version = check.version, !version.isEmpty {
                        KeyValueRow(label: L10n.Common.firmwareVersion, value: version, monospaced: true)
                    }
                    if let firmwareType = check.firmwareType, !firmwareType.isEmpty {
                        KeyValueRow(label: L10n.System.Upgrade.firmwareType, value: firmwareType)
                    }
                    if let sha256 = check.sha256, !sha256.isEmpty {
                        KeyValueRow(label: "SHA-256", value: sha256, monospaced: true, copyable: true)
                    }
                    if let note = check.preferredReleaseNote {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                    }

                    if status.allowsInstall {
                        Toggle(L10n.System.Upgrade.keepCurrentSettings, isOn: $viewModel.localUpgradeKeepConfig)
                            .toggleStyle(.switch)
                        Toggle(L10n.System.Upgrade.keepInstalledPackages, isOn: $viewModel.localUpgradeKeepPackage)
                            .toggleStyle(.switch)

                        HStack {
                            Spacer()
                            Button {
                                showLocalInstallConfirmation = true
                            } label: {
                                if viewModel.isStartingLocalUpgrade {
                                    HStack(spacing: 6) {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text(L10n.System.Upgrade.startingUpgrade)
                                    }
                                } else {
                                    Text(L10n.System.Upgrade.installLocalFirmware)
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(viewModel.isStartingLocalUpgrade)
                        }
                    }
                }

                if viewModel.isWaitingForRebootRecovery {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small)
                        Text(L10n.System.Upgrade.flashingFirmwareWaitingRouterCome)
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                } else if viewModel.rebootRecoverySucceeded {
                    InlineBannerView(
                        tone: .positive,
                        title: "",
                        message: L10n.System.Upgrade.routerRebootedBackOnline
                    )
                } else if let timeoutMsg = viewModel.rebootRecoveryTimeoutMessage {
                    InlineBannerView(
                        tone: .warning,
                        title: "",
                        message: timeoutMsg
                    )
                }
            }
        }
    }

    private var dpiLibraryCard: some View {
        SectionCardView(
            title: L10n.System.Upgrade.dpiSignatureUpdate,
            systemImage: "shield.lefthalf.filled",
            subtitle: L10n.System.Upgrade.deepPacketInspectionSignatureDatabase
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if let dpi = viewModel.dpiConfig {
                    KeyValueRow(label: L10n.Common.currentSignatureVersion, value: dpi.libVersion.isEmpty ? "--" : dpi.libVersion, monospaced: true)
                    KeyValueRow(label: L10n.System.Upgrade.otaClientVersion, value: dpi.otaVersion.isEmpty ? "--" : dpi.otaVersion, monospaced: true)
                } else {
                    Text(L10n.System.Upgrade.dpiSignatureDatabaseVersionNot)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let check = viewModel.dpiCheckResult {
                    if check.upgradeAvailable {
                        StatusBadgeView(
                            text: L10n.System.Upgrade.updateTo(check.libNewVersion),
                            tone: .accent,
                            systemImage: "arrow.down.circle"
                        )
                    } else {
                        StatusBadgeView(
                            text: L10n.System.Upgrade.signatureDatabaseUpDate,
                            tone: .positive,
                            systemImage: "checkmark.circle"
                        )
                    }
                }

                HStack(spacing: 12) {
                    Spacer()

                    Button {
                        Task { await viewModel.checkDPILibUpgrade() }
                    } label: {
                        HStack(spacing: 6) {
                            if viewModel.isCheckingDPI {
                                ProgressView().controlSize(.small)
                            }
                            Text(viewModel.isCheckingDPI ? L10n.Common.checking : L10n.System.Upgrade.checkSignatureUpdates)
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(viewModel.isCheckingDPI || viewModel.isUpgradingDPI)

                    if viewModel.dpiCheckResult?.upgradeAvailable == true {
                        Button {
                            Task { await viewModel.upgradeDPILib() }
                        } label: {
                            HStack(spacing: 6) {
                                if viewModel.isUpgradingDPI {
                                    ProgressView().controlSize(.small)
                                }
                                Text(viewModel.isUpgradingDPI ? L10n.System.Upgrade.updating : L10n.System.Upgrade.updateSignaturesNow)
                            }
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(viewModel.isUpgradingDPI)
                    }
                }
            }
        }
    }
}
