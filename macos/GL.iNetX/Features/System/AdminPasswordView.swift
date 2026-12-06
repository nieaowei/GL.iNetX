import SwiftUI

struct AdminPasswordView: View {
    @Bindable var appViewModel: RouterAppViewModel
    @Bindable var viewModel: SystemAdminViewModel

    @State private var oldPassword: String = ""
    @State private var newPassword: String = ""
    @State private var confirmPassword: String = ""

    var body: some View {
        let lengthOK = (10...63).contains(newPassword.count)
        let allowedOK = SystemAdminValidation.matchesAllowCharacterReg(newPassword)
        let securityOK = SystemAdminValidation.matchesPasswordSecurityReg(newPassword)
        let diffFromOldOK = !newPassword.isEmpty && newPassword != oldPassword
        let confirmOK = !newPassword.isEmpty && confirmPassword == newPassword
        let isValid = !oldPassword.isEmpty && lengthOK && allowedOK && securityOK && diffFromOldOK && confirmOK

        PageScrollContainer(maxWidth: .compact, spacing: 18) {
            SectionCardView(
                title: "修改管理员密码",
                systemImage: "key.fill",
                subtitle: "密码修改成功后将断开当前会话，请使用新密码重新登录"
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    KeyValueRow(label: "管理员账号", value: appViewModel.username, monospaced: true)

                    Divider()

                    VStack(alignment: .leading, spacing: 6) {
                        Text("当前密码")
                            .font(.callout.weight(.medium))
                        RevealableSecureField(
                            "当前密码",
                            text: $oldPassword,
                            prompt: "请输入当前管理员密码",
                            roundedBorder: true
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("新密码")
                            .font(.callout.weight(.medium))
                        RevealableSecureField(
                            "新密码",
                            text: $newPassword,
                            prompt: "请输入 10 至 63 位新密码",
                            roundedBorder: true
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("确认新密码")
                            .font(.callout.weight(.medium))
                        RevealableSecureField(
                            "确认新密码",
                            text: $confirmPassword,
                            prompt: "请再次输入新密码",
                            roundedBorder: true
                        )
                        if !confirmPassword.isEmpty && confirmPassword != newPassword {
                            Text("两次输入的新密码不一致")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    passwordRuleSummary(
                        lengthOK: lengthOK,
                        allowedOK: allowedOK,
                        securityOK: securityOK,
                        diffFromOldOK: diffFromOldOK,
                        confirmOK: confirmOK
                    )

                    if let error = viewModel.passwordErrorMessage, !error.isEmpty {
                        InlineBannerView(tone: .critical, title: "", message: error)
                    }

                    HStack {
                        Spacer()
                        SaveActionButton(
                            title: "修改密码",
                            savingTitle: "正在提交...",
                            isSaving: viewModel.isSavingPassword,
                            isDisabled: !isValid
                        ) {
                            let ok = await viewModel.changeAdminPassword(
                                username: appViewModel.username,
                                oldPassword: oldPassword,
                                newPassword: newPassword,
                                confirmPassword: confirmPassword,
                                appViewModel: appViewModel
                            )
                            if ok {
                                oldPassword = ""
                                newPassword = ""
                                confirmPassword = ""
                            }
                        }
                        .keyboardShortcut(.defaultAction)
                    }
                }
            }
        }
        .navigationTitle("管理员密码")
        .task(id: appViewModel.connectionState) {
            viewModel.passwordErrorMessage = nil
        }
    }

    @ViewBuilder
    private func passwordRuleSummary(
        lengthOK: Bool,
        allowedOK: Bool,
        securityOK: Bool,
        diffFromOldOK: Bool,
        confirmOK: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ruleRow(
                passed: lengthOK,
                text: "长度需为 10 至 63 个字符"
            )
            ruleRow(
                passed: allowedOK,
                text: "仅包含大小写字母、数字、空格或常见 ASCII 特殊符号"
            )
            ruleRow(
                passed: securityOK,
                text: "至少包含大写字母、小写字母、数字和特殊符号中的 2 种"
            )
            ruleRow(
                passed: diffFromOldOK,
                text: "新密码不能与当前密码相同"
            )
            ruleRow(
                passed: confirmOK,
                text: "两次输入的新密码一致"
            )
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }

    private func ruleRow(passed: Bool, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: passed ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(passed ? Color.green : Color.secondary)
                .font(.caption)
            Text(text)
                .font(.caption)
                .foregroundStyle(passed ? Color.primary : Color.secondary)
        }
    }
}
