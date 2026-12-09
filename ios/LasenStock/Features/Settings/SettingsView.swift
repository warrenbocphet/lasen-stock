import SwiftUI
import LasenCore

/// Settings (SPEC §10.10). Milestone 1: profile, change password, privacy policy, sign out, version.
/// Owner sections (Staff accounts, trading day, price alert, Square, shared device),
/// notifications, My PIN and Delete my account arrive in later milestones.
struct SettingsView: View {
    @Environment(SessionStore.self) private var session
    @Environment(SyncMonitor.self) private var sync
    @Environment(\.dismiss) private var dismiss
    @State private var confirmSignOut = false

    var body: some View {
        NavigationStack {
            List {
                if let member = session.member {
                    Section {
                        HStack(spacing: 12) {
                            Text(member.initial)
                                .font(.title3.bold())
                                .foregroundStyle(Theme.onApp)
                                .frame(width: 48, height: 48)
                                .background(Theme.app, in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(member.name).font(.headline)
                                Text(member.email).font(.footnote).foregroundStyle(Theme.muted)
                            }
                            Spacer()
                            Text(member.role.label)
                                .font(.caption.weight(.bold))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .foregroundStyle(Theme.app)
                                .background(Theme.appSoft, in: Capsule())
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                if let restaurant = session.restaurant {
                    Section("Restaurant") {
                        LabeledContent("Name", value: restaurant.name)
                        LabeledContent("Trading day starts at", value: restaurant.tradingCalendar.startLabel)
                    }
                }

                if session.permissions.canEditRestaurantSettings {
                    SquareSettingsSection()
                }

                Section("Account") {
                    NavigationLink("Change password") { ChangePasswordView() }
                    Link(destination: AppInfo.privacyPolicyURL) {
                        HStack {
                            Text("Privacy policy").foregroundStyle(Theme.ink)
                            Spacer()
                            Image(systemName: "arrow.up.right").foregroundStyle(Theme.muted)
                        }
                    }
                    Button("Sign out", role: .destructive) { confirmSignOut = true }
                }

                #if DEBUG
                Section("Developer") {
                    NavigationLink("Design components") { ComponentGalleryView() }
                }
                #endif

                Section {
                } footer: {
                    Text("Stock Control \(AppInfo.version)")
                        .frame(maxWidth: .infinity)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .confirmationDialog("Sign out?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign out", role: .destructive) {
                    dismiss()
                    session.signOut()
                }
            } message: {
                Text(sync.pending > 0
                     ? "\(sync.pending) changes are still waiting to sync. Connect to the internet first, or they may be lost."
                     : "You can sign in again with your email and password.")
            }
        }
    }
}

struct ChangePasswordView: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var current = ""
    @State private var new = ""
    @State private var again = ""
    @State private var busy = false
    @State private var error: String?

    private var rules: (longEnough: Bool, match: Bool) { PasswordRules.problems(password: new, again: again) }

    var body: some View {
        Form {
            Section {
                SecureField("Current password", text: $current).textContentType(.password)
            }
            Section {
                SecureField("New password", text: $new).textContentType(.newPassword)
                SecureField("Type it again", text: $again).textContentType(.newPassword)
            } footer: {
                Label("At least 8 characters · Both match",
                      systemImage: rules.longEnough && rules.match ? "checkmark" : "circle")
                    .foregroundStyle(rules.longEnough && rules.match ? Theme.ok : Theme.muted)
            }
            if let error {
                Section { Text(error).foregroundStyle(Theme.bad) }
            }
            Section {
                Button {
                    save()
                } label: {
                    if busy { ProgressView() } else { Text("Save new password") }
                }
                .disabled(busy || current.isEmpty || !rules.longEnough || !rules.match)
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg)
        .navigationTitle("Change password")
    }

    private func save() {
        busy = true
        error = nil
        Task {
            do {
                try await session.changePassword(current: current, new: new)
                dismiss()
            } catch {
                self.error = SessionStore.message(for: error)
            }
            busy = false
        }
    }
}

/// Square connection (Owner only, SPEC §10.10). OAuth runs through the server; tokens never reach the phone.
struct SquareSettingsSection: View {
    @Environment(SessionStore.self) private var session
    @Environment(\.openURL) private var openURL
    @State private var busy = false
    @State private var message: String?
    @State private var locations: [(id: String, name: String, area: String)] = []
    @State private var confirmDisconnect = false

    var body: some View {
        let r = session.restaurant
        Section {
            if r?.squareConnected == true {
                LabeledContent("Status", value: r?.squareLastSyncAt.map { "Connected · last sync \(WhoWhen.when($0, now: .now))" } ?? "Connected")
                Menu {
                    ForEach(locations, id: \.id) { l in
                        Button("\(l.name) · \(l.area)") { Task { await setLocation(l) } }
                    }
                } label: {
                    LabeledContent("Location", value: r?.squareLocationName ?? "Choose…")
                }
                .task { await loadLocations() }
                Button("Sync now") { Task { await run { _ = try await Backend.call("squareSyncNow"); return "Synced." } } }
                    .disabled(busy || r?.squareLocationId == nil)
                Button("Disconnect", role: .destructive) { confirmDisconnect = true }
            } else {
                Text("Square not connected").foregroundStyle(Theme.muted)
                Button("Connect Square") {
                    Task {
                        await run {
                            let res = try await Backend.call("squareConnectUrl")
                            if let s = res["url"] as? String, let url = URL(string: s) { openURL(url) }
                            return nil
                        }
                    }
                }
                .disabled(busy)
            }
            if let message { Text(message).font(.footnote).foregroundStyle(Theme.muted) }
        } header: {
            Text("Square")
        } footer: {
            Text("Sales come in ex GST for food cost % and Expected vs actual. Only LA'SEN's location is used.")
        }
        .confirmationDialog("Disconnect Square?", isPresented: $confirmDisconnect, titleVisibility: .visible) {
            Button("Disconnect", role: .destructive) { Task { await run { _ = try await Backend.call("squareDisconnect"); return "Disconnected." } } }
        } message: {
            Text("Sales stop coming in. Past sales stay.")
        }
    }

    private func run(_ work: () async throws -> String?) async {
        busy = true
        defer { busy = false }
        do { message = try await work() } catch { message = (error as NSError).localizedDescription }
    }

    private func loadLocations() async {
        guard let res = try? await Backend.call("squareLocations"), let list = res["locations"] as? [[String: Any]] else { return }
        locations = list.compactMap { l in
            guard let id = l["id"] as? String, let name = l["name"] as? String else { return nil }
            return (id, name, l["address"] as? String ?? "")
        }
    }

    private func setLocation(_ l: (id: String, name: String, area: String)) async {
        await run { _ = try await Backend.call("squareSetLocation", ["locationId": l.id, "locationName": l.name]); return "Location set." }
    }
}
