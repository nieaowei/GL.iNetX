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
                title: L10n.System.Admin.changeAdminPassword,
                systemImage: "key.fill",
                subtitle: L10n.System.Admin.currentSessionWillEndAfter
            ) {
                VStack(alignment: .leading, spacing: 14) {
                    KeyValueRow(label: L10n.System.Admin.adminAccount, value: appViewModel.username, monospaced: true)

                    Divider()

                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.System.Admin.currentPassword)
                            .font(.callout.weight(.medium))
                        RevealableSecureField(
                            L10n.System.Admin.currentPassword,
                            text: $oldPassword,
                            prompt: L10n.System.Admin.enterCurrentAdminPassword,
                            roundedBorder: true
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.System.Admin.newPassword)
                            .font(.callout.weight(.medium))
                        RevealableSecureField(
                            L10n.System.Admin.newPassword,
                            text: $newPassword,
                            prompt: L10n.System.Admin.enterNewPassword1063,
                            roundedBorder: true
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(L10n.System.Admin.confirmNewPassword)
                            .font(.callout.weight(.medium))
                        RevealableSecureField(
                            L10n.System.Admin.confirmNewPassword,
                            text: $confirmPassword,
                            prompt: L10n.System.Admin.reEnterNewPassword,
                            roundedBorder: true
                        )
                        if !confirmPassword.isEmpty && confirmPassword != newPassword {
                            Text(L10n.System.Admin.newPasswordsDoNotMatch)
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
                            title: L10n.Common.changePassword,
                            savingTitle: L10n.Common.submitting,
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
        .navigationTitle(L10n.Common.adminPassword)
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
                text: L10n.System.Admin.must1063Characters
            )
            ruleRow(
                passed: allowedOK,
                text: L10n.System.Admin.onlyUppercaseLowercaseLettersDigits
            )
            ruleRow(
                passed: securityOK,
                text: L10n.System.Admin.mustIncludeLeast2Uppercase
            )
            ruleRow(
                passed: diffFromOldOK,
                text: L10n.System.Admin.newPasswordCannotSameCurrent
            )
            ruleRow(
                passed: confirmOK,
                text: L10n.System.Admin.newPasswordsMatch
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
