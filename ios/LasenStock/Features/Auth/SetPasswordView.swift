import SwiftUI
import LasenCore

/// "Set your password", opened from the invite email link (SPEC §10.1).
struct SetPasswordView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    let code: String

    @State private var email: String?
    @State private var password = ""
    @State private var again = ""
    @State private var busy = false
    @State private var error: String?

    private var rules: (longEnough: Bool, match: Bool) {
        PasswordRules.problems(password: password, again: again)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Set your password")
                        .font(.title2.bold())
                        .foregroundStyle(Theme.ink)
                    Text(email.map { "Choose a password for \($0) to sign in to LASEN." } ?? "Choose a password to sign in to LASEN.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.muted)

                    VStack(spacing: 0) {
                        // The email as username lets iOS save the new password for this app (Password AutoFill).
                        row("Email") {
                            TextField("Email", text: Binding(get: { email ?? "" }, set: { _ in }))
                                .textContentType(.username)
                                .keyboardType(.emailAddress)
                                .textInputAutocapitalization(.never)
                                .foregroundStyle(Theme.muted)
                        }
                        Rectangle().fill(Theme.line).frame(height: 1)
                        row("Password") { SecureField("At least 8 characters", text: $password).textContentType(.newPassword) }
                        Rectangle().fill(Theme.line).frame(height: 1)
                        row("Type it again") { SecureField("Same password", text: $again).textContentType(.newPassword) }
                    }
                    .card(radius: 14)

                    ruleLine

                    if let error {
                        MessageBox(notice: Notice(text: error, tone: .bad))
                    }

                    Button {
                        save()
                    } label: {
                        if busy { ProgressView().tint(Theme.onApp) } else { Text("Save and sign in") }
                    }
                    .buttonStyle(.main)
                    .disabled(busy || !rules.longEnough || !rules.match)
                }
                .padding(24)
            }
            .background(Theme.bg)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { session.pendingPasswordCode = nil; dismiss() }
                }
            }
            .task { email = await session.emailForCode(code) }
        }
    }

    private var ruleLine: some View {
        HStack(spacing: 6) {
            Image(systemName: rules.longEnough && rules.match ? "checkmark" : "circle")
            Text("At least 8 characters · Both match")
        }
        .font(.subheadline)
        .foregroundStyle(rules.longEnough && rules.match ? Theme.ok : Theme.muted)
        .accessibilityElement(children: .combine)
    }

    private func row<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(label).font(.callout).foregroundStyle(Theme.muted).frame(width: 110, alignment: .leading)
            content().foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 54)
    }

    private func save() {
        busy = true
        error = nil
        Task {
            do {
                try await session.completeInvite(code: code, password: password)
                dismiss()
            } catch {
                self.error = SessionStore.message(for: error)
            }
            busy = false
        }
    }
}
