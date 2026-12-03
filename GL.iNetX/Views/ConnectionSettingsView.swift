import SwiftUI

struct ConnectionSettingsView: View {
    @Bindable var viewModel: RouterAppViewModel
    @State private var isPasswordVisible: Bool = false

    var body: some View {
        PageScrollContainer(maxWidth: .compact, spacing: 20) {
            headerSection

            Form {
                Section("路由器地址") {
                    TextField("路由器 IP 或域名", text: $viewModel.host, prompt: Text("192.168.8.1"))
                        .textFieldStyle(.roundedBorder)

                    Toggle("使用 HTTPS（自动信任局域网自签名证书）", isOn: $viewModel.useHTTPS)
                }

                Section("登录凭据（通过 macOS Keychain 加密保存）") {
                    TextField("用户名", text: $viewModel.username, prompt: Text("root"))
                        .textFieldStyle(.roundedBorder)

                    HStack(spacing: 8) {
                        Group {
                            if isPasswordVisible {
                                TextField("管理员密码", text: $viewModel.password, prompt: Text("请输入路由器后台密码"))
                            } else {
                                SecureField("管理员密码", text: $viewModel.password, prompt: Text("请输入路由器后台密码"))
                            }
                        }
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            Task {
                                await viewModel.connectAndSave()
                            }
                        }

                        Button {
                            isPasswordVisible.toggle()
                        } label: {
                            Image(systemName: isPasswordVisible ? "eye.slash" : "eye")
                                .foregroundStyle(.secondary)
                                .frame(width: 24, height: 24)
                        }
                        .buttonStyle(.plain)
                        .help(isPasswordVisible ? "隐藏密码" : "显示密码")
                    }
                }
            }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .fixedSize(horizontal: false, vertical: true)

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

                Button("仅保存到 Keychain") {
                    viewModel.saveCredentialsOnly()
                }
                .buttonStyle(.bordered)
                .disabled(isConnecting)

                if viewModel.connectionState.isConnected {
                    Button("断开连接") {
                        Task {
                            await viewModel.disconnect()
                        }
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                if viewModel.hasSavedCredentials {
                    Button("清除 Keychain 凭据", role: .destructive) {
                        Task {
                            await viewModel.clearSavedCredentials()
                        }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isConnecting)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("连接设置")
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
