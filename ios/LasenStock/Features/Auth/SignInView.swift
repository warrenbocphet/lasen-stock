import SwiftUI

/// Sign in (SPEC §10.1, design SignIn.dc.html). No sign-up: the owner invites staff.
struct SignInView: View {
    @Environment(SessionStore.self) private var session
    @State private var email = ""
    @State private var password = ""
    @State private var busy = false
    @FocusState private var focus: Field?

    private enum Field { case email, password }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                VStack(spacing: 6) {
                    Image("LasenLogo")
                        .resizable()
                        .frame(width: 112, height: 112)
                        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
                        .shadow(color: Theme.app.opacity(0.25), radius: 15, y: 10)
                        .accessibilityLabel("LASEN")
                    Text("Stock Control")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.top, 10)
                }
                .padding(.top, 72)

                VStack(spacing: 12) {
                    VStack(spacing: 0) {
                        field("Email") {
                            TextField(text: $email, prompt: Text(verbatim: "you@example.com")) { Text("Email") }
                                .keyboardType(.emailAddress)
                                .textContentType(.username)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.next)
                                .focused($focus, equals: .email)
                                .onSubmit { focus = .password }
                        }
                        Rectangle().fill(Theme.line).frame(height: 1)
                        field("Password") {
                            SecureField("Password", text: $password)
                                .textContentType(.password)
                                .submitLabel(.go)
                                .focused($focus, equals: .password)
                                .onSubmit(signIn)
                        }
                    }
                    .card(radius: 14)

                    if let notice = session.notice {
                        MessageBox(notice: notice)
                    }

                    Button(action: signIn) {
                        if busy { ProgressView().tint(Theme.onApp) } else { Text("Sign in") }
                    }
                    .buttonStyle(.main)
                    .disabled(busy || email.isEmpty || password.isEmpty)

                    Button("Forgot password?") {
                        Task { await session.sendPasswordReset(email: email) }
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.app)
                    .frame(minHeight: 44)
                }
                .padding(.top, 36)

                VStack(spacing: 4) {
                    Text("No account? Ask the owner to add you.")
                    Link("Privacy policy", destination: AppInfo.privacyPolicyURL)
                        .foregroundStyle(Theme.app)
                }
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .padding(.top, 40)
                .padding(.bottom, 28)
            }
            .padding(.horizontal, 24)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg)
    }

    private func field<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 10) {
            Text(label)
                .font(.callout)
                .foregroundStyle(Theme.muted)
                .frame(width: 84, alignment: .leading)
            content()
                .font(.body)
                .foregroundStyle(Theme.ink)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 54)
    }

    private func signIn() {
        guard !busy, !email.isEmpty, !password.isEmpty else { return }
        busy = true
        focus = nil
        Task {
            await session.signIn(email: email, password: password)
            busy = false
        }
    }
}
