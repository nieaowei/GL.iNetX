import SwiftUI

struct ConnectionSettingsView: View {
    @Bindable var viewModel: RouterAppViewModel
    @State private var showClearCredentialsConfirmation = false

    var body: some View {
        PageScrollContainer(maxWidth: .compact, spacing: 20) {
            headerSection

            Form {
                Section("路由器地址") {
                    TextField("路由器 IP 或域名", text: $viewModel.host, prompt: Text("192.168.8.1"))
                        .onChange(of: viewModel.host) { _, _ in
                            viewModel.normalizeHostSchemeIfNeeded()
                        }

                    Toggle("使用 HTTPS（自动信任局域网自签名证书）", isOn: $viewModel.useHTTPS)
                }

                Section("登录凭据（通过 macOS Keychain 加密保存）") {
                    TextField("用户名", text: $viewModel.username, prompt: Text("root"))

                    LabeledContent("管理员密码") {
                        RevealableSecureField(
                            "管理员密码",
                            text: $viewModel.password,
                            prompt: "请输入路由器后台密码",
                            roundedBorder: false
                        ) {
                            guard !isConnecting else { return }
                            Task {
                                await viewModel.connectAndSave()
                            }
                        }
                        .labelsHidden()
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

            if !viewModel.useHTTPS {
                InlineBannerView(
                    tone: .warning,
                    title: "当前使用明文 HTTP 连接",
                    message: "HTTP 模式下会话令牌、LuCI 登录密码及配置数据将在局域网内明文传输，建议保持开启 HTTPS。"
                )
            }

            statusFeedbackView

            HStack(spacing: 12) {
                Button {
                    Task {
                        await viewModel.connectAndSave()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if case .connecting = viewModel.connectionState {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(viewModel.connectionState.isConnected ? "重新连接并保存" : "连接并保存")
                    }
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
                .disabled(isConnecting)

                Spacer()
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("连接设置")
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    viewModel.saveCredentialsOnly()
                } label: {
                    Label("仅保存到 Keychain", systemImage: "key.horizontal")
                }
                .disabled(isConnecting)
                .help("仅保存到 Keychain")

                if viewModel.connectionState.isConnected {
                    Button {
                        Task {
                            await viewModel.disconnect()
                        }
                    } label: {
                        Label("断开连接", systemImage: "wifi.slash")
                    }
                    .help("断开当前路由器连接")
                }

                if viewModel.hasSavedCredentials {
                    Button(role: .destructive) {
                        showClearCredentialsConfirmation = true
                    } label: {
                        Label("清除 Keychain 凭据", systemImage: "trash")
                    }
                    .disabled(isConnecting)
                    .help("清除 Keychain 中保存的凭据")
                }
            }
        }
        .confirmationDialog(
            "清除已保存凭据",
            isPresented: $showClearCredentialsConfirmation,
            titleVisibility: .visible
        ) {
            Button("清除凭据", role: .destructive) {
                Task {
                    await viewModel.clearSavedCredentials()
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将从 macOS Keychain 中移除保存的路由器地址、用户名与密码。")
        }
    }

    private var isConnecting: Bool {
        if case .connecting = viewModel.connectionState {
            return true
        }
        return false
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("路由器连接设置")
                .font(.title2.weight(.semibold))
            Text("支持 GL.iNet 4.x 固件 JSON-RPC 2.0（challenge -> login），密码使用 Unix crypt ($1$/$5$/$6$) + SHA-256 本地签名后发送。")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var statusFeedbackView: some View {
        switch viewModel.connectionState {
        case .error(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.callout)
                .foregroundStyle(.red)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        case .connected:
            Label("已连接至 \(viewModel.host)", systemImage: "checkmark.circle.fill")
                .font(.callout)
                .foregroundStyle(.green)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        default:
            if let message = viewModel.statusBannerMessage {
                Label(message, systemImage: "info.circle.fill")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }
}
