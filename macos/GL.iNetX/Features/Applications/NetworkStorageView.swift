import AppKit
import SwiftUI

private enum NASSectionTab: String, CaseIterable, Identifiable {
    case protocols = "文件服务"
    case shares = "共享文件夹"
    case users = "用户管理"

    var id: String { rawValue }
}

struct NetworkStorageView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: ApplicationsViewModel

    @State private var selectedTab: NASSectionTab = .protocols

    // Protocol draft state
    @State private var draftProtos: [NASProtoConfigItem] = []
    @State private var portTexts: [String: String] = [:]

    // Disk eject confirmation
    @State private var diskToEject: NASDiskPartition?

    // Media directory picker sheet
    private struct MediaDirProtoRoute: Identifiable {
        let id: String
        let initialPath: String
    }

    @State private var mediaDirProtoRoute: MediaDirProtoRoute?

    // User CRUD sheet / delete confirmation
    @State private var userSheetMode: NASUserSheetMode?
    @State private var userToDelete: NASUserItem?
    @State private var showRemoveAllUsersAlert: Bool = false

    // Share CRUD sheet / link sheet / delete confirmation
    @State private var shareSheetMode: NASShareSheetMode?
    @State private var shareLinkItem: NASShareFlatItem?
    @State private var shareToDelete: NASShareFlatItem?
    @State private var showRemoveAllSharesAlert: Bool = false

    private var storageModule: String {
        appViewModel.storageModuleName
    }

    private var reloadTrigger: AppsReloadTrigger {
        AppsReloadTrigger(
            connectionState: appViewModel.connectionState,
            systemInfo: appViewModel.systemInfo
        )
    }

    private var hasUnsavedProtoChanges: Bool {
        guard draftProtos.count == viewModel.nasProtos.count else { return true }
        for (draft, original) in zip(draftProtos, viewModel.nasProtos) {
            if draft != original { return true }
            if let portText = portTexts[draft.name],
               let originalPort = original.port,
               portText.trimmingCharacters(in: .whitespacesAndNewlines) != String(originalPort) {
                return true
            }
        }
        return false
    }

    private var hasProtoValidationError: Bool {
        for proto in draftProtos where proto.enable {
            if proto.port != nil {
                let portText = portTexts[proto.name] ?? String(proto.port ?? 0)
                guard let parsed = AppsValidation.parsePort(portText) else {
                    return true
                }
                if proto.name.lowercased() == "webdav",
                   AppsValidation.validateWebDAVPort(parsed, enabled: true) != nil {
                    return true
                }
            }
        }
        return false
    }

    var body: some View {
        LoadingStateView(
            isLoading: viewModel.isLoadingNAS && !viewModel.hasLoadedNAS,
            errorMessage: viewModel.hasLoadedNAS ? nil : viewModel.nasErrorMessage,
            loadingMessage: "正在加载网络存储 (\(storageModule))...",
            retryAction: { await viewModel.loadNAS(module: storageModule) }
        ) {
            PageScrollContainer(maxWidth: .wide, spacing: 18) {
                diskCard

                if !viewModel.nasServiceRunning {
                    stoppedServiceCard
                } else {
                    nasManagementSection
                }
            }
        }
        .navigationTitle("网络存储")
        .toolbar {
            if viewModel.hasLoadedNAS && viewModel.nasServiceRunning {
                ToolbarItem(placement: .principal) {
                    ToolbarSegmentedPicker(
                        "管理模块",
                        selection: $selectedTab,
                        data: NASSectionTab.allCases,
                        title: \.rawValue
                    )
                }
            }

            ToolbarItemGroup(placement: .primaryAction) {
                if viewModel.hasLoadedNAS && viewModel.nasServiceRunning {
                    if selectedTab == .shares {
                        Button {
                            shareSheetMode = .create
                        } label: {
                            Label("添加共享", systemImage: "plus")
                        }
                        .disabled(viewModel.nasUniqueSharedFolderCount >= 10 || viewModel.nasShareSupportingProtos.isEmpty)
                    } else if selectedTab == .users {
                        Button {
                            userSheetMode = .create
                        } label: {
                            Label("添加用户", systemImage: "plus")
                        }
                    }
                }

                ToolbarRefreshControls(isRefreshing: viewModel.isRefreshingNAS) {
                    await viewModel.loadNAS(module: storageModule, isBackgroundRefresh: true)
                }
            }
        }
        .onAppear {
            viewModel.activateNASView()
        }
        .task(id: reloadTrigger) {
            if case .connecting = appViewModel.connectionState { return }
            viewModel.activateNASView()
            await viewModel.loadNAS(module: storageModule)
            syncProtoDrafts()
        }
        .onChange(of: viewModel.nasProtos) { oldValue, newValue in
            if draftProtos == oldValue || draftProtos.isEmpty {
                syncProtoDrafts()
            }
        }
        .onDisappear {
            viewModel.deactivateNASView()
        }
        .alert("确认安全弹出磁盘", isPresented: Binding(
            get: { diskToEject != nil },
            set: { if !$0 { diskToEject = nil } }
        )) {
            Button("取消", role: .cancel) { diskToEject = nil }
            Button("安全弹出", role: .destructive) {
                if let part = diskToEject {
                    diskToEject = nil
                    Task { await viewModel.ejectNASDisk(module: storageModule, devName: part.devName) }
                }
            }
        } message: {
            if let part = diskToEject {
                Text("确认安全弹出 \(part.label.isEmpty ? part.diskName : part.label) (\(part.devName))？请等待弹出完成后再拔出设备。")
            }
        }
        .alert("确认删除用户", isPresented: Binding(
            get: { userToDelete != nil },
            set: { if !$0 { userToDelete = nil } }
        )) {
            Button("取消", role: .cancel) { userToDelete = nil }
            Button("删除", role: .destructive) {
                if let user = userToDelete {
                    userToDelete = nil
                    Task { await viewModel.removeNASUser(module: storageModule, name: user.name) }
                }
            }
        } message: {
            if let user = userToDelete {
                Text("确定要删除存储用户 “\(user.name)” 吗？该用户的共享权限将被同步移除。")
            }
        }
        .alert("确认删除所有用户", isPresented: $showRemoveAllUsersAlert) {
            Button("取消", role: .cancel) {}
            Button("全部删除", role: .destructive) {
                Task { await viewModel.removeNASUser(module: storageModule, name: nil, removeAll: true) }
            }
        } message: {
            Text("确定要删除全部存储用户吗？私有共享目录将无法被访问。")
        }
        .alert("确认移除共享文件夹", isPresented: Binding(
            get: { shareToDelete != nil },
            set: { if !$0 { shareToDelete = nil } }
        )) {
            Button("取消", role: .cancel) { shareToDelete = nil }
            Button("移除", role: .destructive) {
                if let share = shareToDelete {
                    shareToDelete = nil
                    Task {
                        await viewModel.removeNASShare(
                            module: storageModule,
                            shareID: share.shareID,
                            proto: share.proto
                        )
                    }
                }
            }
        } message: {
            if let share = shareToDelete {
                Text("确认移除 \(share.displayProto) 共享 “\(share.shareName.isEmpty ? share.file : share.shareName)”？这不会删除磁盘中的原始文件。")
            }
        }
        .alert("确认移除所有共享", isPresented: $showRemoveAllSharesAlert) {
            Button("取消", role: .cancel) {}
            Button("全部移除", role: .destructive) {
                Task { await viewModel.removeNASShare(module: storageModule, removeAll: true) }
            }
        } message: {
            Text("确定要移除全部网络共享条目吗？不会删除磁盘数据。")
        }
        .sheet(item: $userSheetMode) { mode in
            NASUserEditorSheet(
                mode: mode,
                storageModule: storageModule,
                viewModel: viewModel
            )
        }
        .sheet(item: $shareSheetMode) { mode in
            NASShareEditorSheet(
                mode: mode,
                storageModule: storageModule,
                viewModel: viewModel
            )
        }
        .sheet(item: $shareLinkItem) { item in
            NASShareLinkSheet(
                item: item,
                host: viewModel.nasRouterHost,
                webDAVProto: viewModel.nasProtos.first { $0.name.lowercased() == "webdav" }
            )
        }
        .sheet(item: $mediaDirProtoRoute) { route in
            NASMediaDirectoryPickerSheet(
                initialPath: route.initialPath,
                storageModule: storageModule,
                viewModel: viewModel
            ) { chosenPath in
                if let idx = draftProtos.firstIndex(where: { $0.id == route.id }) {
                    draftProtos[idx].mediaDir = chosenPath
                }
            }
        }
    }

    // MARK: - Disk Card

    private var diskCard: some View {
        SectionCardView(
            title: "外部存储设备",
            systemImage: "externaldrive.connected.to.line.below",
            subtitle: "后端模块：\(storageModule) · 已连接分区 \(viewModel.nasDisks.flatMap(\.part).count) 个"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if viewModel.nasDiskCount == 0 || viewModel.nasDisks.flatMap(\.part).isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "externaldrive.badge.xmark")
                            .foregroundStyle(.secondary)
                        Text("未检测到已挂载的 USB 存储设备或 SD 卡。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                } else {
                    ForEach(viewModel.nasDisks) { disk in
                        ForEach(disk.part) { part in
                            HStack(spacing: 12) {
                                Image(systemName: disk.sdCard ? "sdcard" : "externaldrive")
                                    .font(.title3)
                                    .foregroundStyle(Color.accentColor)
                                    .frame(width: 24)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(part.label.isEmpty ? part.diskName : "\(part.label) (\(part.diskName))")
                                            .font(.callout.weight(.medium))
                                        StatusBadgeView(
                                            text: disk.sdCard ? "SD 卡" : "USB 设备",
                                            tone: .neutral
                                        )
                                        if !part.fsType.isEmpty {
                                            StatusBadgeView(
                                                text: part.fsType.uppercased(),
                                                tone: part.isFAT32 ? .warning : .accent
                                            )
                                        }
                                    }

                                    HStack(spacing: 10) {
                                        Text("可用 \(formatMB(part.freeSizeMB)) / 总计 \(formatMB(part.totalLenMB))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .monospacedDigit()
                                        if let mount = part.mountPath, !mount.isEmpty {
                                            Text("挂载：\(mount)")
                                                .font(.caption.monospaced())
                                                .foregroundStyle(.secondary)
                                        }
                                    }

                                    if part.isFAT32 {
                                        Text("提示：FAT32 文件系统不支持单文件超过 4 GB。")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                }

                                Spacer()

                                Button("安全弹出") {
                                    diskToEject = part
                                }
                                .buttonStyle(.bordered)
                                .disabled(viewModel.isEjectingNASDisk || part.devName.isEmpty)
                            }
                            .padding(.vertical, 4)

                            if part.id != disk.part.last?.id || disk.id != viewModel.nasDisks.last?.id {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Stopped NAS State

    private var stoppedServiceCard: some View {
        SectionCardView(
            title: "网络存储服务未启动",
            systemImage: "power.circle",
            subtitle: "当前 \(storageModule) 服务处于停止状态，协议、共享与用户接口暂不可读"
        ) {
            VStack(alignment: .leading, spacing: 14) {
                Text("请点击下方“启动服务”初始化网络存储守护进程，启动后即可配置 Samba / WebDAV / DLNA 协议、共享文件夹与访问账户。")
                    .font(.callout)
                    .foregroundStyle(.secondary)

                HStack {
                    Spacer()
                    SaveActionButton(
                        title: "启动服务",
                        savingTitle: "正在启动...",
                        isSaving: viewModel.isStartingNAS
                    ) {
                        await viewModel.startNAS(module: storageModule)
                    }
                }
            }
        }
    }

    // MARK: - Active NAS Management Tabs

    @ViewBuilder
    private var nasManagementSection: some View {
        switch selectedTab {
        case .protocols:
            protocolsTab
        case .shares:
            sharesTab
        case .users:
            usersTab
        }
    }

    // MARK: - Protocols Tab

    private var protocolsTab: some View {
        SectionCardView(
            title: "文件服务协议",
            systemImage: "server.rack",
            subtitle: "启用并配置 Samba、WebDAV、DLNA 等共享协议参数"
        ) {
            if draftProtos.isEmpty {
                Text("暂无可用的文件服务协议。")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach($draftProtos) { $proto in
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text(proto.displayName)
                                    .font(.headline)
                                StatusBadgeView(
                                    text: proto.enable ? "已启用" : "未启用",
                                    tone: proto.enable ? .positive : .neutral
                                )
                                Spacer()
                                Toggle("启用 \(proto.displayName)", isOn: $proto.enable)
                                    .labelsHidden()
                            }

                            if proto.enable {
                                if proto.wanAccess != nil {
                                    Toggle("允许从广域网 (WAN) 访问 \(proto.displayName)", isOn: Binding(
                                        get: { proto.wanAccess ?? false },
                                        set: { proto.wanAccess = $0 }
                                    ))
                                }

                                if proto.sslEnable != nil {
                                    HStack {
                                        Text("\(proto.displayName) 传输协议")
                                            .font(.callout)
                                        Spacer()
                                        Picker("传输协议", selection: Binding(
                                            get: { (proto.sslEnable ?? false) ? 1 : 0 },
                                            set: { proto.sslEnable = ($0 != 0) }
                                        )) {
                                            Text("HTTP").tag(0)
                                            Text("HTTPS").tag(1)
                                        }
                                        .labelsHidden()
                                        .frame(width: 140)
                                    }
                                    if proto.sslEnable == false {
                                        Text("提示：HTTP 明文传输存在窃听风险，建议在公网或不可信网络下使用 HTTPS。")
                                            .font(.caption)
                                            .foregroundStyle(.orange)
                                    }
                                }

                                if proto.port != nil {
                                    let portBinding = Binding<String>(
                                        get: { portTexts[proto.name] ?? String(proto.port ?? 0) },
                                        set: { portTexts[proto.name] = $0 }
                                    )
                                    HStack {
                                        Text("\(proto.displayName) 端口")
                                            .font(.callout)
                                        Spacer()
                                        TextField("1–65535", text: portBinding)
                                            .textFieldStyle(.roundedBorder)
                                            .font(.body.monospacedDigit())
                                            .frame(width: 140)
                                    }

                                    if let err = AppsValidation.validatePort(portBinding.wrappedValue, fieldName: "\(proto.displayName) 端口") {
                                        Text(err)
                                            .font(.caption)
                                            .foregroundStyle(.red)
                                    } else if proto.name.lowercased() == "webdav",
                                              let parsed = AppsValidation.parsePort(portBinding.wrappedValue),
                                              let blockedErr = AppsValidation.validateWebDAVPort(parsed, enabled: proto.enable) {
                                        Text(blockedErr)
                                            .font(.caption)
                                            .foregroundStyle(.red)
                                    }
                                }

                                if proto.anonymous != nil {
                                    Toggle("允许匿名访问", isOn: Binding(
                                        get: { proto.anonymous ?? false },
                                        set: { proto.anonymous = $0 }
                                    ))
                                }

                                if proto.supportsMediaDirectory {
                                    HStack {
                                        Text("媒体共享目录")
                                            .font(.callout)
                                        Spacer()
                                        Text((proto.mediaDir ?? "").isEmpty ? "未指定" : (proto.mediaDir ?? ""))
                                            .font(.callout.monospaced())
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Button("选择目录") {
                                            mediaDirProtoRoute = MediaDirProtoRoute(
                                                id: proto.id,
                                                initialPath: proto.mediaDir ?? ""
                                            )
                                        }
                                        .buttonStyle(.bordered)
                                        .disabled(viewModel.nasDiskCount == 0)
                                    }
                                }
                            }
                        }
                        .padding(12)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 10))
                    }

                    HStack {
                        Spacer()
                        SaveActionButton(
                            title: "应用",
                            savingTitle: "正在应用...",
                            isSaving: viewModel.isSavingNASProtos,
                            isDisabled: !hasUnsavedProtoChanges || hasProtoValidationError
                        ) {
                            await viewModel.saveNASProtoConfig(
                                module: storageModule,
                                protos: draftProtos,
                                portInputs: portTexts
                            )
                        }
                    }
                }
            }
        }
    }

    // MARK: - Shares Tab

    private var sharesTab: some View {
        SectionCardView(
            title: "共享文件夹",
            systemImage: "folder.badge.person.crop",
            subtitle: "已共享目录 \(viewModel.nasUniqueSharedFolderCount)/10 · 支持 Samba 与 WebDAV"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        shareSheetMode = .create
                    } label: {
                        Label("添加共享", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(viewModel.nasUniqueSharedFolderCount >= 10 || viewModel.nasShareSupportingProtos.isEmpty)

                    if viewModel.nasFlattenedShares.count >= 2 {
                        Button("全部移除", role: .destructive) {
                            showRemoveAllSharesAlert = true
                        }
                        .buttonStyle(.bordered)
                    }

                    Spacer()
                }

                if viewModel.nasUniqueSharedFolderCount >= 10 {
                    Text("已达到共享文件夹数量上限（10 个）。")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                let shares = viewModel.nasFlattenedShares
                let lastShareID = shares.last?.id
                if shares.isEmpty {
                    Text("尚未创建共享文件夹，点击“添加共享”可选择存储设备中的目录。")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    LazyVStack(alignment: .leading, spacing: 6) {
                        ForEach(shares) { share in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    HStack(spacing: 6) {
                                        StatusBadgeView(text: share.displayProto, tone: .accent)
                                        Text(share.shareName.isEmpty ? share.file : share.shareName)
                                            .font(.callout.weight(.semibold))
                                        if !share.fileOk {
                                            StatusBadgeView(text: "目录不可用", tone: .critical)
                                        } else if !share.enable {
                                            StatusBadgeView(text: "协议未启用", tone: .warning)
                                        }
                                    }

                                    Text("路径：\(share.file)")
                                        .font(.caption.monospaced())
                                        .foregroundStyle(.secondary)

                                    Text(sharePermissionSummary(share))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                Button("连接地址") {
                                    shareLinkItem = share
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)

                                Button("编辑") {
                                    shareSheetMode = .edit(share)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isMutatingNASShare)

                                Button("移除", role: .destructive) {
                                    shareToDelete = share
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                                .disabled(viewModel.isMutatingNASShare)
                            }
                            .padding(.vertical, 6)

                            if share.id != lastShareID {
                                Divider()
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Users Tab

    private var usersTab: some View {
        SectionCardView(
            title: "访问用户管理",
            systemImage: "person.2",
            subtitle: "用于 Samba / WebDAV 私有共享文件夹的身份验证"
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Button {
                        userSheetMode = .create
                    } label: {
                        Label("添加用户", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)

                    if viewModel.nasUsers.count >= 2 {
                        Button("全部删除", role: .destructive) {
                            showRemoveAllUsersAlert = true
                        }
                        .buttonStyle(.bordered)
                    }

                    Spacer()
                }

                if viewModel.nasUsers.isEmpty {
                    EmptyInlineStateView(title: "尚未创建网络存储用户", systemImage: "person.2")
                } else {
                    ForEach(viewModel.nasUsers) { user in
                        NASUserRowView(
                            user: user,
                            isMutating: viewModel.isMutatingNASUser,
                            onEditPassword: { userSheetMode = .editPassword(user) },
                            onDelete: { userToDelete = user }
                        )

                        if user.id != viewModel.nasUsers.last?.id {
                            Divider()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Helpers

    private func syncProtoDrafts() {
        draftProtos = viewModel.nasProtos
        var nextPorts: [String: String] = [:]
        for item in viewModel.nasProtos {
            if let port = item.port {
                nextPorts[item.name] = String(port)
            }
        }
        portTexts = nextPorts
    }

    private func formatMB(_ mb: Double) -> String {
        if mb >= 1024 * 1024 {
            return String(format: "%.2f TB", mb / (1024 * 1024))
        }
        if mb >= 1024 {
            return String(format: "%.2f GB", mb / 1024)
        }
        return String(format: "%.0f MB", mb)
    }

    private func sharePermissionSummary(_ share: NASShareFlatItem) -> String {
        if share.isPublic {
            return share.isPublicReadonly ? "权限：公开（仅只读）" : "权限：公开（可读写）"
        }
        if share.users.isEmpty {
            return "权限：私有（未授权任何用户）"
        }
        let desc = share.users.map { "\($0.name)(\($0.isReadonly ? "只读" : "读写"))" }.joined(separator: "、")
        return "权限：\(desc)"
    }
}

// MARK: - User Row & Editor Sheet

private struct NASUserRowView: View {
    let user: NASUserItem
    let isMutating: Bool
    let onEditPassword: () -> Void
    let onDelete: () -> Void

    @State private var revealPassword: Bool = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(user.name)
                        .font(.callout.weight(.semibold))
                    CopyIconButton(text: user.name, help: "复制用户名")
                }
                HStack(spacing: 6) {
                    if revealPassword {
                        Text(user.password)
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                            .textSelection(.enabled)
                    } else {
                        Text("••••••••")
                            .font(.caption.monospaced())
                            .foregroundStyle(.secondary)
                    }
                    Button {
                        revealPassword.toggle()
                    } label: {
                        Image(systemName: revealPassword ? "eye.slash" : "eye")
                            .font(.caption)
                    }
                    .buttonStyle(.plain)
                    .help(revealPassword ? "隐藏密码" : "显示密码")
                    .accessibilityLabel(revealPassword ? "隐藏密码" : "显示密码")
                    CopyIconButton(text: user.password, help: "复制密码", isSensitive: true)
                }
            }

            Spacer()

            Button("修改密码", action: onEditPassword)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isMutating)
            Button("删除", role: .destructive, action: onDelete)
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(isMutating)
        }
        .padding(.vertical, 4)
    }
}

private enum NASUserSheetMode: Identifiable {
    case create
    case editPassword(NASUserItem)

    var id: String {
        switch self {
        case .create: return "create"
        case .editPassword(let user): return "edit-\(user.name)"
        }
    }
}

private struct NASUserEditorSheet: View {
    let mode: NASUserSheetMode
    let storageModule: String
    @Bindable var viewModel: ApplicationsViewModel

    @Environment(\.dismiss) private var dismiss
    @State private var username: String = ""
    @State private var password: String = ""

    private var isEditing: Bool {
        if case .editPassword = mode { return true }
        return false
    }

    private var usernameError: String? {
        AppsValidation.validateNASUsername(
            username,
            adminUsername: viewModel.nasAdminUsername,
            existingUsers: viewModel.nasUsers,
            isEditing: isEditing
        )
    }

    private var passwordError: String? {
        AppsValidation.validateNASPassword(password)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(isEditing ? "修改存储用户密码" : "添加存储用户")
                .font(.title3.weight(.semibold))

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("用户名（4–64 位英文字母或数字）")
                            .font(.callout.weight(.medium))
                        TextField("例如：mediauser", text: $username)
                            .textFieldStyle(.roundedBorder)
                            .disabled(isEditing)
                        if !username.isEmpty, let usernameError {
                            Text(usernameError)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text("密码")
                            .font(.callout.weight(.medium))
                        RevealableSecureField("请输入符合安全要求的密码", text: $password, prompt: "请输入符合安全要求的密码")

                        VStack(alignment: .leading, spacing: 4) {
                            ruleRow("长度 10–64 个字符", satisfied: AppsValidation.meetsNASPasswordLength(password))
                            ruleRow("仅限字母、数字及 !@#$%^&*()_+", satisfied: AppsValidation.meetsNASPasswordAllowedChars(password))
                            ruleRow("至少包含数字、小写、大写、特殊字符中的两种", satisfied: AppsValidation.meetsNASPasswordComplexity(password))
                        }
                        .padding(.top, 4)
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: isEditing ? "保存密码" : "添加用户",
                    savingTitle: "正在提交...",
                    isSaving: viewModel.isMutatingNASUser,
                    isDisabled: usernameError != nil || passwordError != nil
                ) {
                    let ok: Bool
                    if isEditing {
                        ok = await viewModel.updateNASUserPassword(
                            module: storageModule,
                            name: username,
                            password: password
                        )
                    } else {
                        ok = await viewModel.addNASUser(
                            module: storageModule,
                            name: username,
                            password: password
                        )
                    }
                    if ok {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 440, minHeight: 330)
        .onAppear {
            if case .editPassword(let user) = mode {
                username = user.name
                password = ""
            }
        }
    }

    private func ruleRow(_ label: String, satisfied: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: satisfied ? "checkmark.circle.fill" : "circle")
                .font(.caption)
                .foregroundStyle(satisfied ? .green : .secondary)
            Text(label)
                .font(.caption)
                .foregroundStyle(satisfied ? .primary : .secondary)
        }
    }
}

// MARK: - Share Editor Sheet & Directory Browser

private enum NASShareSheetMode: Identifiable {
    case create
    case edit(NASShareFlatItem)

    var id: String {
        switch self {
        case .create: return "create"
        case .edit(let item): return "edit-\(item.id)"
        }
    }
}

private struct NASShareEditorSheet: View {
    let mode: NASShareSheetMode
    let storageModule: String
    @Bindable var viewModel: ApplicationsViewModel

    @Environment(\.dismiss) private var dismiss

    @State private var selectedPath: String = ""
    @State private var selectedProto: String = "samba"
    @State private var shareName: String = ""
    @State private var isPublic: Bool = false
    @State private var publicReadonly: Bool = true
    @State private var readWriteUsers: Set<String> = []
    @State private var readonlyUsers: Set<String> = []

    private var editingItem: NASShareFlatItem? {
        if case .edit(let item) = mode { return item }
        return nil
    }

    private var availableProtocols: [NASProtoConfigItem] {
        NASShareSelectionLogic.availableProtocols(
            supported: viewModel.nasShareSupportingProtos,
            existingShares: viewModel.nasShares,
            selectedPath: selectedPath,
            isEditing: editingItem != nil
        )
    }

    private var shareNameValidationError: String? {
        guard selectedProto.lowercased() == "samba" else { return nil }
        return AppsValidation.validateNASShareName(
            shareName,
            proto: selectedProto,
            currentShareID: editingItem?.shareID,
            existingShares: viewModel.nasFlattenedShares
        )
    }

    private var canSubmit: Bool {
        guard !selectedPath.isEmpty else { return false }
        if editingItem == nil {
            guard availableProtocols.contains(where: { $0.name == selectedProto }) else {
                return false
            }
        }
        if selectedProto.lowercased() == "samba", shareNameValidationError != nil {
            return false
        }
        if !isPublic && readWriteUsers.isEmpty && readonlyUsers.isEmpty { return false }
        return true
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(editingItem == nil ? "添加共享文件夹" : "编辑共享文件夹")
                .font(.title3.weight(.semibold))

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if editingItem == nil {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("选择文件夹路径")
                                .font(.callout.weight(.medium))
                            NASDirectoryBrowserView(
                                storageModule: storageModule,
                                viewModel: viewModel,
                                selectedPath: $selectedPath
                            )
                            .frame(minHeight: 160, maxHeight: 220)
                        }
                    } else {
                        KeyValueRow(label: "文件夹路径", value: selectedPath, monospaced: true)
                    }

                    HStack {
                        Text("共享协议")
                            .font(.callout.weight(.medium))
                        Spacer()
                        if editingItem == nil, !selectedPath.isEmpty, availableProtocols.isEmpty {
                            Text("该目录已在所有支持协议下创建共享")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        } else {
                            Picker("共享协议", selection: $selectedProto) {
                                ForEach(availableProtocols) { proto in
                                    Text(proto.displayName).tag(proto.name)
                                }
                            }
                            .labelsHidden()
                            .frame(minWidth: 150, maxWidth: 220)
                            .disabled(editingItem != nil)
                        }
                    }

                    if selectedProto.lowercased() == "samba",
                       editingItem != nil || selectedPath.isEmpty || !availableProtocols.isEmpty {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("共享名称（Samba）")
                                .font(.callout.weight(.medium))
                            TextField("例如：MediaShare", text: $shareName)
                                .textFieldStyle(.roundedBorder)
                            if let err = shareNameValidationError {
                                Text(err)
                                    .font(.caption)
                                    .foregroundStyle(.red)
                            }
                        }
                    }

                    Divider()

                    Toggle("允许匿名公开访问", isOn: $isPublic)

                    if isPublic {
                        Picker("公开访问权限", selection: $publicReadonly) {
                            Text("仅只读").tag(true)
                            Text("可读写").tag(false)
                        }
                        .pickerStyle(.segmented)
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("授权用户权限（至少选择一位用户）")
                                .font(.callout.weight(.medium))
                            if viewModel.nasUsers.isEmpty {
                                Text("暂无存储用户，请先在“用户管理”中添加用户或开启匿名公开访问。")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                            } else {
                                VStack(alignment: .leading, spacing: 6) {
                                    ForEach(viewModel.nasUsers) { user in
                                        HStack {
                                            Text(user.name)
                                                .font(.callout)
                                            Spacer()
                                            Picker("", selection: permissionBinding(for: user.name)) {
                                                Text("无权限").tag(0)
                                                Text("只读").tag(1)
                                                Text("读写").tag(2)
                                            }
                                            .pickerStyle(.segmented)
                                            .frame(width: 210)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)

                SaveActionButton(
                    title: editingItem == nil ? "添加共享" : "保存设置",
                    savingTitle: "正在提交...",
                    isSaving: viewModel.isMutatingNASShare,
                    isDisabled: !canSubmit
                ) {
                    await submitShare()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(minWidth: 520, minHeight: 460)
        .task {
            if editingItem == nil {
                _ = await viewModel.loadNASDirectory(module: storageModule, path: "")
            }
        }
        .onChange(of: selectedPath) { _, newValue in
            guard editingItem == nil, !newValue.isEmpty else { return }
            if !availableProtocols.contains(where: { $0.name == selectedProto }),
               let first = availableProtocols.first {
                selectedProto = first.name
            }
            if selectedProto.lowercased() == "samba", shareName.isEmpty {
                let base = newValue.split(separator: "/").last.map(String.init) ?? "share"
                shareName = base
            }
        }
        .onChange(of: selectedProto) { _, newProto in
            if newProto.lowercased() != "samba" {
                shareName = ""
            } else if editingItem == nil, shareName.isEmpty, !selectedPath.isEmpty {
                let base = selectedPath.split(separator: "/").last.map(String.init) ?? "share"
                shareName = base
            }
        }
        .onAppear {
            if let item = editingItem {
                selectedPath = item.file
                selectedProto = item.proto
                shareName = item.shareName
                isPublic = item.isPublic
                publicReadonly = item.isPublicReadonly
                readWriteUsers = Set(item.users.filter { !$0.isReadonly }.map(\.name))
                readonlyUsers = Set(item.users.filter { $0.isReadonly }.map(\.name))
            } else if let firstProto = viewModel.nasShareSupportingProtos.first?.name {
                selectedProto = firstProto
            }
        }
    }

    private func permissionBinding(for username: String) -> Binding<Int> {
        Binding(
            get: {
                if readWriteUsers.contains(username) { return 2 }
                if readonlyUsers.contains(username) { return 1 }
                return 0
            },
            set: { level in
                readWriteUsers.remove(username)
                readonlyUsers.remove(username)
                if level == 1 {
                    readonlyUsers.insert(username)
                } else if level == 2 {
                    readWriteUsers.insert(username)
                }
            }
        )
    }

    private func submitShare() async {
        let usersPayload: [NASShareUserAccess]?
        if isPublic {
            usersPayload = nil
        } else {
            let rw = readWriteUsers.sorted().map { NASShareUserAccess(name: $0, readonly: 0) }
            let ro = readonlyUsers.sorted().map { NASShareUserAccess(name: $0, readonly: 1) }
            usersPayload = rw + ro
        }

        let trimmedName = selectedProto.lowercased() == "samba"
            ? shareName.trimmingCharacters(in: .whitespacesAndNewlines)
            : nil

        let success: Bool
        if let item = editingItem {
            let params = NASSetShareParams(
                shareID: item.shareID,
                file: selectedPath,
                proto: selectedProto,
                shareName: trimmedName,
                publicAccess: isPublic ? 1 : 0,
                publicReadonly: isPublic ? (publicReadonly ? 1 : 0) : nil,
                users: usersPayload
            )
            success = await viewModel.updateNASShare(module: storageModule, params: params)
        } else {
            let params = NASAddShareParams(
                file: selectedPath,
                proto: selectedProto,
                shareName: trimmedName,
                publicAccess: isPublic ? 1 : 0,
                publicReadonly: isPublic ? (publicReadonly ? 1 : 0) : nil,
                users: usersPayload
            )
            success = await viewModel.addNASShare(module: storageModule, params: params)
        }

        if success {
            dismiss()
        }
    }
}

private struct NASMediaDirectoryPickerSheet: View {
    let initialPath: String
    let storageModule: String
    @Bindable var viewModel: ApplicationsViewModel
    let onSelect: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedPath: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("选择媒体共享目录")
                .font(.title3.weight(.semibold))

            NASDirectoryBrowserView(
                storageModule: storageModule,
                viewModel: viewModel,
                selectedPath: $selectedPath
            )
            .frame(minHeight: 220)

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("确认选择") {
                    onSelect(selectedPath)
                    dismiss()
                }
                .buttonStyle(.borderedProminent)
                .disabled(selectedPath.isEmpty)
            }
        }
        .padding(24)
        .frame(minWidth: 460, minHeight: 360)
        .onAppear {
            selectedPath = initialPath
        }
        .task {
            _ = await viewModel.loadNASDirectory(module: storageModule, path: "")
        }
    }
}

private struct NASDirectoryBrowserView: View {
    let storageModule: String
    @Bindable var viewModel: ApplicationsViewModel
    @Binding var selectedPath: String

    @State private var expandedPaths: Set<String> = []

    var body: some View {
        let rootEntries = viewModel.nasDirectoryCache[""] ?? []
        Group {
            if viewModel.nasLoadingDirectories.contains("") && rootEntries.isEmpty {
                HStack {
                    ProgressView().controlSize(.small)
                    Text("正在读取存储目录...")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if rootEntries.isEmpty {
                VStack(spacing: 8) {
                    Text("未找到可浏览的目录（请确认磁盘已挂载）")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Button("重新加载目录") {
                        Task { _ = await viewModel.loadNASDirectory(module: storageModule, path: "") }
                    }
                    .buttonStyle(.bordered)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 4) {
                        ForEach(rootEntries) { entry in
                            NASDirectoryNodeRow(
                                entry: entry,
                                depth: 0,
                                storageModule: storageModule,
                                viewModel: viewModel,
                                selectedPath: $selectedPath,
                                expandedPaths: $expandedPaths
                            )
                        }
                    }
                    .padding(8)
                }
            }
        }
        .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }
}

private struct NASDirectoryNodeRow: View {
    let entry: NASFileEntry
    let depth: Int
    let storageModule: String
    @Bindable var viewModel: ApplicationsViewModel
    @Binding var selectedPath: String
    @Binding var expandedPaths: Set<String>

    private var isExpanded: Bool {
        expandedPaths.contains(entry.n)
    }

    private var isLoading: Bool {
        viewModel.nasLoadingDirectories.contains(entry.n)
    }

    private var children: [NASFileEntry] {
        viewModel.nasDirectoryCache[entry.n] ?? []
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                if entry.haveDir {
                    Button {
                        toggleExpand()
                    } label: {
                        if isLoading {
                            ProgressView().controlSize(.mini)
                                .frame(width: 16, height: 16)
                        } else {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(.caption2.weight(.semibold))
                                .frame(width: 16, height: 16)
                        }
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer().frame(width: 16)
                }

                Button {
                    selectedPath = entry.n
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(Color.accentColor)
                            .font(.callout)

                        Text(entry.displayName)
                            .font(.callout)
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        Spacer()

                        if selectedPath == entry.n {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("选择目录 \(entry.displayName)")
            }
            .padding(.leading, CGFloat(depth * 16))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                selectedPath == entry.n ? Color.accentColor.opacity(0.14) : Color.clear,
                in: RoundedRectangle(cornerRadius: 6)
            )

            if isExpanded {
                LazyVStack(alignment: .leading, spacing: 2) {
                    ForEach(children) { child in
                        NASDirectoryNodeRow(
                            entry: child,
                            depth: depth + 1,
                            storageModule: storageModule,
                            viewModel: viewModel,
                            selectedPath: $selectedPath,
                            expandedPaths: $expandedPaths
                        )
                    }
                }
            }
        }
    }

    private func toggleExpand() {
        if isExpanded {
            expandedPaths.remove(entry.n)
        } else {
            expandedPaths.insert(entry.n)
            if viewModel.nasDirectoryCache[entry.n] == nil {
                Task {
                    _ = await viewModel.loadNASDirectory(module: storageModule, path: entry.n)
                }
            }
        }
    }
}

private struct NASShareLinkSheet: View {
    let item: NASShareFlatItem
    let host: String
    let webDAVProto: NASProtoConfigItem?

    @Environment(\.dismiss) private var dismiss

    private var linkRows: [(label: String, url: String)] {
        NASShareSelectionLogic.shareLinks(for: item, host: host, webDAVProto: webDAVProto)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("共享访问地址 (\(item.displayProto))")
                .font(.title3.weight(.semibold))

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(linkRows, id: \.label) { row in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(localizedDisplayString(row.label))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(row.url)
                                    .font(.callout.monospaced())
                                    .textSelection(.enabled)
                            }
                            Spacer()
                            CopyIconButton(text: row.url, help: "复制 \(row.label)")
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
                    }
                }
            }

            HStack {
                Spacer()
                Button("关闭") { dismiss() }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(minWidth: 480, minHeight: 240)
    }
}
