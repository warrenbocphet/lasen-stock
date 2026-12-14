import SwiftUI
import FirebaseAuth
import LasenCore

/// Staff accounts (SPEC §10.11): who can sign in. Not a roster.
struct StaffAccountsView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @State private var adding = false
    @State private var toast: String?

    var body: some View {
        let sorted = StaffGuard.sorted(store.members.map(\.summary))
        List {
            Section {
                ForEach(sorted, id: \.id) { s in
                    if let m = store.member(s.id) {
                        NavigationLink { PersonDetailView(memberId: s.id) } label: { MemberRow(member: m, isMe: s.id == session.uid) }
                    }
                }
            } footer: {
                Text("Who can sign in to the app. Not a roster.")
            }
        }
        .navigationTitle("Staff accounts")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button { adding = true } label: { Label("Add staff", systemImage: "person.badge.plus") }
            }
        }
        .sheet(isPresented: $adding) { AddStaffView { toast = $0 } }
        .overlay(alignment: .bottom) {
            if let toast {
                Text(toast).font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.bottom, 30)
                    .task { try? await Task.sleep(for: .seconds(3)); self.toast = nil }
            }
        }
    }
}

struct MemberRow: View {
    let member: Member
    var isMe = false

    var body: some View {
        HStack(spacing: 12) {
            Text(member.initial).font(.headline).foregroundStyle(Theme.onApp)
                .frame(width: 38, height: 38).background(member.status == .removed ? Theme.muted : Theme.app, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(member.name + (isMe ? " (you)" : "")).font(.headline)
                Text("\(member.email ?? "") · \(member.role.label)").font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
            Text(member.status.label).font(.caption.weight(.bold))
                .padding(.horizontal, 8).padding(.vertical, 3)
                .foregroundStyle(member.status == .active ? Theme.ok : (member.status == .invited ? Theme.app : Theme.muted))
                .background(member.status == .active ? Theme.okSoft : (member.status == .invited ? Theme.appSoft : Theme.fill), in: Capsule())
        }
        .opacity(member.status == .removed ? 0.55 : 1)
        .accessibilityElement(children: .combine)
    }
}

/// Add staff: name, email, role → invite email ("Set your password").
struct AddStaffView: View {
    @Environment(\.dismiss) private var dismiss
    /// Called with the message to show after inviting.
    let sent: (String) -> Void
    @State private var name = ""
    @State private var email = ""
    @State private var role: Role = .staff
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name).textContentType(.name)
                    TextField("Email", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never).autocorrectionDisabled()
                    Picker("Role", selection: $role) { ForEach(Role.allCases, id: \.self) { Text($0.label).tag($0) } }
                        .pickerStyle(.segmented)
                } footer: {
                    Text(role == .owner ? "Owners also see Cost, prices and sales, and manage staff." : "Staff never see prices, costs or sales.")
                }
                if let error { Section { Text(error).foregroundStyle(Theme.bad) } }
            }
            .navigationTitle("Add staff")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send invite") { Task { await invite() } }
                        .disabled(busy || name.collapsingSpaces().isEmpty || !EmailAddress.isValid(email))
                }
            }
        }
    }

    nonisolated static func inviteResult(email: String, emailSent: Bool) -> String {
        emailSent ? "Invite sent to \(email)"
                  : "\(email) was added, but the email didn’t send. Open their name and tap Resend invite."
    }

    private func invite() async {
        busy = true
        defer { busy = false }
        do {
            let res = try await Backend.call("inviteStaff", ["name": name.collapsingSpaces(), "email": email.trimmingCharacters(in: .whitespaces), "role": role.rawValue])
            let e = res["email"] as? String ?? email
            // The server emails the "Set your password" link from the restaurant's Gmail.
            sent(Self.inviteResult(email: e, emailSent: res["emailSent"] as? Bool ?? false))
            dismiss()
        } catch {
            self.error = (error as NSError).localizedDescription
        }
    }
}

/// Person detail: role, resend invite, reset password, remove / restore access.
struct PersonDetailView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    let memberId: String
    @State private var confirmRemove = false
    @State private var message: String?
    @State private var busy = false

    var body: some View {
        if let m = store.member(memberId) {
            let all = store.members.map(\.summary)
            let removeReason = StaffGuard.removeBlocked(target: m.summary, me: session.uid ?? "", members: all)
            Form {
                Section { MemberRow(member: m, isMe: memberId == session.uid) }
                if m.status != .removed {
                    Section {
                        Picker("Role", selection: Binding(get: { m.role }, set: { r in call("setRole", ["uid": memberId, "role": r.rawValue], done: "Role changed.") })) {
                            ForEach(Role.allCases, id: \.self) { Text($0.label).tag($0) }
                        }
                        .disabled(busy || StaffGuard.roleChangeBlocked(target: m.summary, to: .staff, members: all) != nil && m.role == .owner)
                        if m.role == .owner, let reason = StaffGuard.roleChangeBlocked(target: m.summary, to: .staff, members: all) {
                            Text(reason).font(.footnote).foregroundStyle(Theme.muted)
                        }
                    }
                    Section {
                        if m.status == .invited { Button("Resend invite") { reset(m, "Invite sent again.") } }
                        Button("Send password reset email") { reset(m, "Reset email sent.") }
                    }
                    Section {
                        Button("Remove access", role: .destructive) { confirmRemove = true }.disabled(removeReason != nil || busy)
                            // Attached to its button: on iOS 26 the dialog is a popover pointing at this view.
                            .confirmationDialog("Remove \(m.name)'s access?", isPresented: $confirmRemove, titleVisibility: .visible) {
                                Button("Remove access", role: .destructive) { call("removeAccess", ["uid": memberId], done: "Access removed.") }
                            } message: {
                                Text("They will be signed out and can't open the app any more. Their past counts and prep ticks stay.")
                            }
                        if let removeReason { Text(removeReason).font(.footnote).foregroundStyle(Theme.muted) }
                    }
                } else if m.deletedAt == nil {
                    Section { Button("Restore access") { call("restoreAccess", ["uid": memberId], done: "Access restored.") } }
                } else {
                    Section { Text("This person deleted their account. Their past counts stay as “Former staff”.").foregroundStyle(Theme.muted) }
                }
                if let message { Section { Text(message).foregroundStyle(Theme.muted) } }
            }
            .navigationTitle(m.name)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func call(_ fn: String, _ data: [String: Any], done: String) {
        busy = true
        Task {
            do { _ = try await Backend.call(fn, data); message = done } catch { message = (error as NSError).localizedDescription }
            busy = false
        }
    }

    private func reset(_ m: Member, _ done: String) {
        guard let email = m.email else { return }
        Task {
            do {
                _ = try await Backend.call("requestPasswordEmail", ["email": email])
                message = done
            } catch {
                message = SessionStore.resetNotice(for: error).text
            }
        }
    }
}

/// My PIN for shared kitchen devices.
struct MyPinView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var pin = ""
    @State private var again = ""
    @State private var error: String?
    @State private var busy = false

    var body: some View {
        Form {
            Section {
                SecureField("4-digit PIN", text: $pin).keyboardType(.numberPad)
                SecureField("Type it again", text: $again).keyboardType(.numberPad)
            } footer: {
                Text("Used to unlock shared kitchen phones and iPads. Everything you do there is recorded as you.")
            }
            if let error { Section { Text(error).foregroundStyle(Theme.bad) } }
            Section {
                Button("Save PIN") {
                    busy = true
                    Task {
                        do { _ = try await Backend.call("setMyPin", ["pin": pin]); dismiss() } catch { self.error = (error as NSError).localizedDescription }
                        busy = false
                    }
                }
                .disabled(busy || PinRules.problem(pin) != nil || pin != again)
            }
        }
        .navigationTitle("My PIN")
        .onChange(of: pin) { _, p in error = p.count == 4 ? PinRules.problem(p)?.message : nil }
    }
}

/// Delete my account (Apple 5.1.1(v), SPEC §10.10).
struct DeleteAccountView: View {
    @Environment(SessionStore.self) private var session
    @Environment(RestaurantStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var password = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        let blocked = session.member.flatMap { StaffGuard.deleteBlocked(me: $0.summary, members: store.members.map(\.summary)) }
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Image(systemName: "person.crop.circle.badge.xmark").font(.system(size: 44)).foregroundStyle(Theme.bad)
                Text("Delete my account").font(.title2.bold())
                Text("Your sign-in, email and PIN are deleted. You can't undo this.")
                Text("Your past counts, deliveries and prep ticks stay as restaurant records, shown as “Former staff”.")
                    .foregroundStyle(Theme.muted)
                if let blocked {
                    MessageBox(notice: Notice(text: blocked, tone: .neutral))
                } else {
                    SecureField("Your password", text: $password)
                        .textContentType(.password)
                        .padding(14).card()
                }
                if let error { Text(error).foregroundStyle(Theme.bad) }
                Spacer()
                Button("Delete my account") {
                    busy = true
                    Task {
                        do { _ = try await session.deleteAccount(password: password) } catch { self.error = SessionStore.message(for: error) }
                        busy = false
                    }
                }
                .buttonStyle(.mainDestructive)
                .disabled(blocked != nil || password.isEmpty || busy)
            }
            .font(.subheadline)
            .padding(24)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }
}

/// Shared device lock screen (SPEC §10.12): PIN only, no name list.
struct PinLockView: View {
    @Environment(SessionStore.self) private var session
    @State private var pin = ""
    @State private var error: String?
    @State private var busy = false
    @State private var showOwnerExit = false
    @State private var shakes = 0

    var body: some View {
        VStack(spacing: 18) {
            Spacer()
            Text("\(session.sharedDevice?.name ?? "Kitchen phone") · shared").font(.footnote.weight(.semibold)).foregroundStyle(Theme.muted)
            Text("Who's counting?").font(.title.bold())
            Text("Type your 4-digit PIN").foregroundStyle(Theme.muted)
            HStack(spacing: 18) {
                ForEach(0..<4, id: \.self) { i in
                    Circle().fill(i < pin.count ? Theme.app : Theme.fill).frame(width: 16, height: 16)
                }
            }
            .modifier(Shake(times: CGFloat(shakes)))
            .accessibilityLabel("\(pin.count) of 4 digits")
            Text(error ?? " ").font(.subheadline).foregroundStyle(Theme.bad)
            keypad
            Text("Locks after 3 minutes of no use.").font(.footnote).foregroundStyle(Theme.muted)
            Spacer()
            Button("Owner: turn off shared mode") { showOwnerExit = true }
                .font(.footnote).foregroundStyle(Theme.app)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.bg)
        .sensoryFeedback(.error, trigger: shakes)
        .sheet(isPresented: $showOwnerExit) { OwnerExitView() }
    }

    private var keypad: some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.fixed(78), spacing: 22), count: 3), spacing: 16) {
            ForEach(keys, id: \.self) { k in
                if k.isEmpty {
                    Color.clear.frame(width: 78, height: 78)
                } else {
                    Button { press(k) } label: {
                        Text(k).font(.system(size: 30, weight: .medium))
                            .frame(width: 78, height: 78)
                            .foregroundStyle(Theme.ink)
                            .background(k == "⌫" ? Color.clear : Theme.surface, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(busy)
                    .accessibilityLabel(k == "⌫" ? "Delete" : k)
                }
            }
        }
    }

    private func press(_ k: String) {
        if k == "⌫" { if !pin.isEmpty { pin.removeLast() }; return }
        guard pin.count < 4 else { return }
        pin.append(k)
        error = nil
        if pin.count == 4 {
            busy = true
            let entered = pin
            Task {
                if let message = await session.unlock(pin: entered) {
                    error = message
                    withAnimation(.default) { shakes += 1 }
                }
                pin = ""
                busy = false
            }
        }
    }
}

private struct Shake: GeometryEffect {
    var times: CGFloat
    var animatableData: CGFloat {
        get { times }
        set { times = newValue }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 8 * sin(times * .pi * 4), y: 0))
    }
}

private struct OwnerExitView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var email = ""
    @State private var password = ""
    @State private var error: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Owner email", text: $email).keyboardType(.emailAddress).textInputAutocapitalization(.never)
                    SecureField("Password", text: $password)
                } footer: {
                    Text("This phone stops being shared and stays signed in as you.")
                }
                if let error { Section { Text(error).foregroundStyle(Theme.bad) } }
            }
            .navigationTitle("Turn off shared mode")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Turn off") {
                        Task {
                            if let e = await session.disableSharedDevice(email: email, password: password) { error = e } else { dismiss() }
                        }
                    }
                    .disabled(email.isEmpty || password.isEmpty)
                }
            }
        }
    }
}

/// "L  Counting as Linh · Switch   Locks in 2:41" (shared devices), plus auto-lock.
struct SharedDeviceBar: View {
    @Environment(SessionStore.self) private var session
    @State private var lastActivity = Date()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { ctx in
            let remaining = AutoLock.remaining(lastActivity: lastActivity, now: ctx.date)
            HStack(spacing: 8) {
                Text(session.member?.initial ?? "?").font(.caption.bold()).foregroundStyle(Theme.onApp)
                    .frame(width: 22, height: 22).background(Theme.app, in: Circle())
                Text("Counting as \(Text(session.member?.name ?? "").bold())").font(.footnote)
                Button("Switch") { session.signOut() }.font(.footnote.weight(.semibold)).foregroundStyle(Theme.app)
                Spacer()
                Text("Locks in \(AutoLock.label(remaining))").font(.caption).foregroundStyle(Theme.muted).monospacedDigit()
            }
            .padding(.horizontal, 12).padding(.vertical, 6)
            .background(.regularMaterial, in: Capsule())
            .padding(.horizontal, Theme.margin)
            .onChange(of: remaining == 0) { _, locked in if locked { session.signOut() } }
        }
        .background(TouchWatcher { lastActivity = Date() })
    }
}

/// Installs a window-wide touch recognizer so any tap or scroll counts as activity.
private struct TouchWatcher: UIViewRepresentable {
    let onTouch: () -> Void

    func makeUIView(context: Context) -> UIView {
        let v = UIView(frame: .zero)
        v.isUserInteractionEnabled = false
        DispatchQueue.main.async {
            guard let window = v.window else { return }
            let r = TouchActivityRecognizer(target: nil, action: nil)
            r.cancelsTouchesInView = false
            r.onTouch = onTouch
            window.addGestureRecognizer(r)
            context.coordinator.recognizer = r
        }
        return v
    }

    func updateUIView(_ v: UIView, context: Context) {}

    static func dismantleUIView(_ v: UIView, coordinator: Coordinator) {
        if let r = coordinator.recognizer { r.view?.removeGestureRecognizer(r) }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var recognizer: UIGestureRecognizer? }
}
